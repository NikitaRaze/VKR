// ModelSim counterpart of the board BDF. The accelerator is inside NiosSystem.
module de2_115_dct (
    input  logic CLOCK_50,
    input  logic [1:0] KEY,
    output wire [7:0] LEDG,
    output wire [10:0] LEDR
);
    wire clock, la_clock, locked, txd, timer_pulse;
    wire [24:0] counter;
    wire [7:0] led_pio;
    altpll0 inst (.areset(~KEY[0]), .inclk0(CLOCK_50), .c0(clock),
                  .c1(la_clock), .locked(locked));
    lpm_counter0 inst1 (.clock(clock), .aclr(~locked), .q(counter));
    assign LEDG = {counter[24], led_pio[6:0]};
    // The original TRI output for the logic-analyzer clock has OE tied low.
    assign LEDR = {1'bz, txd, led_pio[7:4], timer_pulse, led_pio[3:0]};
    NiosSystem u_nios (
        .clk_0(clock),
        .reset_n(locked),
        .in_port_to_the_sw({1'b0, ~KEY[1]}),
        .out_port_from_the_Led(led_pio),
        .rxd_to_the_uart_0(1'b1),
        .txd_from_the_uart_0(txd),
        .timeout_pulse_from_the_timer_0(timer_pulse)
    );
endmodule
