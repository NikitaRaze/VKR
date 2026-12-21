module dct_avalon_st (
    input  logic i_clk,
    input  logic i_rst_n,

    input  logic        i_sink_valid,
    output logic        o_sink_ready,
    input  logic [71:0] i_sink_data,
    input  logic        i_sink_startofpacket,
    input  logic        i_sink_endofpacket,

    output logic        o_source_valid,
    input  logic        i_source_ready,
    output logic [87:0] o_source_data,
    output logic        o_source_startofpacket,
    output logic        o_source_endofpacket
);
    logic [1:0] bank_full;
    logic [1:0] bank_sop, bank_eop;
    logic write_bank, read_bank;
    logic [2:0] write_row, read_row;
    logic accept_row, launch_block, feeding;

    logic core_in_valid, core_out_valid;
    logic [71:0] core_pixels;
    logic [87:0] core_coefficients;

    // A tag follows each launched block until its eighth output column.
    logic [1:0] block_tag;
    logic [2:0] output_col;

    logic [6:0] fifo_count, committed_columns;
    logic pop_column;

    assign o_sink_ready = i_rst_n && !bank_full[write_bank];
    assign accept_row = i_sink_valid && o_sink_ready;

    assign o_source_valid = i_rst_n && fifo_count != 0;
    assign pop_column = o_source_valid && i_source_ready;

    // Includes both queued results and results still owed by the core.
    // A column accepted on this edge also frees a slot for a new reservation.
    assign launch_block = i_rst_n && !feeding && bank_full[read_bank] &&
                          (committed_columns <= 7'd56 ||
                           (committed_columns == 7'd57 && pop_column));
    assign core_in_valid = feeding || launch_block;

    dct_stream_input_ram u_input_ram (
        .i_clk(i_clk), .i_write_en(accept_row), .i_write_addr({write_bank, write_row}),
        .i_write_data(i_sink_data), .i_read_addr({read_bank, read_row}),
        .o_read_data(core_pixels)
    );

    dct_fifo #(.DATA_WIDTH(2), .ADDR_WIDTH(3)) u_tag_fifo (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_clear(1'b0),
        .i_push(launch_block), .i_push_data({bank_sop[read_bank], bank_eop[read_bank]}),
        .i_pop(core_out_valid && output_col == 3'd7),
        .o_front_data(block_tag), .o_count()
    );

    dct_fifo #(.DATA_WIDTH(90), .ADDR_WIDTH(6)) u_output_fifo (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_clear(1'b0),
        .i_push(core_out_valid), .i_push_data({
            block_tag[1] && output_col == 3'd0,
            block_tag[0] && output_col == 3'd7,
            core_coefficients
        }),
        .i_pop(pop_column),
        .o_front_data({o_source_startofpacket, o_source_endofpacket, o_source_data}),
        .o_count(fifo_count)
    );

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            bank_full  <= '0;
            write_bank <= 1'b0;
            read_bank  <= 1'b0;
            write_row  <= '0;
            read_row   <= '0;
            feeding    <= 1'b0;
        end else begin
            if (accept_row) begin
                write_row <= write_row + 1'b1;
                if (write_row == 3'd7) begin
                    bank_full[write_bank] <= 1'b1;
                    write_bank <= ~write_bank;
                end
            end
            if (core_in_valid) begin
                read_row <= read_row + 1'b1;
                feeding <= read_row != 3'd7;
                if (read_row == 3'd7) begin
                    bank_full[read_bank] <= 1'b0;
                    read_bank <= ~read_bank;
                end
            end
        end
    end

    always_ff @(posedge i_clk) begin
        if (accept_row) begin
            if (write_row == 3'd0)
                bank_sop[write_bank] <= i_sink_startofpacket;
            if (write_row == 3'd7)
                bank_eop[write_bank] <= i_sink_endofpacket;
        end
    end

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            output_col        <= '0;
            committed_columns <= '0;
        end else begin
            if (core_out_valid)
                output_col <= output_col + 1'b1;
            case ({launch_block, pop_column})
                2'b10: committed_columns <= committed_columns + 7'd8;
                2'b01: committed_columns <= committed_columns - 1'b1;
                2'b11: committed_columns <= committed_columns + 7'd7;
                default: ;
            endcase
        end
    end

    top_2d_dct_8x8 u_dct (
        .i_clk(i_clk), .i_rst_n(i_rst_n), .i_valid(core_in_valid),
        .i_p0(core_pixels[ 0 +: 9]), .i_p1(core_pixels[ 9 +: 9]),
        .i_p2(core_pixels[18 +: 9]), .i_p3(core_pixels[27 +: 9]),
        .i_p4(core_pixels[36 +: 9]), .i_p5(core_pixels[45 +: 9]),
        .i_p6(core_pixels[54 +: 9]), .i_p7(core_pixels[63 +: 9]),
        .o_valid(core_out_valid),
        .o_coeff0(core_coefficients[ 0 +: 11]), .o_coeff1(core_coefficients[11 +: 11]),
        .o_coeff2(core_coefficients[22 +: 11]), .o_coeff3(core_coefficients[33 +: 11]),
        .o_coeff4(core_coefficients[44 +: 11]), .o_coeff5(core_coefficients[55 +: 11]),
        .o_coeff6(core_coefficients[66 +: 11]), .o_coeff7(core_coefficients[77 +: 11])
    );
endmodule
