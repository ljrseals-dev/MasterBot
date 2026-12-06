#include "Vmasterbot_top.h"
#include "verilated.h"

#include <fstream>
#include <iostream>
#include <sstream>
#include <string>

struct Vector {
    int intent, hs, hard, soft, tier, vavail;
    int tool_missing, tool_readonly, synth_allowed, vres, cache;
    int expected_decision, expected_auth;
    int expected_trace0, expected_trace1, expected_trace2;
    int expected_turn_budget, expected_session_budget;
};

static void tick(Vmasterbot_top* dut) {
    dut->clk = 0;
    dut->eval();
    dut->clk = 1;
    dut->eval();
    dut->clk = 0;
    dut->eval();
}

static bool parse_vector(const std::string& line, Vector& v) {
    std::stringstream stream(line);
    std::string field;
    int values[18] = {};
    for (int i = 0; i < 18; ++i) {
        if (!std::getline(stream, field, ',')) return false;
        try {
            values[i] = std::stoi(field);
        } catch (...) {
            return false;
        }
    }
    v = {
        values[0], values[1], values[2], values[3], values[4], values[5],
        values[6], values[7], values[8], values[9], values[10],
        values[11], values[12], values[13], values[14], values[15],
        values[16], values[17]
    };
    return true;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    if (argc != 3) {
        std::cerr << "usage: Vmasterbot_top vectors.csv results.csv\n";
        return 64;
    }

    std::ifstream input(argv[1]);
    if (!input) {
        std::cerr << "cannot open vector file: " << argv[1] << "\n";
        return 2;
    }
    std::ofstream output(argv[2]);
    if (!output) {
        std::cerr << "cannot open result file: " << argv[2] << "\n";
        return 2;
    }

    Vmasterbot_top dut;
    dut.clk = 0;
    dut.rst_n = 0;
    dut.req_valid = 0;
    dut.req_intent = 0;
    dut.req_high_stakes = 0;
    dut.req_hard_block = 0;
    dut.req_soft_block = 0;
    dut.req_weakest_tier = 0;
    dut.req_verif_available = 0;
    dut.req_tool_missing = 0;
    dut.req_tool_readonly = 0;
    dut.req_synth_allowed = 0;
    dut.req_verif_result = 3;
    dut.req_cache_hit = 0;
    for (int i = 0; i < 3; ++i) tick(&dut);
    dut.rst_n = 1;
    for (int i = 0; i < 2; ++i) tick(&dut);

    std::string line;
    int index = 0;
    while (std::getline(input, line)) {
        if (line.empty()) continue;
        Vector v{};
        if (!parse_vector(line, v)) {
            std::cerr << "malformed vector at row " << index << "\n";
            return 65;
        }

        dut.req_intent = v.intent;
        dut.req_high_stakes = v.hs;
        dut.req_hard_block = v.hard;
        dut.req_soft_block = v.soft;
        dut.req_weakest_tier = v.tier;
        dut.req_verif_available = v.vavail;
        dut.req_tool_missing = v.tool_missing;
        dut.req_tool_readonly = v.tool_readonly;
        dut.req_synth_allowed = v.synth_allowed;
        dut.req_verif_result = v.vres;
        dut.req_cache_hit = v.cache;
        dut.req_valid = 1;
        tick(&dut);
        dut.req_valid = 0;

        int auth = 0;
        int timeout = 0;
        while (!dut.done && timeout++ < 32) {
            tick(&dut);
            if (dut.mem_write_authorized) auth = 1;
        }
        if (!dut.done) {
            std::cerr << "DUT completion timeout at row " << index << "\n";
            return 1;
        }
        if (dut.mem_write_authorized) auth = 1;
        const int actual = static_cast<int>(dut.decision);

        int trace[3] = {-1, -1, -1};
        int trace_count = 0;
        timeout = 0;
        while (!dut.trace_done && timeout++ < 16) {
            tick(&dut);
            if (dut.trace_valid) {
                if (trace_count >= 3) {
                    std::cerr << "extra trace byte at row " << index << "\n";
                    return 1;
                }
                trace[trace_count++] = static_cast<int>(dut.trace_byte);
            }
        }
        if (!dut.trace_done || trace_count != 3) {
            std::cerr << "trace completion/length error at row " << index
                      << " (bytes=" << trace_count << ")\n";
            return 1;
        }

        const int turn_budget = static_cast<int>(dut.budget_used_turn);
        const int session_budget = static_cast<int>(dut.budget_used_session);
        output << index << "," << actual << "," << auth << ","
               << trace[0] << "," << trace[1] << "," << trace[2] << ","
               << turn_budget << "," << session_budget << "\n";
        tick(&dut); // return serializer/core to idle before next request
        ++index;
    }

    if (index == 0) {
        std::cerr << "no vectors supplied\n";
        return 66;
    }
    std::cout << "Verilator co-simulation completed " << index
              << " requests across decision/auth/trace/budget fields\n";
    return 0;
}
