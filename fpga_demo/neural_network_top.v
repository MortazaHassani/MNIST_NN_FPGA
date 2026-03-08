// Neural Network Top - with VGA display and drawing interface
//
// ============================================================
//  CONTROLS
// ============================================================
//  KEY[3]  Move cursor UP         (active low, debounced)
//  KEY[2]  Move cursor DOWN       (active low, debounced)
//  KEY[1]  Move cursor LEFT       (active low, debounced)
//  KEY[0]  Move cursor RIGHT / toggle pixel  (active low)
//
//  SW[0]   Enable (UP = running, DOWN = reset)
//  SW[1]   Draw mode: when ON, moving cursor paints pixels
//  SW[9]   Clear entire grid
//  SW[8]   Run inference (slide up to classify)
//
// ============================================================
//  OUTPUTS
// ============================================================
//  VGA     28x28 drawing grid (yellow cursor, white pixels)
//  HEX0    Predicted digit (0-9) after inference
//  LEDR    State / activity indicators
// ============================================================

module neural_network_top (
    input  wire        CLOCK_50,

    input  wire [3:0]  KEY,         // Active low
    input  wire [9:0]  SW,

    output wire [9:0]  LEDR,
    output wire [6:0]  HEX0,

    // VGA
    output wire        VGA_HS,
    output wire        VGA_VS,
    output wire [7:0]  VGA_R,
    output wire [7:0]  VGA_G,
    output wire [7:0]  VGA_B,
    output wire        VGA_BLANK_N,
    output wire        VGA_SYNC_N,
    output wire        VGA_CLK
);

    // ---- Clocks ----
    wire clk_50 = CLOCK_50;

    // 25 MHz pixel clock (divide by 2)
    reg clk_25;
    always @(posedge clk_50) clk_25 <= ~clk_25;

    // Slow clock for neural network (50MHz / 500 = 100kHz)
    wire clk_slow;
    clock_divider clk_div (
        .clk_in  (clk_50),
        .clk_out (clk_slow),
        .DIVISOR (32'd500)
    );

    // ---- Reset & control ----
    wire resetn    = SW[0];
    wire clear     = SW[9];
    wire draw_mode = SW[1];

    // Detect SW[8] rising edge in the SLOW clock domain
    // (NN runs at 100kHz; switch flip takes ~ms, edge is always caught)
    reg sw8_slow_prev;
    reg run_nn;
    always @(posedge clk_slow or negedge resetn) begin
        if (!resetn) begin
            sw8_slow_prev <= 1'b0;
            run_nn        <= 1'b0;
        end else begin
            sw8_slow_prev <= SW[8];
            run_nn        <= SW[8] & ~sw8_slow_prev; // one slow-clock pulse
        end
    end

    // ---- Drawing controller ----
    wire        draw_write_en;
    wire [15:0] draw_write_addr;
    wire [31:0] draw_write_data;
    wire [4:0]  cursor_col, cursor_row;
    wire [15:0] draw_read_addr;
    wire [31:0] draw_pixel_value;   // current pixel under cursor

    drawing_controller draw_ctrl (
        .clk        (clk_50),
        .resetn     (resetn),
        .KEY        (KEY),
        .clear      (clear),
        .draw_mode  (draw_mode),
        .write_en   (draw_write_en),
        .write_addr (draw_write_addr),
        .write_data (draw_write_data),
        .cursor_col (cursor_col),
        .cursor_row (cursor_row),
        .pixel_value(draw_pixel_value),
        .read_addr  (draw_read_addr)
    );

    // ---- VGA controller ----
    wire [9:0] pixel_x, pixel_y;
    wire       vga_active;

    vga_controller vga_ctrl (
        .clk_25  (clk_25),
        .resetn  (resetn),
        .hsync   (VGA_HS),
        .vsync   (VGA_VS),
        .pixel_x (pixel_x),
        .pixel_y (pixel_y),
        .active  (vga_active)
    );

    // VGA image memory read port
    wire [15:0] vga_addr;
    wire [31:0] vga_pixel;

    // ---- Neural network ----
    wire        nn_done;
    wire [3:0]  nn_state, nn_next;
    wire [3:0]  nn_result;

    neural_network nn (
        .clk           (clk_slow),
        .clk_fast      (clk_50),
        .resetn        (resetn),
        .start         (run_nn),
        .done          (nn_done),
        .current_state (nn_state),
        .next_state    (nn_next),
        .argmax_output (nn_result),
        // Image memory write port (drawing controller)
        .img_write_en  (draw_write_en),
        .img_write_addr(draw_write_addr),
        .img_write_data(draw_write_data),
        // VGA image memory read port
        .vga_addr      (vga_addr),
        .vga_data_out  (vga_pixel)
    );

    // Read back pixel under cursor for toggle logic
    // (routed through nn's vga port when not in vga scan - ok for now, 
    //  drawing_controller uses combinational read which is fine)

    // ---- VGA display ----
    vga_display vga_disp (
        .clk_25    (clk_25),
        .resetn    (resetn),
        .pixel_x   (pixel_x),
        .pixel_y   (pixel_y),
        .active    (vga_active),
        .cursor_col(cursor_col),
        .cursor_row(cursor_row),
        .vga_addr  (vga_addr),
        .vga_pixel (vga_pixel),
        .nn_result (nn_result),
        .nn_done   (nn_done),
        .VGA_R     (VGA_R),   // 8-bit
        .VGA_G     (VGA_G),   // 8-bit
        .VGA_B     (VGA_B)    // 8-bit
    );

    // VGA required signals
    assign VGA_CLK     = clk_25;
    assign VGA_BLANK_N = vga_active;
    assign VGA_SYNC_N  = 1'b0;

    // ---- 7-segment display ----
    reg [6:0] seg7;
    always @(*) begin
        case (nn_result)
            4'd0: seg7 = 7'b1000000;
            4'd1: seg7 = 7'b1111001;
            4'd2: seg7 = 7'b0100100;
            4'd3: seg7 = 7'b0110000;
            4'd4: seg7 = 7'b0011001;
            4'd5: seg7 = 7'b0010010;
            4'd6: seg7 = 7'b0000010;
            4'd7: seg7 = 7'b1111000;
            4'd8: seg7 = 7'b0000000;
            4'd9: seg7 = 7'b0010000;
            4'd10: seg7 = 7'b0111111; // Dash '-' to indicate ready/blank
            default: seg7 = 7'b1111111; // off
        endcase
    end
    assign HEX0 = seg7;

    // ---- LEDs ----
    assign LEDR[3:0] = nn_state;    // current NN state
    assign LEDR[4]   = nn_done;     // done indicator
    assign LEDR[5]   = run_nn;      // inference running
    assign LEDR[6]   = draw_mode;   // draw mode on
    assign LEDR[7]   = clear;       // clear active
    assign LEDR[9:8] = 2'b00;

endmodule
