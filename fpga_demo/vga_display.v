// VGA Grid Display
// Renders the 28x28 drawing grid centered on a 640x480 screen
// Each cell = 14x14 pixels -> 392x392 grid, centered: x_off=124, y_off=44
// Colors:
//   Drawn pixel   : white  (3'b111)
//   Cursor cell   : yellow (3'b110)
//   Grid border   : dark grey
//   Background    : black  (3'b000)
//   Result banner : shows predicted digit

module vga_display (
    input  wire        clk_25,
    input  wire        resetn,

    // VGA timing inputs
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire        active,

    // Cursor position
    input  wire [4:0]  cursor_col,
    input  wire [4:0]  cursor_row,

    // Image memory read port
    output wire [15:0] vga_addr,
    input  wire [31:0] vga_pixel,

    // Neural network result
    input  wire [3:0]  nn_result,
    input  wire        nn_done,

    // VGA color outputs (8-bit per channel for DE1-SoC ADV7123 DAC)
    output reg  [7:0]  VGA_R,
    output reg  [7:0]  VGA_G,
    output reg  [7:0]  VGA_B
);

    // Grid layout: 28 cells * 14px = 392px, centered in 640x480
    localparam CELL      = 14;
    localparam GRID_W    = 28 * CELL;   // 392
    localparam GRID_H    = 28 * CELL;   // 392
    localparam X_OFF     = (640 - GRID_W) / 2;  // 124
    localparam Y_OFF     = (480 - GRID_H) / 2;  // 44

    // Which grid cell is the current pixel in?
    wire in_grid = (pixel_x >= X_OFF) && (pixel_x < X_OFF + GRID_W) &&
                   (pixel_y >= Y_OFF) && (pixel_y < Y_OFF + GRID_H);

    wire [9:0] rel_x = pixel_x - X_OFF;
    wire [9:0] rel_y = pixel_y - Y_OFF;

    wire [4:0] cell_col = rel_x / CELL;
    wire [4:0] cell_row = rel_y / CELL;

    // Sub-pixel position within the cell (for grid lines)
    wire [3:0] sub_x = rel_x % CELL;
    wire [3:0] sub_y = rel_y % CELL;
    wire is_grid_line = (sub_x == 0) || (sub_y == 0);

    // Is cursor on this cell?
    wire is_cursor = in_grid && (cell_col == cursor_col) && (cell_row == cursor_row);

    // Address into image memory for this cell
    assign vga_addr = (in_grid) ? (cell_row * 28 + cell_col) : 16'd0;
    wire pixel_on = (vga_pixel != 32'd0);

    // Color output
    always @(posedge clk_25) begin
        if (!active) begin
            VGA_R <= 8'd0;
            VGA_G <= 8'd0;
            VGA_B <= 8'd0;
        end else if (in_grid) begin
            if (is_cursor) begin
                if (pixel_on) begin
                    // Cursor + drawn: bright cyan
                    VGA_R <= 8'd0;
                    VGA_G <= 8'd255;
                    VGA_B <= 8'd255;
                end else begin
                    // Cursor empty: yellow
                    VGA_R <= 8'd255;
                    VGA_G <= 8'd255;
                    VGA_B <= 8'd0;
                end
            end else if (is_grid_line) begin
                // Grid lines: dark grey
                VGA_R <= 8'd40;
                VGA_G <= 8'd40;
                VGA_B <= 8'd40;
            end else if (pixel_on) begin
                // Drawn pixel: white
                VGA_R <= 8'd255;
                VGA_G <= 8'd255;
                VGA_B <= 8'd255;
            end else begin
                // Empty cell: black
                VGA_R <= 8'd0;
                VGA_G <= 8'd0;
                VGA_B <= 8'd0;
            end
        end else begin
            if (pixel_x < 10'd40 && pixel_y < 10'd40) begin
                // Top-left red orientation marker
                VGA_R <= 8'd255;
                VGA_G <= 8'd0;
                VGA_B <= 8'd0;
            end else begin
                // Outside grid: dark blue background
                VGA_R <= 8'd0;
                VGA_G <= 8'd0;
                VGA_B <= 8'd50;
            end
        end
    end

endmodule
