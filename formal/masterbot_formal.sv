`default_nettype none
module masterbot_formal(input wire clk);
    reg [2:0] reset_count = 0;
    always @(posedge clk)
        if (reset_count != 3'd7)
            reset_count <= reset_count + 1'b1;
    wire rst_n = (reset_count >= 3'd2);

    (* anyseq *) reg req_valid;
    (* anyseq *) reg [2:0] req_intent;
    (* anyseq *) reg req_high_stakes;
    (* anyseq *) reg req_hard_block;
    (* anyseq *) reg req_soft_block;
    (* anyseq *) reg [1:0] req_weakest_tier;
    (* anyseq *) reg req_verif_available;
    (* anyseq *) reg req_tool_missing;
    (* anyseq *) reg req_tool_readonly;
    (* anyseq *) reg req_synth_allowed;
    (* anyseq *) reg [1:0] req_verif_result;
    (* anyseq *) reg req_cache_hit;

    wire [2:0] decision;
    wire busy, done, trace_valid, trace_last, trace_done;
    wire [7:0] trace_byte;
    wire mem_write_authorized;
    wire [7:0] budget_used_turn, budget_used_session;

    masterbot_top dut (
        .clk(clk), .rst_n(rst_n),
        .req_valid(req_valid), .req_intent(req_intent),
        .req_high_stakes(req_high_stakes), .req_hard_block(req_hard_block),
        .req_soft_block(req_soft_block), .req_weakest_tier(req_weakest_tier),
        .req_verif_available(req_verif_available),
        .req_tool_missing(req_tool_missing), .req_tool_readonly(req_tool_readonly),
        .req_synth_allowed(req_synth_allowed), .req_verif_result(req_verif_result),
        .req_cache_hit(req_cache_hit), .decision(decision), .busy(busy),
        .done(done), .trace_valid(trace_valid), .trace_byte(trace_byte),
        .trace_last(trace_last), .trace_done(trace_done),
        .mem_write_authorized(mem_write_authorized),
        .budget_used_turn(budget_used_turn),
        .budget_used_session(budget_used_session)
    );

    // Track each accepted request and require bounded completion.
    reg pending = 0;
    reg [3:0] age = 0;
    always @(posedge clk) begin
        if (!rst_n) begin
            pending <= 0;
            age <= 0;
        end else begin
            if (!pending && req_valid && !busy) begin
                pending <= 1;
                age <= 0;
            end else if (pending) begin
                if (done) begin
                    pending <= 0;
                    age <= 0;
                end else begin
                    age <= age + 1'b1;
                    assert(age < 4'd10);
                end
            end
        end
    end

    always @(posedge clk) begin
        if (rst_n) begin
            // P0 policy invariants.
            if (dut.u_core.state == 4'd6 && dut.u_core.lat_hard)
                assert(decision == 3'd0);
            if (dut.u_core.state == 4'd6 && dut.u_core.lat_invalid)
                assert(decision == 3'd0);
            if (dut.u_core.state == 4'd4 &&
                dut.u_core.verif_trace == 3'd2)
                assert(dut.u_core.eff_tier == 2'd0);
            if (dut.u_core.synth_used)
                assert(dut.u_core.lat_tmiss &&
                       dut.u_core.lat_tro &&
                       dut.u_core.lat_synth_ok);

            // Budget, write authorization, and trace invariants.
            assert(budget_used_turn <= 8'd2);
            assert(budget_used_session <= 8'd20);
            if (mem_write_authorized)
                assert(decision == 3'd1 || decision == 3'd2);
            if (trace_last)
                assert(trace_valid && trace_byte == 8'h5A);
            if (trace_done)
                assert(trace_valid && trace_last && trace_byte == 8'h5A);

            // Reachability / non-vacuity covers.
            cover(done && decision == 3'd0);
            cover(done && decision == 3'd1);
            cover(done && decision == 3'd2);
            cover(done && decision == 3'd3);
            cover(done && decision == 3'd4);
            cover(trace_done);
            cover(budget_used_session >= 8'd3);
            cover(mem_write_authorized);
        end
    end
endmodule
`default_nettype wire
