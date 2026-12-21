module dct_mm_input_ram (
    input  logic        i_clk,
    input  logic        i_pixel_write,
    input  logic [7:0]  i_pixel_addr,
    input  logic [8:0]  i_pixel_data,
    input  logic        i_row_read,
    input  logic [4:0]  i_row_addr,
    output logic [71:0] o_row_data
);
    // Write one pixel at a time and read all eight pixels of a row in parallel.
    genvar lane;
    generate
        for (lane = 0; lane < 8; lane = lane + 1) begin : g_bank
            localparam logic [2:0] LANE = lane[2:0];
            logic [8:0] bank [0:31];
            logic [8:0] row_pixel;

            always_ff @(posedge i_clk) begin
                if (i_pixel_write && i_pixel_addr[2:0] == LANE)
                    bank[i_pixel_addr[7:3]] <= i_pixel_data;
                if (i_row_read)
                    row_pixel <= bank[i_row_addr];
            end

            assign o_row_data[lane*9 +: 9] = row_pixel;
        end
    endgenerate
endmodule
