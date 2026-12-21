module tb_dct_avalon_top;
    timeunit 1ns;
    timeprecision 1ps;

    localparam logic [15:0] RESET = 16'h1, START = 16'h2, STATUS = 16'h3, ERROR = 16'h4,
                            BLOCK_COUNT = 16'h5, MEM_IN_DATA = 16'h6, MEM_ADDR = 16'h7,
                            MEM_CMD = 16'h8, MEM_OUT_DATA = 16'h9;

    bit clk, rst;
    always #5 clk = ~clk;
    avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(16)) avalon_if();
    dct_avalon_top dut (
        .i_clk(clk),
        .i_rst(rst),
        .i_avalon_read(avalon_if.read),
        .i_avalon_write(avalon_if.write),
        .i_avalon_address(avalon_if.address),
        .i_avalon_writedata(avalon_if.writedata),
        .i_avalon_byteenable(avalon_if.byteenable),
        .o_avalon_waitrequest(avalon_if.waitrequest),
        .o_avalon_readdatavalid(avalon_if.readdatavalid),
        .o_avalon_writeresponsevalid(avalon_if.writeresponsevalid),
        .o_avalon_readdata(avalon_if.readdata),
        .o_avalon_response(avalon_if.response)
    );

    int expected [0:255];

    task automatic write_word(input logic [15:0] address, input logic [31:0] data);
        @(negedge clk);
        avalon_if.address = address;
        avalon_if.writedata = data;
        avalon_if.write = 1;
        do @(posedge clk); while (avalon_if.waitrequest);
        if (!avalon_if.writeresponsevalid || avalon_if.response != 0)
            $fatal(1, "Avalon write failed at word %h", address);
        #1;
        avalon_if.write = 0;
    endtask

    task automatic read_word(input logic [15:0] address, output logic [31:0] data);
        @(negedge clk);
        avalon_if.address = address;
        avalon_if.read = 1;
        do @(posedge clk); while (avalon_if.waitrequest);
        if (!avalon_if.readdatavalid || avalon_if.response != 0)
            $fatal(1, "Avalon read failed at word %h", address);
        data = avalon_if.readdata;
        #1;
        avalon_if.read = 0;
    endtask

    task automatic expect_word(input logic [15:0] address, input logic [31:0] expected);
        logic [31:0] actual;
        read_word(address, actual);
        if (actual !== expected)
            $fatal(1, "Word %h: got %h, expected %h", address, actual, expected);
    endtask

    task automatic load_image;
        int input_file, coeff_file, width, height, pixel;
        input_file = $fopen("../test_data/photo_16x16_input.txt", "r");
        coeff_file = $fopen("../test_data/photo_16x16_coeffs.txt", "r");
        if (input_file == 0 || coeff_file == 0)
            $fatal(1, "Could not open the image files");
        if ($fscanf(input_file, "%d %d", width, height) != 2 || width != 16 || height != 16)
            $fatal(1, "Bad input image header");
        if ($fscanf(coeff_file, "%d %d", width, height) != 2 || width != 16 || height != 16)
            $fatal(1, "Bad reference image header");
        for (int i = 0; i < 256; i++) begin
            if ($fscanf(input_file, "%d", pixel) != 1 || $fscanf(coeff_file, "%d", expected[i]) != 1)
                $fatal(1, "Missing image value at index %0d", i);
            write_word(MEM_ADDR, i);
            write_word(MEM_IN_DATA, {23'b0, pixel[8:0]});
            write_word(MEM_CMD, 1);
        end
        $fclose(input_file);
        $fclose(coeff_file);
    endtask

    task automatic wait_done;
        logic [31:0] status;
        repeat (120) begin
            read_word(STATUS, status);
            if (status[2]) begin
                if (status[1:0] !== 2'b01)
                    $fatal(1, "Unexpected status at completion: %h", status);
                return;
            end
        end
        $fatal(1, "Timed out waiting for DONE");
    endtask

    task automatic drain_results(input int count);
        logic [31:0] data;
        for (int i = 0; i < count; i++) begin
            write_word(MEM_ADDR, i);
            write_word(MEM_CMD, 2);
            // The command is consumed on the next rising edge.
            @(posedge clk);
            #1;
            expect_word(STATUS, 13);
            read_word(MEM_OUT_DATA, data);
            if (data !== {21'b0, expected[i][10:0]})
                $fatal(1, "Coefficient %0d: got %0d, expected %0d", i, $signed(data[10:0]), expected[i]);
        end
    endtask

    initial begin
        rst = 1;
        avalon_if.address = 0;
        avalon_if.writedata = 0;
        avalon_if.byteenable = 4'hf;
        avalon_if.read = 0;
        avalon_if.write = 0;
        repeat (2) @(negedge clk);
        rst = 0;
        expect_word(STATUS, 1);
        expect_word(BLOCK_COUNT, 1);

        // A high address bit must not alias the low BLOCK_COUNT address.
        @(negedge clk);
        avalon_if.address = 16'h8005;
        avalon_if.writedata = 3;
        avalon_if.write = 1;
        do @(posedge clk); while (avalon_if.waitrequest);
        if (avalon_if.writeresponsevalid !== 1'b1 || avalon_if.response !== 2'b10)
            $fatal(1, "Expected an address error for word 0x8005");
        #1;
        avalon_if.write = 0;
        expect_word(BLOCK_COUNT, 1);

        write_word(START, 1);
        expect_word(STATUS, 1);
        expect_word(ERROR, 32'h10);
        write_word(ERROR, 32'h10);
        write_word(BLOCK_COUNT, 5);
        write_word(START, 3);
        expect_word(STATUS, 1);
        expect_word(ERROR, 32'h02);
        write_word(ERROR, 32'h02);
        write_word(MEM_ADDR, 256);
        write_word(MEM_CMD, 1);
        @(posedge clk);
        #1;
        expect_word(ERROR, 32'h08);
        write_word(ERROR, 32'h08);

        load_image();
        write_word(BLOCK_COUNT, 4);
        write_word(START, 3);
        write_word(START, 3);
        write_word(BLOCK_COUNT, 1);
        write_word(MEM_CMD, 2);
        expect_word(BLOCK_COUNT, 4);
        expect_word(ERROR, 32'h15);
        write_word(ERROR, 32'h15);
        wait_done();

        write_word(MEM_ADDR, 1);
        write_word(MEM_CMD, 2);
        expect_word(STATUS, 5);
        expect_word(ERROR, 32'h08); // FIFO head is still at index zero
        write_word(ERROR, 32'h08);
        drain_results(256);
        write_word(MEM_CMD, 2);
        expect_word(STATUS, 5);
        expect_word(ERROR, 32'h20); // empty FIFO
        write_word(ERROR, 32'h20);

        write_word(BLOCK_COUNT, 1);
        write_word(START, 3);
        wait_done();
        drain_results(64);
        expect_word(ERROR, 0);

        write_word(BLOCK_COUNT, 4);
        write_word(START, 3);
        repeat (16) @(posedge clk);
        write_word(RESET, 1);
        repeat (80) @(posedge clk);
        expect_word(STATUS, 1);
        expect_word(BLOCK_COUNT, 1);
        expect_word(MEM_OUT_DATA, 0);

        // A new job can reuse the pixels in RAM after a soft reset.
        write_word(START, 3);
        wait_done();
        drain_results(64);
        expect_word(ERROR, 0);
        $display("PASS: RAM -> DCT -> FIFO, 256 coefficients and repeat/reset cases");
        $finish;
    end

    initial begin
        #50000;
        $fatal(1, "Simulation timeout");
    end
endmodule
