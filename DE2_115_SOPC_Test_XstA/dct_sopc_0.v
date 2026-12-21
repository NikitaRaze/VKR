// dct_sopc_0.v

// This file was auto-generated as part of a SOPC Builder generate operation.
// If you edit it your changes will probably be lost.

`timescale 1 ps / 1 ps
module dct_sopc_0 (
		input  wire        i_clk,                  // clock.clk
		input  wire        i_rst,                  //      .reset
		input  wire [3:0]  i_avalon_address,       //    s1.address
		input  wire        i_avalon_read,          //      .read
		input  wire        i_avalon_write,         //      .write
		input  wire        i_avalon_chipselect,    //      .chipselect
		input  wire [3:0]  i_avalon_byteenable,    //      .byteenable
		input  wire [31:0] i_avalon_writedata,     //      .writedata
		output wire [31:0] o_avalon_readdata,      //      .readdata
		output wire        o_avalon_readdatavalid, //      .readdatavalid
		output wire        o_avalon_waitrequest    //      .waitrequest
	);

	dct_sopc #(
		.DCT_VERSION (65536)
	) dct_sopc_0 (
		.i_clk                  (i_clk),                  // clock.clk
		.i_rst                  (i_rst),                  //      .reset
		.i_avalon_address       (i_avalon_address),       //    s1.address
		.i_avalon_read          (i_avalon_read),          //      .read
		.i_avalon_write         (i_avalon_write),         //      .write
		.i_avalon_chipselect    (i_avalon_chipselect),    //      .chipselect
		.i_avalon_byteenable    (i_avalon_byteenable),    //      .byteenable
		.i_avalon_writedata     (i_avalon_writedata),     //      .writedata
		.o_avalon_readdata      (o_avalon_readdata),      //      .readdata
		.o_avalon_readdatavalid (o_avalon_readdatavalid), //      .readdatavalid
		.o_avalon_waitrequest   (o_avalon_waitrequest)    //      .waitrequest
	);

endmodule
