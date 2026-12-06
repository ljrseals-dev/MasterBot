`timescale 1ns/1ps
`default_nettype none
module tb_mem_ctrl;
    reg clk = 0; always #5 clk = ~clk;
    reg rst_n = 0;
    reg [127:0] dek = 128'hA0B1C2D3E4F5060708090A0B0C0D0E0F;
    reg cmd_valid = 0;
    reg [1:0] cmd = 0;
    reg [5:0] cmd_addr = 0;
    reg [63:0] cmd_data = 0;
    reg [1:0] cmd_prov = 0, cmd_conf = 0;
    reg [15:0] cmd_ttl = 0, now_tick = 100;
    reg [7:0] cmd_tenant = 0;
    wire cmd_ready, rsp_valid, rsp_error;
    wire [63:0] rsp_data;
    wire [1:0] rsp_prov, rsp_conf;
    integer err = 0;

    mem_ctrl u_dut (
        .clk(clk), .rst_n(rst_n), .tenant_dek(dek),
        .cmd_valid(cmd_valid), .cmd_ready(cmd_ready),
        .cmd(cmd), .cmd_addr(cmd_addr),
        .cmd_data(cmd_data), .cmd_prov(cmd_prov), .cmd_conf(cmd_conf),
        .cmd_ttl(cmd_ttl), .cmd_tenant(cmd_tenant), .now_tick(now_tick),
        .rsp_valid(rsp_valid), .rsp_data(rsp_data),
        .rsp_prov(rsp_prov), .rsp_conf(rsp_conf), .rsp_error(rsp_error)
    );

    task automatic issue(input [1:0] c, input [5:0] a, input [7:0] tenant);
        begin
            @(negedge clk);
            if (!cmd_ready) begin
                $display("FAIL controller not ready before command");
                err=err+1;
            end
            cmd_valid=1; cmd=c; cmd_addr=a; cmd_tenant=tenant;
            cmd_data=64'hDEADBEEFCAFEBABE; cmd_prov=0; cmd_conf=2; cmd_ttl=0;
            @(negedge clk); cmd_valid=0;
            if (cmd_ready) begin
                $display("FAIL controller reported ready while response pending");
                err=err+1;
            end
            // Mutate live inputs after acceptance: controller must use the
            // captured command/address/tenant, never these new values.
            cmd=2'd3; cmd_addr=6'd63; cmd_tenant=8'hFE;
            wait(rsp_valid);
            @(posedge clk);
            if (!cmd_ready) begin
                $display("FAIL controller did not return to ready after response");
                err=err+1;
            end
        end
    endtask

    task automatic expect_error(input [1:0] c, input [5:0] a, input [7:0] tenant);
        begin
            issue(c,a,tenant);
            if (!rsp_error) begin
                $display("FAIL protected command %0d was not rejected", c);
                err=err+1;
            end
            if (rsp_data !== 64'd0 || rsp_prov !== 2'd0 || rsp_conf !== 2'd0) begin
                $display("FAIL rejected command exposed response data/metadata");
                err=err+1;
            end
        end
    endtask

    initial begin
        repeat(3) @(posedge clk); rst_n=1; repeat(2) @(posedge clk);

        expect_error(2'd0, 6'd0, 8'd7); // WRITE fails closed
        expect_error(2'd1, 6'd0, 8'd7); // READ fails closed

        issue(2'd2, 6'd0, 8'd7);
        if (rsp_error) begin $display("FAIL DELETE rejected"); err=err+1; end
        issue(2'd3, 6'd0, 8'd7);
        if (rsp_error) begin $display("FAIL WIPE rejected"); err=err+1; end

        $display("Memory fail-closed/ready test: %0d errors", err);
        if (err != 0) $fatal(1, "Memory controller test failed");
        $display("ALL PASS");
        $finish;
    end
endmodule
`default_nettype wire
