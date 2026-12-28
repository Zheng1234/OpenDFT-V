export DESIGN_NICKNAME = opendft_mbist
export DESIGN_NAME = mbist_controller
export PLATFORM = sky130hd

export VERILOG_FILES = $(abspath $(dir $(DESIGN_CONFIG))/../../../../rtl/mbist/mbist_controller.sv)
export SDC_FILE = $(abspath $(dir $(DESIGN_CONFIG))/constraint.sdc)

export SYNTH_HDL_FRONTEND = slang
export NUM_CORES = 2

export CORE_UTILIZATION = 35
export CORE_ASPECT_RATIO = 1
export CORE_MARGIN = 2

export TNS_END_PERCENT = 100
export SETUP_REPAIR_PHASES = PARALLEL_EVAL
export OPENROAD_HIERARCHICAL = 0
