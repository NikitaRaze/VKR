`timescale 1ns / 1ps

module dct8_1d_pipeline #(
    parameter int IN_WIDTH  = 9,
    parameter int OUT_WIDTH = 12
)(
    input  logic                          i_clk,
    input  logic                          i_rst_n,
    input  logic                          i_valid,
    input  logic signed [IN_WIDTH-1:0]    i_x0, i_x1, i_x2, i_x3, i_x4, i_x5, i_x6, i_x7,
    output logic                          o_valid,
    output logic signed [OUT_WIDTH-1:0]   o_y0, o_y1, o_y2, o_y3, o_y4, o_y5, o_y6, o_y7
);

    localparam int CALC_W = IN_WIDTH + 18;

    // CSD умножение 
    function automatic logic signed [CALC_W-1:0] mult_e_sub_d(input logic signed [CALC_W-1:0] x);
        return -((x <<< 6) + (x <<< 3) - x);
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_e_add_d(input logic signed [CALC_W-1:0] x);
        return (x <<< 8) + (x <<< 6) + (x <<< 5) + (x <<< 1) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_d(input logic signed [CALC_W-1:0] x);
        return (x <<< 8) - (x <<< 6) + (x <<< 4) + (x <<< 2) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_b(input logic signed [CALC_W-1:0] x);
        return (x <<< 8) - (x <<< 3) + (x <<< 1) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_g_sub_b(input logic signed [CALC_W-1:0] x);
        return - (x <<< 8) + (x <<< 6) - (x <<< 3) - x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_g_add_b(input logic signed [CALC_W-1:0] x);
        return (x <<< 8) + (x <<< 5) + (x <<< 4) - (x <<< 2) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_f(input logic signed [CALC_W-1:0] x);
        return (x <<< 7) + (x <<< 3) + (x <<< 1) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_c_sub_f(input logic signed [CALC_W-1:0] x);
        return (x <<< 7) + (x <<< 6) + (x <<< 2);
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_c_add_f(input logic signed [CALC_W-1:0] x);
        return (x <<< 9) - (x <<< 5) - (x <<< 3) + x;
    endfunction

    function automatic logic signed [CALC_W-1:0] mult_h(input logic signed [CALC_W-1:0] x);
        return (x <<< 8) + (x <<< 6) + (x <<< 5) + (x <<< 3) + (x <<< 1);
    endfunction

    // -------------------------------------------------------------------------
    // СТАДИЯ 1 (Входные бабочки)
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s1 [0:7];
    logic v1;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v1 <= 1'b0;
            for (int i = 0; i < 8; i = i + 1) s1[i] <= '0;
        end else begin
            v1 <= i_valid;
            if (i_valid) begin
                s1[0] <= i_x0 + i_x7;
                s1[1] <= i_x1 + i_x6;
                s1[2] <= i_x2 + i_x5;
                s1[3] <= i_x3 + i_x4;
                s1[4] <= i_x3 - i_x4;
                s1[5] <= i_x2 - i_x5;
                s1[6] <= i_x1 - i_x6;
                s1[7] <= i_x0 - i_x7;
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 2 (Регистры 8 и 9)
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s2 [0:9];
    logic v2;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v2 <= 1'b0;
            for (int i = 0; i < 10; i = i + 1) s2[i] <= '0;
        end else begin
            v2 <= v1;
            if (v1) begin
                s2[0] <= s1[0] + s1[3];
                s2[1] <= s1[1] + s1[2];
                s2[2] <= s1[1] - s1[2];
                s2[3] <= s1[0] - s1[3];
                s2[4] <= mult_e_sub_d(s1[7]);
                s2[5] <= s1[5];
                s2[6] <= s1[6];
                s2[7] <= mult_e_add_d(s1[4]);
                s2[8] <= s1[4] + s1[7];
                s2[9] <= s1[5] + s1[6];
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 3 (y0, y4 и умножения нечетной ветви)
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s3 [0:9];
    logic v3;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v3 <= 1'b0;
            for (int i = 0; i < 10; i = i + 1) s3[i] <= '0;
        end else begin
            v3 <= v2;
            if (v2) begin
                s3[0] <= s2[0] + s2[1]; // y0
                s3[1] <= s2[0] - s2[1]; // y4
                s3[2] <= s2[2];
                s3[3] <= s2[3];
                s3[4] <= s2[4];
                s3[5] <= mult_g_sub_b(s2[6]);
                s3[6] <= mult_g_add_b(s2[5]);
                s3[7] <= s2[7];
                s3[8] <= mult_d(s2[8]);
                s3[9] <= mult_b(s2[9]);
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 4
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s4 [0:8];
    logic v4;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v4 <= 1'b0;
            for (int i = 0; i < 9; i = i + 1) s4[i] <= '0;
        end else begin
            v4 <= v3;
            if (v3) begin
                s4[0] <= s3[0];
                s4[1] <= s3[1];
                s4[2] <= s3[2];
                s4[3] <= s3[3];
                s4[4] <= s3[8] + s3[4];
                s4[5] <= s3[9] + s3[5];
                s4[6] <= s3[9] - s3[6];
                s4[7] <= s3[8] - s3[7];
                s4[8] <= s3[2] + s3[3];
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 5
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s5 [0:8];
    logic v5;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v5 <= 1'b0;
            for (int i = 0; i < 9; i = i + 1) s5[i] <= '0;
        end else begin
            v5 <= v4;
            if (v4) begin
                s5[0] <= s4[0];
                s5[1] <= s4[1];
                s5[2] <= s4[2];
                s5[3] <= s4[3];
                s5[4] <= s4[4] + s4[6];
                s5[5] <= s4[7] - s4[5];
                s5[6] <= s4[4] - s4[6];
                s5[7] <= s4[7] + s4[5];
                s5[8] <= mult_f(s4[8]);
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 6
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s6 [0:8];
    logic v6;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v6 <= 1'b0;
            for (int i = 0; i < 9; i = i + 1) s6[i] <= '0;
        end else begin
            v6 <= v5;
            if (v5) begin
                s6[0] <= s5[0];
                s6[1] <= s5[1];
                s6[2] <= mult_c_sub_f(s5[3]);
                s6[3] <= mult_c_add_f(s5[2]);
                s6[4] <= s5[7] - s5[4]; // y7
                s6[5] <= s5[5];
                s6[6] <= s5[6];
                s6[7] <= s5[7] + s5[4]; // y1
                s6[8] <= s5[8];
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 7
    // -------------------------------------------------------------------------
    logic signed [CALC_W-1:0] s7 [0:7];
    logic v7;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            v7 <= 1'b0;
            for (int i = 0; i < 8; i = i + 1) s7[i] <= '0;
        end else begin
            v7 <= v6;
            if (v6) begin
                s7[0] <= s6[0];
                s7[1] <= s6[1];
                s7[2] <= s6[8] + s6[2]; // y2
                s7[3] <= s6[8] - s6[3]; // y6
                s7[4] <= s6[4];         // y7
                s7[5] <= mult_h(s6[5]); // y3
                s7[6] <= mult_h(s6[6]); // y5
                s7[7] <= s6[7];         // y1
            end
        end
    end

    // -------------------------------------------------------------------------
    // СТАДИЯ 8 
    // -------------------------------------------------------------------------
    wire signed [CALC_W-1:0] shift_y2 = s7[2] >>> 8;
    wire signed [CALC_W-1:0] shift_y6 = s7[3] >>> 8;
    wire signed [CALC_W-1:0] shift_y7 = s7[4] >>> 8;
    wire signed [CALC_W-1:0] shift_y3 = s7[5] >>> 16;
    wire signed [CALC_W-1:0] shift_y5 = s7[6] >>> 16;
    wire signed [CALC_W-1:0] shift_y1 = s7[7] >>> 8;

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            o_valid <= 1'b0;
            o_y0 <= '0; o_y1 <= '0; o_y2 <= '0; o_y3 <= '0;
            o_y4 <= '0; o_y5 <= '0; o_y6 <= '0; o_y7 <= '0;
        end else begin
            o_valid <= v7;
            if (v7) begin
                o_y0 <= s7[0][OUT_WIDTH-1:0];
                o_y4 <= s7[1][OUT_WIDTH-1:0];
                o_y2 <= shift_y2[OUT_WIDTH-1:0];
                o_y6 <= shift_y6[OUT_WIDTH-1:0];
                o_y7 <= shift_y7[OUT_WIDTH-1:0];
                o_y3 <= shift_y3[OUT_WIDTH-1:0];
                o_y5 <= shift_y5[OUT_WIDTH-1:0];
                o_y1 <= shift_y1[OUT_WIDTH-1:0];
            end
        end
    end

endmodule
