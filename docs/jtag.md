# JTAG and MBIST Access

## Scope

OpenDFT-V includes an IEEE 1149.1-inspired JTAG Test Access Port (TAP) and a USER-register bridge for accessing the MBIST controller.

The current implementation provides:
- A 16-state TAP controller.
- A 4-bit instruction register.
- IDCODE, MBIST, and BYPASS instructions.
- A 42-bit serial command and response interface.
- Access to the MBIST register interface through a clock-domain-crossing bridge.

Boundary-scan EXTEST and physical I/O boundary cells are not implemented.

## TAP Instructions

| Instruction | Opcode | Description |
|---|---|---|
| EXTEST | `0000` | Reserved; not implemented |
| IDCODE | `0001` | Reads the 32-bit identification register |
| MBIST | `0010` | Selects the MBIST USER data register |
| BYPASS | `1111` | One-bit bypass data register |

The default IDCODE parameter is `0x00000001`, a placeholder. Tests may override it with a project-specific value.

Unsupported instruction values select BYPASS behavior.

## MBIST Command Format

Commands are shifted least-significant bit first through the 42-bit USER data register.

| Bits | Field | Description |
|---|---|---|
| `[41]` | VALID | Command-valid flag |
| `[40]` | WRITE | Read (`0`) or write (`1`) |
| `[39:32]` | ADDRESS | MBIST register address |
| `[31:0]` | DATA | Write data |

A command with VALID cleared is ignored. Only one outstanding command is supported. A new command submitted while the bridge is busy is ignored.

## MBIST Response Format

Responses are shifted least-significant bit first.

| Bits | Field | Description |
|---|---|---|
| `[41]` | DONE | Command completed |
| `[40]` | ERROR | Command rejected or invalid |
| `[39:8]` | READ_DATA | Read result |
| `[7:0]` | RESERVED | Reserved; reads as zero |

`READ_DATA` contains the register value for reads and zero for writes or rejected commands.

## Register Access

The bridge exposes the following MBIST register addresses:

| Address | Register | Access |
|---|---|---|
| `0x00` | CONTROL | Read/write |
| `0x04` | STATUS | Read/write (write-one-to-clear) |
| `0x08` | FAILADR | Read-only |
| `0x0C` | EXPECTED | Read-only |
| `0x10` | OBSERVED | Read-only |
| `0x14` | CONFIG | Read-only |

Writes to unsupported addresses and read-only registers are rejected.

STATUS bits DONE, FAIL, and ABORTED are cleared by writing a `1` to the
corresponding bit. Writing a `0` leaves that status bit unchanged.

## Clock-Domain Crossing

The bridge connects the JTAG TCK domain to the MBIST system-clock domain using a toggle-based request/acknowledge handshake.

The request and response control toggles pass through synchronizers. Associated multi-bit payload buses are held stable during their respective handshakes.

This is a functional RTL implementation, not a completed physical CDC signoff. An implementation flow must review the bundled-data paths, apply appropriate timing constraints, and perform CDC analysis. Synchronizer placement, bus skew, metastability risk, and reset implementation require technology- and flow-specific verification.

## Reset Contract

The current bridge requires `trst_n` and `rst_n` to be asserted together as a coordinated reset operation.

Independent reset assertion is not supported. A reset during an outstanding command aborts that command. The host must reinitialize the interface and submit the command again after reset recovery.

The current RTL does not implement locally synchronized reset deassertion. A physical implementation should use a coordinated reset strategy with locally synchronized reset deassertion and must verify that no transaction is accepted before both domains are ready.

## Verification

The regression suite checks:
- TAP reset and IDCODE serial readback.
- MBIST and BYPASS instruction selection.
- Unsupported-instruction fallback.
- Pause-IR and Pause-DR behavior.
- Register reads and writes.
- Invalid addresses and read-only write rejection.
- VALID-low commands and busy-command rejection.
- Coordinated reset recovery.
- End-to-end MBIST execution and fault diagnostic readback through JTAG.

These tests demonstrate functional behavior in simulation. They do not establish physical boundary-scan coverage, silicon defect coverage, or CDC signoff.
