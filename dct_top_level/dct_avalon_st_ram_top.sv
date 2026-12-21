`timescale 1ns / 1ps

module dct_avalon_st_ram_top #(
    parameter integer RAM_ADDR_WIDTH = 16
) (
    input  logic i_clk,
    input  logic i_rst_n,

    input  logic                      i_frame_valid,
    output logic                      o_frame_ready,
    input  logic [RAM_ADDR_WIDTH-1:0] i_frame_base_addr,
    input  logic [RAM_ADDR_WIDTH-1:0] i_frame_block_count,

    output logic                      o_ram_read,
    output logic [RAM_ADDR_WIDTH-1:0] o_ram_read_addr,
    input  logic [71:0]                i_ram_read_data,

    output logic        o_source_valid,
    input  logic        i_source_ready,
    output logic [87:0] o_source_data,
    output logic        o_source_startofpacket,
    output logic        o_source_endofpacket
);
    logic [RAM_ADDR_WIDTH-1:0] blocks_remaining;
    logic [2:0] row_in_block;
    logic first_row, last_row;
    logic can_read, accept_frame;
    logic sink_valid, sink_ready, sink_startofpacket, sink_endofpacket;

    // The RAM output register holds its value while ram_read is low.
    assign can_read = !sink_valid || sink_ready;
    assign o_ram_read = i_rst_n && blocks_remaining != '0 && can_read;
    assign last_row = blocks_remaining == 1 && row_in_block == 3'd7;

    // Accept the next frame on the same edge that requests the current last row.
    assign o_frame_ready = i_rst_n && can_read && (blocks_remaining == '0 || last_row);
    assign accept_frame = i_frame_valid && o_frame_ready;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            o_ram_read_addr      <= '0;
            blocks_remaining   <= '0;
            row_in_block       <= '0;
            first_row          <= 1'b0;
            sink_valid         <= 1'b0;
            sink_startofpacket <= 1'b0;
            sink_endofpacket   <= 1'b0;
        end else begin
            if (can_read)
                sink_valid <= o_ram_read;

            if (o_ram_read) begin
                o_ram_read_addr      <= o_ram_read_addr + 1'b1;
                row_in_block       <= row_in_block + 1'b1;
                first_row          <= 1'b0;
                sink_startofpacket <= first_row;
                sink_endofpacket   <= last_row;
                if (row_in_block == 3'd7)
                    blocks_remaining <= blocks_remaining - 1'b1;
            end

            if (accept_frame) begin
                o_ram_read_addr    <= i_frame_base_addr;
                blocks_remaining <= i_frame_block_count;
                row_in_block     <= '0;
                first_row        <= 1'b1;
            end
        end
    end

    dct_avalon_st u_stream (
        .i_clk(i_clk), .i_rst_n(i_rst_n),
        .i_sink_valid(sink_valid), .o_sink_ready(sink_ready), .i_sink_data(i_ram_read_data),
        .i_sink_startofpacket(sink_startofpacket), .i_sink_endofpacket(sink_endofpacket),
        .o_source_valid(o_source_valid), .i_source_ready(i_source_ready), .o_source_data(o_source_data),
        .o_source_startofpacket(o_source_startofpacket), .o_source_endofpacket(o_source_endofpacket)
    );
endmodule
