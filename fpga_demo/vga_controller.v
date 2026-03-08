// VGA Controller - 640x480 @ 60Hz
// Pixel clock: 25MHz (from 50MHz divided by 2)
// H: 640 visible | 16 front | 96 sync | 48 back  = 800 total
// V: 480 visible | 10 front |  2 sync | 33 back  = 525 total

module vga_controller (
    input  wire        clk_25,     // 25 MHz pixel clock
    input  wire        resetn,
    output reg         hsync,
    output reg         vsync,
    output wire [9:0]  pixel_x,    // current visible pixel X (0-639)
    output wire [9:0]  pixel_y,    // current visible pixel Y (0-479)
    output wire        active      // high when in visible region
);

    // Horizontal timing
    localparam H_VISIBLE    = 640;
    localparam H_FRONT      = 16;
    localparam H_SYNC       = 96;
    localparam H_BACK       = 48;
    localparam H_TOTAL      = 800;

    // Vertical timing
    localparam V_VISIBLE    = 480;
    localparam V_FRONT      = 10;
    localparam V_SYNC       = 2;
    localparam V_BACK       = 33;
    localparam V_TOTAL      = 525;

    reg [9:0] h_count;
    reg [9:0] v_count;

    // Horizontal counter
    always @(posedge clk_25 or negedge resetn) begin
        if (!resetn)
            h_count <= 0;
        else if (h_count == H_TOTAL - 1)
            h_count <= 0;
        else
            h_count <= h_count + 1;
    end

    // Vertical counter
    always @(posedge clk_25 or negedge resetn) begin
        if (!resetn)
            v_count <= 0;
        else if (h_count == H_TOTAL - 1) begin
            if (v_count == V_TOTAL - 1)
                v_count <= 0;
            else
                v_count <= v_count + 1;
        end
    end

    // Sync signals (active low)
    always @(posedge clk_25) begin
        hsync <= ~(h_count >= (H_VISIBLE + H_FRONT) && h_count < (H_VISIBLE + H_FRONT + H_SYNC));
        vsync <= ~(v_count >= (V_VISIBLE + V_FRONT) && v_count < (V_VISIBLE + V_FRONT + V_SYNC));
    end

    assign active  = (h_count < H_VISIBLE) && (v_count < V_VISIBLE);
    assign pixel_x = h_count;
    assign pixel_y = v_count;

endmodule
