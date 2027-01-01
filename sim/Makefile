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

JTAG_TAP_RTL := ../rtl/jtag/jtag_tap.sv
JTAG_BRIDGE_RTL := ../rtl/jtag/jtag_mbist_bridge.sv
JTAG_TAP_TB := ../tb/jtag/jtag_tap_tb.sv
JTAG_BRIDGE_TB := ../tb/jtag/jtag_mbist_bridge_tb.sv
JTAG_INTEGRATION_TB := ../tb/jtag/jtag_mbist_integration_tb.sv

JTAG_TAP_BUILD_DIR := $(BUILD_DIR)/jtag_tap
JTAG_BRIDGE_BUILD_DIR := $(BUILD_DIR)/jtag_bridge
JTAG_INTEGRATION_BUILD_DIR := $(BUILD_DIR)/jtag_integration

.PHONY: all test integration-test synth gate-level-test jtag-tap-test jtag-bridge-test jtag-integration-test jtag-test clean

all: test

test:
	$(VERILATOR) --binary --timing --top-module mbist_tb -Wall -Wno-fatal \
		--Mdir $(BUILD_DIR) $(RTL) $(TB)
	./$(BUILD_DIR)/Vmbist_tb

integration-test:
	$(VERILATOR) --binary --timing --top-module mbist_top_tb -Wall -Wno-fatal \
		--Mdir $(INTEGRATION_BUILD_DIR) $(TOP_RTL) $(INTEGRATION_TB)
	./$(INTEGRATION_BUILD_DIR)/Vmbist_top_tb

synth:
	$(SYNTH_SCRIPT)

gate-level-test: synth
	rm -rf $(GATE_BUILD_DIR)
	$(VERILATOR) --binary --timing --top-module mbist_gate_tb -Wall -Wno-fatal --Mdir $(GATE_BUILD_DIR) $(GATE_NETLIST) ../rtl/mbist/sram_model.sv $(GATE_TB)
	./$(GATE_BUILD_DIR)/Vmbist_gate_tb

jtag-tap-test:
	$(VERILATOR) --binary --timing --top-module jtag_tap_tb -Wall -Wno-fatal \
		--Mdir $(JTAG_TAP_BUILD_DIR) $(JTAG_TAP_RTL) $(JTAG_TAP_TB)
	./$(JTAG_TAP_BUILD_DIR)/Vjtag_tap_tb

jtag-bridge-test:
	$(VERILATOR) --binary --timing --top-module jtag_mbist_bridge_tb -Wall -Wno-fatal \
		--Mdir $(JTAG_BRIDGE_BUILD_DIR) $(JTAG_BRIDGE_RTL) $(JTAG_BRIDGE_TB)
	./$(JTAG_BRIDGE_BUILD_DIR)/Vjtag_mbist_bridge_tb

jtag-integration-test:
	$(VERILATOR) --binary --timing --top-module jtag_mbist_integration_tb -Wall -Wno-fatal \
		--Mdir $(JTAG_INTEGRATION_BUILD_DIR) \
		$(JTAG_TAP_RTL) $(JTAG_BRIDGE_RTL) $(TOP_RTL) $(JTAG_INTEGRATION_TB)
	./$(JTAG_INTEGRATION_BUILD_DIR)/Vjtag_mbist_integration_tb

jtag-test: jtag-tap-test jtag-bridge-test jtag-integration-test

clean:
	rm -rf $(BUILD_DIR) $(INTEGRATION_BUILD_DIR) $(SYNTH_BUILD_DIR) ../build-jtag
