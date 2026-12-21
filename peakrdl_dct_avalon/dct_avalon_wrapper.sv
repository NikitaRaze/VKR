module dct_avalon_wrapper #(
    parameter logic [31:0] VERSION = 32'h0001_0000
) (
    input  logic i_clk,
    input  logic i_rst_n,
    avalon_mm_intf.agent avalon_if,

    input  logic i_ready,
    input  logic i_busy,
    input  logic i_done,
    input  logic i_mem_rd_valid,
    input  logic [5:0] i_error_set,
    input  logic signed [10:0] i_mem_out_data,

    output logic o_reset,
    output logic o_start,
    output logic o_memory_mode,
    output logic [31:0] o_block_count,
    output logic o_block_count_write,
    output logic signed [8:0] o_mem_in_data,
    output logic [31:0] o_mem_addr,
    output logic o_mem_write,
    output logic o_mem_read
);
    dct_regs_pkg::dct_regs__in_t hwif_in;
    dct_regs_pkg::dct_regs__out_t hwif_out;

    dct_regs u_regs (
        .clk(i_clk),
        .arst_n(i_rst_n),
        .avalon_read(avalon_if.read),
        .avalon_write(avalon_if.write),
        .avalon_waitrequest(avalon_if.waitrequest),
        .avalon_address(avalon_if.address),
        .avalon_writedata(avalon_if.writedata),
        .avalon_byteenable(avalon_if.byteenable),
        .avalon_readdatavalid(avalon_if.readdatavalid),
        .avalon_writeresponsevalid(avalon_if.writeresponsevalid),
        .avalon_readdata(avalon_if.readdata),
        .avalon_response(avalon_if.response),
        .hwif_in(hwif_in),
        .hwif_out(hwif_out)
    );

    assign o_reset             = hwif_out.RESET.request.value;
    assign o_start             = hwif_out.START.request.value;
    assign o_memory_mode       = hwif_out.START.memory_mode.value;
    assign o_block_count       = hwif_out.BLOCK_COUNT.value.value;
    assign o_block_count_write = hwif_out.BLOCK_COUNT.value.swmod;
    assign o_mem_in_data       = hwif_out.MEM_IN_DATA.pixel.value;
    assign o_mem_addr          = hwif_out.MEM_ADDR.value.value;
    assign o_mem_write         = hwif_out.MEM_CMD.write_input.value;
    assign o_mem_read          = hwif_out.MEM_CMD.read_output.value;

    always_comb begin
        hwif_in.config_rst_n = i_rst_n && !o_reset;
        hwif_in.VERSION.major.next = VERSION[31:16];
        hwif_in.VERSION.minor.next = VERSION[15:0];
        hwif_in.STATUS.ready.next = i_ready;
        hwif_in.STATUS.busy.next = i_busy;
        hwif_in.STATUS.done.next = i_done;
        hwif_in.STATUS.mem_rd_valid.next = i_mem_rd_valid;
        hwif_in.MEM_OUT_DATA.coefficient.next = i_mem_out_data;
        hwif_in.BLOCK_COUNT.value.swwe = !i_busy && !o_reset;

        hwif_in.ERROR.start_busy         = '{next: !o_reset, we: o_reset || i_error_set[0]};
        hwif_in.ERROR.bad_block_count    = '{next: !o_reset, we: o_reset || i_error_set[1]};
        hwif_in.ERROR.block_count_busy   = '{next: !o_reset, we: o_reset || i_error_set[2]};
        hwif_in.ERROR.bad_mem_address    = '{next: !o_reset, we: o_reset || i_error_set[3]};
        hwif_in.ERROR.bad_mem_command    = '{next: !o_reset, we: o_reset || i_error_set[4]};
        hwif_in.ERROR.result_unavailable = '{next: !o_reset, we: o_reset || i_error_set[5]};
    end
endmodule
