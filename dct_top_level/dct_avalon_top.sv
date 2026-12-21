module dct_avalon_top #(
    parameter integer DCT_VERSION = 65536
) (
    input  logic        i_clk,
    input  logic        i_rst,

    input  logic        i_avalon_read,
    input  logic        i_avalon_write,
    input  logic [15:0] i_avalon_address,
    input  logic [31:0] i_avalon_writedata,
    input  logic [3:0]  i_avalon_byteenable,

    output logic        o_avalon_waitrequest,
    output logic        o_avalon_readdatavalid,
    output logic        o_avalon_writeresponsevalid,
    output logic [31:0] o_avalon_readdata,
    output logic [1:0]  o_avalon_response
);
    avalon_mm_intf #(.DATA_WIDTH(32), .ADDR_WIDTH(16)) avalon_if();
    logic rst_n;
    logic reset_request, start_request, memory_mode, block_count_write;
    logic mem_write, mem_read;
    logic [31:0] block_count, mem_addr;
    logic signed [8:0] mem_in_data;
    logic signed [10:0] mem_out_data;
    logic busy, job_active, done, mem_rd_valid;
    logic [5:0] error_set;

    logic core_rst_n, core_in_valid, core_out_valid;
    logic [71:0] pixels;
    logic [87:0] coefficients;
    logic [5:0] row_limit, rows_fetched;
    logic start_job, count_valid, address_valid, memory_command_valid;
    logic ram_write, ram_read, fifo_push, fifo_pop, fifo_empty, fifo_address_matches;

    // One FIFO entry is an entire column. Avalon reads its coefficients one by one.
    logic [87:0] fifo_column;
    logic [5:0] columns_written, fifo_count;
    logic [8:0] coefficients_read;

    assign avalon_if.read              = i_avalon_read;
    assign avalon_if.write             = i_avalon_write;
    assign avalon_if.address           = i_avalon_address;
    assign avalon_if.writedata         = i_avalon_writedata;
    assign avalon_if.byteenable        = i_avalon_byteenable;
    assign o_avalon_waitrequest        = avalon_if.waitrequest;
    assign o_avalon_readdatavalid      = avalon_if.readdatavalid;
    assign o_avalon_writeresponsevalid = avalon_if.writeresponsevalid;
    assign o_avalon_readdata           = avalon_if.readdata;
    assign o_avalon_response           = avalon_if.response;

    assign rst_n = !i_rst;
    assign core_rst_n = rst_n && !reset_request;
    assign count_valid = block_count >= 32'd1 && block_count <= 32'd4;
    assign start_job = core_rst_n && start_request && memory_mode && !busy && count_valid;
    assign job_active = busy || start_job;

    assign address_valid = mem_addr[31:8] == '0;
    assign memory_command_valid = !busy && (mem_write ^ mem_read);
    assign ram_write = core_rst_n && !start_job && memory_command_valid && mem_write && address_valid;
    assign ram_read = core_rst_n && busy && rows_fetched < row_limit;

    assign fifo_push = core_rst_n && busy && core_out_valid && columns_written < row_limit;
    assign fifo_empty = fifo_count == '0;
    assign fifo_address_matches = mem_addr[7:0] == coefficients_read[7:0];
    assign fifo_pop = core_rst_n && !start_job && memory_command_valid && mem_read &&
                      address_valid && !fifo_empty && fifo_address_matches;

    assign error_set[0] = start_request && busy;
    assign error_set[1] = start_request && memory_mode && !busy && !count_valid;
    assign error_set[2] = block_count_write && job_active;
    assign error_set[3] = memory_command_valid &&
                          (!address_valid || (mem_read && !fifo_empty && !fifo_address_matches));
    assign error_set[4] = (start_request && !memory_mode && !busy) ||
                          ((mem_read || mem_write) && (!memory_command_valid || start_job));
    assign error_set[5] = memory_command_valid && mem_read && address_valid && fifo_empty;

    dct_avalon_wrapper #(.VERSION(DCT_VERSION)) u_wrapper (
        .i_clk(i_clk), .i_rst_n(rst_n), .avalon_if(avalon_if),
        .i_ready(!job_active && !reset_request), .i_busy(job_active && !reset_request),
        .i_done(done && !start_job && !reset_request),
        .i_mem_rd_valid(mem_rd_valid && !mem_read && !start_job && !reset_request),
        .i_error_set(error_set), .i_mem_out_data(mem_out_data),
        .o_reset(reset_request), .o_start(start_request), .o_memory_mode(memory_mode),
        .o_block_count(block_count), .o_block_count_write(block_count_write),
        .o_mem_in_data(mem_in_data), .o_mem_addr(mem_addr),
        .o_mem_write(mem_write), .o_mem_read(mem_read)
    );

    dct_mm_input_ram u_input_ram (
        .i_clk(i_clk), .i_pixel_write(ram_write), .i_pixel_addr(mem_addr[7:0]),
        .i_pixel_data(mem_in_data), .i_row_read(ram_read), .i_row_addr(rows_fetched[4:0]),
        .o_row_data(pixels)
    );

    top_2d_dct_8x8 u_dct (
        .i_clk(i_clk), .i_rst_n(core_rst_n), .i_valid(core_in_valid),
        .i_p0(pixels[ 0 +: 9]), .i_p1(pixels[ 9 +: 9]),
        .i_p2(pixels[18 +: 9]), .i_p3(pixels[27 +: 9]),
        .i_p4(pixels[36 +: 9]), .i_p5(pixels[45 +: 9]),
        .i_p6(pixels[54 +: 9]), .i_p7(pixels[63 +: 9]),
        .o_valid(core_out_valid),
        .o_coeff0(coefficients[ 0 +: 11]), .o_coeff1(coefficients[11 +: 11]),
        .o_coeff2(coefficients[22 +: 11]), .o_coeff3(coefficients[33 +: 11]),
        .o_coeff4(coefficients[44 +: 11]), .o_coeff5(coefficients[55 +: 11]),
        .o_coeff6(coefficients[66 +: 11]), .o_coeff7(coefficients[77 +: 11])
    );

    dct_fifo #(.DATA_WIDTH(88), .ADDR_WIDTH(5)) u_output_fifo (
        .i_clk(i_clk), .i_rst_n(rst_n), .i_clear(reset_request || start_job),
        .i_push(fifo_push), .i_push_data(coefficients),
        .i_pop(fifo_pop && coefficients_read[2:0] == 3'd7),
        .o_front_data(fifo_column), .o_count(fifo_count)
    );

    always_ff @(posedge i_clk or negedge rst_n) begin
        if (!rst_n) begin
            busy              <= 1'b0;
            done              <= 1'b0;
            mem_rd_valid      <= 1'b0;
            mem_out_data      <= '0;
            core_in_valid     <= 1'b0;
            row_limit         <= '0;
            rows_fetched      <= '0;
            columns_written   <= '0;
            coefficients_read <= '0;
        end else if (reset_request || start_job) begin
            busy              <= start_job;
            done              <= 1'b0;
            mem_rd_valid      <= 1'b0;
            mem_out_data      <= '0;
            core_in_valid     <= 1'b0;
            row_limit         <= start_job ? {block_count[2:0], 3'b000} : 6'd0;
            rows_fetched      <= '0;
            columns_written   <= '0;
            coefficients_read <= '0;
        end else begin
            core_in_valid <= ram_read;
            if (ram_read)
                rows_fetched <= rows_fetched + 1'b1;

            if (fifo_push) begin
                columns_written <= columns_written + 1'b1;
                if (columns_written + 6'd1 == row_limit) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                end
            end

            if (mem_read)
                mem_rd_valid <= fifo_pop;

            if (fifo_pop) begin
                mem_out_data <= fifo_column[coefficients_read[2:0]*11 +: 11];
                coefficients_read <= coefficients_read + 1'b1;
            end
        end
    end
endmodule
