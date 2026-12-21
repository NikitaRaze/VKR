module tb_dct_avalon_st;
    timeunit 1ns;
    timeprecision 1ps;

    localparam int CONTINUOUS_BLOCKS = 13;
    localparam int PAUSED_BLOCKS = 9;
    localparam int STALLED_BLOCKS = 21;
    localparam int TOTAL_BLOCKS = CONTINUOUS_BLOCKS + PAUSED_BLOCKS + STALLED_BLOCKS;

    bit clk, rst_n;
    always #5 clk = ~clk;
    logic sink_valid, sink_ready, sink_startofpacket, sink_endofpacket;
    logic [71:0] sink_data;
    logic source_valid, source_ready, source_startofpacket, source_endofpacket;
    logic [87:0] source_data;
    dct_avalon_st dut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_sink_valid(sink_valid),
        .o_sink_ready(sink_ready),
        .i_sink_data(sink_data),
        .i_sink_startofpacket(sink_startofpacket),
        .i_sink_endofpacket(sink_endofpacket),
        .o_source_valid(source_valid),
        .i_source_ready(source_ready),
        .o_source_data(source_data),
        .o_source_startofpacket(source_startofpacket),
        .o_source_endofpacket(source_endofpacket)
    );

    logic [159:0] vectors [0:TOTAL_BLOCKS*8-1];
    bit frame_start [0:TOTAL_BLOCKS-1];
    bit frame_end [0:TOTAL_BLOCKS-1];
    int input_rows, core_rows, output_columns, output_frames;
    int input_gap_cycles, output_stall_cycles, backpressure_cycles, reservation_wait_cycles;
    bit was_stalled, saw_full_fifo, stalled_endofpacket;
    logic [89:0] stalled_output;

    task automatic send_frame(input int first_block, input int blocks, input bit with_gaps);
        for (int row = 0; row < blocks*8; row++) begin
            @(negedge clk);
            if (with_gaps && (row == 0 || row % 6 == 2)) begin
                sink_valid = 0;
                repeat (row == 0 ? 11 : 3) @(negedge clk);
            end
            sink_valid = 1;
            sink_data = vectors[first_block*8 + row][71:0];
            sink_startofpacket = row == 0;
            sink_endofpacket = row == blocks*8-1;
            do @(posedge clk); while (!sink_ready);
        end
    endtask

    task automatic finish_input_and_drain(input int blocks_sent);
        @(negedge clk);
        sink_valid = 0;
        while (output_columns < blocks_sent*8)
            @(negedge clk);
    endtask

    always @(posedge clk) begin
        if (rst_n) begin
            if (input_rows < CONTINUOUS_BLOCKS*8 && sink_valid && !sink_ready)
                $fatal(1, "Input throttled in the continuous scenario");
            if (sink_valid && sink_ready)
                input_rows++;
            if (input_rows >= CONTINUOUS_BLOCKS*8 &&
                input_rows < (CONTINUOUS_BLOCKS+PAUSED_BLOCKS)*8 &&
                input_rows % 8 != 0 && !sink_valid)
                input_gap_cycles++;
            if (sink_valid && !sink_ready && !source_ready)
                backpressure_cycles++;

            if (!dut.core_in_valid && (core_rows % 8 != 0 ||
                                       (core_rows > 0 && core_rows < CONTINUOUS_BLOCKS*8)))
                $fatal(1, "Unexpected bubble at core row %0d", core_rows);
            if (dut.core_in_valid) begin
                if (core_rows >= TOTAL_BLOCKS*8 || dut.core_pixels !== vectors[core_rows][71:0])
                    $fatal(1, "Wrong input data or extra row at DCT input %0d", core_rows);
                core_rows++;
            end

            if (dut.committed_columns > 64 || dut.fifo_count > dut.committed_columns ||
                (dut.core_out_valid && dut.fifo_count == 64 && !dut.pop_column))
                $fatal(1, "Output reservation or FIFO overflow");
            if (dut.fifo_count == 64)
                saw_full_fifo = 1;
            if (!source_ready && !dut.feeding && dut.bank_full[dut.read_bank] &&
                dut.fifo_count <= 56 && dut.committed_columns > 56 && !dut.launch_block)
                reservation_wait_cycles++;

            if (was_stalled && (!source_valid ||
                {source_startofpacket, source_endofpacket, source_data} !== stalled_output))
                $fatal(1, "Output changed while stalled at column %0d", output_columns);
            was_stalled = source_valid && !source_ready;
            if (was_stalled) begin
                stalled_output = {source_startofpacket, source_endofpacket, source_data};
                output_stall_cycles++;
                if (source_endofpacket)
                    stalled_endofpacket = 1;
            end

            if (output_columns > 0 && output_columns < CONTINUOUS_BLOCKS*8 && !source_valid)
                $fatal(1, "Unexpected bubble at continuous output column %0d", output_columns);
            if (source_valid && source_ready) begin
                if (output_columns >= TOTAL_BLOCKS*8)
                    $fatal(1, "Unexpected extra output column");
                if (source_data !== vectors[output_columns][159:72])
                    $fatal(1, "Block %0d, column %0d: got %h, expected %h",
                           output_columns / 8, output_columns % 8, source_data,
                           vectors[output_columns][159:72]);
                if (source_startofpacket !==
                    ((output_columns % 8 == 0) && frame_start[output_columns / 8]) ||
                    source_endofpacket !==
                    ((output_columns % 8 == 7) && frame_end[output_columns / 8]))
                    $fatal(1, "Incorrect frame markers at column %0d", output_columns);
                if (source_endofpacket)
                    output_frames++;
                output_columns++;
            end
        end
    end

    initial begin
        $readmemh("avalon_st_vectors.hex", vectors);
        // Frame ranges are inclusive. The seven frames share one core reset.
        frame_start[0] = 1;  frame_end[8] = 1;
        frame_start[9] = 1;  frame_end[12] = 1;
        frame_start[13] = 1; frame_end[13] = 1;
        frame_start[14] = 1; frame_end[18] = 1;
        frame_start[19] = 1; frame_end[21] = 1;
        frame_start[22] = 1; frame_end[27] = 1;
        frame_start[28] = 1; frame_end[42] = 1;
        sink_valid = 0;
        sink_data = '0;
        sink_startofpacket = 0;
        sink_endofpacket = 0;
        source_ready = 1;
        repeat (3) @(negedge clk);
        rst_n = 1;

        send_frame(0, 9, 0);
        send_frame(9, 4, 0);
        finish_input_and_drain(CONTINUOUS_BLOCKS);
        $display("PASS: continuous, 2 frames, 13 blocks, 832 coefficients, no bubbles");

        send_frame(13, 1, 1);
        send_frame(14, 5, 1);
        send_frame(19, 3, 1);
        finish_input_and_drain(CONTINUOUS_BLOCKS + PAUSED_BLOCKS);
        if (input_gap_cycles == 0)
            $fatal(1, "Input gaps inside blocks were not exercised");
        $display("PASS: input gaps, 3 frames, 9 blocks, 576 coefficients");

        source_ready = 0;
        fork
            begin
                send_frame(22, 6, 0);
                send_frame(28, 15, 0);
                finish_input_and_drain(TOTAL_BLOCKS);
            end
            begin
                wait (source_valid);
                repeat (160) @(negedge clk);
                source_ready = 1;
                wait (source_valid && source_endofpacket);
                @(negedge clk);
                source_ready = 0;
                repeat (6) @(negedge clk);
                source_ready = 1;
            end
        join
        if (!saw_full_fifo || output_stall_cycles < 150 || backpressure_cycles == 0 ||
            reservation_wait_cycles == 0 || !stalled_endofpacket)
            $fatal(1, "Output stalls did not exercise full FIFO, reservation, backpressure and endofpacket");
        $display("PASS: output stall, 2 frames, 21 blocks, 1344 coefficients");

        repeat (40) @(negedge clk);
        if (input_rows != TOTAL_BLOCKS*8 || core_rows != TOTAL_BLOCKS*8 ||
            output_columns != TOTAL_BLOCKS*8 || output_frames != 7 || dut.committed_columns != 0)
            $fatal(1, "Incorrect final counts");
        $display("PASS: 7 frames, 43 blocks, 2752 coefficients; %0d stalled output cycles",
                 output_stall_cycles);
        $finish;
    end

    initial begin
        #20000;
        $fatal(1, "Simulation timeout");
    end
endmodule
