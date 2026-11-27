`timescale 1ns / 1ps

module tb_fir_lab5;
    reg clk_in = 0;
    always #5 clk_in = ~clk_in;
    wire [10:0] display_pass, display_fail;
    wire [2:0] state_pass, state_fail;
    wire dp_pass, dp_fail;
    wire symmetric_done, generic_done;

    fir_lab5_basys3 #(.SCAN_CYCLES(32)) board_pass (
        .clk_in(clk_in), .seg_display(display_pass), .seg_dp(dp_pass), .current_state(state_pass)
    );
    fir_lab5_basys3 #(.SCAN_CYCLES(32)) board_bad_last_word (
        .clk_in(clk_in), .seg_display(display_fail), .seg_dp(dp_fail), .current_state(state_fail)
    );
    fir_core_exercise #(.SYMMETRIC(1)) symmetric_core (.done(symmetric_done));
    fir_core_exercise #(.SYMMETRIC(0)) generic_core (.done(generic_done));

    reg [319:0] expected [0:11];
    initial begin
        $readmemh("expected_q88.mem", expected);
        #1;
        board_bad_last_word.reference_rom[11] = expected[11] ^ 320'h1;
    end

    integer course_groups = 0;
    integer accepts = 0;
    time last_accept;
    always @(posedge board_pass.clk) begin
        if (!board_pass.rst && board_pass.input_valid && board_pass.input_ready) begin
            if (accepts > 0 && $time - last_accept != 125)
                $fatal(1, "Board group rate differs from 8 MHz");
            accepts = accepts + 1;
            last_accept = $time;
        end
        if (!board_pass.rst && board_pass.result_valid) begin
            if (course_groups >= 12 || board_pass.result !== expected[course_groups])
                $fatal(1, "Course vector mismatch at group %0d", course_groups);
            course_groups = course_groups + 1;
        end
    end

    reg [3:0] pass_digits = 0, fail_digits = 0;
    always @(negedge board_pass.clk) begin
        if (state_pass == 3'b001) begin
            case (display_pass)
                11'b0111_0011000: pass_digits[3] = 1;
                11'b1011_0001000: pass_digits[2] = 1;
                11'b1101_0100100: pass_digits[1] = 1;
                11'b1110_0100100: pass_digits[0] = 1;
                default: if (&pass_digits) $fatal(1, "Invalid PASS display");
            endcase
        end
        if (state_fail == 3'b010) begin
            case (display_fail)
                11'b0111_0110000: fail_digits[3] = 1;
                11'b1011_1111010: fail_digits[2] = 1;
                11'b1101_1111010: fail_digits[1] = 1;
                11'b1110_1111111: fail_digits[0] = 1;
                default: if (&fail_digits) $fatal(1, "Invalid Err display");
            endcase
        end
    end

    initial begin
        wait (symmetric_done && generic_done && (&pass_digits) && (&fail_digits));
        if (course_groups != 12 || accepts != 12 || board_pass.checked != 12 ||
            board_bad_last_word.checked != 12 || dp_pass !== 1'b1 || dp_fail !== 1'b1)
            $fatal(1, "Board group count mismatch");
        $display("LAB5_XSIM_PASSED course_groups=%0d course_samples=%0d pass_digits=%h fail_digits=%h",
                 course_groups, course_groups*20, pass_digits, fail_digits);
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Experiment 5 simulation timed out");
    end
endmodule

module fir_core_exercise #(parameter SYMMETRIC = 0) (output reg done = 0);
    localparam ISSUE_CYCLES = SYMMETRIC ? 8 : 16;
    reg clk = 0;
    always #3.125 clk = ~clk;
    reg rst = 1;
    reg input_valid = 0;
    reg [319:0] input_data = 0;
    reg [511:0] coeff = 0;
    wire input_ready, output_valid;
    wire [319:0] output_data;
    fir_20x32 #(.SYMMETRIC(SYMMETRIC)) dut (
        .coeff(coeff[(SYMMETRIC ? 256 : 512)-1:0]), .*
    );

    integer cycle = 0;
    integer inputs = 0, outputs = 0, flushed = 0, consecutive = 0;
    integer previous_accept = -100;
    integer source_history [0:30];
    integer source [0:50];
    logic [319:0] expected_queue [0:127];
    integer deadline_queue [0:127];
    integer head = 0, tail = 0;
    longint signed sum;
    logic expected_valid;
    always @(posedge clk) begin
        cycle = cycle + 1;
        if (rst) begin
            foreach (source_history[i]) source_history[i] = 0;
            flushed = flushed + tail - head;
            head = 0;
            tail = 0;
            previous_accept = -100;
            #1;
            if (output_valid !== 1'b0)
                $fatal(1, "Output valid during reset, symmetric=%0d", SYMMETRIC);
        end else begin
            if (input_valid && input_ready) begin
                inputs = inputs + 1;
                if (cycle - previous_accept == ISSUE_CYCLES)
                    consecutive = consecutive + 1;
                previous_accept = cycle;
                foreach (source_history[i])
                    source[i] = source_history[i];
                for (int i = 0; i < 20; i++)
                    source[31+i] = $signed(input_data[16*i +: 16]);
                for (int i = 0; i < 20; i++) begin
                    sum = 0;
                    for (int tap = 0; tap < 32; tap++)
                        sum += source[31+i-tap] * $signed(coeff[16*tap +: 16]);
                    expected_queue[tail][16*i +: 16] = (sum + 64'sd1048576) >>> 21;
                end
                deadline_queue[tail] = cycle + ISSUE_CYCLES - 1 + 5;
                tail = tail + 1;
                foreach (source_history[i])
                    source_history[i] = source[i+20];
            end
            expected_valid = head < tail && cycle == deadline_queue[head];
            #1;
            if (output_valid !== expected_valid)
                $fatal(1, "Valid timing mismatch, symmetric=%0d, cycle=%0d", SYMMETRIC, cycle);
            if (expected_valid) begin
                if (output_data !== expected_queue[head])
                    $fatal(1, "Convolution mismatch, symmetric=%0d, cycle=%0d, got=%h expected=%h",
                           SYMMETRIC, cycle, output_data, expected_queue[head]);
                head = head + 1;
                outputs = outputs + 1;
            end
        end
    end

    reg [31:0] rng = SYMMETRIC ? 32'h9137a57f : 32'h44a83c65;
    function automatic logic [15:0] next_sample();
        rng ^= rng << 13;
        rng ^= rng >> 17;
        rng ^= rng << 5;
        return rng[15:0];
    endfunction

    task automatic send_group(input integer pattern);
        @(negedge clk);
        for (int i = 0; i < 20; i++)
            case (pattern)
                0: input_data[16*i +: 16] = 16'h0000;
                1, 2: input_data[16*i +: 16] = 16'h8000;
                3: input_data[16*i +: 16] = i[0] ? 16'h8000 : 16'h7fff;
                4: input_data[16*i +: 16] = i[0] ? 16'hffc0 : 16'h0040;
                default: input_data[16*i +: 16] = next_sample();
            endcase
        for (int i = 0; i < (SYMMETRIC ? 16 : 32); i++) begin
            case (pattern)
                1, 2, 3: coeff[16*i +: 16] = 16'h8000;
                4: coeff[16*i +: 16] = (i == 0) ? 16'h4000 : 16'h0000;
                default: coeff[16*i +: 16] = next_sample();
            endcase
            if (SYMMETRIC)
                coeff[16*(31-i) +: 16] = coeff[16*i +: 16];
        end
        input_valid = 1;
        do @(posedge clk); while (!input_ready);
    endtask

    initial begin
        repeat (4) @(negedge clk);
        rst = 0;
        for (int pattern = 0; pattern < 43; pattern++)
            send_group(pattern);
        // Abort a group in flight, then verify that history restarts at zero.
        @(negedge clk);
        input_valid = 0;
        repeat (ISSUE_CYCLES + 1) @(negedge clk);
        rst = 1;
        repeat (4) @(negedge clk);
        rst = 0;
        for (int pattern = 0; pattern < 19; pattern++) begin
            send_group(pattern);
            if (pattern % 3 == 0) begin
                @(negedge clk);
                input_valid = 0;
                repeat (ISSUE_CYCLES + 3) @(negedge clk);
            end
        end
        @(negedge clk);
        input_valid = 0;
        repeat (ISSUE_CYCLES + 10) @(negedge clk);
        if (inputs != 62 || outputs != 61 || flushed != 1 || consecutive < 40 || head != tail)
            $fatal(1, "Core coverage mismatch, symmetric=%0d in=%0d out=%0d flushed=%0d consecutive=%0d",
                   SYMMETRIC, inputs, outputs, flushed, consecutive);
        $display("LAB5_CORE_PASSED symmetric=%0d groups=%0d samples=%0d flushed=%0d consecutive=%0d",
                 SYMMETRIC, outputs, outputs*20, flushed, consecutive);
        done = 1;
    end
endmodule
