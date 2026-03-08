// Dual-port image memory (784 pixels, 32-bit each)
// Port A: Read-only  (neural network)
// Port B: Write/Read (drawing controller)

module image_memory_dp (
    input  wire        clk,

    // Port A - Read (neural network)
    input  wire [15:0] nn_addr,
    output reg  [31:0] nn_data_out,

    // Port B - Write (drawing controller)
    input  wire        draw_write_en,
    input  wire [15:0] draw_addr,
    input  wire [31:0] draw_data_in,

    // Port B - Read (VGA display reads pixel values)
    input  wire [15:0] vga_addr,
    output reg  [31:0] vga_data_out
);

    reg [31:0] memory [0:783];

    // Load initial image from file
    initial begin
        $readmemh("mem/image.mif", memory);
    end

    // Port A: NN reads (combinational)
    always @(*) begin
        nn_data_out = memory[nn_addr];
    end

    // Port B: Drawing writes (clocked)
    always @(posedge clk) begin
        if (draw_write_en)
            memory[draw_addr] <= draw_data_in;
    end

    // Port B: VGA reads (combinational)
    always @(*) begin
        vga_data_out = memory[vga_addr];
    end

endmodule
