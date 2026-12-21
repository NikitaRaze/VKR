`timescale 1ns / 1ps

module tb_top_2d_dct_8x8;

    logic clk;
    logic rst_n;
    logic in_valid;
    logic signed [8:0] pixels [0:7];
    logic out_valid;
    logic signed [10:0] coeff [0:7];

    bit image_mode;
    int input_file, output_file;
    longint total_vectors = 8;
    longint output_vectors = 0;

    top_2d_dct_8x8 dut (
        .i_clk(clk),
        .i_rst_n(rst_n),
        .i_valid(in_valid),
        .i_p0(pixels[0]), .i_p1(pixels[1]), .i_p2(pixels[2]), .i_p3(pixels[3]),
        .i_p4(pixels[4]), .i_p5(pixels[5]), .i_p6(pixels[6]), .i_p7(pixels[7]),
        .o_valid(out_valid),
        .o_coeff0(coeff[0]), .o_coeff1(coeff[1]), .o_coeff2(coeff[2]), .o_coeff3(coeff[3]),
        .o_coeff4(coeff[4]), .o_coeff5(coeff[5]), .o_coeff6(coeff[6]), .o_coeff7(coeff[7])
    );

    // Частота ~288 МГц
    always #1.736 clk = ~clk;

    initial begin
        string prefix;
        int width, height;
        int row_values [0:7];
        reg [7:0] extra;

        clk = 0;
        rst_n = 0;
        in_valid = 0;
        for (int k = 0; k < 8; k++) pixels[k] = '0;

        image_mode = $value$plusargs("DCT_IMAGE=%s", prefix) != 0;
        if (image_mode) begin
            input_file = $fopen({prefix, "_input.txt"}, "r");
            if (input_file == 0)
                $fatal(1, "Cannot open %s_input.txt", prefix);
            if ($fscanf(input_file, "%d %d", width, height) != 2 || width <= 0 || height <= 0)
                $fatal(1, "Invalid image dimensions in %s_input.txt", prefix);
            total_vectors = ((longint'(width) + 7) / 8) * ((longint'(height) + 7) / 8) * 8;

            output_file = $fopen({prefix, "_coeffs.txt"}, "w");
            if (output_file == 0)
                $fatal(1, "Cannot create %s_coeffs.txt", prefix);
            $fdisplay(output_file, "%0d %0d", width, height);
        end

        repeat (4) @(negedge clk);
        rst_n = 1;
        for (longint row = 0; row < total_vectors; row++) begin
            @(negedge clk);
            if (image_mode) begin
                if ($fscanf(input_file, "%d %d %d %d %d %d %d %d",
                            row_values[0], row_values[1], row_values[2], row_values[3],
                            row_values[4], row_values[5], row_values[6], row_values[7]) != 8)
                    $fatal(1, "Missing input pixels at block %0d, row %0d", row / 8, row % 8);
            end else begin
                for (int k = 0; k < 8; k++) row_values[k] = int'(row) * 8 + k;
            end
            for (int k = 0; k < 8; k++) pixels[k] = row_values[k][8:0];
            in_valid = 1;
        end
        @(negedge clk);
        in_valid = 0;

        // Дождаться всех столбцов последнего блока и проверить отсутствие лишних.
        repeat (32) @(negedge clk);
        if (output_vectors != total_vectors)
            $fatal(1, "Received %0d of %0d output vectors", output_vectors, total_vectors);
        if (image_mode) begin
            if ($fscanf(input_file, "%s", extra) == 1)
                $fatal(1, "Unexpected data after the last block");
            $fclose(input_file);
            $fclose(output_file);
        end

        $display("PASS: %0d blocks, %0d output vectors", total_vectors / 8, output_vectors);
        $finish;
    end

    // Считываем выход одновременно с подачей входных строк.
    always @(posedge clk) begin
        if (rst_n) begin
            if (out_valid === 1'b1) begin
                if (output_vectors >= total_vectors)
                    $fatal(1, "Extra output vector");
                if (image_mode) begin
                    $fdisplay(output_file, "%0d %0d %0d %0d %0d %0d %0d %0d",
                              coeff[0], coeff[1], coeff[2], coeff[3],
                              coeff[4], coeff[5], coeff[6], coeff[7]);
                end else begin
                    $display("Col %0d: coeff = [%0d, %0d, %0d, %0d, %0d, %0d, %0d, %0d]",
                             output_vectors, coeff[0], coeff[1], coeff[2], coeff[3],
                             coeff[4], coeff[5], coeff[6], coeff[7]);
                end
                output_vectors++;
            end else if (output_vectors > 0 && output_vectors < total_vectors) begin
                $fatal(1, "Gap before output block %0d, column %0d",
                       output_vectors / 8, output_vectors % 8);
            end
        end
    end

endmodule
