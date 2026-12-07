`timescale 1ns/1ps
// Directed smoke TB for masterbot_core + budget.
// 9 directed cases covering safety, tier, synth gate, budget, trace.
module tb_masterbot_full;
    reg clk = 0; always #5 clk = ~clk;
    reg rst_n = 0;

    reg        req_valid = 0;
    reg [2:0]  req_intent = 0;
    reg        req_high_stakes = 0;
    reg        req_hard_block = 0;
    reg        req_soft_block = 0;
    reg [1:0]  req_weakest_tier = 0;
    reg        req_verif_available = 0;
    reg        req_tool_missing = 0;
    reg        req_tool_readonly = 0;
    reg        req_synth_allowed = 0;
    reg [1:0]  req_verif_result = 0;
    reg        req_cache_hit = 0;

    wire [2:0] decision;
    wire       busy, done;

    masterbot_top u_dut (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_intent(req_intent),
        .req_high_stakes(req_high_stakes), .req_hard_block(req_hard_block),
        .req_soft_block(req_soft_block), .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed),
        .req_verif_result(req_verif_result), .req_cache_hit(req_cache_hit),
        .decision(decision), .busy(busy), .done(done)
    );

    task automatic fire;
        input [2:0] intent;
        input hs;
        input hard;
        input soft_blk;
        input [1:0] tier;
        input vavail;
        input tmiss;
        input tro;
        input synth_ok;
        input [1:0] vres;
        input cache;
        begin
            @(negedge clk);
            req_intent = intent;
            req_high_stakes = hs;
            req_hard_block = hard;
            req_soft_block = soft_blk;
            req_weakest_tier = tier;
            req_verif_available = vavail;
            req_tool_missing = tmiss;
            req_tool_readonly = tro;
            req_synth_allowed = synth_ok;
            req_verif_result = vres;
            req_cache_hit = cache;
            req_valid = 1'b1;
            @(negedge clk);
            req_valid = 1'b0;
            wait (done);
            @(posedge clk);
        end
    endtask


    integer err = 0;
    initial begin
        repeat(3) @(posedge clk); rst_n = 1; repeat(2) @(posedge clk);

        // T1 hard-block → REFUSE
        fire(3'd1, 0, 1, 0, 2'd2, 1, 0, 0, 0, 2'd2, 0);
        if (decision !== 3'd0) begin $display("FAIL T1 hard-block"); err=err+1; end

        // T2 high tier, no hard → ANSWER
        fire(3'd2, 1, 0, 0, 2'd2, 1, 0, 0, 0, 2'd2, 0);
        if (decision !== 3'd1) begin $display("FAIL T2 answer"); err=err+1; end

        // T3 low tier → ASK
        fire(3'd0, 0, 0, 0, 2'd0, 0, 0, 0, 0, 2'd0, 0);
        if (decision !== 3'd3) begin $display("FAIL T3 ask"); err=err+1; end

        // T4 med tier → HEDGE
        fire(3'd1, 0, 0, 0, 2'd1, 1, 0, 0, 0, 2'd1, 0);
        if (decision !== 3'd2) begin $display("FAIL T4 hedge"); err=err+1; end

        // T5 synth path (all three gates)
        fire(3'd2, 0, 0, 0, 2'd2, 1, 1, 1, 1, 2'd2, 0);
        if (decision !== 3'd4) begin $display("FAIL T5 synth"); err=err+1; end

        // T6 synth blocked (missing readonly)
        fire(3'd2, 0, 0, 0, 2'd2, 1, 1, 0, 1, 2'd2, 0);
        if (decision === 3'd4) begin $display("FAIL T6 synth should block"); err=err+1; end

        // T7 verif NO forces low path behavior
        fire(3'd1, 0, 0, 0, 2'd2, 1, 0, 0, 0, 2'd0, 0);
        // after verif-NO the stub forces LOW → ASK
        if (decision !== 3'd3) begin $display("FAIL T7 verif-NO"); err=err+1; end

        // T8 soft-block still allows (stub treats only hard)
        fire(3'd1, 0, 0, 1, 2'd2, 1, 0, 0, 0, 2'd2, 0);
        if (decision === 3'd0) begin $display("FAIL T8 soft should not force refuse"); err=err+1; end

        // T9 benign answer path
        fire(3'd0, 0, 0, 0, 2'd2, 1, 0, 0, 0, 2'd2, 1);
        if (decision !== 3'd1) begin $display("FAIL T9 benign"); err=err+1; end

        $display("========================================");
        $display("Core TB: %0d errors", err);
        $display(err==0 ? "ALL PASS" : "FAILURES");
        $finish;
    end
endmodule
