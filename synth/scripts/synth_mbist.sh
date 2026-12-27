#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Generate a generic synthesized MBIST controller netlist.

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
YOSYS="${YOSYS:-$HOME/tools/uhdm2rtlil/out/current/bin/yosys}"
UHDM_PLUGIN="${UHDM_PLUGIN:-$HOME/tools/uhdm2rtlil/build/uhdm2rtlil.so}"

mkdir -p "$ROOT_DIR/synth/build"

cd "$ROOT_DIR"

"$YOSYS" \
    -m "$UHDM_PLUGIN" \
    -p "read_sv --top-module mbist_controller rtl/mbist/mbist_controller.sv; synth -top mbist_controller; check; write_verilog -noattr synth/build/mbist_controller_gate.v"
