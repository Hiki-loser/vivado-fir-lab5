`timescale 1ns / 1ps

module fir_lab5_basys3 #(
    parameter SCAN_CYCLES = 160000
) (
    input  wire        clk_in,
    output reg  [10:0] seg_display,
    output wire        seg_dp,
    output wire  [2:0] current_state
);
    localparam GROUPS = 12;
    localparam SAMPLE_PERIOD = 20; // 160 MHz / 20 = 8 MHz group rate.

    wire clk_feedback, clk_feedback_buf, clk_unbuffered, clk, locked;
    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.0),
        .CLKFBOUT_MULT_F(8.0),
        .DIVCLK_DIVIDE(1),
        .CLKOUT0_DIVIDE_F(5.0)
    ) clock_manager (
        .CLKIN1(clk_in), .CLKFBIN(clk_feedback_buf), .CLKFBOUT(clk_feedback),
        .CLKOUT0(clk_unbuffered), .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0),
        .CLKFBOUTB(), .CLKOUT0B(), .CLKOUT1(), .CLKOUT1B(), .CLKOUT2(),
        .CLKOUT2B(), .CLKOUT3(), .CLKOUT3B(), .CLKOUT4(), .CLKOUT5(), .CLKOUT6()
    );
    BUFG feedback_buffer (.I(clk_feedback), .O(clk_feedback_buf));
    BUFG clock_buffer (.I(clk_unbuffered), .O(clk));

    (* ASYNC_REG = "TRUE" *) reg [3:0] lock_sync = 0;
    always @(posedge clk or negedge locked) begin
        if (!locked)
            lock_sync <= 0;
        else
            lock_sync <= {lock_sync[2:0], 1'b1};
    end
    wire rst = !lock_sync[3];

    reg [319:0] input_rom [0:GROUPS-1];
    reg [319:0] reference_rom [0:GROUPS-1];
    reg [255:0] coeff_rom [0:0];
    initial begin
        $readmemh("input_q313.mem", input_rom);
        $readmemh("expected_q88.mem", reference_rom);
        $readmemh("coeff_q016.mem", coeff_rom);
    end

    reg [3:0] input_index;
    reg [4:0] sample_timer;
    reg all_issued;
    reg [319:0] input_q;
    wire input_valid = !all_issued && sample_timer == 0;
    wire input_ready;
    wire [319:0] result;
    wire result_valid;
    fir_20x32 #(.SYMMETRIC(1)) filter (
        .clk(clk), .rst(rst), .input_valid(input_valid), .input_ready(input_ready),
        .input_data(input_q), .coeff(coeff_rom[0]),
        .output_valid(result_valid), .output_data(result)
    );

    always @(posedge clk) begin
        if (rst) begin
            input_index <= 0;
            sample_timer <= SAMPLE_PERIOD - 1;
            all_issued <= 0;
        end else if (!all_issued) begin
            if (sample_timer != 0) begin
                sample_timer <= sample_timer - 1'b1;
            end else if (input_ready) begin
                sample_timer <= SAMPLE_PERIOD - 1;
                if (input_index == GROUPS - 1)
                    all_issued <= 1;
                else
                    input_index <= input_index + 1'b1;
            end
        end
        if (!rst && !all_issued && sample_timer == 1)
            input_q <= input_rom[input_index];
    end

    reg [3:0] result_index, checked;
    reg [319:0] result_q, reference_q;
    reg result_pending, check_pending;
    reg [19:0] lane_mismatch;
    reg done, failed;

    // Read the matching ROM word, compare each lane, then reduce the mismatch flags.
    always @(posedge clk) begin
        if (rst) begin
            result_index <= 0;
            checked <= 0;
            result_pending <= 0;
            check_pending <= 0;
            done <= 0;
            failed <= 0;
        end else begin
            result_pending <= result_valid && result_index < GROUPS;
            check_pending <= result_pending;
            if (result_valid && result_index < GROUPS) begin
                result_index <= result_index + 1'b1;
                result_q <= result;
                reference_q <= reference_rom[result_index];
            end
            if (check_pending) begin
                checked <= checked + 1'b1;
                failed <= failed || (|lane_mismatch);
                if (checked == GROUPS - 1)
                    done <= 1;
            end
        end
    end

    genvar lane;
    generate
        for (lane = 0; lane < 20; lane = lane + 1) begin : check_lane
            always @(posedge clk) begin
                if (result_pending)
                    lane_mismatch[lane] <= result_q[lane*16 +: 16] != reference_q[lane*16 +: 16];
            end
        end
    endgenerate

    assign current_state = rst ? 3'b000 : !done ? 3'b100 : failed ? 3'b010 : 3'b001;
    assign seg_dp = 1'b1;

    reg [$clog2(SCAN_CYCLES)-1:0] scan_timer;
    reg [1:0] digit;
    always @(posedge clk) begin
        if (rst) begin
            scan_timer <= 0;
            digit <= 0;
            seg_display <= 11'h7ff;
        end else begin
            if (scan_timer == SCAN_CYCLES - 1) begin
                scan_timer <= 0;
                digit <= digit + 1'b1;
            end else begin
                scan_timer <= scan_timer + 1'b1;
            end
            seg_display[10:7] <= ~(4'b0001 << digit);
            if (!done) begin
                seg_display[6:0] <= 7'b1111110; // -
            end else if (failed) begin
                case (digit)
                    2'd3: seg_display[6:0] <= 7'b0110000; // E
                    2'd2, 2'd1: seg_display[6:0] <= 7'b1111010; // r
                    default: seg_display[6:0] <= 7'b1111111;
                endcase
            end else begin
                case (digit)
                    2'd3: seg_display[6:0] <= 7'b0011000; // P
                    2'd2: seg_display[6:0] <= 7'b0001000; // A
                    default: seg_display[6:0] <= 7'b0100100; // S
                endcase
            end
        end
    end
endmodule
