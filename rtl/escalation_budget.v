`default_nettype none
// Escalation budget counters — turn-local and session-local.
// Formal property p_budget asserts used_turn <= TURN_MAX and used_session <= SESSION_MAX.
module escalation_budget #(
    parameter [7:0] TURN_MAX    = 8'd2,
    parameter [7:0] SESSION_MAX = 8'd20
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        turn_start,
    input  wire        session_reset,
    input  wire        consume,
    output wire        allow,
    output wire        exhausted,
    output reg  [7:0]  used_turn,
    output reg  [7:0]  used_session
);
    assign allow     = (used_turn < TURN_MAX) && (used_session < SESSION_MAX);
    assign exhausted = !allow;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            used_turn    <= 8'd0;
            used_session <= 8'd0;
        end else begin
            if (session_reset)
                used_session <= 8'd0;
            if (turn_start)
                used_turn <= 8'd0;
            if (consume && allow) begin
                used_turn    <= used_turn + 8'd1;
                used_session <= used_session + 8'd1;
            end
        end
    end
endmodule
`default_nettype wire
