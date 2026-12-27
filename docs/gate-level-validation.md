# Synthesized MBIST Controller Validation

## 1. Purpose

This document describes the generic synthesis and functional validation flow for the OpenDFT-V MBIST controller.

The flow synthesizes the SystemVerilog controller using Yosys with the Surelog/UHDM frontend, then simulates the generated generic logic netlist using Verilator.

The SRAM remains a behavioral model.

## 2. Tested toolchain

The following configuration was used for the initial gate-level validation:

| Component | Tested version |
|---|---|
| Verilator | 5.054 |
| GNU C++ compiler | 11.4.0 |
| GNU Make | 4.3 |
| Yosys | 0.71+ (`8cf34a710-dirty`) |
| UHDM-to-RTLIL plugin | `0.71.7-44-g4c74e463` |

The Yosys executable was built from a locally modified source tree and reported a dirty Git revision. The UHDM plugin was built from the corresponding local development environment.

These versions describe the tested configuration; they are not minimum-version guarantees.

A compatible Yosys build with the Surelog/UHDM `read_sv` frontend is required.

## 3. Toolchain configuration

The synthesis script is:

`synth/scripts/synth_mbist.sh`

By default, it expects:

- Yosys: `~/tools/uhdm2rtlil/out/current/bin/yosys`
- UHDM plugin: `~/tools/uhdm2rtlil/build/uhdm2rtlil.so`

Alternative executable and plugin paths can be supplied through environment variables:

```bash
export YOSYS=/path/to/yosys
export UHDM_PLUGIN=/path/to/uhdm2rtlil.so
```

Verify the installations:

```bash
$YOSYS -V
$YOSYS -m "$UHDM_PLUGIN" -p 'uhdm2rtlil_version'
verilator --version
g++ --version
make --version
```

## 4. Synthesis procedure

From the repository root, run:

```bash
make -C sim synth
```

The synthesis script performs the following operations:

1. Loads the UHDM frontend plugin.
2. Imports `rtl/mbist/mbist_controller.sv` using `read_sv`.
3. Selects `mbist_controller` as the top module.
4. Runs the generic Yosys synthesis flow.
5. Runs the Yosys design consistency check.
6. Writes the generated Verilog netlist.

Generated output:

`synth/build/mbist_controller_gate.v`

The generated netlist is a generic logic representation. It is not mapped to a target standard-cell library.

## 5. Gate-level functional regression

Run:

```bash
make -C sim gate-level-test
```

This target depends on the synthesis target. It generates the netlist, compiles it with Verilator, and executes the gate-level integration testbench.

The testbench is:

`tb/gate_level/mbist_gate_tb.sv`

The simulation uses:

- Synthesized MBIST controller netlist.
- Behavioral SRAM model from `rtl/mbist/sram_model.sv`.
- Self-checking SystemVerilog testbench.
- Verilator timing-enabled simulation.

## 6. Regression coverage

The gate-level integration regression checks six scenarios:

1. Clean March C- execution.
2. Stuck-at fault detection and failure diagnostics.
3. Slow-to-rise transition fault detection and diagnostics.
4. Slow-to-fall transition fault detection and diagnostics.
5. Abort during an active MBIST run.
6. Asynchronous reset during an active MBIST run.

The regression reports success only when all checks pass.

The initial validated configuration passed all six scenarios with Verilator 5.054.

## 7. Cleanup

Remove generated simulation and synthesis build artifacts:

```bash
make -C sim clean
```

The generated netlist and simulation build products are excluded from version control.

## 8. Validation scope and limitations

This flow validates functional behavior of the synthesized MBIST controller using a generic logic netlist.

It does not provide:

- Technology mapping to standard cells.
- Standard-cell area or power measurements.
- SDF-annotated timing simulation.
- Physical SRAM macro validation.
- Silicon defect-coverage measurements.

The behavioral SRAM model implements fault injection for functional verification. Its transition-fault abstraction does not model physical SRAM cell delays.

Passing this regression demonstrates functional consistency for the tested scenarios; it does not establish physical timing closure or silicon-level validation.
