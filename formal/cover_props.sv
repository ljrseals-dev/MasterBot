// Every decision must be reachable
c_refuse: cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd0);
c_answer: cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd1);
c_hedge:  cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd2);
c_ask:    cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd3);
c_synth:  cover property (@(posedge clk) disable iff (!rst_n) decision == 3'd4);

// Budget consumption reachable
c_budget_used: cover property (@(posedge clk) disable iff (!rst_n)
                               u_budget.used_session == 8'd3);
// Trace emission reachable
c_trace_fired: cover property (@(posedge clk) disable iff (!rst_n) trace_start);
// Synthesis gate blocked path reachable (write effect + missing tool)
c_synth_blocked: cover property (@(posedge clk) disable iff (!rst_n)
                                 u_core.lat_tmiss && !u_core.lat_tro && !u_core.synth_used);
