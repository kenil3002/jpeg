`include "dct_1d.v"
`include "dct_2d.v"
`include "tp_mem.v"
`include "quantization.v"
`include "jpeg_compression_top.v"

`timescale 1ns/1ps

module tb_jpeg_compression_top();

reg clk, rst, enb;
reg quality_sel;
reg [7:0] data_in;
reg [7:0] data_65536 [0:65535];
wire [11:0] data_out;
wire data_valid;

jpeg_compression_top TEST(data_out, data_valid, data_in, clk, rst, enb, quality_sel);

integer i, j, k;
integer f;

initial begin
    f = $fopen("quantized_output.txt");
    //#1490 // 
    #1500;
    for (j=0; j<65536; j=j+1) begin
        $fwrite(f, "%012b\n", data_out);
        k = j / 8;
        #(10);
    end
    $fclose(f);
end

initial begin
    rst <= 1;
    clk <= 1;
    enb <= 0;
    quality_sel <= 1;  // 0 for Q50, 1 for Q90
    //$readmemb("./data1.txt", data_65536);
    $readmemb("./image_blocks.txt", data_65536);
    #11
    rst <= 0;
    #9
    for (i=0; i<65536; i=i+1) begin 
        data_in <= data_65536[i];  // ev
        #(10);
        enb <= 1;
    end
    #1470
    $finish;
end

always #5 clk <= ~clk;

endmodule


