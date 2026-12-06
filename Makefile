IVERILOG   ?= iverilog
VVP        ?= vvp
VERILATOR  ?= verilator
YOSYS      ?= yosys
SBY        ?= sby

RTL   = rtl/masterbot_core.v rtl/escalation_budget.v rtl/mem_crypto.v rtl/mem_bank.v \
        rtl/mem_ctrl.v rtl/trace_serializer.v rtl/req_encode.v rtl/masterbot_top.v rtl/masterbot_soc.v
TB    = tb/tb_masterbot_full.v tb/tb_mem_ctrl.v

.PHONY: all sim formal synth ref lint clean

all: sim

sim: $(RTL) $(TB)
	$(IVERILOG) -g2012 -o tb_core.vvp tb/tb_masterbot_full.v $(RTL)
	$(IVERILOG) -g2012 -o tb_mem.vvp  tb/tb_mem_ctrl.v $(RTL)
	$(VVP) tb_core.vvp && $(VVP) tb_mem.vvp

formal:
	cd formal && $(SBY) -f masterbot.sby

synth:
	$(YOSYS) -s synth.ys | tee synth.rpt

ref:
	cd python && python3 masterbot_ref.py
	cd python && python3 model_emitter.py
	cd python && python3 memory_cli.py

lint:
	$(VERILATOR) --lint-only -Wall -Wno-PINCONNECTEMPTY --top-module masterbot_top \
		rtl/masterbot_core.v rtl/escalation_budget.v \
		rtl/trace_serializer.v rtl/masterbot_top.v

clean:
	rm -rf *.vvp sim_main obj_dir formal/*.sby.d formal/*.sby.log synth.rpt
