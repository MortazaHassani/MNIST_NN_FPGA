// Drawing Controller
// Controls the 28x28 pixel grid via push buttons
//
// KEY[3] = Move cursor UP    (active low)
// KEY[2] = Move cursor DOWN  (active low)
// KEY[1] = Move cursor LEFT  (active low)
// KEY[0] = Toggle pixel at cursor / start inference (held)
// SW[9]  = Clear entire grid
// SW[1]  = Draw mode: when high, moving the cursor draws pixels

module drawing_controller (
    input  wire        clk,
    input  wire        resetn,
    input  wire [3:0]  KEY,        // Active low push buttons
    input  wire        clear,      // SW[9]: clears entire grid
    input  wire        draw_mode,  // SW[1]: auto-draw while moving

    // Write port to image memory
    output reg         write_en,
    output reg  [15:0] write_addr,
    output reg  [31:0] write_data,

    // Cursor position for VGA display
    output reg  [4:0]  cursor_col, // 0-27
    output reg  [4:0]  cursor_row, // 0-27

    // Read back pixel value (to toggle)
    input  wire [31:0] pixel_value,
    output wire [15:0] read_addr
);

    // ---- Button debounce (sample every ~10ms at 50MHz = 500000 cycles) ----
    localparam DEBOUNCE_MAX = 500_000;

    reg [19:0] db_cnt [0:3];
    reg [3:0]  key_stable;
    reg [3:0]  key_prev;
    reg [3:0]  key_pulse;   // single-cycle pulse on press

    integer i;
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            key_stable <= 4'b1111;
            key_prev   <= 4'b1111;
            key_pulse  <= 4'b0000;
            for (i = 0; i < 4; i = i+1)
                db_cnt[i] <= 0;
        end else begin
            key_pulse <= 4'b0000;
            for (i = 0; i < 4; i = i+1) begin
                if (KEY[i] == key_stable[i]) begin
                    db_cnt[i] <= 0;
                end else begin
                    if (db_cnt[i] == DEBOUNCE_MAX - 1) begin
                        key_stable[i] <= KEY[i];
                        db_cnt[i]     <= 0;
                        // Pulse on falling edge (button pressed = KEY goes low)
                        if (KEY[i] == 1'b0)
                            key_pulse[i] <= 1'b1;
                    end else begin
                        db_cnt[i] <= db_cnt[i] + 1;
                    end
                end
            end
        end
    end

    // ---- Clear state machine ----
    // When SW[9] is asserted, sequentially zero all 784 addresses
    reg        clearing;
    reg [9:0]  clear_idx;

    // ---- Main cursor & draw logic ----
    assign read_addr = cursor_row * 28 + cursor_col;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            cursor_col <= 5'd0;
            cursor_row <= 5'd0;
            write_en   <= 1'b0;
            write_addr <= 16'd0;
            write_data <= 32'd0;
            clearing   <= 1'b0;
            clear_idx  <= 10'd0;
        end else begin
            write_en <= 1'b0; // default off

            // ---- Clear takes priority ----
            if (clear && !clearing) begin
                clearing  <= 1'b1;
                clear_idx <= 10'd0;
            end

            if (clearing) begin
                write_en   <= 1'b1;
                write_addr <= clear_idx;
                write_data <= 32'd0;
                if (clear_idx == 10'd783) begin
                    clearing <= 1'b0;
                end else begin
                    clear_idx <= clear_idx + 1;
                end
            end else begin
                // ---- Cursor movement ----
                if (key_pulse[3] && cursor_row > 0)        // UP
                    cursor_row <= cursor_row - 1;
                if (key_pulse[2] && cursor_row < 27)       // DOWN
                    cursor_row <= cursor_row + 1;
                if (key_pulse[1] && cursor_col > 0)        // LEFT
                    cursor_col <= cursor_col - 1;
                if (key_pulse[0] && cursor_col < 27)       // RIGHT
                    cursor_col <= cursor_col + 1;

                // ---- Draw mode & Toggle logic ----
                if (draw_mode && (key_pulse != 4'b0)) begin
                    // Auto-draw while moving
                    write_en   <= 1'b1;
                    write_addr <= cursor_row * 28 + cursor_col;
                    write_data <= 32'd1;
                end
            end
        end
    end

endmodule
