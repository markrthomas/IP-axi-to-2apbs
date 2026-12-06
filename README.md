# IP-axi-to-2apbs

<!-- hardware-use-disclaimer -->
> **Disclaimer: not for use in real hardware as is.** This repository is a design-verification
> and research project. Its RTL, testbenches and models are based on Arm AMBA AXI4 and APB4. It must not be used
> in a real hardware project (silicon, FPGA or any shipping product) unless that project meets the
> requirements of those standards: obtaining the specifications under their terms, and any
> membership, licensing, compliance or conformance testing and certification the standards
> bodies require. Passing the tests here does not establish compliance with any standard. The
> material is provided as is, without warranty of any kind.

IP AXI to 2× APB4 bridge RTL and self-checking testbenches.

## Architecture

The bridge is a restricted AXI4 slave that serializes one AXI transaction at a
time into APB4 transfers on one of two APB master ports. Address bit 31 selects
the port, carving the 32-bit space into two 2 GiB windows. Unsupported burst
parameters or a burst that would cross the port boundary are rejected with
`DECERR`; `PSLVERR` or a malformed `WLAST` map to `SLVERR`.

```mermaid
flowchart LR
    M["AXI4 master"]

    subgraph BR["axi4_to_apb4_2x_burst — single outstanding transaction"]
        direction TB
        AXI["AXI4 slave port<br/>AW · W · B · AR · R"]
        DEC["Address decode + parameter checks<br/>addr[31] port select<br/>AxSIZE / AxBURST / window-cross → DECERR"]
        SEQ["APB sequencer<br/>beat → APB transfer<br/>setup / access / wait (PREADY)"]
        RSP["Response policy<br/>OKAY · SLVERR (PSLVERR / bad WLAST) · DECERR"]
        AXI --> DEC --> SEQ --> RSP --> AXI
    end

    P0["APB0 master<br/>0x0000_0000 – 0x7FFF_FFFF"]
    P1["APB1 master<br/>0x8000_0000 – 0xFFFF_FFFF"]

    M -->|"AW · W · AR"| AXI
    AXI -->|"B · R"| M
    SEQ -->|"addr[31] = 0"| P0
    SEQ -->|"addr[31] = 1"| P1
```

Two RTL variants live in `src/`: `axi4_to_apb4_2x_simple` (single-beat) and
`axi4_to_apb4_2x_burst` (restricted `INCR`/`FIXED` bursts). The full target
behavior is specified in [`doc/design_contract.md`](doc/design_contract.md).

## Directory layout

- `src/` - canonical RTL entrypoints for the bridges
- `test/` - canonical testbench entrypoints
- `uvm/` - UVM-based verification environment (VCS and Xcelium targets); `uvm/vlt/` is the license-free open-source Verilator UVM flow
- `Dockerfile`, `docker/`, `.railway/railway.ts` - containerized UVM-on-Verilator gate for off-box / cloud (Railway) runs; `.railway/railway.ts` is Railway Infrastructure as Code (replaces the deprecated `railway.toml`) — see `uvm/vlt/README.md`. `Dockerfile.dev` is the VS Code devcontainer image (`.devcontainer/`) and `Dockerfile.ci` the full-toolchain CI smoke image (`docker-ci-image.yml`)
- `doc/` - documentation

## Design contract

The target behavior for a fully functional bridge is defined in
[`doc/design_contract.md`](doc/design_contract.md). Use that document as the
reference for RTL completion, verification scope, and integration assumptions.

## Verification &amp; reporting

Beyond the Icarus directed testbenches, several OSS verification and reporting
flows run from the repo root (each degrades gracefully if its tool is absent):

| Flow | Command | What it does |
|------|---------|--------------|
| cocotb (Python) | `make cocotb` | UVM-equivalent directed tests for the simple, burst, and regblock DUTs. |
| PyUVM testbench | `make pyuvm` | Full pyUVM hierarchy (sequencer / driver / scoreboard) over the burst bridge. |
| PyUVM waves | `make pyuvm-waves` / `make pyuvm-wave-view` | Randomized, seed-controlled run that dumps an FST and opens it in GTKWave with a grouped [save file](cocotb/pyuvm_waves/pyuvm_burst.gtkw). |
| Formal | `make formal` | SymbiYosys BMC + cover (safety + liveness) proofs. |
| Coverage | `make cov-report` / `make cov-html` | Verilator line + toggle coverage → terminal table + self-contained HTML report (line is the enforced signal; toggle is informational — see `doc/coverage_notes.md`). |
| Performance | `make perf` / `make perf-html` | Benchmarks the burst bridge and reports simulation speed and design cycles-per-beat / sustained bandwidth. |
| UVM on Verilator | `make -C uvm/vlt lint` / `simple` / `ci` | License-free UVM env under open-source Verilator 5.050 (`uvm/vlt/README.md`). |
| Container / cloud | `make docker-uvm-run` / `make railway-run` | Run the full UVM gate off-box in Docker or on Railway (one-shot deploy that returns PASS/FAIL); `make check-docker` runs the offline plumbing tests. |
| Metrics dashboard | `make report` / `make report_check` | Aggregate coverage + UVM tops + cocotb + formal + perf into `report/{metrics.json,report.md,report.html}`, and **compare/contrast run environments** (local / container / Railway / CI). `report_check` is an advisory threshold gate. |

Reproduce a specific random wave trace with `PYUVM_SEED=<n> make pyuvm-waves`.

The **metrics dashboard** (`make report`) rolls up every flow above into one
self-contained HTML report and shows the same UVM tops side by side across
environments (walltime / peak RSS per top). A CI run publishes it as the
`metrics-report` artifact (`verilator-sim.yml`); a container/Railway run echoes an
`env-*.json` fragment you can drop into a local `report/` to add that environment
to the comparison.

## Xcelium Tutorial

If you have Cadence Xcelium (or are setting it up for the first time), start with
[`doc/xcelium_tutorial.md`](doc/xcelium_tutorial.md).  It covers installation,
`-uvmhome` setup, running all five UVM tests, waveform capture, debugging
techniques, and adding your own test class — all using this bridge as the lab DUT.

## Prerequisites

- [Icarus Verilog](https://github.com/steveicarus/iverilog): `iverilog` and `vvp` on your `PATH`.
- Optional, for waveform viewing: [GTKWave](https://gtkwave.github.io/gtkwave/) on `PATH` (override with `GTKWAVE=/path/to/gtkwave`).

## Quick start

Running **`make`** with no arguments prints **help** with all common targets.
The `help`/`lint`/`check`/`regress`/`coverage`/`formal`/`ci`/`clean` gate
targets follow the shared cross-repo convention in
[`DV_STANDARDS.md`](DV_STANDARDS.md).

| Goal | Command |
|------|---------|
| Fast regression (simple + burst) | `make test` or `make test-all` |
| Every simulator TB (except wait-state sweep) | `make test-full` |
| Lint + fast regression | `make check` |
| Lint + full TB set | `make check-full` |
| Build one simulator executable | `make sim WAVETB=simple` (see `make help`) |
| Random stress run → FST → GTKWave (layout, zoomed to fit) | `make wave` (fresh `STRESS_SEED` each run; `STRESS_SEED=<n>` replays) |
| Dump FST/VCD without opening viewer | `make waves` or `make wave-simple` … |
| Run sim and open GTKWave | `make gtk` or `make gtk-simple` … |

Individual tests still map to **`make test-simple`**, **`make test-burst`**, **`make test-burst-ext`**, **`make test-param`**, **`make test-simple-ws`**.

## Build and test (detail)

From the repo root:

| Target | Description |
|--------|-------------|
| `make test` | Same as **`test-all`**. |
| `make test-all` | Simple + burst TBs. |
| `make test-full` | All TBs except **`test-simple-ws-sweep`**. |
| `make check` | **`lint`** then **`test-all`**. |
| `make check-full` | **`lint`** then **`test-full`**. |
| `make test-simple` | Simple bridge (`axi4_to_apb4_2x_simple`) with default simple TB. |
| `make test-burst` | Burst bridge (`axi4_to_apb4_2x_burst`) TB. |
| `make test-burst-ext` | Extended / repro scenarios (`tb_axi4_to_apb4_2x_burst_extended.v`, top `tb_repro_issues`). |
| `make test-param` | Parameterized APB decode / width corner (`tb_parameterized_config.v`). |
| `make test-simple-ws` | Simple bridge with configurable APB read wait-states (see below). |
| `make test-simple-ws-sweep` | Runs `test-simple-ws` with `WAIT_CYCLES` 1, 2, and 3. |
| `make sim` | Builds the simulator for **`WAVETB`** (`simple`, `burst`, `burst-ext`, `simple-ws`, `param`). |
| `make lint` | Compiles all TBs with `-Wall` (no simulation run). |
| `make clean` | Removes generated simulator binaries and default waveform outputs. |

### Waveforms (VCD / FST)

With [Icarus `vvp`](https://steveicarus.github.io/iverilog/usage/waveform_viewer.html), dumps are enabled with **`+wave`**. For **FST** (compact, good for GTKWave), use a **`.fst` filename** and pass **`-fst`** as an extended argument **after** the compiled simulator name (some toolchains mis-parse **`-fst`** if it appears before the binary):

```bash
make wave                          # random stress run → waves_stress.fst, opened in GTKWave
make waves WAVETB=simple           # dump only → waves_simple.fst
make waves WAVETB=burst
make waves WAVETB=simple-ws WAIT_CYCLES=1
make wave-simple WAVEFMT=vcd       # waves_simple.vcd, no -fst
```

Override the output file with **`WAVEFILE=path`**.

### GTKWave (simulate + viewer)

```bash
make gtk                           # default bench: simple
make gtk WAVETB=burst
make gtk-simple | gtk-burst | gtk-burst-ext | gtk-simple-ws | gtk-param
```

The **`gtk-*`** targets run the matching simulation with **`+wave`**, then start **`$(GTKWAVE)`** in the background. Set **`GTKWAVE_FLAGS`** for extra viewer flags if needed.

### APB read wait-state depth (`WAIT_CYCLES`)

The wait-state testbench `tb_axi4_to_apb4_2x_simple_ws.v` uses the compile-time macro `READ_WAIT_CYCLES`. The Makefile passes it from the variable `WAIT_CYCLES` (default `2`).

Examples:

```bash
make test-simple-ws                    # uses WAIT_CYCLES=2
make test-simple-ws WAIT_CYCLES=1    # one-cycle read stall pattern
make test-simple-ws-sweep            # runs 1, 2, and 3
```

Generated executables and simulation traces are listed in `.gitignore` and should not be committed.
