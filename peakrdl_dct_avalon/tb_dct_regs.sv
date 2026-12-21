module tb_dct_regs;
    bit clk;
    bit busy, set_errors;
    always #5 clk = ~clk;

    logic rst_n;
    logic reset_command, start, memory_mode, block_count_write;
    logic [31:0] block_count, mem_addr;
    logic signed [8:0] mem_in_data;
    logic mem_write, mem_read;
    avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(16)) avalon_if();

    dct_avalon_wrapper dut (
        .i_clk(clk), .i_rst_n(rst_n), .avalon_if(avalon_if),
        .i_ready(!busy), .i_busy(busy), .i_done(1'b1), .i_mem_rd_valid(1'b1),
        .i_error_set({set_errors, 4'b0, set_errors}), .i_mem_out_data(-11'sd3),
        .o_reset(reset_command), .o_start(start), .o_memory_mode(memory_mode),
        .o_block_count(block_count), .o_block_count_write(block_count_write),
        .o_mem_in_data(mem_in_data), .o_mem_addr(mem_addr),
        .o_mem_write(mem_write), .o_mem_read(mem_read)
    );

    task automatic write_word(input logic [15:0] word_addr,
                              input logic [31:0] value,
                              input logic [3:0] lanes = 4'hf,
                              input logic [1:0] expected_response = 2'b00);
        @(negedge clk);
        avalon_if.address = word_addr;
        avalon_if.byteenable = lanes;
        avalon_if.writedata = value;
        avalon_if.write = 1'b1;
        #1;
        if (avalon_if.waitrequest || !avalon_if.writeresponsevalid || avalon_if.response != expected_response)
            $fatal(1, "Unexpected write response at word %h", word_addr);
        if (block_count_write !== (word_addr == 16'h5 && lanes != 0))
            $fatal(1, "Unexpected BLOCK_COUNT write strobe at word %h", word_addr);
        @(posedge clk);
        #1;
        avalon_if.write = 1'b0;
    endtask

    task automatic read_word(input logic [15:0] word_addr,
                             input logic [31:0] expected,
                             input logic [1:0] expected_response = 2'b00);
        @(negedge clk);
        avalon_if.address = word_addr;
        avalon_if.byteenable = 4'hf;
        avalon_if.read = 1'b1;
        #1;
        if (avalon_if.waitrequest || !avalon_if.readdatavalid ||
            avalon_if.response != expected_response || avalon_if.readdata !== expected)
            $fatal(1, "Read word %h: got %h, expected %h (response %b)",
                   word_addr, avalon_if.readdata, expected, avalon_if.response);
        @(posedge clk);
        #1;
        avalon_if.read = 1'b0;
    endtask

    initial begin
        rst_n = 0;
        avalon_if.read = 0;
        avalon_if.write = 0;
        avalon_if.address = 0;
        avalon_if.byteenable = 0;
        avalon_if.writedata = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;

        read_word(16'h0, 32'h00010000); // VERSION
        read_word(16'h3, 32'h0000000d); // STATUS
        read_word(16'h5, 32'd1);        // BLOCK_COUNT reset
        write_word(16'h5, 32'd4);
        read_word(16'h5, 32'd4);
        busy = 1;
        write_word(16'h5, 32'd2);
        read_word(16'h5, 32'd4);        // hardware inhibited the write
        busy = 0;

        write_word(16'h6, 32'hffffffff); // MEM_IN_DATA
        read_word(16'h6, 32'h000001ff);  // reserved bits read as zero
        write_word(16'h6, 32'h0, 4'b0001);
        read_word(16'h6, 32'h00000100);  // preserve the upper pixel bit
        write_word(16'h7, 32'h000000a5); // MEM_ADDR
        read_word(16'h7, 32'h000000a5);
        read_word(16'h9, 32'h000007fd);  // MEM_OUT_DATA

        write_word(16'h2, 32'h00000003, 4'b0010);
        if (start || memory_mode)
            $fatal(1, "Disabled byte triggered START");
        write_word(16'h2, 32'h00000003, 4'b0001);
        if (!start || !memory_mode)
            $fatal(1, "Memory START command missing");
        @(posedge clk);
        #1;
        if (start || memory_mode)
            $fatal(1, "START did not self-clear");
        write_word(16'h8, 32'h00000001);
        if (!mem_write || mem_read || mem_addr != 32'ha5 || mem_in_data != 9'sh100)
            $fatal(1, "Wrong memory write strobe");
        write_word(16'h8, 32'h00000002);
        if (mem_write || !mem_read)
            $fatal(1, "Wrong memory read strobe");

        set_errors = 1;
        @(posedge clk);
        #1;
        set_errors = 0;
        read_word(16'h4, 32'h21);
        write_word(16'h4, 32'h20, 4'b0010);
        read_word(16'h4, 32'h21);
        write_word(16'h4, 32'h20, 4'b0001);
        read_word(16'h4, 32'h01); // W1C preserves other flags

        write_word(16'h1, 32'h1);
        if (!reset_command || block_count != 32'd1)
            $fatal(1, "RESET pulse missing");
        read_word(16'h5, 32'd1);
        read_word(16'h4, 32'd0);
        read_word(16'hf, 32'h0, 2'b10);
        // Every upper address bit must participate in register decoding.
        for (int bit_idx = 4; bit_idx < 16; bit_idx++) begin
            read_word(16'h1 << bit_idx, 32'h0, 2'b10);
            write_word((16'h1 << bit_idx) | 16'h5, 32'd3, 4'hf, 2'b10);
            read_word(16'h5, 32'd1);
        end
        write_word(16'h0, 32'hffffffff, 4'hf, 2'b10);
        read_word(16'h2, 32'h0, 2'b10);

        $display("PASS: Avalon-MM register map, byte enables, command pulses and W1C");
        $finish;
    end

    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end
endmodule
