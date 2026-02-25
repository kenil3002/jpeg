// ============================================================
//  zigzag.v
//  Collects 64 quantized DCT coefficients (row-major order,
//  one per clock when quant_valid=1) into an internal buffer,
//  then re-emits them in JPEG zigzag scan order, one per clock.
//
//  Interface
//  ---------
//  Inputs  : clk, rst
//            quant_in [BWi-1:0]  – signed quantized coefficient
//            quant_valid         – one coefficient per cycle
//  Outputs : zz_out  [BWi-1:0]  – zigzag-ordered coefficient
//            zz_valid            – output is valid
//            zz_last             – high on the 64th output (EOB position)
// ============================================================

module zigzag
#(parameter BWi = 12)
(
    input                      clk,
    input                      rst,

    // From quantization
    input  signed [BWi-1:0]    quant_in,
    input                      quant_valid,

    // To RLE
    output reg signed [BWi-1:0] zz_out,
    output reg                  zz_valid,
    output reg                  zz_last
);

// ----------------------------------------------------------
// JPEG standard 8x8 zigzag scan order
// Each entry = row*8 + col of the ORIGINAL matrix position
// that maps to zigzag index 0..63
// ----------------------------------------------------------
reg [5:0] ZZ_ORDER [0:63];
initial begin
    ZZ_ORDER[ 0] =  0; ZZ_ORDER[ 1] =  1; ZZ_ORDER[ 2] =  8; ZZ_ORDER[ 3] = 16;
    ZZ_ORDER[ 4] =  9; ZZ_ORDER[ 5] =  2; ZZ_ORDER[ 6] =  3; ZZ_ORDER[ 7] = 10;
    ZZ_ORDER[ 8] = 17; ZZ_ORDER[ 9] = 24; ZZ_ORDER[10] = 32; ZZ_ORDER[11] = 25;
    ZZ_ORDER[12] = 18; ZZ_ORDER[13] = 11; ZZ_ORDER[14] =  4; ZZ_ORDER[15] =  5;
    ZZ_ORDER[16] = 12; ZZ_ORDER[17] = 19; ZZ_ORDER[18] = 26; ZZ_ORDER[19] = 33;
    ZZ_ORDER[20] = 40; ZZ_ORDER[21] = 48; ZZ_ORDER[22] = 41; ZZ_ORDER[23] = 34;
    ZZ_ORDER[24] = 27; ZZ_ORDER[25] = 20; ZZ_ORDER[26] = 13; ZZ_ORDER[27] =  6;
    ZZ_ORDER[28] =  7; ZZ_ORDER[29] = 14; ZZ_ORDER[30] = 21; ZZ_ORDER[31] = 28;
    ZZ_ORDER[32] = 35; ZZ_ORDER[33] = 42; ZZ_ORDER[34] = 49; ZZ_ORDER[35] = 56;
    ZZ_ORDER[36] = 57; ZZ_ORDER[37] = 50; ZZ_ORDER[38] = 43; ZZ_ORDER[39] = 36;
    ZZ_ORDER[40] = 29; ZZ_ORDER[41] = 22; ZZ_ORDER[42] = 15; ZZ_ORDER[43] = 23;
    ZZ_ORDER[44] = 30; ZZ_ORDER[45] = 37; ZZ_ORDER[46] = 44; ZZ_ORDER[47] = 51;
    ZZ_ORDER[48] = 58; ZZ_ORDER[49] = 59; ZZ_ORDER[50] = 52; ZZ_ORDER[51] = 45;
    ZZ_ORDER[52] = 38; ZZ_ORDER[53] = 31; ZZ_ORDER[54] = 39; ZZ_ORDER[55] = 46;
    ZZ_ORDER[56] = 53; ZZ_ORDER[57] = 60; ZZ_ORDER[58] = 61; ZZ_ORDER[59] = 54;
    ZZ_ORDER[60] = 47; ZZ_ORDER[61] = 55; ZZ_ORDER[62] = 62; ZZ_ORDER[63] = 63;
end

// ----------------------------------------------------------
// Internal storage: one full 8x8 block
// ----------------------------------------------------------
reg signed [BWi-1:0] block_buf [0:63];

// State machine
localparam FILL   = 1'b0;   // Collecting 64 inputs
localparam DRAIN  = 1'b1;   // Emitting in zigzag order

reg        state;
reg [5:0]  fill_cnt;   // counts 0..63 during FILL
reg [5:0]  drain_cnt;  // counts 0..63 during DRAIN

always @(posedge clk) begin
    if (rst) begin
        state      <= FILL;
        fill_cnt   <= 0;
        drain_cnt  <= 0;
        zz_valid   <= 0;
        zz_last    <= 0;
        zz_out     <= 0;
    end
    else begin
        // Default
        zz_valid <= 0;
        zz_last  <= 0;

        case (state)
            // ---- FILL: store incoming coefficients ----
            FILL: begin
                if (quant_valid) begin
                    block_buf[fill_cnt] <= quant_in;
                    if (fill_cnt == 6'd63) begin
                        fill_cnt  <= 0;
                        drain_cnt <= 0;
                        state     <= DRAIN;
                    end
                    else begin
                        fill_cnt <= fill_cnt + 1;
                    end
                end
            end

            // ---- DRAIN: emit in zigzag order ----
            DRAIN: begin
                zz_out   <= block_buf[ ZZ_ORDER[drain_cnt] ];
                zz_valid <= 1'b1;
                zz_last  <= (drain_cnt == 6'd63);

                if (drain_cnt == 6'd63) begin
                    drain_cnt <= 0;
                    state     <= FILL;
                end
                else begin
                    drain_cnt <= drain_cnt + 1;
                end
            end
        endcase
    end
end

endmodule