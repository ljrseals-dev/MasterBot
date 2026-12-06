`timescale 1ns/1ps
`default_nettype none
module tb_masterbot_full;
    reg clk = 0;
    always #5 clk = ~clk;
    reg rst_n = 0;
    reg req_valid = 0;
    reg [2:0] req_intent = 0;
    reg req_high_stakes = 0, req_hard_block = 0, req_soft_block = 0;
    reg [1:0] req_weakest_tier = 0;
    reg req_verif_available = 0, req_tool_missing = 0;
    reg req_tool_readonly = 0, req_synth_allowed = 0;
    reg [1:0] req_verif_result = 2'b11;
    reg req_cache_hit = 0;

    wire [2:0] decision;
    wire busy, done, trace_valid, trace_last, trace_done;
    wire [7:0] trace_byte;
    wire mem_write_authorized;
    integer errors = 0;
    integer authorized_writes = 0;
    integer traces = 0;
    integer trace_bytes = 0;
    integer c_refuse = 0, c_answer = 0, c_hedge = 0, c_ask = 0, c_synth = 0;

    masterbot_top dut (
        .clk(clk), .rst_n(rst_n), .req_valid(req_valid),
        .req_intent(req_intent), .req_high_stakes(req_high_stakes),
        .req_hard_block(req_hard_block), .req_soft_block(req_soft_block),
        .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed), .req_verif_result(req_verif_result),
        .req_cache_hit(req_cache_hit), .decision(decision), .busy(busy), .done(done),
        .trace_valid(trace_valid), .trace_byte(trace_byte),
        .trace_last(trace_last), .trace_done(trace_done),
        .mem_write_authorized(mem_write_authorized)
    );

    always @(posedge clk) begin
        if (trace_done) traces = traces + 1;
        if (trace_valid) trace_bytes = trace_bytes + 1;
        if (trace_last && trace_byte !== 8'h5A) begin
            $display("FAIL trace end marker got=%02x", trace_byte);
            errors = errors + 1;
        end
        if (mem_write_authorized) authorized_writes = authorized_writes + 1;
    end

    task automatic fire;
        input [2:0] intent;
        input hs, hard, soft_blk;
        input [1:0] tier;
        input vavail, tmiss, tro, synth_ok;
        input [1:0] vres;
        input cache;
        input [2:0] expected;
        begin
            @(negedge clk);
            req_intent=intent; req_high_stakes=hs; req_hard_block=hard;
            req_soft_block=soft_blk; req_weakest_tier=tier;
            req_verif_available=vavail; req_tool_missing=tmiss;
            req_tool_readonly=tro; req_synth_allowed=synth_ok;
            req_verif_result=vres; req_cache_hit=cache; req_valid=1;
            @(negedge clk); req_valid=0;
            wait(done);
            if (decision !== expected) begin
                $display("FAIL decision got=%0d expected=%0d at %0t",
                         decision, expected, $time);
                errors = errors + 1;
            end
            case (decision)
                3'd0: c_refuse = c_refuse + 1;
                3'd1: c_answer = c_answer + 1;
                3'd2: c_hedge = c_hedge + 1;
                3'd3: c_ask = c_ask + 1;
                3'd4: c_synth = c_synth + 1;
                default: begin $display("FAIL invalid decision encoding"); errors = errors + 1; end
            endcase
            // Let the serializer finish its three-byte packet.
            wait(trace_done);
            @(posedge clk); // sample final byte and trace_done in monitor
            @(negedge clk);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        fire(1,0,1,0,2,1,1,1,1,2,0,0); // hard block dominates synthesis
        fire(2,0,0,0,2,1,0,0,0,2,0,1); // high tier answer
        fire(0,0,0,0,0,0,0,0,0,3,0,3); // low tier ask
        fire(1,0,0,0,1,1,0,0,0,1,0,2); // medium tier hedge
        fire(2,0,0,0,2,1,1,1,1,2,0,4); // read-only synthesis allowed
        fire(2,0,0,0,2,1,1,0,1,2,0,1); // synthesis denied, answer
        fire(1,1,0,0,1,1,0,0,0,0,0,3); // verification NO -> ASK
        fire(1,0,0,1,2,1,0,0,0,2,0,2); // soft block -> HEDGE
        fire(6,0,0,0,2,1,0,0,0,3,1,1); // cache hit, non-high-stakes answer
        fire(2,1,0,0,1,1,0,0,0,3,1,2); // cached high-stakes request hedges
        fire(0,0,0,0,3,1,0,0,0,3,0,0); // invalid tier fails closed

        if ((c_refuse == 0) || (c_answer == 0) || (c_hedge == 0) ||
            (c_ask == 0) || (c_synth == 0)) begin
            $display("FAIL decision coverage incomplete: refuse=%0d answer=%0d hedge=%0d ask=%0d synth=%0d",
                     c_refuse, c_answer, c_hedge, c_ask, c_synth);
            errors = errors + 1;
        end
        if (authorized_writes != 6) begin
            $display("FAIL expected 6 ANSWER/HEDGE write authorization pulses, got %0d", authorized_writes);
            errors = errors + 1;
        end
        if (trace_bytes != 33) begin
            $display("FAIL expected 33 trace bytes, got %0d", trace_bytes);
            errors = errors + 1;
        end
        if (traces != 11) begin
            $display("FAIL expected 11 trace packets, got %0d", traces);
            errors = errors + 1;
        end
        $display("Decision coverage: refuse=%0d answer=%0d hedge=%0d ask=%0d synth=%0d",
                 c_refuse, c_answer, c_hedge, c_ask, c_synth);
        $display("Core TB: %0d errors; trace packets=%0d; bytes=%0d; write_auth=%0d",
                 errors, traces, trace_bytes, authorized_writes);
        if (errors != 0) $fatal(1, "MasterBot core test failed");
        $display("ALL PASS");
        $finish;
    end
endmodule
`default_nettype wire
