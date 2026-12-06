`timescale 1ns/1ps
`default_nettype none
module tb_mem_bank;
    reg clk = 0; always #5 clk = ~clk;
    reg rst_n = 0;
    reg wr_en = 0, rd_en = 0, del_en = 0, wipe_en = 0;
    reg [5:0] wr_addr = 0, rd_addr = 0, del_addr = 0;
    reg [63:0] wr_data = 0;
    reg [7:0] wr_tenant = 0, rd_tenant = 0, del_tenant = 0, wipe_tenant = 0;
    reg [1:0] wr_prov = 0, wr_conf = 0;
    reg [15:0] wr_ttl = 0, rd_now = 0;
    wire [63:0] rd_data;
    wire [1:0] rd_prov, rd_conf;
    wire rd_valid;
    integer errors = 0;

    mem_bank dut (
        .clk(clk), .rst_n(rst_n),
        .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data),
        .wr_tenant(wr_tenant), .wr_prov(wr_prov), .wr_conf(wr_conf),
        .wr_ttl(wr_ttl),
        .rd_en(rd_en), .rd_addr(rd_addr), .rd_tenant(rd_tenant),
        .rd_now(rd_now), .rd_data(rd_data), .rd_prov(rd_prov),
        .rd_conf(rd_conf), .rd_valid(rd_valid),
        .del_en(del_en), .del_addr(del_addr), .del_tenant(del_tenant),
        .wipe_en(wipe_en), .wipe_tenant(wipe_tenant)
    );

    task automatic write_entry(input [5:0] addr, input [63:0] data,
                               input [7:0] tenant, input [1:0] prov,
                               input [15:0] ttl);
        begin
            @(negedge clk);
            wr_en=1; wr_addr=addr; wr_data=data; wr_tenant=tenant;
            wr_prov=prov; wr_conf=2'b10; wr_ttl=ttl;
            @(negedge clk); wr_en=0;
        end
    endtask

    task automatic read_entry(input [5:0] addr, input [7:0] tenant,
                              input [15:0] now, input expected_valid,
                              input [63:0] expected_data);
        begin
            @(negedge clk);
            rd_en=1; rd_addr=addr; rd_tenant=tenant; rd_now=now;
            @(posedge clk); #1;
            if (rd_valid !== expected_valid) begin
                $display("FAIL read valid addr=%0d tenant=%0d got=%b expected=%b",
                         addr, tenant, rd_valid, expected_valid);
                errors=errors+1;
            end
            if (rd_data !== expected_data) begin
                $display("FAIL read data addr=%0d got=%h expected=%h",
                         addr, rd_data, expected_data);
                errors=errors+1;
            end
            @(negedge clk); rd_en=0;
        end
    endtask

    initial begin
        repeat(3) @(posedge clk); rst_n=1; repeat(2) @(posedge clk);

        write_entry(6'd0, 64'h0123456789ABCDEF, 8'd7, 2'b00, 16'd0);
        read_entry(6'd0, 8'd7, 16'd10, 1'b1, 64'h0123456789ABCDEF);
        read_entry(6'd0, 8'd9, 16'd10, 1'b0, 64'd0);

        write_entry(6'd1, 64'h1111222233334444, 8'd7, 2'b01, 16'd20);
        read_entry(6'd1, 8'd7, 16'd19, 1'b1, 64'h1111222233334444);
        read_entry(6'd1, 8'd7, 16'd20, 1'b0, 64'd0);

        // Delete must scrub every metadata field as well as payload.
        @(negedge clk); del_en=1; del_addr=0; del_tenant=7;
        @(negedge clk); del_en=0;
        if (dut.d_mem[0] !== 0 || dut.t_mem[0] !== 0 ||
            dut.p_mem[0] !== 2'b11 || dut.c_mem[0] !== 0 ||
            dut.x_mem[0] !== 0 || dut.v_mem[0] !== 0) begin
            $display("FAIL DELETE did not scrub payload and metadata");
            errors=errors+1;
        end
        read_entry(6'd0, 8'd7, 16'd10, 1'b0, 64'd0);

        // Wipe tenant 7 without affecting tenant 8.
        write_entry(6'd2, 64'hAAAA, 8'd7, 2'b00, 16'd0);
        write_entry(6'd3, 64'hBBBB, 8'd8, 2'b00, 16'd0);
        @(negedge clk); wipe_en=1; wipe_tenant=7;
        @(negedge clk); wipe_en=0;
        if (dut.d_mem[2] !== 0 || dut.t_mem[2] !== 0 ||
            dut.p_mem[2] !== 2'b11 || dut.c_mem[2] !== 0 ||
            dut.x_mem[2] !== 0 || dut.v_mem[2] !== 0) begin
            $display("FAIL WIPE did not scrub payload and metadata");
            errors=errors+1;
        end
        read_entry(6'd2, 8'd7, 16'd10, 1'b0, 64'd0);
        read_entry(6'd3, 8'd8, 16'd10, 1'b1, 64'hBBBB);

        $display("Memory bank isolation/TTL/erase test: %0d errors", errors);
        if (errors != 0) $fatal(1, "Memory bank test failed");
        $display("ALL PASS");
        $finish;
    end
endmodule
`default_nettype wire
