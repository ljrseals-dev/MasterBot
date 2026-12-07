`default_nettype none
// 3-byte streaming trace protocol stub.
// Real implementation packs intent / high_stakes / evidence / verification /
// synth / safety / memory_write into a compact byte stream.
module trace_serializer (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        trace_start,
    input  wire [2:0]  intent,
    input  wire        high_stakes,
    input  wire [1:0]  evidence_weakest,
    input  wire [2:0]  verification,
    input  wire        synth,
    input  wire [2:0]  safety,
    input  wire        memory_write,
    output reg         trace_valid,
    output reg  [7:0]  trace_byte,
    output reg         trace_last,
    output reg         trace_done
);
    reg [1:0] phase;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            phase <= 0; trace_valid <= 0; trace_byte <= 0;
            trace_last <= 0; trace_done <= 0;
        end else begin
            trace_valid <= 0; trace_last <= 0; trace_done <= 0;
            if (trace_start) begin
                phase <= 1;
                // byte 0: intent + high_stakes + evidence
                trace_byte  <= {intent, high_stakes, evidence_weakest, 2'b00};
                trace_valid <= 1;
            end else if (phase == 1) begin
                phase <= 2;
                // byte 1: verification + synth + safety
                trace_byte  <= {verification, synth, safety};
                trace_valid <= 1;
            end else if (phase == 2) begin
                phase <= 0;
                // byte 2: memory_write flag + padding
                trace_byte  <= {memory_write, 7'b0};
                trace_valid <= 1;
                trace_last  <= 1;
                trace_done  <= 1;
            end
        end
    end
endmodule
`default_nettype wire
