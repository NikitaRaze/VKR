`timescale 1ns/1ps
module tb_de2_115_dct;
    bit clk;
    bit reset_n;
    wire [7:0] green;
    wire [10:0] red;
    wire [7:0] leds = {red[8], green[6:0]};
    int pixels_written, columns_written, coefficients_read;

    always #10 clk = ~clk;
    de2_115_dct dut (
        .CLOCK_50(clk), .KEY({1'b1, reset_n}),
        .LEDR(red), .LEDG(green)
    );
    defparam dut.u_nios.the_onchip_memory2_0.INIT_FILE = "dct_program.dat";

    always @(posedge dut.clock) begin
        if (dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.ram_write)
            pixels_written++;
        if (dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.fifo_push)
            columns_written++;
        if (dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.fifo_pop)
            coefficients_read++;
        if (reset_n && dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.error_set !== 0 && dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.i_rst === 1'b0)
            $fatal(1, "DCT error flags: %h", dut.u_nios.the_dct_sopc_0.dct_sopc_0.u_dct.error_set);
    end

    initial begin
        repeat (12) @(negedge clk);
        reset_n = 1;
        wait (dut.locked === 1'b1);
        wait (leds === 8'h40);
        if (red[7] !== 1'b1) $fatal(1, "Missing running indicator");
        wait (leds !== 8'h40);
        if (leds !== 8'h01 || red[0] !== 1'b1 || pixels_written != 256 ||
            columns_written != 32 || coefficients_read != 256)
            $fatal(1, "PIO=%h, writes=%0d columns=%0d reads=%0d",
                   leds, pixels_written, columns_written, coefficients_read);
        repeat (2000) @(posedge clk);
        $display("PASS: Nios II firmware, 256 pixels, 32 columns, 256 coefficients");
        $finish;
    end

    initial begin
        #10000000;
        $fatal(1, "Nios II timeout: PIO=%h writes=%0d reads=%0d",
               leds, pixels_written, coefficients_read);
    end
endmodule

