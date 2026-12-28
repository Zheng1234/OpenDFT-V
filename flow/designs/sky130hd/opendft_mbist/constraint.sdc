current_design mbist_controller

# Exploratory 100 MHz clock target.
create_clock -name core_clock -period 10.0 [get_ports clk]
set_clock_uncertainty 0.2 [get_clocks core_clock]

# External input timing assumptions (excluding clock and async reset).
set_input_delay -clock core_clock -max 2.0 \
    [get_ports {reg_valid reg_write reg_addr[*] reg_wdata[*] mem_rdata[*]}]
set_input_delay -clock core_clock -min 0.2 \
    [get_ports {reg_valid reg_write reg_addr[*] reg_wdata[*] mem_rdata[*]}]

# External output timing assumptions.
set_output_delay -clock core_clock -max 2.0 \
    [get_ports {reg_rdata[*] reg_ready mem_req mem_we mem_addr[*] mem_wdata[*]}]
set_output_delay -clock core_clock -min 0.2 \
    [get_ports {reg_rdata[*] reg_ready mem_req mem_we mem_addr[*] mem_wdata[*]}]

# Asynchronous active-low reset: exclude it from ordinary data-path timing.
set_false_path -from [get_ports rst_n]
