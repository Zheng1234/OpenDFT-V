VERILATOR ?= verilator
BUILD_DIR ?= build
RTL := ../rtl/mbist/mbist_controller.sv ../rtl/mbist/sram_model.sv
TB  := ../tb/mbist/mbist_tb.sv

.PHONY: all test clean
all: test

test:
	$(VERILATOR) --binary --timing --top-module mbist_tb -Wall -Wno-fatal \
		--Mdir $(BUILD_DIR) $(RTL) $(TB)
	./$(BUILD_DIR)/Vmbist_tb

clean:
	rm -rf $(BUILD_DIR)
