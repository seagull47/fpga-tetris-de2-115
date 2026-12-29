# FPGA Tetris on Terasic DE2-115

[简体中文](README.zh-CN.md)

A three-person FPGA course project for the Terasic DE2-115 (Cyclone IV E, EP4CE115F29C7). The game runs in Verilog on the FPGA. A 10×20 board supports seven tetrominoes, movement, rotation, automatic and accelerated descent, locking, line clearing, scoring, a next-piece preview, pause, restart, and game over.

![640×480 frame captured from the RTL VGA outputs](assets/vga-simulation.png)

*One frame captured from the integrated RTL testbench. The lower piece has locked and the next piece has spawned.*

## Architecture

```mermaid
flowchart LR
  A[KEY and SW] --> B[Sync, debounce, event queue]
  B --> C[Game core]
  C --> D[20-row snapshot]
  D --> E[Double-buffered board and HUD]
  E --> F[640×480 RGB888 VGA]
```

The board clock is divided from 50 MHz to 25 MHz. The game uses clock enables and accepts input events through `event_ready`. The active piece uses a signed anchor and a 4×4 mask. Collision checks visit occupied mask cells individually. Rotation is accepted only if the target placement is legal. Locking and bottom-up line compaction run as sequenced operations. Clearing 1–4 lines awards 100, 300, 500 or 800 points multiplied by the current level. Every ten total lines increase the level.

VGA uses an 800×525 raster with a 640×480 active area, approximately 59.52 Hz at 25 MHz. During vertical blanking, the display requests 20 synchronous 40-bit board rows. It captures the active piece and HUD metadata at request acceptance and publishes the completed buffer at the frame boundary.

## Build and program

Use Quartus Prime Lite 25.1 with Cyclone IV E device support. With the Quartus command-line tools on PATH, run from the repository root.

```powershell
Set-Location fpga
quartus_sh --flow compile hnu_de2
python check_build.py
```

In the GUI, open `fpga/hnu_de2.qpf` and compile the `hnu_de2` revision. The generated image is `fpga/output_files/hnu_de2.sof`.

1. Confirm the DE2-115 board model and the JP7 2.5 V setting (default pins 5–6). Connect the board power supply, USB-Blaster and VGA monitor. Set the board to RUN.
2. Open Quartus Programmer, select USB-Blaster and JTAG, and use Auto Detect to confirm EP4CE115. Assign the generated SOF to that device, select Program/Configure, and start programming.
3. Set SW0–SW4 and SW17 low and press KEY0. Set SW17 high to check the VGA color bars.

| Control | Action |
| --- | --- |
| KEY0 / KEY1 / KEY2 / KEY3 | Reset / left / right / clockwise rotation |
| SW1:SW0 | Gravity interval of 800 / 500 / 300 / 150 ms for 00 / 01 / 10 / 11 |
| SW2 / SW3 | Pause while high / restart on a rising edge |
| SW4 / SW17 | Accelerated descent at 40 ms per cell / VGA color bars |
| LEDG0–3 | Ready, paused, game over, frame activity (steady LEDG3 also signals queue overflow) |

JTAG programming with the SOF is volatile. See the [Terasic DE2-115 manual](https://www.terasic.com.tw/wiki/images/f/f2/DE2_115_manual.pdf) for board setup.

## Run the tests

Install Python 3 and Icarus Verilog (`iverilog` and `vvp` on PATH). No Python packages are required.

```powershell
python sim/run.py
python sim/run.py tb_de2_video tb_snapshot_interface
```

The suite runs 13 self-checking benches, including an independent reference-model game, snapshot handshake and reset cases, and pin-level VGA raster checks. The VGA bench regenerates the screenshot at `sim/out/preview.png`. See [validation results](docs/validation.md) for tool versions, exit codes, Quartus resources and timing.

The clean-source rerun passed all 13 benches. Quartus completed with 0 errors and 4 warnings, using 3,359 logic elements, 1,793 registers and 44 pins. The worst setup and hold slacks at 25 MHz were +12.911 ns and +0.181 ns.

## Repository and team

| Path | Purpose |
| --- | --- |
| `rtl/` | Synthesizable DE2-115 top level, shared game core, input and VGA modules |
| `fpga/` | Quartus project, 44 pin assignments, timing constraints and build checker |
| `sim/` | Regression runner, testbenches and A1/A2 reference fixtures |
| `docs/` | Version provenance, validation and publication review |
| `assets/` | VGA capture generated from simulation |

Member A developed the game core and coordinated integration. Member B handled VGA timing, rendering and the game interface. Member C handled input, clock and reset, Quartus setup and board bring-up. The integrated design is a team deliverable.

## Limitations

The archived verification covers RTL simulation and the Quartus compile and timing reports. DE2-115 on-board operation and monitor compatibility still need a recorded hardware check. The output constraints use an internal timing budget. External DAC and PCB delays still need board-level characterization. Rotation uses collision rejection without wall kicks.

See the [publication review](docs/publication-review.md) for source and asset provenance.
