
module quantization
#(
    parameter BWi = 12,
    parameter BWo = 12 )
(
    // FIX: signed so 2's-complement negation is meaningful for IDCT downstream
    output reg signed [BWo-1:0] quant_out,
    output reg                  quant_valid,
    input  signed [BWi-1:0]     dct_in,
    input                       clk, rst, enb,
    input                       quality_sel   // 0: Quality 50, 1: Quality 90
);

reg [7:0] quant_table_q50 [0:63];
reg [7:0] quant_table_q90 [0:63];

reg [2:0] row_cnt, col_cnt;
wire [5:0] position;

wire [7:0]            quant_value;
wire signed [BWi-1:0] dct_in_abs;
wire signed [BWi-1:0] rounded_result;

assign position      = {row_cnt, col_cnt};
assign quant_value   = quality_sel ? quant_table_q90[position] : quant_table_q50[position];

// Absolute value
assign dct_in_abs    = dct_in[BWi-1] ? -dct_in : dct_in;

// Round-to-nearest: (|x| + Q/2) / Q
assign rounded_result = (dct_in_abs + (quant_value >> 1)) / quant_value;

initial begin
    // Quality 50 Luminance Quantization Table (JPEG standard)
    quant_table_q50[0]  = 16;  quant_table_q50[1]  = 11;  quant_table_q50[2]  = 10;  quant_table_q50[3]  = 16;
    quant_table_q50[4]  = 24;  quant_table_q50[5]  = 40;  quant_table_q50[6]  = 51;  quant_table_q50[7]  = 61;
    quant_table_q50[8]  = 12;  quant_table_q50[9]  = 12;  quant_table_q50[10] = 14;  quant_table_q50[11] = 19;
    quant_table_q50[12] = 26;  quant_table_q50[13] = 58;  quant_table_q50[14] = 60;  quant_table_q50[15] = 55;
    quant_table_q50[16] = 14;  quant_table_q50[17] = 13;  quant_table_q50[18] = 16;  quant_table_q50[19] = 24;
    quant_table_q50[20] = 40;  quant_table_q50[21] = 57;  quant_table_q50[22] = 69;  quant_table_q50[23] = 56;
    quant_table_q50[24] = 14;  quant_table_q50[25] = 17;  quant_table_q50[26] = 22;  quant_table_q50[27] = 29;
    quant_table_q50[28] = 51;  quant_table_q50[29] = 87;  quant_table_q50[30] = 80;  quant_table_q50[31] = 62;
    quant_table_q50[32] = 18;  quant_table_q50[33] = 22;  quant_table_q50[34] = 37;  quant_table_q50[35] = 56;
    quant_table_q50[36] = 68;  quant_table_q50[37] = 109; quant_table_q50[38] = 103; quant_table_q50[39] = 77;
    quant_table_q50[40] = 24;  quant_table_q50[41] = 35;  quant_table_q50[42] = 55;  quant_table_q50[43] = 64;
    quant_table_q50[44] = 81;  quant_table_q50[45] = 104; quant_table_q50[46] = 113; quant_table_q50[47] = 92;
    quant_table_q50[48] = 49;  quant_table_q50[49] = 64;  quant_table_q50[50] = 78;  quant_table_q50[51] = 87;
    quant_table_q50[52] = 103; quant_table_q50[53] = 121; quant_table_q50[54] = 120; quant_table_q50[55] = 101;
    quant_table_q50[56] = 72;  quant_table_q50[57] = 92;  quant_table_q50[58] = 95;  quant_table_q50[59] = 98;
    quant_table_q50[60] = 112; quant_table_q50[61] = 100; quant_table_q50[62] = 103; quant_table_q50[63] = 99;

    // Quality 90 Luminance Quantization Table
    quant_table_q90[0]  = 3;   quant_table_q90[1]  = 2;   quant_table_q90[2]  = 2;   quant_table_q90[3]  = 3;
    quant_table_q90[4]  = 5;   quant_table_q90[5]  = 8;   quant_table_q90[6]  = 10;  quant_table_q90[7]  = 12;
    quant_table_q90[8]  = 2;   quant_table_q90[9]  = 2;   quant_table_q90[10] = 3;   quant_table_q90[11] = 4;
    quant_table_q90[12] = 5;   quant_table_q90[13] = 12;  quant_table_q90[14] = 12;  quant_table_q90[15] = 11;
    quant_table_q90[16] = 3;   quant_table_q90[17] = 3;   quant_table_q90[18] = 3;   quant_table_q90[19] = 5;
    quant_table_q90[20] = 8;   quant_table_q90[21] = 11;  quant_table_q90[22] = 14;  quant_table_q90[23] = 11;
    quant_table_q90[24] = 3;   quant_table_q90[25] = 3;   quant_table_q90[26] = 4;   quant_table_q90[27] = 6;
    quant_table_q90[28] = 10;  quant_table_q90[29] = 17;  quant_table_q90[30] = 16;  quant_table_q90[31] = 12;
    quant_table_q90[32] = 4;   quant_table_q90[33] = 4;   quant_table_q90[34] = 7;   quant_table_q90[35] = 11;
    quant_table_q90[36] = 14;  quant_table_q90[37] = 22;  quant_table_q90[38] = 21;  quant_table_q90[39] = 15;
    quant_table_q90[40] = 5;   quant_table_q90[41] = 7;   quant_table_q90[42] = 11;  quant_table_q90[43] = 13;
    quant_table_q90[44] = 16;  quant_table_q90[45] = 21;  quant_table_q90[46] = 23;  quant_table_q90[47] = 18;
    quant_table_q90[48] = 10;  quant_table_q90[49] = 13;  quant_table_q90[50] = 16;  quant_table_q90[51] = 17;
    quant_table_q90[52] = 21;  quant_table_q90[53] = 24;  quant_table_q90[54] = 24;  quant_table_q90[55] = 20;
    quant_table_q90[56] = 14;  quant_table_q90[57] = 18;  quant_table_q90[58] = 19;  quant_table_q90[59] = 20;
    quant_table_q90[60] = 22;  quant_table_q90[61] = 20;  quant_table_q90[62] = 21;  quant_table_q90[63] = 20;
end

always @(posedge clk) begin
    if (rst) begin
        quant_out   <= 0;
        quant_valid <= 0;
        row_cnt     <= 0;
        col_cnt     <= 0;
    end
    else if (enb) begin
        // FIX: quant_out is signed, so -rounded_result is correct 2's complement.
        if (dct_in[BWi-1])
            quant_out <= -rounded_result;
        else
            quant_out <= rounded_result;

        quant_valid <= 1'b1;

        if (col_cnt == 3'd7) begin
            col_cnt <= 0;
            if (row_cnt == 3'd7)
                row_cnt <= 0;
            else
                row_cnt <= row_cnt + 1;
        end
        else begin
            col_cnt <= col_cnt + 1;
        end
    end
    else begin
        quant_valid <= 1'b0;
    end
end

endmodule



// module quantization
// #(
//     parameter BWi = 12,
//     parameter BWo = 12 )
// (
//     output reg signed [BWo-1:0] quant_out,
//     output reg                  quant_valid,
//     input  signed [BWi-1:0]     dct_in,
//     input                       clk, rst, enb,
//     input                       quality_sel   // 0: Quality 50, 1: Quality 90
// );

// reg [7:0] quant_table_q50 [0:63];
// reg [7:0] quant_table_q90 [0:63];

// reg [2:0] row_cnt, col_cnt;
// wire [5:0] position;

// // --- Combinational (current cycle) ---
// wire [7:0]            quant_value;
// wire signed [BWi-1:0] dct_in_abs;
// wire signed [BWi-1:0] rounded_result;

// // --- Registered (delayed one cycle to match quant_out register) ---
// reg  [7:0]            quant_value_reg;
// reg  signed [BWi-1:0] dct_in_reg;
// wire signed [BWi-1:0] dct_in_abs_reg;
// wire signed [BWi-1:0] rounded_result_reg;

// assign position      = {row_cnt, col_cnt};
// assign quant_value   = quality_sel ? quant_table_q90[position] : quant_table_q50[position];

// // Absolute value (combinational, current input)
// assign dct_in_abs    = dct_in[BWi-1] ? -dct_in : dct_in;

// // Absolute value (registered input)
// assign dct_in_abs_reg     = dct_in_reg[BWi-1] ? -dct_in_reg : dct_in_reg;

// // Round-to-nearest using REGISTERED values so Q and data are aligned
// assign rounded_result_reg = (dct_in_abs_reg + (quant_value_reg >> 1)) / quant_value_reg;

// // Keep combinational version for reference (unused in output path now)
// assign rounded_result = (dct_in_abs + (quant_value >> 1)) / quant_value;

// initial begin
//     // Quality 50 Luminance Quantization Table (JPEG standard)
//     quant_table_q50[0]  = 16;  quant_table_q50[1]  = 11;  quant_table_q50[2]  = 10;  quant_table_q50[3]  = 16;
//     quant_table_q50[4]  = 24;  quant_table_q50[5]  = 40;  quant_table_q50[6]  = 51;  quant_table_q50[7]  = 61;
//     quant_table_q50[8]  = 12;  quant_table_q50[9]  = 12;  quant_table_q50[10] = 14;  quant_table_q50[11] = 19;
//     quant_table_q50[12] = 26;  quant_table_q50[13] = 58;  quant_table_q50[14] = 60;  quant_table_q50[15] = 55;
//     quant_table_q50[16] = 14;  quant_table_q50[17] = 13;  quant_table_q50[18] = 16;  quant_table_q50[19] = 24;
//     quant_table_q50[20] = 40;  quant_table_q50[21] = 57;  quant_table_q50[22] = 69;  quant_table_q50[23] = 56;
//     quant_table_q50[24] = 14;  quant_table_q50[25] = 17;  quant_table_q50[26] = 22;  quant_table_q50[27] = 29;
//     quant_table_q50[28] = 51;  quant_table_q50[29] = 87;  quant_table_q50[30] = 80;  quant_table_q50[31] = 62;
//     quant_table_q50[32] = 18;  quant_table_q50[33] = 22;  quant_table_q50[34] = 37;  quant_table_q50[35] = 56;
//     quant_table_q50[36] = 68;  quant_table_q50[37] = 109; quant_table_q50[38] = 103; quant_table_q50[39] = 77;
//     quant_table_q50[40] = 24;  quant_table_q50[41] = 35;  quant_table_q50[42] = 55;  quant_table_q50[43] = 64;
//     quant_table_q50[44] = 81;  quant_table_q50[45] = 104; quant_table_q50[46] = 113; quant_table_q50[47] = 92;
//     quant_table_q50[48] = 49;  quant_table_q50[49] = 64;  quant_table_q50[50] = 78;  quant_table_q50[51] = 87;
//     quant_table_q50[52] = 103; quant_table_q50[53] = 121; quant_table_q50[54] = 120; quant_table_q50[55] = 101;
//     quant_table_q50[56] = 72;  quant_table_q50[57] = 92;  quant_table_q50[58] = 95;  quant_table_q50[59] = 98;
//     quant_table_q50[60] = 112; quant_table_q50[61] = 100; quant_table_q50[62] = 103; quant_table_q50[63] = 99;

//     // Quality 90 Luminance Quantization Table
//     quant_table_q90[0]  = 3;   quant_table_q90[1]  = 2;   quant_table_q90[2]  = 2;   quant_table_q90[3]  = 3;
//     quant_table_q90[4]  = 5;   quant_table_q90[5]  = 8;   quant_table_q90[6]  = 10;  quant_table_q90[7]  = 12;
//     quant_table_q90[8]  = 2;   quant_table_q90[9]  = 2;   quant_table_q90[10] = 3;   quant_table_q90[11] = 4;
//     quant_table_q90[12] = 5;   quant_table_q90[13] = 12;  quant_table_q90[14] = 12;  quant_table_q90[15] = 11;
//     quant_table_q90[16] = 3;   quant_table_q90[17] = 3;   quant_table_q90[18] = 3;   quant_table_q90[19] = 5;
//     quant_table_q90[20] = 8;   quant_table_q90[21] = 11;  quant_table_q90[22] = 14;  quant_table_q90[23] = 11;
//     quant_table_q90[24] = 3;   quant_table_q90[25] = 3;   quant_table_q90[26] = 4;   quant_table_q90[27] = 6;
//     quant_table_q90[28] = 10;  quant_table_q90[29] = 17;  quant_table_q90[30] = 16;  quant_table_q90[31] = 12;
//     quant_table_q90[32] = 4;   quant_table_q90[33] = 4;   quant_table_q90[34] = 7;   quant_table_q90[35] = 11;
//     quant_table_q90[36] = 14;  quant_table_q90[37] = 22;  quant_table_q90[38] = 21;  quant_table_q90[39] = 15;
//     quant_table_q90[40] = 5;   quant_table_q90[41] = 7;   quant_table_q90[42] = 11;  quant_table_q90[43] = 13;
//     quant_table_q90[44] = 16;  quant_table_q90[45] = 21;  quant_table_q90[46] = 23;  quant_table_q90[47] = 18;
//     quant_table_q90[48] = 10;  quant_table_q90[49] = 13;  quant_table_q90[50] = 16;  quant_table_q90[51] = 17;
//     quant_table_q90[52] = 21;  quant_table_q90[53] = 24;  quant_table_q90[54] = 24;  quant_table_q90[55] = 20;
//     quant_table_q90[56] = 14;  quant_table_q90[57] = 18;  quant_table_q90[58] = 19;  quant_table_q90[59] = 20;
//     quant_table_q90[60] = 22;  quant_table_q90[61] = 20;  quant_table_q90[62] = 21;  quant_table_q90[63] = 20;
// end

// always @(posedge clk) begin
//     if (rst) begin
//         quant_out       <= 0;
//         quant_valid     <= 0;
//         row_cnt         <= 0;
//         col_cnt         <= 0;
//         quant_value_reg <= 0;
//         dct_in_reg      <= 0;
//     end
//     else if (enb) begin

//         // ── Stage 1: register both the input sample AND the Q value
//         //    that belongs to it (both indexed by the CURRENT counter).
//         //    After this clock edge, dct_in_reg and quant_value_reg
//         //    hold a matched pair.
//         dct_in_reg      <= dct_in;
//         quant_value_reg <= quant_value;   // quant_value uses current row_cnt/col_cnt

//         // ── Stage 2: compute and output using the registered matched pair.
//         //    rounded_result_reg is combinational from the two regs above,
//         //    so quant_out gets the correctly paired result.
//         if (dct_in_reg[BWi-1])
//             quant_out <= -rounded_result_reg;
//         else
//             quant_out <=  rounded_result_reg;

//         quant_valid <= 1'b1;

//         // ── Advance counter (indexes the NEXT incoming sample)
//         if (col_cnt == 3'd7) begin
//             col_cnt <= 0;
//             if (row_cnt == 3'd7)
//                 row_cnt <= 0;
//             else
//                 row_cnt <= row_cnt + 1;
//         end
//         else begin
//             col_cnt <= col_cnt + 1;
//         end
//     end
//     else begin
//         quant_valid <= 1'b0;
//     end
// end

// endmodule