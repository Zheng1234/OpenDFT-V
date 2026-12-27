# SPDX-License-Identifier: Apache-2.0
VERILATOR ?= verilator
BUILD_DIR ?= build
INTEGRATION_BUILD_DIR ?= build-integration

RTL := ../rtl/mbist/mbist_controller.sv \
       ../rtl/mbist/sram_model.sv

TOP_RTL := $(RTL) ../rtl/mbist/mbist_top.sv

TB := ../tb/mbist/mbist_tb.sv
INTEGRATION_TB := ../tb/mbist/mbist_top_tb.sv

.PHONY: all test integration-test clean

all: test

test:
	$(VERILATOR) --binary --timing --top-module mbist_tb -Wall -Wno-fatal \
		--Mdir $(BUILD_DIR) $(RTL) $(TB)
	./$(BUILD_DIR)/Vmbist_tb

integration-test:
	$(VERILATOR) --binary --timing --top-module mbist_top_tb -Wall -Wno-fatal \
		--Mdir $(INTEGRATION_BUILD_DIR) $(TOP_RTL) $(INTEGRATION_TB)
	./$(INTEGRATION_BUILD_DIR)/Vmbist_top_tb

clean:
	rm -rf $(BUILD_DIR) $(INTEGRATION_BUILD_DIR)
