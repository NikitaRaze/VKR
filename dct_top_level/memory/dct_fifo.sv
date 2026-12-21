module dct_fifo #(
    parameter integer DATA_WIDTH = 88,
    parameter integer ADDR_WIDTH = 5
) (
    input  logic                  i_clk,
    input  logic                  i_rst_n,
    input  logic                  i_clear,
    input  logic                  i_push,
    input  logic [DATA_WIDTH-1:0] i_push_data,
    input  logic                  i_pop,
    output logic [DATA_WIDTH-1:0] o_front_data,
    output logic [ADDR_WIDTH:0]   o_count
);
    localparam integer DEPTH = 1 << ADDR_WIDTH;
    localparam logic [ADDR_WIDTH:0] CAPACITY = {1'b1, {ADDR_WIDTH{1'b0}}};

    logic [DATA_WIDTH-1:0] entries [0:DEPTH-1];
    logic [ADDR_WIDTH-1:0] write_addr, read_addr;
    logic write_en, read_en;

    assign read_en = i_pop && o_count != '0;
    assign write_en = i_push && (o_count != CAPACITY || read_en);
    assign o_front_data = entries[read_addr];

    always_ff @(posedge i_clk) begin
        if (i_rst_n && !i_clear && write_en)
            entries[write_addr] <= i_push_data;
    end

    always_ff @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            write_addr <= '0;
            read_addr  <= '0;
            o_count      <= '0;
        end else if (i_clear) begin
            write_addr <= '0;
            read_addr  <= '0;
            o_count      <= '0;
        end else begin
            if (write_en)
                write_addr <= write_addr + 1'b1;
            if (read_en)
                read_addr <= read_addr + 1'b1;

            case ({write_en, read_en})
                2'b10: o_count <= o_count + 1'b1;
                2'b01: o_count <= o_count - 1'b1;
                default: ;
            endcase
        end
    end
endmodule
