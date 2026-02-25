// ============================================================
//  jpeg_compression_top.v
//  Full JPEG compression pipeline:
//    Pixel → 1D DCT → Transpose → 2D DCT → Transpose
//          → Quantization → Zigzag Scan → RLE
// ============================================================

module jpeg_compression_top_1 (
    // --- Original outputs (kept for compatibility) ---
    output signed [11:0] quant_data_out,    // Raw quantized coefficient (debug)
    output               quant_valid,        // Quantization valid (debug)

    // --- Zigzag outputs ---
    output signed [11:0] zz_data_out,       // Zigzag-ordered coefficient
    output               zz_valid_out,      // Zigzag output valid
    output               zz_last_out,       // Last coefficient of 8x8 block

    // --- RLE outputs ---
    output [3:0]         rle_run_out,       // Zero run length (0..15)
    output signed [11:0] rle_val_out,       // Coefficient value
    output               rle_valid_out,     // RLE pair valid
    output               rle_eob_out,       // End-of-block marker
    output               rle_zrl_out,       // ZRL (15,0) marker
    output               rle_dc_out,        // High for DC coefficient

    // --- Inputs ---
    input  [7:0]         pixel_data_in,
    input                clk, rst, enb,
    input                quality_sel         // 0: Quality 50, 1: Quality 90
);

// ----------------------------------------------------------
// Parameters
// ----------------------------------------------------------
parameter BWo1d = 10;   // 1D DCT output width
parameter BWo2d = 12;   // 2D DCT output width
parameter BWq   = 12;   // Quantization output width

// ----------------------------------------------------------
// Internal signals
// ----------------------------------------------------------
reg  [7:0]          pixel_data_in_reg;

wire [BWo1d-1:0]        dct_1d_out, tp_1d_out;
wire signed [BWo2d-1:0] dct_2d_out, tp_2d_out;

wire tp_1d_enb, tp_2d_enb;
wire dct_2d_enb, dct_fin_enb;

wire signed [BWo2d-1:0] dct_to_quant;
wire signed [BWq-1:0]   quant_out;
wire                     quant_valid_sig;

wire signed [BWq-1:0]   zz_data;
wire                     zz_valid, zz_last;

// ----------------------------------------------------------
// Stage 1 : 1D DCT  (Row-wise)
// ----------------------------------------------------------
dct_1d DCT1D (
    .dct_out    (dct_1d_out),
    .tp_mem_enb (tp_1d_enb),
    .dct_in     (pixel_data_in_reg),
    .clk        (clk),
    .rst        (rst),
    .enb        (enb)
);

// ----------------------------------------------------------
// Transpose Memory 1
// ----------------------------------------------------------
tp_mem #(.BW(BWo1d)) TP1D (
    .mem_out (tp_1d_out),
    .enb_out (dct_2d_enb),
    .mem_in  (dct_1d_out),
    .clk     (clk),
    .rst     (rst),
    .enb     (tp_1d_enb)
);

// ----------------------------------------------------------
// Stage 2 : 2D DCT  (Column-wise)
// ----------------------------------------------------------
dct_2d DCT2D (
    .dct_out    (dct_2d_out),
    .tp_mem_enb (tp_2d_enb),
    .dct_in     (tp_1d_out),
    .clk        (clk),
    .rst        (rst),
    .enb        (dct_2d_enb)
);

// ----------------------------------------------------------
// Transpose Memory 2
// ----------------------------------------------------------
tp_mem #(.BW(BWo2d)) TP2D (
    .mem_out (tp_2d_out),
    .enb_out (dct_fin_enb),
    .mem_in  (dct_2d_out),
    .clk     (clk),
    .rst     (rst),
    .enb     (tp_2d_enb)
);

assign dct_to_quant = tp_2d_out;

// ----------------------------------------------------------
// Stage 3 : Quantization
// ----------------------------------------------------------
quantization #(
    .BWi (BWo2d),
    .BWo (BWq)
) QUANT (
    .quant_out   (quant_out),
    .quant_valid (quant_valid_sig),
    .dct_in      (dct_to_quant),
    .clk         (clk),
    .rst         (rst),
    .enb         (dct_fin_enb),
    .quality_sel (quality_sel)
);

// ----------------------------------------------------------
// Stage 4 : Zigzag Scan
// ----------------------------------------------------------
zigzag #(.BWi(BWq)) ZZ (
    .clk         (clk),
    .rst         (rst),
    .quant_in    (quant_out),
    .quant_valid (quant_valid_sig),
    .zz_out      (zz_data),
    .zz_valid    (zz_valid),
    .zz_last     (zz_last)
);

// ----------------------------------------------------------
// Stage 5 : Run-Length Encoding
// ----------------------------------------------------------
rle #(.BWi(BWq)) RLE (
    .clk       (clk),
    .rst       (rst),
    .zz_in     (zz_data),
    .zz_valid  (zz_valid),
    .zz_last   (zz_last),
    .rle_run   (rle_run_out),
    .rle_val   (rle_val_out),
    .rle_valid (rle_valid_out),
    .rle_eob   (rle_eob_out),
    .rle_zrl   (rle_zrl_out),
    .rle_dc    (rle_dc_out)
);

// ----------------------------------------------------------
// Output assignments
// ----------------------------------------------------------
assign quant_data_out = quant_out;
assign quant_valid    = quant_valid_sig;

assign zz_data_out    = zz_data;
assign zz_valid_out   = zz_valid;
assign zz_last_out    = zz_last;

// ----------------------------------------------------------
// Input register
// ----------------------------------------------------------
always @(posedge clk) begin
    if (rst)
        pixel_data_in_reg <= 8'b0;
    else
        pixel_data_in_reg <= pixel_data_in;
end

endmodule