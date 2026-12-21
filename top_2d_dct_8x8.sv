`timescale 1ns / 1ps

module top_2d_dct_8x8 (
    input  logic                   i_clk,
    input  logic                   i_rst_n,
    input  logic                   i_valid,
    // Входные пиксели строки блока (-255..255, 9 бит со знаком)
    input  logic signed [8:0]      i_p0, i_p1, i_p2, i_p3, i_p4, i_p5, i_p6, i_p7,
    output logic                   o_valid,
    // Выходные коэффициенты 2D DCT (-721..721, 11 бит со знаком)
    output logic signed [10:0]     o_coeff0, o_coeff1, o_coeff2, o_coeff3,
    output logic signed [10:0]     o_coeff4, o_coeff5, o_coeff6, o_coeff7
);

    // -------------------------------------------------------------------------
    // Первая стадия (Row 1D DCT: 9 бит -> 12 бит)
    // -------------------------------------------------------------------------
    logic [95:0]              row_res;
    logic                    row_valid;

    dct8_1d_pipeline #(
        .IN_WIDTH(9),
        .OUT_WIDTH(12)
    ) inst_row_dct (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_valid(i_valid),
        .i_x0(i_p0), .i_x1(i_p1), .i_x2(i_p2), .i_x3(i_p3),
        .i_x4(i_p4), .i_x5(i_p5), .i_x6(i_p6), .i_x7(i_p7),
        .o_valid(row_valid),
        .o_y0(row_res[ 0 +: 12]), .o_y1(row_res[12 +: 12]),
        .o_y2(row_res[24 +: 12]), .o_y3(row_res[36 +: 12]),
        .o_y4(row_res[48 +: 12]), .o_y5(row_res[60 +: 12]),
        .o_y6(row_res[72 +: 12]), .o_y7(row_res[84 +: 12])
    );

    // -------------------------------------------------------------------------
    // Промежуточный транспонирующий буфер (8 слов по 12 бит)
    // -------------------------------------------------------------------------
    logic [95:0]              col_res;
    logic                    trans_valid;

    parallel_transpose_8x8 inst_transpose (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_valid(row_valid),
        .i_row_in(row_res),
        .o_valid(trans_valid),
        .o_col_out(col_res)
    );

    // -------------------------------------------------------------------------
    // Вторая стадия (Column 1D DCT: вход 12 бит, выход 14 бит без переполнения)
    // -------------------------------------------------------------------------
    logic signed [13:0] raw_col_out [0:7];
    logic               col_dct_valid;

    dct8_1d_pipeline #(
        .IN_WIDTH(12),
        .OUT_WIDTH(14)
    ) inst_col_dct (
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .i_valid(trans_valid),
        .i_x0(col_res[ 0 +: 12]), .i_x1(col_res[12 +: 12]),
        .i_x2(col_res[24 +: 12]), .i_x3(col_res[36 +: 12]),
        .i_x4(col_res[48 +: 12]), .i_x5(col_res[60 +: 12]),
        .i_x6(col_res[72 +: 12]), .i_x7(col_res[84 +: 12]),
        .o_valid(col_dct_valid),
        .o_y0(raw_col_out[0]), .o_y1(raw_col_out[1]), .o_y2(raw_col_out[2]), .o_y3(raw_col_out[3]),
        .o_y4(raw_col_out[4]), .o_y5(raw_col_out[5]), .o_y6(raw_col_out[6]), .o_y7(raw_col_out[7])
    );

    // -------------------------------------------------------------------------
    // Финальное масштабирование на 1/8 (сдвиг >>> 3) к 11 битам
    // -------------------------------------------------------------------------
    wire signed [13:0] scaled_c0 = raw_col_out[0] >>> 3;
    wire signed [13:0] scaled_c1 = raw_col_out[1] >>> 3;
    wire signed [13:0] scaled_c2 = raw_col_out[2] >>> 3;
    wire signed [13:0] scaled_c3 = raw_col_out[3] >>> 3;
    wire signed [13:0] scaled_c4 = raw_col_out[4] >>> 3;
    wire signed [13:0] scaled_c5 = raw_col_out[5] >>> 3;
    wire signed [13:0] scaled_c6 = raw_col_out[6] >>> 3;
    wire signed [13:0] scaled_c7 = raw_col_out[7] >>> 3;

    assign o_valid = col_dct_valid;
    assign o_coeff0 = scaled_c0[10:0];
    assign o_coeff1 = scaled_c1[10:0];
    assign o_coeff2 = scaled_c2[10:0];
    assign o_coeff3 = scaled_c3[10:0];
    assign o_coeff4 = scaled_c4[10:0];
    assign o_coeff5 = scaled_c5[10:0];
    assign o_coeff6 = scaled_c6[10:0];
    assign o_coeff7 = scaled_c7[10:0];

endmodule
