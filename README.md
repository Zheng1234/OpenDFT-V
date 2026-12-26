# OpenDFT-V

**Open-source DFT pre-silicon and physical-validation framework**

OpenDFT-V is an independently developed, vendor-neutral project for validating design-for-test infrastructure across RTL simulation, virtual platforms, and physical hardware.

## Scope and provenance

- Uses publicly available standards, public documentation, and independently authored designs.
- Contains no vendor-internal specifications, register maps, RTL, firmware, source code, or test sequences.
- Does not assume any vendor-specific SoC interconnect or register-access mechanism.
- Third-party tools and dependencies retain their own licenses; see `THIRD_PARTY.md` as dependencies are added.

## First milestone: MBIST reference IP

The first demonstrator is a small, configurable SRAM MBIST controller and behavioral memory model. It will establish a common test intent and result format before QEMU or physical adapters are introduced.

Planned capabilities:

1. Memory-mapped control/status interface.
2. March C- test sequence.
3. Behavioral single-port SRAM model.
4. Optional stuck-at and transition fault injection.
5. Self-checking RTL testbench and Verilator regression.
6. Python test runner/reporting interface.

## Repository layout

```text
rtl/mbist/       Synthesizable MBIST RTL
tb/mbist/       Self-checking SystemVerilog testbench
sim/             Simulation build and run scripts
software/        Python and C++ test clients
platform/        Future QEMU and Verilator integration
physical/        Future physical JTAG/test-access adapters
docs/            Architecture, interface, and verification specifications
examples/        Runnable reference examples
```

## Development status

The initial MBIST RTL, behavioral SRAM model, self-checking testbench, interface specification, and Verilator Makefile are present. Run `make -C sim test` on a machine with Verilator installed. The testbench has not yet been executed in this environment because Verilator is not installed here.

## License

Original project files, including the initial RTL and software, are licensed under Apache-2.0. Third-party tools and dependencies retain their own licenses; see `THIRD_PARTY.md`.
