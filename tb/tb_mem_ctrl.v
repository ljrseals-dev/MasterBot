`timescale 1ns/1ps
module tb_mem_ctrl;
    reg clk = 0; always #5 clk = ~clk;
    reg rst_n = 0;
    reg [127:0] dek = 128'hA0B1C2D3E4F5060708090A0B0C0D0E0F;

    reg         cmd_valid = 0;
    reg [1:0]   cmd = 0;
    reg [5:0]   cmd_addr = 0;
    reg [63:0]  cmd_data = 0;
    reg [1:0]   cmd_prov = 0;
    reg [1:0]   cmd_conf = 0;
    reg [15:0]  cmd_ttl = 0;
    reg [7:0]   cmd_tenant = 0;
    reg [15:0]  now_tick = 100;

    wire        rsp_valid;
    wire [63:0] rsp_data;
    wire [1:0]  rsp_prov, rsp_conf;
    wire        rsp_error;

    mem_ctrl u_dut (
        .clk(clk), .rst_n(rst_n),
        .tenant_dek(dek),
        .cmd_valid(cmd_valid), .cmd(cmd), .cmd_addr(cmd_addr),
        .cmd_data(cmd_data), .cmd_prov(cmd_prov), .cmd_conf(cmd_conf),
        .cmd_ttl(cmd_ttl), .cmd_tenant(cmd_tenant), .now_tick(now_tick),
        .rsp_valid(rsp_valid), .rsp_data(rsp_data),
        .rsp_prov(rsp_prov), .rsp_conf(rsp_conf), .rsp_error(rsp_error)
    );

    task automatic issue(input [1:0] c, input [5:0] a, input [63:0] d,
                        input [1:0] p, input [15:0] ttl, input [7:0] tn);
        begin
            @(negedge clk);
            cmd_valid=1; cmd=c; cmd_addr=a; cmd_data=d;
            cmd_prov=p; cmd_conf=2; cmd_ttl=ttl; cmd_tenant=tn;
            @(negedge clk); cmd_valid=0;
            wait(rsp_valid);
            @(posedge clk);
        end
    endtask

    integer err = 0;
    initial begin
        repeat(2) @(posedge clk); rst_n = 1; repeat(2) @(posedge clk);

        // T1: user-stated write + read → must succeed
        issue(0, 6'd0, 64'hDEAD_BEEF, 2'b00, 0, 8'd7);
        issue(1, 6'd0, 0, 0, 0, 8'd7);
        if (rsp_error) begin $display("FAIL T1: user-stated not readable"); err=err+1; end

        // T2: tenant isolation — different tenant must NOT read T1's entry
        issue(1, 6'd0, 0, 0, 0, 8'd9);
        if (!rsp_error) begin $display("FAIL T2: tenant leak"); err=err+1; end

        // T3: system-derived write → must NOT read back (D3 gate)
        issue(0, 6'd1, 64'h0000_CAFE, 2'b10, 0, 8'd7);
        issue(1, 6'd1, 0, 0, 0, 8'd7);
        if (!rsp_error) begin $display("FAIL T3: system-derived readable"); err=err+1; end

        // T4: TTL expiry
        issue(0, 6'd2, 64'h1111, 2'b00, 16'd500, 8'd7); // expires at 500
        now_tick = 600;
        issue(1, 6'd2, 0, 0, 0, 8'd7);
        if (!rsp_error) begin $display("FAIL T4: TTL ignored"); err=err+1; end

        // T5: delete
        issue(0, 6'd3, 64'h2222, 2'b00, 0, 8'd7);
        issue(2, 6'd3, 0, 0, 0, 8'd7);
        issue(1, 6'd3, 0, 0, 0, 8'd7);
        if (!rsp_error) begin $display("FAIL T5: delete ignored"); err=err+1; end

        // T6: wipe all for tenant
        issue(0, 6'd4, 64'hAAAA, 2'b00, 0, 8'd7);
        issue(0, 6'd5, 64'hBBBB, 2'b00, 0, 8'd7);
        issue(3, 6'd0, 0, 0, 0, 8'd7); // wipe tenant 7
        issue(1, 6'd4, 0, 0, 0, 8'd7);
        if (!rsp_error) begin $display("FAIL T6: wipe incomplete"); err=err+1; end

        $display("========================================");
        $display("Memory test: %0d errors", err);
        if (err != 0) $fatal(1, "Memory controller test failed");
        $display("ALL PASS");
        $finish;
    end
endmodule
