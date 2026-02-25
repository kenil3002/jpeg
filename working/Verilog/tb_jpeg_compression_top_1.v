`include "dct_1d.v"
`include "dct_2d.v"
`include "tp_mem.v"
`include "quantization.v"
`include "zigzag.v"
`include "rle.v"
`include "jpeg_compression_top_1.v"

`timescale 1ns/1ps

// ============================================================
//  tb_jpeg_compression_top.v
//  Feeds 65536 raw 8-bit pixels (256x256 grayscale) from
//  data1.txt through the full JPEG compression pipeline and
//  writes three output files:
//
//  quantized_output.txt  – one 12-bit signed value per line
//                          (same as original tb, kept for reference)
//
//  zigzag_output.txt     – 64 signed values per 8x8 block,
//                          in zigzag scan order, blank line between blocks
//
//  rle_output.txt        – one RLE pair per line:
//                          DC   <value>
//                          AC   run=<r>  val=<v>
//                          ZRL
//                          EOB
//                          (blank line between blocks)
// ============================================================

module tb_jpeg_compression_top();

// ----------------------------------------------------------
// Clock, reset, control
// ----------------------------------------------------------
reg        clk, rst, enb;
reg        quality_sel;

// ----------------------------------------------------------
// DUT I/O
// ----------------------------------------------------------
reg  [7:0]  data_in;

// Quantization (original ports)
wire signed [11:0] quant_data_out;
wire               quant_valid;

// Zigzag ports
wire signed [11:0] zz_data_out;
wire               zz_valid_out;
wire               zz_last_out;

// RLE ports
wire [3:0]         rle_run_out;
wire signed [11:0] rle_val_out;
wire               rle_valid_out;
wire               rle_eob_out;
wire               rle_zrl_out;
wire               rle_dc_out;

// ----------------------------------------------------------
// DUT instantiation
// ----------------------------------------------------------
jpeg_compression_top_1 DUT (
    .quant_data_out (quant_data_out),
    .quant_valid    (quant_valid),
    .zz_data_out    (zz_data_out),
    .zz_valid_out   (zz_valid_out),
    .zz_last_out    (zz_last_out),
    .rle_run_out    (rle_run_out),
    .rle_val_out    (rle_val_out),
    .rle_valid_out  (rle_valid_out),
    .rle_eob_out    (rle_eob_out),
    .rle_zrl_out    (rle_zrl_out),
    .rle_dc_out     (rle_dc_out),
    .pixel_data_in  (data_in),
    .clk            (clk),
    .rst            (rst),
    .enb            (enb),
    .quality_sel    (quality_sel)
);

// ----------------------------------------------------------
// Image data buffer
// ----------------------------------------------------------
reg [7:0] data_65536 [0:65535];

// ----------------------------------------------------------
// File handles
// ----------------------------------------------------------
integer fq;   // quantized_output.txt
integer fzz;  // zigzag_output.txt
integer frle; // rle_output.txt

// Block counters for formatting
integer zz_coeff_cnt;   // 0..63 within current block
integer rle_block_done; // flag: saw EOB in this block

integer i;

// ----------------------------------------------------------
// Clock
// ----------------------------------------------------------
always #5 clk = ~clk;

// ----------------------------------------------------------
// Stimulus: feed pixels
// ----------------------------------------------------------
initial begin
    clk         = 1;
    rst         = 1;
    enb         = 0;
    quality_sel = 1;       // 1 = Quality 90,  0 = Quality 50

    $readmemb("./data1.txt", data_65536);

    // Hold reset for a couple of cycles
    #11;
    rst = 0;
    #9;

    // Feed all 65536 pixels, one per clock cycle
    for (i = 0; i < 65536; i = i + 1) begin
        data_in = data_65536[i];
        enb     = 1;
        #10;
    end

    enb = 0;

    // Wait long enough for the full pipeline to drain:
    //   ~64 cycles  zigzag fill
    //   ~64 cycles  zigzag drain
    //   ~64 cycles  RLE drain
    //   + pipeline latency (~200 extra cycles to be safe)
    #20000;

    $fclose(fq);
    $fclose(fzz);
    $fclose(frle);

    $display("--------------------------------------------");
    $display("Simulation complete.");
    $display("  quantized_output.txt  -> raw quantized coefficients");
    $display("  zigzag_output.txt     -> zigzag-ordered blocks");
    $display("  rle_output.txt        -> RLE encoded stream");
    $display("--------------------------------------------");
    $finish;
end

// ----------------------------------------------------------
// Open output files at time 0
// ----------------------------------------------------------
initial begin
    fq   = $fopen("quantized_output.txt",  "w");
    fzz  = $fopen("zigzag_output.txt",     "w");
    frle = $fopen("rle_output.txt",        "w");

    $fwrite(fq,   "# Quantized DCT Coefficients (signed decimal)\n");
    $fwrite(fzz,  "# Zigzag-ordered DCT Coefficients per 8x8 block\n");
    $fwrite(frle, "# RLE encoded stream (JPEG-style)\n");

    zz_coeff_cnt   = 0;
    rle_block_done = 0;
end

// ----------------------------------------------------------
// Capture: Quantized output  →  quantized_output.txt
// ----------------------------------------------------------
always @(posedge clk) begin
    if (quant_valid)
        $fwrite(fq, "%0d\n", $signed(quant_data_out));
end

// ----------------------------------------------------------
// Capture: Zigzag output  →  zigzag_output.txt
// One block = 64 lines, then a blank separator line
// ----------------------------------------------------------
always @(posedge clk) begin
    if (zz_valid_out) begin
        $fwrite(fzz, "%0d\n", $signed(zz_data_out));
        zz_coeff_cnt = zz_coeff_cnt + 1;

        if (zz_last_out) begin
            $fwrite(fzz, "\n");   // blank line between blocks
            zz_coeff_cnt = 0;
        end
    end
end

// ----------------------------------------------------------
// Capture: RLE output  →  rle_output.txt
// Format per pair:
//   DC    <value>
//   AC    run=<r>  val=<v>
//   ZRL
//   EOB              ← then blank line
// ----------------------------------------------------------
always @(posedge clk) begin
    if (rle_valid_out) begin
        if (rle_dc_out) begin
            $fwrite(frle, "DC    val=%0d\n", $signed(rle_val_out));
        end
        else if (rle_zrl_out) begin
            $fwrite(frle, "ZRL\n");
        end
        else if (rle_eob_out) begin
            $fwrite(frle, "EOB\n\n");   // blank line after each block
        end
        else begin
            $fwrite(frle, "AC    run=%0d  val=%0d\n",
                    rle_run_out, $signed(rle_val_out));
        end
    end
end

endmodule