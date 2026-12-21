// Avalon-MM slave for SOPC Builder 11. One read may be pending.
// Incoming addresses are local 32-bit word indices in a 64-byte window.
module dct_sopc #(
    parameter integer DCT_VERSION = 65536
) (
    input  logic         i_clk,
    input  logic         i_rst,
    input  logic [3:0]   i_avalon_address,
    input  logic         i_avalon_read,
    input  logic         i_avalon_write,
    input  logic         i_avalon_chipselect,
    input  logic [3:0]   i_avalon_byteenable,
    input  logic [31:0]  i_avalon_writedata,
    output logic [31:0]  o_avalon_readdata,
    output logic         o_avalon_readdatavalid,
    output logic         o_avalon_waitrequest
);
    logic [31:0] read_data;
    logic read_valid;
    dct_avalon_top #(.DCT_VERSION(DCT_VERSION)) u_dct (
        .i_clk                       (i_clk),
        .i_rst                       (i_rst),
        .i_avalon_read               (i_avalon_chipselect && i_avalon_read),
        .i_avalon_write              (i_avalon_chipselect && i_avalon_write),
        .i_avalon_address            ({12'b0, i_avalon_address}),
        .i_avalon_byteenable         (i_avalon_byteenable),
        .i_avalon_writedata          (i_avalon_writedata),
        .o_avalon_readdata           (read_data),
        .o_avalon_readdatavalid      (read_valid),
        .o_avalon_waitrequest        (o_avalon_waitrequest),
        .o_avalon_writeresponsevalid (),
        .o_avalon_response           ()
    );
    // Register the same-cycle PeakRDL response for the SOPC interconnect.
    always_ff @(posedge i_clk or posedge i_rst) begin
        if (i_rst) begin
            o_avalon_readdata <= 0;
            o_avalon_readdatavalid <= 0;
        end else begin
            o_avalon_readdatavalid <= read_valid && !o_avalon_waitrequest;
            if (read_valid && !o_avalon_waitrequest)
                o_avalon_readdata <= read_data;
        end
    end
endmodule
