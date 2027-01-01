# SKY130HD Physical Implementation and Timing Analysis

## 1. Purpose

This document describes an exploratory standard-cell physical implementation
flow for the OpenDFT-V MBIST controller.

The flow extends the project's validation progression:

1. RTL functional simulation.
2. Generic synthesized-netlist functional simulation.
3. Technology mapping to SKY130HD standard cells.
4. Physical implementation, clock-tree synthesis, and routing.
5. Extracted-parasitic setup and hold timing analysis.

This is a controller-only implementation. The SRAM remains a behavioral
simulation model and is not implemented as a physical SRAM macro.

The results are exploratory engineering results, not production signoff.

## 2. Tools and platform

The tested environment used:

| Component | Version or configuration |
|---|---|
| Platform | SKY130HD |
| Standard-cell library | SKY130 FD SC HD |
| OpenROAD | 26Q4-4911-gb6acd764df |
| Yosys | 0.71+ (`8cf34a710-dirty`) |
| SystemVerilog frontend | Slang |
| GNU Make | 4.3 |
| Operating system | Ubuntu 22.04.5 LTS |

The Yosys executable was built from a locally modified source tree.
Its reported Git revision was dirty. These versions describe the tested
environment and are not minimum-version guarantees.

The physical implementation uses OpenROAD Flow Scripts (ORFS), maintained
outside this repository. The tested ORFS path was:

`~/tools/OpenROAD-flow-scripts`

The tested Yosys executable was:

`~/tools/uhdm2rtlil/out/current/bin/yosys`

The OpenROAD executable was:

`/usr/bin/openroad`

A compatible ORFS installation, SKY130HD platform files, Liberty library,
LEF files, and extraction rules are required.

## 3. Repository configuration

The design configuration is:

`flow/designs/sky130hd/opendft_mbist/config.mk`

The timing constraints are:

`flow/designs/sky130hd/opendft_mbist/constraint.sdc`

The configuration selects:

- Design: `mbist_controller`
- Platform: `sky130hd`
- SystemVerilog frontend: Slang
- Core utilization target: 35%
- Core aspect ratio: 1
- Core margin: 2
- Two implementation threads

The SDC defines an exploratory 10 ns clock target (100 MHz), 0.2 ns
clock uncertainty, and external input/output delays of 0.2 ns minimum
and 2.0 ns maximum.

The asynchronous active-low reset is false-pathed from ordinary data-path
timing analysis. Reset recovery and removal are therefore not validated
by these constraints.

The external interface delays are assumptions for this experiment.
They must be justified by actual interface timing requirements before
signoff use.

## 4. Running the physical flow

The following commands show the tested ORFS invocation pattern. Adjust
the paths if the tools or repository are installed elsewhere.

From the ORFS checkout:

    cd ~/tools/OpenROAD-flow-scripts

    DESIGN_CONFIG="$HOME/Downloads/opendft-v-initial/opendft-v/flow/designs/sky130hd/opendft_mbist/config.mk"
    YOSYS_EXE="$HOME/tools/uhdm2rtlil/out/current/bin/yosys"
    OPENROAD_EXE=/usr/bin/openroad

Run the synthesis, floorplan, and placement stages:

    make -C flow synth DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix

    make -C flow floorplan DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix

    make -C flow place DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix

Run clock-tree synthesis and routing with the hold-repair margin used
in the recorded experiment:

    make -C flow cts DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix HOLD_SLACK_MARGIN=0.05

    make -C flow route DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix HOLD_SLACK_MARGIN=0.05

Finally, request the finish/report stage:

    make -C flow finish DESIGN_CONFIG="$DESIGN_CONFIG" YOSYS_EXE="$YOSYS_EXE" OPENROAD_EXE="$OPENROAD_EXE" FLOW_VARIANT=holdfix HOLD_SLACK_MARGIN=0.05

The finish target completed final database generation, parasitic extraction,
and timing reporting. Its subsequent GDS merge step failed because the
Python KLayout module was not installed. Therefore, the final timing
artifacts are available, but the merged GDS output was not produced.

## 5. Results

The completed `holdfix` implementation produced the following results:

| Metric | Result |
|---|---:|
| Standard-cell area | 5,625.4 µm² |
| Clock period constraint | 10.0 ns |
| Setup worst negative slack (WNS) | +3.599 ns |
| Setup total negative slack (TNS) | 0 ns |
| Hold worst negative slack (WNS) | +0.0625 ns |
| Hold total negative slack (TNS) | 0 ns |
| Setup violating endpoints | 0 |
| Hold violating endpoints | 0 |
| OpenROAD detailed-router DRC violations (not foundry signoff) | 0 |

The final timing analysis used extracted parasitics. An independent OpenROAD
recheck loaded the final ODB, SDC, and SPEF files and reproduced the timing
result. The worst hold path was from input `reg_wdata[3]` to the
`aborted_q` register, with approximately 62.5 ps positive hold slack.

The reported OpenSTA clock minimum period was approximately 6.40 ns,
corresponding to a tool-derived Fmax of approximately 156.2 MHz. This is
a result of the analyzed paths and constraints, not a validated maximum
operating frequency or a signoff frequency claim.

## 6. Output files

The final implementation artifacts are under the ORFS flow directory:

- `results/sky130hd/opendft_mbist/holdfix/6_final.odb`
- `results/sky130hd/opendft_mbist/holdfix/6_final.def`
- `results/sky130hd/opendft_mbist/holdfix/6_final.sdc`
- `results/sky130hd/opendft_mbist/holdfix/6_final.spef`
- `results/sky130hd/opendft_mbist/holdfix/6_final.v`

The final timing report is:

`reports/sky130hd/opendft_mbist/holdfix/6_finish.rpt`

The machine-readable metrics are:

`logs/sky130hd/opendft_mbist/holdfix/6_report.json`

These paths are relative to the ORFS `flow` directory.

## 7. Scope and limitations

The results demonstrate a completed exploratory standard-cell
implementation and extracted-parasitic setup/hold analysis for the MBIST
controller. They do not establish production readiness or silicon-level
DFT coverage.

Important limitations:

- Timing analysis was performed at one typical-typical (TT) corner,
  1.8 V and 25 °C. Multi-corner, multi-mode signoff was not performed.
- The 10 ns clock and external input/output delays are experimental
  constraints, not confirmed system interface requirements.
- The asynchronous reset was false-pathed. Reset recovery and removal
  were not validated.
- The power activity propagation did not converge in the reported run.
  Power results are therefore not presented as validated measurements.
- The merged GDS generation step did not complete because the Python
  KLayout module was unavailable.
- Isolated SDF timing-check experiments have been performed using public
  SKY130HD cell models and the Xezim simulator. These experiments are not a
  full SDF-annotated simulation of the routed SKY130HD netlist; complete
  cell-path delay annotation and timing-aware functional validation remain
  outstanding.
- The SRAM is still a behavioral model; no physical SRAM macro was
  integrated into this implementation.
- No silicon measurement, physical defect injection, ATPG coverage
  measurement, or hardware correlation is claimed.

The results should be interpreted as an initial open-source physical
implementation milestone. Further work is required for timing signoff,
full routed-netlist SDF annotation and functional validation,
memory-macro integration, and eventual hardware correlation.
