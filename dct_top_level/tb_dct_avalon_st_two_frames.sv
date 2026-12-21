module tb_dct_avalon_st_two_frames;
    timeunit 1ns;
    timeprecision 1ps;

    localparam int RAM_ADDR_WIDTH = 8;
    localparam logic [RAM_ADDR_WIDTH-1:0] FRAME1_BLOCKS = 9, FRAME2_BLOCKS = 4;
    localparam logic [RAM_ADDR_WIDTH-1:0] FRAME1_BASE = 16, FRAME2_BASE = 96;
    localparam int FRAME1_ROWS = FRAME1_BLOCKS * 8;
    localparam int TOTAL_ROWS = FRAME1_ROWS + FRAME2_BLOCKS * 8;

    bit clk;
    bit rst_n;
    always #5 clk = ~clk;

    logic frame_valid, frame_ready;
    logic [RAM_ADDR_WIDTH-1:0] frame_base_addr, frame_block_count;
    logic ram_read;
    logic [RAM_ADDR_WIDTH-1:0] ram_read_addr;
    logic [71:0] ram_read_data;
    logic source_valid, source_ready, source_startofpacket, source_endofpacket;
    logic [87:0] source_data;

    dct_avalon_st_ram_top #(.RAM_ADDR_WIDTH(RAM_ADDR_WIDTH)) dut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_frame_valid(frame_valid),
        .o_frame_ready(frame_ready),
        .i_frame_base_addr(frame_base_addr),
        .i_frame_block_count(frame_block_count),
        .o_ram_read(ram_read),
        .o_ram_read_addr(ram_read_addr),
        .i_ram_read_data(ram_read_data),
        .o_source_valid(source_valid),
        .i_source_ready(source_ready),
        .o_source_data(source_data),
        .o_source_startofpacket(source_startofpacket),
        .o_source_endofpacket(source_endofpacket)
    );

    logic [159:0] vectors [0:43*8-1];
    logic [71:0] frame_ram [0:(1 << RAM_ADDR_WIDTH)-1];
    int ram_reads, rows_sent, core_rows, columns_received, frames_received;
    int ram_stall_cycles;
    bit check_continuous;
    bit ram_was_stalled, output_was_stalled;
    logic [RAM_ADDR_WIDTH-1:0] held_addr;
    logic [73:0] held_row;
    logic [89:0] held_column;

    // Model the external RAM's registered read port and clock enable.
    always @(posedge clk) begin
        if (ram_read)
            ram_read_data <= frame_ram[ram_read_addr];
    end

    task automatic send_frame(input logic [RAM_ADDR_WIDTH-1:0] base_addr,
                              input logic [RAM_ADDR_WIDTH-1:0] block_count);
        frame_valid = 1'b1;
        frame_base_addr = base_addr;
        frame_block_count = block_count;
        do @(posedge clk); while (!frame_ready);
        @(negedge clk);
        frame_valid = 1'b0;
    endtask

    always @(posedge clk) begin
        if (rst_n) begin
            if (check_continuous && ram_reads > 0 && ram_reads < TOTAL_ROWS && !ram_read)
                $fatal(1, "Gap in RAM reads after %0d rows", ram_reads);
            if (ram_read) begin
                if (ram_reads >= TOTAL_ROWS ||
                    ram_read_addr != (ram_reads < FRAME1_ROWS ? FRAME1_BASE + ram_reads :
                                      FRAME2_BASE + ram_reads - FRAME1_ROWS))
                    $fatal(1, "Unexpected RAM address %0d for row %0d", ram_read_addr, ram_reads);
                ram_reads++;
            end

            if (ram_was_stalled &&
                (!dut.sink_valid || ram_read_addr !== held_addr ||
                 {dut.sink_startofpacket, dut.sink_endofpacket, ram_read_data} !== held_row))
                $fatal(1, "RAM address, row or markers changed while the DCT input was stalled");
            ram_was_stalled = dut.sink_valid && !dut.sink_ready;
            if (ram_was_stalled) begin
                if (ram_read)
                    $fatal(1, "RAM read with the previous row still pending");
                ram_stall_cycles++;
                held_addr = ram_read_addr;
                held_row = {dut.sink_startofpacket, dut.sink_endofpacket, ram_read_data};
            end

            if (dut.sink_valid && dut.sink_ready) begin
                if (rows_sent >= TOTAL_ROWS || ram_read_data !== vectors[rows_sent][71:0])
                    $fatal(1, "Wrong input data at row %0d", rows_sent);
                if (dut.sink_startofpacket !== (rows_sent == 0 || rows_sent == FRAME1_ROWS) ||
                    dut.sink_endofpacket !== (rows_sent == FRAME1_ROWS - 1 || rows_sent == TOTAL_ROWS - 1))
                    $fatal(1, "Wrong input frame markers at row %0d", rows_sent);
                rows_sent++;
            end
            if (check_continuous && core_rows > 0 && core_rows < TOTAL_ROWS && !dut.u_stream.core_in_valid)
                $fatal(1, "Gap at DCT input after row %0d", core_rows);
            if (dut.u_stream.core_in_valid)
                core_rows++;

            if (output_was_stalled &&
                (!source_valid || {source_startofpacket, source_endofpacket, source_data} !== held_column))
                $fatal(1, "Output column or markers changed while the receiver was stalled");
            output_was_stalled = source_valid && !source_ready;
            if (output_was_stalled)
                held_column = {source_startofpacket, source_endofpacket, source_data};

            if (source_valid && source_ready) begin
                if (columns_received >= TOTAL_ROWS)
                    $fatal(1, "Extra output column");
                if (source_data !== vectors[columns_received][159:72])
                    $fatal(1, "Wrong coefficients in block %0d, column %0d",
                           columns_received / 8, columns_received % 8);
                if (source_startofpacket !== (columns_received == 0 || columns_received == FRAME1_ROWS) ||
                    source_endofpacket !== (columns_received == FRAME1_ROWS - 1 ||
                                             columns_received == TOTAL_ROWS - 1))
                    $fatal(1, "Wrong frame markers at output column %0d", columns_received);
                if (source_endofpacket)
                    frames_received++;
                columns_received++;
            end
        end
    end

    task automatic run_pair(input bit with_stall);
        ram_reads = 0;
        rows_sent = 0;
        core_rows = 0;
        columns_received = 0;
        frames_received = 0;
        ram_stall_cycles = 0;
        check_continuous = !with_stall;
        source_ready = !with_stall;
        send_frame(FRAME1_BASE, FRAME1_BLOCKS);
        send_frame(FRAME2_BASE, FRAME2_BLOCKS);
        if (with_stall) begin
            repeat (160) @(negedge clk);
            source_ready = 1'b1;
        end
        wait (columns_received == TOTAL_ROWS);
        repeat (40) @(negedge clk);
        if (ram_reads != TOTAL_ROWS || rows_sent != TOTAL_ROWS ||
            core_rows != TOTAL_ROWS || frames_received != 2)
            $fatal(1, "Unexpected final counts");
        if (with_stall && ram_stall_cycles == 0)
            $fatal(1, "Output stall did not reach the RAM reader");
        if (with_stall)
            $display("PASS: stalled, 2 frames, %0d blocks, %0d coefficients, RAM paused for %0d cycles",
                     TOTAL_ROWS / 8, columns_received * 8, ram_stall_cycles);
        else
            $display("PASS: continuous, 2 frames, %0d blocks, %0d coefficients, no gaps in RAM or DCT",
                     TOTAL_ROWS / 8, columns_received * 8);
    endtask

    initial begin
        frame_valid = 1'b0;
        frame_base_addr = '0;
        frame_block_count = '0;
        source_ready = 1'b0;
        $readmemh("avalon_st_vectors.hex", vectors);
        for (int row = 0; row < FRAME1_ROWS; row++)
            frame_ram[FRAME1_BASE + row] = vectors[row][71:0];
        for (int row = 0; row < TOTAL_ROWS - FRAME1_ROWS; row++)
            frame_ram[FRAME2_BASE + row] = vectors[FRAME1_ROWS + row][71:0];
        $display("RAM: frame 1 at %0d..%0d, frame 2 at %0d..%0d",
                 FRAME1_BASE, FRAME1_BASE + FRAME1_ROWS - 1,
                 FRAME2_BASE, FRAME2_BASE + TOTAL_ROWS - FRAME1_ROWS - 1);

        repeat (3) @(negedge clk);
        rst_n = 1;
        run_pair(1'b0);
        run_pair(1'b1);
        $display("PASS: RAM reader, 4 frames, 26 blocks, 1664 coefficients");
        $finish;
    end

    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end
endmodule
