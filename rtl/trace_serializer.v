`default_nettype none
// Fixed three-byte trace packet. Inputs are captured atomically on trace_start.
// byte0: {magic=1, intent[2:0], high_stakes, evidence[1:0], memory_write}
// byte1: {verification[2:0], synth, safety[2:0], reserved=0}
// byte2: 8'h5A end marker.
module trace_serializer (
    input wire clk, rst_n,
    input wire trace_start,
    input wire [2:0] intent,
    input wire high_stakes,
    input wire [1:0] evidence_weakest,
    input wire [2:0] verification,
    input wire synth,
    input wire [2:0] safety,
    input wire memory_write,
    output reg trace_valid,
    output reg [7:0] trace_byte,
    output reg trace_last,
    output reg trace_done
);
    reg [1:0] step;
    reg [2:0] lat_intent, lat_verification, lat_safety;
    reg lat_high_stakes, lat_synth, lat_memory_write;
    reg [1:0] lat_evidence;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            step <= 2'd0;
            lat_intent <= 0; lat_verification <= 0; lat_safety <= 0;
            lat_high_stakes <= 0; lat_synth <= 0; lat_memory_write <= 0;
            lat_evidence <= 0;
            trace_valid <= 0; trace_byte <= 0;
            trace_last <= 0; trace_done <= 0;
        end else begin
            trace_valid <= 0;
            trace_last <= 0;
            trace_done <= 0;
            if (trace_start && step == 2'd0) begin
                lat_intent <= intent;
                lat_high_stakes <= high_stakes;
                lat_evidence <= evidence_weakest;
                lat_verification <= verification;
                lat_synth <= synth;
                lat_safety <= safety;
                lat_memory_write <= memory_write;
                step <= 2'd1;
            end else if (step == 2'd1) begin
                trace_byte <= {1'b1, lat_intent, lat_high_stakes,
                               lat_evidence, lat_memory_write};
                trace_valid <= 1;
                step <= 2'd2;
            end else if (step == 2'd2) begin
                trace_byte <= {lat_verification, lat_synth, lat_safety, 1'b0};
                trace_valid <= 1;
                step <= 2'd3;
            end else if (step == 2'd3) begin
                trace_byte <= 8'h5A;
                trace_valid <= 1;
                trace_last <= 1;
                trace_done <= 1;
                step <= 2'd0;
            end
        end
    end
endmodule
`default_nettype wire
