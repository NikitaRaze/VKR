module dct_stream_input_ram (
    input  logic        i_clk,
    input  logic        i_write_en,
    input  logic [3:0]  i_write_addr,
    input  logic [71:0] i_write_data,
    input  logic [3:0]  i_read_addr,
    output logic [71:0] o_read_data
);
    // The high address bit selects one of the two eight-row block buffers.
    logic [71:0] rows [0:15];

    always_ff @(posedge i_clk) begin
        if (i_write_en)
            rows[i_write_addr] <= i_write_data;
    end

    assign o_read_data = rows[i_read_addr];
endmodule
