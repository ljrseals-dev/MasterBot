IVERILOG   ?= iverilog
VVP        ?= vvp
VERILATOR  ?= verilator
YOSYS      ?= yosys
SBY        ?= sby

RTL   = rtl/masterbot_core.v rtl/escalation_budget.v rtl/mem_crypto.v rtl/mem_bank.v \
        rtl/mem_ctrl.v rtl/trace_serializer.v rtl/req_encode.v rtl/masterbot_top.v rtl/masterbot_soc.v
TB    = tb/tb_masterbot_full.v tb/tb_mem_ctrl.v tb/tb_mem_bank.v

.PHONY: all sim formal synth ref lint cosim cosim_bin clean

all: sim

sim: $(RTL) $(TB)
	$(IVERILOG) -g2012 -o tb_core.vvp tb/tb_masterbot_full.v $(RTL)
	$(IVERILOG) -g2012 -o tb_mem.vvp  tb/tb_mem_ctrl.v $(RTL)
	$(IVERILOG) -g2012 -o tb_bank.vvp tb/tb_mem_bank.v rtl/mem_bank.v
	$(VVP) tb_core.vvp && $(VVP) tb_mem.vvp && $(VVP) tb_bank.vvp

formal:
	cd formal && $(SBY) -f masterbot.sby

synth:
	$(YOSYS) -s synth.ys > synth.rpt 2>&1 || { cat synth.rpt; exit 1; }; cat synth.rpt

ref:
	cd python && python3 masterbot_ref.py
	cd python && python3 model_emitter.py
	cd python && python3 memory_cli.py

COSIM_RTL = rtl/masterbot_core.v rtl/escalation_budget.v rtl/trace_serializer.v rtl/masterbot_top.v

cosim: cosim_bin
	python3 python/cosim.py generate
	./obj_dir/Vmasterbot_top build/cosim_vectors.csv build/cosim_results.csv
	python3 python/cosim.py check

cosim_bin: $(COSIM_RTL) cosim/sim_main.cpp
	$(VERILATOR) --cc --exe --build -j 4 --top-module masterbot_top $(COSIM_RTL) cosim/sim_main.cpp

lint:
	$(VERILATOR) --lint-only -Wall -Wno-PINCONNECTEMPTY --top-module masterbot_top \
		rtl/masterbot_core.v rtl/escalation_budget.v \
		rtl/trace_serializer.v rtl/masterbot_top.v

clean:
	rm -rf *.vvp sim_main obj_dir build formal/*.sby.d formal/*.sby.log synth.rpt
