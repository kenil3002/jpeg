// ============================================================
//  rle.v  –  JPEG-style Run-Length Encoding
//
//  Accepts the 64 zigzag-ordered quantized DCT coefficients
//  one per clock (zz_valid=1) and produces (run, value) pairs
//  following the JPEG AC coefficient RLE convention:
//
//    · For every non-zero coefficient  → output (run_count, value)
//      where run_count = number of preceding zeros (0..15).
//      If run_count > 15 the encoder inserts (15,0) ZRL symbols.
//    · After all 64 values, if the last coefficients were zero,
//      an EOB (End-Of-Block) marker (run=0, value=0) is appended.
//    · The DC coefficient (first in zigzag, index 0) is passed
//      straight through with run=0 so the caller can handle
//      DPCM separately if desired.
//
//  Interface
//  ---------
//  Inputs  : clk, rst
//            zz_in    [BWi-1:0]  – zigzag-ordered coefficient
//            zz_valid            – one coefficient per cycle
//            zz_last             – high on the 64th coefficient
//  Outputs : rle_run  [3:0]      – zero run length (0..15)
//            rle_val  [BWi-1:0]  – non-zero coefficient (or 0 for EOB/ZRL)
//            rle_valid           – output pair is valid
//            rle_eob             – this pair is the EOB marker
//            rle_zrl             – this pair is a ZRL (15,0) marker
//            rle_dc              – this pair is the DC coefficient
// ============================================================

module rle
#(parameter BWi = 12)
(
    input                       clk,
    input                       rst,

    // From zigzag
    input  signed [BWi-1:0]     zz_in,
    input                       zz_valid,
    input                       zz_last,

    // Output RLE pairs
    output reg [3:0]            rle_run,
    output reg signed [BWi-1:0] rle_val,
    output reg                  rle_valid,
    output reg                  rle_eob,
    output reg                  rle_zrl,
    output reg                  rle_dc
);

// ----------------------------------------------------------
// Internal state
// ----------------------------------------------------------
reg [3:0]  zero_run;        // current run of zeros (0..15)
reg [5:0]  coeff_idx;       // position in zigzag sequence 0..63

// Output FIFO – small 2-entry buffer to decouple ZRL insertion
// from the single-cycle input.  We use a simple 4-deep FIFO.
localparam FIFO_DEPTH = 4;
reg [BWi+5:0] fifo [0:FIFO_DEPTH-1]; // {dc,zrl,eob,valid,run[3:0],val[BWi-1:0]}
reg [2:0]     fifo_wptr, fifo_rptr;
wire          fifo_empty = (fifo_wptr == fifo_rptr);
wire          fifo_full  = ((fifo_wptr + 1) % FIFO_DEPTH == fifo_rptr);

// FIFO field packing: [BWi+5]=dc, [BWi+4]=zrl, [BWi+3]=eob, [BWi+2:BWi-1]=run(4b), [BWi-1:0]=val
// Simpler: just use individual bits
localparam W = BWi + 4 + 1 + 1 + 1; // val + run + eob + zrl + dc
// W = 12+4+1+1+1 = 19 for BWi=12
reg [W-1:0] fifo2 [0:FIFO_DEPTH-1];
reg [1:0]   wp, rp;
wire        f_empty = (wp == rp);
wire        f_full  = ((wp + 2'd1) == rp);

// Pack helper: {dc(1), zrl(1), eob(1), run(4), val(BWi)}
`define PACK(dc_b, zrl_b, eob_b, run_b, val_b) \
    {dc_b, zrl_b, eob_b, run_b, val_b}

task fifo_push;
    input              dc_b, zrl_b, eob_b;
    input [3:0]        run_b;
    input signed [BWi-1:0] val_b;
    begin
        if (!f_full) begin
            fifo2[wp] <= `PACK(dc_b, zrl_b, eob_b, run_b, val_b);
            wp <= wp + 2'd1;
        end
        // If full: data lost (shouldn't happen with FIFO_DEPTH=4 for this use-case)
    end
endtask

// ----------------------------------------------------------
// Input side: accumulate and push to FIFO
// ----------------------------------------------------------
always @(posedge clk) begin
    if (rst) begin
        zero_run  <= 0;
        coeff_idx <= 0;
        wp        <= 0;
    end
    else if (zz_valid) begin
        if (coeff_idx == 0) begin
            // ---- DC coefficient: always emit as-is ----
            fifo_push(1'b1, 1'b0, 1'b0, 4'd0, zz_in);
            zero_run  <= 0;
            coeff_idx <= 1;
        end
        else begin
            // ---- AC coefficient ----
            if (zz_in == 0 && !zz_last) begin
                // Zero coefficient (not the last)
                if (zero_run == 4'd15) begin
                    // Emit ZRL symbol (15,0) and reset run
                    fifo_push(1'b0, 1'b1, 1'b0, 4'd15, {BWi{1'b0}});
                    zero_run <= 0;
                end
                else begin
                    zero_run <= zero_run + 1;
                end
                coeff_idx <= coeff_idx + 1;
            end
            else if (zz_in == 0 && zz_last) begin
                // Trailing zeros: emit EOB
                fifo_push(1'b0, 1'b0, 1'b1, 4'd0, {BWi{1'b0}});
                zero_run  <= 0;
                coeff_idx <= 0;
            end
            else begin
                // Non-zero AC coefficient
                fifo_push(1'b0, 1'b0, 1'b0, zero_run, zz_in);
                zero_run  <= 0;
                if (zz_last)
                    coeff_idx <= 0;
                else
                    coeff_idx <= coeff_idx + 1;
            end
        end
    end
end

// ----------------------------------------------------------
// Output side: drain FIFO every clock
// ----------------------------------------------------------
always @(posedge clk) begin
    if (rst) begin
        rp        <= 0;
        rle_valid <= 0;
        rle_run   <= 0;
        rle_val   <= 0;
        rle_eob   <= 0;
        rle_zrl   <= 0;
        rle_dc    <= 0;
    end
    else begin
        if (!f_empty) begin
            // Unpack
            rle_dc    <= fifo2[rp][W-1];
            rle_zrl   <= fifo2[rp][W-2];
            rle_eob   <= fifo2[rp][W-3];
            rle_run   <= fifo2[rp][BWi+3:BWi];
            rle_val   <= fifo2[rp][BWi-1:0];
            rle_valid <= 1'b1;
            rp        <= rp + 2'd1;
        end
        else begin
            rle_valid <= 1'b0;
            rle_eob   <= 1'b0;
            rle_zrl   <= 1'b0;
            rle_dc    <= 1'b0;
        end
    end
end

endmodule