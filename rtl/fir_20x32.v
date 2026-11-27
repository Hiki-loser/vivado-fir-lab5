`timescale 1ns / 1ps

module fir_20x32 #(
    parameter SYMMETRIC = 0
) (
    input  wire         clk,
    input  wire         rst,
    input  wire         input_valid,
    output wire         input_ready,
    input  wire [319:0] input_data,
    // coeff[16*k +: 16] is h[k]. Symmetric mode takes h[0] through h[15].
    input  wire [(SYMMETRIC ? 256 : 512)-1:0] coeff,
    output wire         output_valid,
    output wire [319:0] output_data
);
    localparam GROUPS = SYMMETRIC ? 8 : 16;
    localparam COEFF_BITS = GROUPS * 32;

    reg [495:0] history;
    wire [815:0] window = {input_data, history};
    reg [815:0] newest;
    reg [COEFF_BITS-1:0] coeff_shift;
    reg [3:0] remaining;
    wire accept = input_valid && input_ready;
    wire advance = remaining != 0;
    assign input_ready = !rst && !advance;

    // Shared tags travel through the same six stages as all twenty lanes.
    reg [5:0] valid_pipe;
    reg [4:0] first_pipe;
    reg [5:0] last_pipe;
    always @(posedge clk) begin
        if (rst) begin
            history <= 0;
            remaining <= 0;
            valid_pipe <= 0;
            first_pipe <= 0;
            last_pipe <= 0;
        end else begin
            valid_pipe <= {valid_pipe[4:0], accept || advance};
            first_pipe <= {first_pipe[3:0], accept};
            last_pipe <= {last_pipe[4:0], remaining == 1};
            if (accept) begin
                history <= window[815:320];
                remaining <= GROUPS - 1;
            end else if (advance) begin
                remaining <= remaining - 1'b1;
            end
        end
    end

    // Stage 1: forward each group by two taps using short, fixed shifts.
    // Newest/right shifts toward older samples; oldest/left does the reverse.
    always @(posedge clk) begin
        if (accept) begin
            newest <= window;
            coeff_shift <= coeff;
        end else if (advance) begin
            newest <= newest << 32;
            coeff_shift <= coeff_shift >> 32;
        end
    end

    wire [559:0] oldest;
    generate
        if (SYMMETRIC) begin : symmetric_window
            reg [559:0] samples;
            always @(posedge clk) begin
                if (accept)
                    samples <= window[559:0];
                else if (advance)
                    samples <= samples >> 32;
            end
            assign oldest = samples;
        end else begin : generic_window
            assign oldest = 0;
        end
    endgenerate

    genvar lane;
    generate
        for (lane = 0; lane < 20; lane = lane + 1) begin : lanes
            fir_20x32_lane filter_lane (
                .clk(clk),
                .valid(valid_pipe[4:0]),
                .first(first_pipe[4]),
                .new0(newest[(31+lane)*16 +: 16]),
                .new1(newest[(30+lane)*16 +: 16]),
                .old0(oldest[lane*16 +: 16]),
                .old1(oldest[(lane+1)*16 +: 16]),
                .h0(coeff_shift[15:0]),
                .h1(coeff_shift[31:16]),
                .result(output_data[lane*16 +: 16])
            );
        end
    endgenerate
    assign output_valid = valid_pipe[5] && last_pipe[5];
endmodule

module fir_20x32_lane (
    input  wire               clk,
    input  wire [4:0]         valid,
    input  wire               first,
    input  wire signed [15:0] new0, new1, old0, old1,
    input  wire signed [15:0] h0, h1,
    output wire        [15:0] result
);
    localparam signed [36:0] ROUND_BIAS = 37'sd1048576;
    reg signed [16:0] pair0, pair1;
    reg signed [15:0] coeff0, coeff1;
    (* use_dsp = "yes" *) reg signed [32:0] product0, product1;
    reg signed [32:0] product0_q, product1_q;
    reg signed [33:0] partial;
    reg signed [36:0] accumulator;
    wire signed [36:0] addend = first ? ROUND_BIAS : accumulator;

    always @(posedge clk) begin
        // Stage 2: 17-bit pre-add retains the sign and carry of both samples.
        if (valid[0]) begin
            pair0 <= new0 + old0;
            pair1 <= new1 + old1;
            coeff0 <= h0;
            coeff1 <= h1;
        end
        // Stages 3 and 4: signed multiply and DSP output register.
        if (valid[1]) begin
            product0 <= pair0 * coeff0;
            product1 <= pair1 * coeff1;
        end
        if (valid[2]) begin
            product0_q <= product0;
            product1_q <= product1;
        end
        // Stages 5 and 6: two products per group, accumulated at full precision.
        if (valid[3])
            partial <= product0_q + product1_q;
        if (valid[4])
            accumulator <= addend + partial;
    end

    // Q3.13 × Q0.16 has 29 fractional bits. Q8.8 drops 21 bits.
    // Adding half an LSB once gives nearest rounding with ties toward +infinity.
    assign result = accumulator[36:21];
endmodule
