// module jpeg_compression_top(
//     output [11:0] quant_data_out,    // Quantized output (12-bit to match quantization module)
//     output        quant_valid,        // Valid signal from quantization
//     input  [7:0]  pixel_data_in,      // Input pixel data
//     input  clk, rst, enb,
//     input  quality_sel                // 0: Quality 50, 1: Quality 90
// );

// // Parameters
// parameter BWo1d = 10;  // 1D DCT output width
// parameter BWo2d = 12;  // 2D DCT output width
// parameter BWq   = 12;  // Quantization output width (12-bit to match your module)

// // Internal signals for DCT
// reg [7:0] pixel_data_in_reg;
// wire [BWo1d-1:0] dct_1d_out, tp_1d_out;
// wire [BWo2d-1:0] dct_2d_out, tp_2d_out;
// wire tp_1d_enb, tp_2d_enb;
// wire dct_2d_enb, dct_fin_enb;

// // Internal signals for Quantization
// wire signed [BWo2d-1:0] dct_to_quant;
// wire [BWq-1:0] quant_out;
// wire quant_valid_sig;

// // ===== DCT Pipeline =====
// // Stage 1: 1D DCT (Row-wise)
// dct_1d DCT1D(
//     .dct_out(dct_1d_out), 
//     .tp_mem_enb(tp_1d_enb), 
//     .dct_in(pixel_data_in_reg), 
//     .clk(clk), 
//     .rst(rst), 
//     .enb(enb)
// );

// // Transpose Memory 1
// tp_mem #(.BW(BWo1d)) TP1D(
//     .mem_out(tp_1d_out), 
//     .enb_out(dct_2d_enb), 
//     .mem_in(dct_1d_out), 
//     .clk(clk), 
//     .rst(rst), 
//     .enb(tp_1d_enb)
// );

// // Stage 2: 2D DCT (Column-wise)
// dct_2d DCT2D(
//     .dct_out(dct_2d_out), 
//     .tp_mem_enb(tp_2d_enb), 
//     .dct_in(tp_1d_out), 
//     .clk(clk), 
//     .rst(rst), 
//     .enb(dct_2d_enb)
// );

// // Transpose Memory 2
// tp_mem #(.BW(BWo2d)) TP2D(
//     .mem_out(tp_2d_out), 
//     .enb_out(dct_fin_enb), 
//     .mem_in(dct_2d_out), 
//     .clk(clk), 
//     .rst(rst), 
//     .enb(tp_2d_enb)
// );

// // Connect DCT output to Quantization input
// assign dct_to_quant = tp_2d_out;

// // ===== Quantization Stage (YOUR MODULE) =====
// quantization #(
//     .BWi(BWo2d),  // 12-bit input from DCT
//     .BWo(BWq)     // 12-bit output
// ) QUANT(
//     .quant_out(quant_out), 
//     .quant_valid(quant_valid_sig),    // ← Changed from quant_done
//     .dct_in(dct_to_quant), 
//     .clk(clk), 
//     .rst(rst), 
//     .enb(dct_fin_enb),
//     .quality_sel(quality_sel)         // ← Added quality_sel
// );

// // Output assignments
// assign quant_data_out = quant_out;
// assign quant_valid = quant_valid_sig;

// // Input register
// always @ (posedge clk) begin
//     if (rst) begin
//         pixel_data_in_reg <= 8'b0;
//     end
//     else begin
//         pixel_data_in_reg <= pixel_data_in;
//     end
// end

// endmodule



// update

module jpeg_compression_top(
    output signed [11:0] quant_data_out,   // Quantized output (signed 12-bit)
    output               quant_valid,
    input  [7:0]         pixel_data_in,
    input                clk, rst, enb,
    input                quality_sel        // 0: Quality 50, 1: Quality 90
);

parameter BWo1d = 10;
parameter BWo2d = 12;
parameter BWq   = 12;

reg [7:0] pixel_data_in_reg;
wire [BWo1d-1:0]        dct_1d_out, tp_1d_out;
wire signed [BWo2d-1:0] dct_2d_out, tp_2d_out;
wire tp_1d_enb, tp_2d_enb;
wire dct_2d_enb, dct_fin_enb;

wire signed [BWo2d-1:0] dct_to_quant;
wire signed [BWq-1:0]   quant_out;
wire                     quant_valid_sig;

// Stage 1: 1D DCT (Row-wise)
dct_1d DCT1D(
    .dct_out    (dct_1d_out),
    .tp_mem_enb (tp_1d_enb),
    .dct_in     (pixel_data_in_reg),
    .clk        (clk),
    .rst        (rst),
    .enb        (enb)
);

// Transpose Memory 1
tp_mem #(.BW(BWo1d)) TP1D(
    .mem_out (tp_1d_out),
    .enb_out (dct_2d_enb),
    .mem_in  (dct_1d_out),
    .clk     (clk),
    .rst     (rst),
    .enb     (tp_1d_enb)
);

// Stage 2: 2D DCT (Column-wise)
dct_2d DCT2D(
    .dct_out    (dct_2d_out),
    .tp_mem_enb (tp_2d_enb),
    .dct_in     (tp_1d_out),
    .clk        (clk),
    .rst        (rst),
    .enb        (dct_2d_enb)
);

// Transpose Memory 2
tp_mem #(.BW(BWo2d)) TP2D(
    .mem_out (tp_2d_out),
    .enb_out (dct_fin_enb),
    .mem_in  (dct_2d_out),
    .clk     (clk),
    .rst     (rst),
    .enb     (tp_2d_enb)
);

assign dct_to_quant = tp_2d_out;

// Quantization
quantization #(
    .BWi(BWo2d),
    .BWo(BWq)
) QUANT(
    .quant_out   (quant_out),
    .quant_valid (quant_valid_sig),
    .dct_in      (dct_to_quant),
    .clk         (clk),
    .rst         (rst),
    .enb         (dct_fin_enb),
    .quality_sel (quality_sel)
);

assign quant_data_out = quant_out;
assign quant_valid    = quant_valid_sig;

always @ (posedge clk) begin
    if (rst)
        pixel_data_in_reg <= 8'b0;
    else
        pixel_data_in_reg <= pixel_data_in;
end

endmodule