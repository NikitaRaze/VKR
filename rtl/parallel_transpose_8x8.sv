`timescale 1ns / 1ps

module parallel_transpose_8x8 (
    input  logic                          i_clk,
    input  logic                          i_rst_n,
    input  logic                          i_valid,
    input  logic [95:0]                   i_row_in,
    output logic                          o_valid,
    output logic [95:0]                   o_col_out
);

    logic signed [11:0] mem [0:1][0:7][0:7];

    logic [2:0] wr_cnt;
    logic [2:0] rd_cnt;
    logic       wr_bank;
    logic       rd_bank;
    logic       reading;
    logic       block_ready;

    logic signed [11:0] mux_col [0:7];

    // -------------------------------------------------------------------------
    // 1. Запись восьми 12-битных слов входной строки
    // -------------------------------------------------------------------------
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            wr_cnt      <= 3'd0;
            wr_bank     <= 1'b0;
            block_ready <= 1'b0;
        end else begin
            block_ready <= 1'b0;
            if (i_valid) begin
                for (int c = 0; c < 8; c = c + 1) begin
                    mem[wr_bank][wr_cnt][c] <= i_row_in[c*12 +: 12];
                end

                wr_cnt <= wr_cnt + 3'd1;
                if (wr_cnt == 3'd7) begin
                    wr_bank     <= ~wr_bank;
                    block_ready <= 1'b1;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // 2. Управляющая логика чтения (FSM / переключение банков)
    // -------------------------------------------------------------------------
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            rd_cnt    <= 3'd0;
            rd_bank   <= 1'b0;
            reading   <= 1'b0;
            o_valid <= 1'b0;
        end else begin
            if (block_ready && !reading) begin
                reading   <= 1'b1;
                rd_bank   <= wr_bank ^ 1'b1;
                rd_cnt    <= 3'd0;
                o_valid <= 1'b0;
            end

            if (reading) begin
                o_valid <= 1'b1;
                rd_cnt    <= rd_cnt + 3'd1;

                if (rd_cnt == 3'd7) begin
                    if (block_ready) begin
                        rd_bank <= ~rd_bank;
                        reading <= 1'b1;
                    end else begin
                        reading <= 1'b0;
                    end
                end
            end else begin
                o_valid <= 1'b0;
            end
        end
    end

    // -------------------------------------------------------------------------
    // 3. 8 мультиплексоров
    // -------------------------------------------------------------------------
    always_comb begin
        for (int r = 0; r < 8; r = r + 1) begin
            case (rd_cnt)
                3'd0: mux_col[r] = mem[rd_bank][r][0];
                3'd1: mux_col[r] = mem[rd_bank][r][1];
                3'd2: mux_col[r] = mem[rd_bank][r][2];
                3'd3: mux_col[r] = mem[rd_bank][r][3];
                3'd4: mux_col[r] = mem[rd_bank][r][4];
                3'd5: mux_col[r] = mem[rd_bank][r][5];
                3'd6: mux_col[r] = mem[rd_bank][r][6];
                3'd7: mux_col[r] = mem[rd_bank][r][7];
                default: mux_col[r] = 12'sd0;
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // 4. Синхронная выдача восьми 12-битных слов столбца
    // -------------------------------------------------------------------------
    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            o_col_out <= '0;
        end else if (reading) begin
            for (int k = 0; k < 8; k = k + 1) begin
                o_col_out[k*12 +: 12] <= mux_col[k];
            end
        end
    end

endmodule
