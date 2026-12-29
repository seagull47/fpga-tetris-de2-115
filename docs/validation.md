# Validation record

## Baseline

The archive uses `boards/hnu_de2` from the course workspace. SHA-256 comparison against the extracted DE2-115 delivery directory matched all 18 production RTL files, the QPF/QSF/SDC and the delivery SOF. This identifies the integrated delivery candidate. The course workspace also contains a red-board port, individual demos and older experiments. Only the two A1/A2 RTL fixtures needed by the regression suite are carried over, under `sim/base/`. The three `tb_red_*` names are retained for shared logic tests and do not select the red-board FPGA target.

The production Verilog, testbenches and timing constraints are copied verbatim. The QSF references are adjusted to point from `fpga/` to `../rtl/`. FPGA configuration images are generated locally.

## Clean-source rerun

The initial source commit was exported with `git archive HEAD` and unpacked into separate clean directories for simulation and Quartus. Neither export contained existing FPGA build products. The Windows tools were Python 3.11.9, Icarus Verilog 12.0 (devel, g2693dd32b), and Quartus Prime Lite 25.1std.0 build 1129. The commands below assume the tools are on PATH.

| Command | Directory | Exit code | Result |
| --- | --- | --- | --- |
| `python sim/run.py` | Repository root | 0 | Verilog-2001 top-level check and all 13 self-checking benches passed |
| `quartus_sh --flow compile hnu_de2` | `fpga/` | 0 | EP4CE115F29C7 full compilation, 0 errors and 4 warnings |
| `python check_build.py` | `fpga/` | 0 | 44 unique pin locations and I/O standards, clock and timing report checks passed |

| Benches | Verified behavior |
| --- | --- |
| `tb_piece_drop_demo`, `tb_piece_move_demo` | Baseline O-piece fall, reset, event and boundary behavior |
| `tb_piece_rom`, `tb_piece_motion` | 28 exact masks and rotations, signed bounds, occupied cells and event priority |
| `tb_tetris_board`, `tb_tetris_clear` | Serialized lock writes, 0–4 clears, stable row order, zero-fill and score/level updates |
| `tb_game_flow`, `tb_tetris_game_core` | Deterministic generation, pause/restart and top-out. Reference-model game checked 25 placements, line clears and level-up |
| `tb_snapshot_interface` | 6 accepted requests, 5 complete, 1 reset-aborted. Also checks busy rejection, row timing and data |
| `tb_red_controls`, `tb_red_protocol`, `tb_red_round` | Shared input, snapshot error handling and game flow, including all four speeds and 11 locks before top-out |
| `tb_de2_video` | 420,000 clocks per frame, 307,200 visible samples and 200 cell centers. Checks sync, blanking, controls and frame consistency |

The new pin-level capture exactly matches `assets/vga-simulation.png`. PNG SHA-256 is `3a96cdc90149117424bb825287af50fe4f49c1489769ae747583748dd4c84745`.

## Quartus results

| Quartus result | Clean-source rerun |
| --- | --- |
| Logic elements | 3,359 / 114,480 |
| Registers | 1,793 |
| Pins | 44 / 529 |
| Memory bits | 1,920 / 3,981,312 |
| 9-bit multiplier elements | 2 / 532 |
| Worst clk25 setup / hold slack | +12.911 ns / +0.181 ns |

Warnings cover the tied-low `VGA_SYNC_N` (13024 and 13410), LogicLock availability (292013), and the Cyclone IV E I/O electrical requirement reminder (169177). The new SOF hash is `03a2ffcbe5a0037a458c7a7abb65fb593ab0fae2146f85cb92c7d536f0532d73`. The original delivery hash is `078b354d4a6ace9b25f07e881c900b5de206e2e812cc422bec180e3b90bdc9ba`. Resource and timing results match the original records. Reproducibility here refers to a working rebuild and equivalent validation results.

Hardware checks still to capture include JTAG programming, real monitor lock, physical inputs and long-duration play. The current 0–14 ns output timing budget is internal to the FPGA constraints. It does not model the external DAC and board propagation delays.
