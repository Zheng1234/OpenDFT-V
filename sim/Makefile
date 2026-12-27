# SPDX-License-Identifier: Apache-2.0
VERILATOR ?= verilator
BUILD_DIR ?= build
INTEGRATION_BUILD_DIR ?= build-integration

SYNTH_DIR := ../synth
SYNTH_SCRIPT := $(SYNTH_DIR)/scripts/synth_mbist.sh
SYNTH_BUILD_DIR := $(SYNTH_DIR)/build
GATE_BUILD_DIR := $(SYNTH_BUILD_DIR)/verilator
GATE_NETLIST := $(SYNTH_BUILD_DIR)/mbist_controller_gate.v

RTL := ../rtl/mbist/mbist_controller.sv ../rtl/mbist/sram_model.sv

TOP_RTL := $(RTL) ../rtl/mbist/mbist_top.sv

TB := ../tb/mbist/mbist_tb.sv
INTEGRATION_TB := ../tb/mbist/mbist_top_tb.sv
GATE_TB := ../tb/gate_level/mbist_gate_tb.sv

.PHONY: all test integration-test synth gate-level-test clean

all: test

test:
	$(VERILATOR) --binary --timing --top-module mbist_tb -Wall -Wno-fatal \\
		--Mdir $(BUILD_DIR) $(RTL) $(TB)
	./$(BUILD_DIR)/Vmbist_tb

integration-test:
	$(VERILATOR) --binary --timing --top-module mbist_top_tb -Wall -Wno-fatal \\
		--Mdir $(INTEGRATION_BUILD_DIR) $(TOP_RTL) $(INTEGRATION_TB)
	./$(INTEGRATION_BUILD_DIR)/Vmbist_top_tb

synth:
	$(SYNTH_SCRIPT)

gate-level-test: synth
	rm -rf $(GATE_BUILD_DIR)
	$(VERILATOR) --binary --timing --top-module mbist_gate_tb -Wall -Wno-fatal --Mdir $(GATE_BUILD_DIR) $(GATE_NETLIST) ../rtl/mbist/sram_model.sv $(GATE_TB)
	./$(GATE_BUILD_DIR)/Vmbist_gate_tb

clean:
	rm -rf $(BUILD_DIR) $(INTEGRATION_BUILD_DIR) $(SYNTH_BUILD_DIR)
