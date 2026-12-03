IVERILOG ?= iverilog
VVP ?= vvp
GTKWAVE ?= gtkwave
GTKWAVE_FLAGS ?=
VERILATOR ?= verilator

VERILATOR_ROOT := $(shell v=$$(command -v verilator 2>/dev/null); [ -n "$$v" ] && realpath "$$(dirname "$$v")/../share/verilator")
VERILATOR_INC  := $(VERILATOR_ROOT)/include
VERILATOR_CPP  := $(VERILATOR_INC)/verilated.cpp $(VERILATOR_INC)/verilated_cov.cpp \
                  $(VERILATOR_INC)/verilated_threads.cpp

COV_DIR_SIMPLE := obj_dir_cov_simple
COV_DIR_BURST  := obj_dir_cov_burst

UVM_SV_LINT_SRCS = \
	uvm/sv/interfaces/axi4_master_if.sv \
	uvm/sv/interfaces/apb_burst_ext_side_if.sv \
	uvm/sv/interfaces/apb_sel_tracker_if.sv \
	uvm/sv/interfaces/apb_mon_if.sv \
	uvm/sv/models/apb_dual_mem_simple.sv \
	uvm/sv/models/apb_dual_mem_burst.sv \
	uvm/sv/models/apb_dual_mem_ws.sv \
	uvm/sv/models/apb_dual_mem_param.sv \
	uvm/sv/models/apb_ext_mem_dual.sv \
	uvm/sv/pkg/bridge_stimulus_pkg.sv

# Default UVM SV lint is strict (separate tops; see scripts/verilator_lint_uvm_strict.sh).
# Relaxed: one multitop elaboration with broad waivers (quick local smoke).
VERILATOR_LINT_UVM_RELAXED_FLAGS := --lint-only \
	-Wno-fatal \
	-Wno-MULTITOP \
	-Wno-DECLFILENAME \
	-Wno-UNUSEDSIGNAL \
	-Wno-UNDRIVEN \
	-Wno-WIDTHEXPAND \
	-Wno-WIDTHTRUNC

IVERILOG_FLAGS ?= -g2012 -Wall -I$(CURDIR)/test

# Markdown to PDF (requires pandoc + $(PANDOC_PDF_ENGINE), e.g. pdflatex from TeX Live)
PANDOC ?= pandoc
README_MD ?= README.md
README_PDF ?= README.pdf
PANDOC_PDF_ENGINE ?= pdflatex
PANDOC_PDF_VARS ?= -V geometry:margin=1in -V fontsize=11pt

# All Markdown sources (repo root; skips .git), each becomes a sibling .pdf via md-pdfs
ALL_MD := $(shell find . -name .git -prune -o -name '*.md' -type f -print 2>/dev/null | LC_ALL=C sort)
ALL_MD_PDF := $(ALL_MD:%.md=%.pdf)

# All README.md only (same pandoc rule as %.pdf: %.md)
ALL_README_MD := $(shell find . -name .git -prune -o -name 'README.md' -type f -print 2>/dev/null | LC_ALL=C sort)
ALL_README_PDF := $(ALL_README_MD:%.md=%.pdf)

README_PDF_DEFAULT := $(patsubst %.md,%.pdf,$(README_MD))

REGBLOCK_RTL = src/axi3lite_regblock.v
REGBLOCK_TB  = test/tb_axi3lite_regblock.v
COV_DIR_RB   = obj_dir_cov_regblock

SIMPLE_TB = test/tb_axi4_to_apb4_2x_simple.v
SIMPLE_RTL = src/axi4_to_apb4_2x_simple.v
BURST_TB = test/tb_axi4_to_apb4_2x_burst.v
BURST_EXT_TB = test/tb_axi4_to_apb4_2x_burst_extended.v
BURST_RTL = src/axi4_to_apb4_2x_burst.v
SIMPLE_WS_TB = test/tb_axi4_to_apb4_2x_simple_ws.v
PARAM_TB = test/tb_parameterized_config.v
STRESS_TB = test/tb_stress_burst.v
# AXI4/APB4 compliance regressions (doc/design_contract.md §T0.4 O1-O3)
COMPL_SIMPLE_TB = test/tb_compliance_simple.v
COMPL_BURST_TB  = test/tb_compliance_burst.v
WAVE_MACROS = test/wave_macros.v

WAIT_CYCLES ?= 2
READ_WS     ?= 2

# Stress test knobs (passed as vvp plusargs)
STRESS_N     ?= 200   # random transactions (total sim length)
STRESS_SEED  ?= 0     # $random seed; change for different stimulus
STRESS_WAIT0 ?= 1     # APB0 wait cycles per transfer
STRESS_WAIT1 ?= 1     # APB1 wait cycles per transfer
STRESS_BP    ?= 3     # max BREADY/RREADY back-pressure cycles

# Waveform dumps (GTKWave / Surfer). FST requires vvp -fst after the sim binary.
WAVEFMT ?= fst

ifeq ($(WAVEFMT),fst)
 VVP_WAVEFLAGS := -fst
else ifeq ($(WAVEFMT),vcd)
 VVP_WAVEFLAGS :=
else
 $(error WAVEFMT must be fst or vcd)
endif

# Default bench for: make wave | make gtk | make sim
# stress = tb_stress_burst.v, a randomised, self-checking mixed-transaction
# regression (STRESS_N=200 random single/burst writes+reads by default) — the
# default so an unqualified `make wave`/`make gtk` shows real, varied traffic
# rather than one fixed directed sequence.
WAVETB ?= stress

.PHONY: help default test test-all test-full check check-full check-uvm check-uvm-mirror lint-uvm-sv lint-uvm-sv-relaxed \
	test-simple test-simple-ws test-simple-ws-sweep test-burst test-burst-ext test-param \
	test-stress wave-stress gtk-stress test-regblock \
	lint clean sim readme-pdf readme-md-pdfs md-pdfs \
	wave waves wave-simple wave-burst wave-burst-ext wave-simple-ws wave-param \
	gtk gtk-simple gtk-burst gtk-burst-ext gtk-simple-ws gtk-param \
	regress coverage cov-report formal ci cocotb cocotb-regblock _lint_iverilog _lint_verilator \
	_cov_regblock \
	uvm-vcs uvm-vcs-simple uvm-vcs-burst uvm-vcs-burst-ext uvm-vcs-simple-ws uvm-vcs-parameterized \
	uvm-vcs-rand-burst uvm-vcs-rand-integrity uvm-vcs-stress \
	uvm-vcs-regblock-hw-reset uvm-vcs-regblock-bit-bash uvm-vcs-regblock-reg-access uvm-vcs-regblock-directed \
	uvm-xcelium uvm-xcelium-simple uvm-xcelium-burst uvm-xcelium-burst-ext uvm-xcelium-simple-ws uvm-xcelium-parameterized \
	uvm-xcelium-rand-burst uvm-xcelium-rand-integrity uvm-xcelium-stress

default: help

help:
	@echo "IP-axi-to-2apbs - common targets"
	@echo ""
	@echo "  Tests (fast -> full):"
	@echo "    make test          # same as test-all (simple + burst)"
	@echo "    make test-all"
	@echo "    make test-full     # all TBs except wait-state sweep"
	@echo "    make check         # lint then test-all"
	@echo "    make check-full    # lint then test-full"
	@echo "    make test-simple | test-burst | test-burst-ext | test-param | test-simple-ws"
	@echo "    make test-simple-ws-sweep    # WAIT_CYCLES 1,2,3"
	@echo "    make test-stress             # randomised stress (STRESS_N/SEED/WAIT0/WAIT1/BP)"
	@echo "    make wave-stress             # stress + FST waveform dump"
	@echo "    make gtk-stress              # stress + launch GTKWave"
	@echo "    STRESS_N=500 STRESS_SEED=7 STRESS_WAIT0=2 STRESS_WAIT1=0 STRESS_BP=4"
	@echo ""
	@echo "  Build simulators only:"
	@echo "    make sim                    # WAVETB=stress|simple|burst|burst-ext|simple-ws|param (default: stress)"
	@echo "    make sim_simple sim_burst ..."
	@echo ""
	@echo "  Waveforms:"
	@echo "    make wave                   # random stress run (fresh STRESS_SEED; STRESS_SEED=n replays) -> FST,"
	@echo "                                #   then GTKWave w/ test/tb_stress_burst.gtkw, zoomed to fit"
	@echo "    make waves                  # dump only; WAVETB=stress|simple|burst|burst-ext|simple-ws|param (default: stress)"
	@echo "    make wave-simple | wave-burst | wave-stress | ..."
	@echo "    WAVEFMT=fst|vcd   WAVEFILE=path   WAIT_CYCLES=n (for simple-ws)"
	@echo ""
	@echo "  GTKWave (simulate + launch viewer):"
	@echo "    make gtk                    # uses WAVETB (default: stress); opens test/tb_stress_burst.gtkw"
	@echo "    make gtk-stress | gtk-simple | gtk-burst | gtk-burst-ext | gtk-simple-ws | gtk-param"
	@echo "    GTKWAVE=/path/to/gtkwave  GTKWAVE_FLAGS='...'"
	@echo ""
	@echo "  UVM mirror (no VCS required):"
	@echo "    make check-uvm-mirror   # literals vs test/tb_*.v (python3)"
	@echo "    make lint-uvm-sv        # strict Verilator (per-module + shims; scripts/verilator_lint_uvm_strict.sh)"
	@echo "    make lint-uvm-sv-relaxed # single-pass multitop; many warnings waived"
	@echo "    make check-uvm          # check-uvm-mirror + lint-uvm-sv (strict)"
	@echo ""
	@echo "  UVM simulation — Synopsys VCS (requires export UVM_HOME=...):"
	@echo "    make uvm-vcs-simple | uvm-vcs-burst | uvm-vcs-burst-ext | uvm-vcs-parameterized"
	@echo "    make uvm-vcs-simple-ws [READ_WS=N]  # default READ_WS=2"
	@echo "    make uvm-vcs-rand-burst             # constrained-random write+read sequences"
	@echo "    make uvm-vcs-rand-integrity         # write-then-read integrity rounds"
	@echo "    make uvm-vcs-stress [STRESS_N=N]    # three-phase stress (mirrors tb_stress_burst.v)"
	@echo "    make uvm-vcs                        # all 5 directed VCS targets"
	@echo ""
	@echo "  UVM simulation — Cadence Xcelium (requires export UVM_HOME=...):"
	@echo "    make uvm-xcelium-simple | uvm-xcelium-burst | uvm-xcelium-burst-ext | uvm-xcelium-parameterized"
	@echo "    make uvm-xcelium-simple-ws [READ_WS=N]  # default READ_WS=2"
	@echo "    make uvm-xcelium-rand-burst             # constrained-random write+read sequences"
	@echo "    make uvm-xcelium-rand-integrity         # write-then-read integrity rounds"
	@echo "    make uvm-xcelium-stress [STRESS_N=N]    # three-phase stress (mirrors tb_stress_burst.v)"
	@echo "    make uvm-xcelium                        # all 5 directed Xcelium targets"
	@echo ""
	@echo "  Docs:"
	@echo "    make readme-pdf               # README.md -> README.pdf (override README_MD / README_PDF)"
	@echo "    make readme-md-pdfs           # every README.md -> sibling README.pdf"
	@echo "    make md-pdfs                  # every *.md under . (except .git) -> sibling .pdf"
	@echo "    PANDOC_PDF_ENGINE=xelatex     # optional, for richer Unicode/fonts"
	@echo ""
	@echo "  Coverage:"
	@echo "    make cov-report                   # build + run + terminal table + coverage_report.html"
	@echo "    make cov-html                     # cov-report, then open the HTML in a browser"
	@echo "    COV_REPORT_HTML=my.html make cov-report"
	@echo "    make coverage                     # build + run only (produces .info files)"
	@echo "    make stress                       # stress / randomized simulation (n/a stub if none)"
	@echo ""
	@echo "  Performance:"
	@echo "    make perf                         # benchmark burst bridge + terminal table + perf_report.html"
	@echo "    make perf-html                    # perf, then open the HTML in a browser"
	@echo "    PERF_ITERS=20000 make perf        # larger workload for a steadier timing sample"
	@echo ""
	@echo "  Metrics dashboard (aggregate all flows + compare run environments):"
	@echo "    make report                       # run feasible flows -> report/{metrics.json,report.md,report.html}"
	@echo "    make report_check                 # advisory perf/quality threshold gate (not in CI gate)"
	@echo ""
	@echo "  PyUVM:"
	@echo "    make pyuvm                        # run the PyUVM burst testbench (directed + random)"
	@echo "    make pyuvm-waves                  # randomized PyUVM run, dump FST for GTKWave"
	@echo "    make pyuvm-wave-view              # pyuvm-waves, then open the trace in GTKWave"
	@echo "    PYUVM_SEED=<n> make pyuvm-waves   # reproduce a specific random trace"
	@echo ""
	@echo ""
	@echo "  Docker / Railway (license-free UVM on Verilator in a container):"
	@echo "    make railway-run                  # ONE-SHOT: login/link + up + wait for PASS/FAIL"
	@echo "    make docker-uvm-build             # build image (root Dockerfile)"
	@echo "    make docker-uvm-run               # build + run the full UVM gate in a container"
	@echo "    make railway-deploy               # railway up only (needs: railway login && railway link)"
	@echo "    make railway-logs                 # tail the Railway deployment logs"
	@echo "    make check-docker                 # offline plumbing tests (no build/network)"
	@echo "    UVM_IMAGE=name:tag  DOCKER=podman  RAILWAY=railway"
	@echo ""
	@echo "  Other: make lint | make clean | make check-full"
	@echo "  swarm      Swarm A (verification) via Claude Code; swarm-rr = Swarm B (random regression); swarm-dry = show the command"
	@echo "  batch      the Railway batch (docker/entrypoint.sh ci); board = swarm status; heavy T=<t> = one heavy target at a time"
	@echo "  swarm-profile / swarm-kit-check   print .claude/swarm.env / check kit drift (shared kit: markrthomas/dv-swarm-kit)"

# --- tests -------------------------------------------------------------------

test: test-all

test-all: test-simple test-burst test-regblock test-compliance

test-full: test-simple test-burst test-burst-ext test-param test-simple-ws test-compliance

check: lint test-all

check-full: lint test-full

test-regblock: sim_regblock
	$(VVP) sim_regblock

test-simple: sim_simple
	$(VVP) sim_simple

test-simple-ws: sim_simple_ws_$(WAIT_CYCLES)
	$(VVP) sim_simple_ws_$(WAIT_CYCLES)

test-simple-ws-sweep:
	$(MAKE) test-simple-ws WAIT_CYCLES=1
	$(MAKE) test-simple-ws WAIT_CYCLES=2
	$(MAKE) test-simple-ws WAIT_CYCLES=3

test-burst: sim_burst
	$(VVP) sim_burst

test-burst-ext: sim_burst_ext
	$(VVP) sim_burst_ext

# AXI4/APB4 compliance: AW/AR/W VALID conflicts, PSTRB on reads, DECERR W drain.
.PHONY: test-compliance
test-compliance: sim_compl_simple sim_compl_burst
	$(VVP) sim_compl_simple
	$(VVP) sim_compl_burst

test-param: sim_param
	$(VVP) sim_param

check-uvm-mirror:
	python3 $(CURDIR)/scripts/uvm_mirror_check.py --root $(CURDIR)

lint-uvm-sv:
	bash $(CURDIR)/scripts/verilator_lint_uvm_strict.sh

lint-uvm-sv-relaxed:
	$(VERILATOR) --version >/dev/null
	$(VERILATOR) $(VERILATOR_LINT_UVM_RELAXED_FLAGS) $(UVM_SV_LINT_SRCS)

check-uvm: check-uvm-mirror lint-uvm-sv

# --- UVM simulation (VCS + Xcelium) ------------------------------------------
# Requires: export UVM_HOME=/path/to/uvm (must contain src/uvm.sv)

uvm-vcs-simple:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_simple

uvm-vcs-burst:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_burst

uvm-vcs-burst-ext:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_burst_ext

uvm-vcs-simple-ws:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_simple_ws READ_WS=$(READ_WS)

uvm-vcs-parameterized:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_parameterized

uvm-vcs-rand-burst:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_rand_burst

uvm-vcs-rand-integrity:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_rand_integrity

uvm-vcs-stress:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_stress STRESS_N=$(STRESS_N)

uvm-vcs: uvm-vcs-simple uvm-vcs-burst uvm-vcs-burst-ext uvm-vcs-simple-ws uvm-vcs-parameterized

uvm-xcelium-simple:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_simple

uvm-xcelium-burst:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_burst

uvm-xcelium-burst-ext:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_burst_ext

uvm-xcelium-simple-ws:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_simple_ws READ_WS=$(READ_WS)

uvm-xcelium-parameterized:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_parameterized

uvm-xcelium-rand-burst:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_rand_burst

uvm-xcelium-rand-integrity:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_rand_integrity

uvm-xcelium-stress:
	$(MAKE) -C $(CURDIR)/uvm/xcelium sim_stress STRESS_N=$(STRESS_N)

uvm-xcelium: uvm-xcelium-simple uvm-xcelium-burst uvm-xcelium-burst-ext uvm-xcelium-simple-ws uvm-xcelium-parameterized

# --- compile -----------------------------------------------------------------

sim_regblock: $(REGBLOCK_TB) $(REGBLOCK_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $^

sim_simple: $(SIMPLE_TB) $(SIMPLE_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_burst: $(BURST_TB) $(BURST_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_burst_ext: $(BURST_EXT_TB) $(BURST_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_compl_simple: $(COMPL_SIMPLE_TB) $(SIMPLE_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_compl_burst: $(COMPL_BURST_TB) $(BURST_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_simple_ws_%: $(SIMPLE_WS_TB) $(SIMPLE_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -DREAD_WAIT_CYCLES=$* -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_param: $(PARAM_TB) $(BURST_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

sim_stress: $(STRESS_TB) $(BURST_RTL) $(WAVE_MACROS)
	$(IVERILOG) $(IVERILOG_FLAGS) -o $@ $(filter-out $(WAVE_MACROS),$^)

# Run without waveform (fast pass/fail)
test-stress: sim_stress
	$(VVP) sim_stress \
	  +N=$(STRESS_N) +SEED=$(STRESS_SEED) \
	  +WAIT0=$(STRESS_WAIT0) +WAIT1=$(STRESS_WAIT1) +BP=$(STRESS_BP)

# Run with waveform dump (FST for GTKWave / Surfer)
wave-stress: WAVEFILE ?= waves_stress.fst
wave-stress: sim_stress
	$(VVP) sim_stress $(VVP_WAVEFLAGS) \
	  +N=$(STRESS_N) +SEED=$(STRESS_SEED) \
	  +WAIT0=$(STRESS_WAIT0) +WAIT1=$(STRESS_WAIT1) +BP=$(STRESS_BP) \
	  +wave +wavefile=$(WAVEFILE)

# Curated GTKWave save file: top-level DUT interface signals (AXI channels,
# both APB ports, bridge internal state) grouped by function. Opened
# automatically since gtk-stress is the make wave/gtk default (WAVETB=stress).
STRESS_GTKW := $(CURDIR)/test/tb_stress_burst.gtkw

gtk-stress: WAVEFILE ?= waves_stress.fst
gtk-stress: wave-stress
	@printf 'Opening %s in GTKWave (grouped: %s)...\n' "$(WAVEFILE)" "$(STRESS_GTKW)"; \
	command -v "$(GTKWAVE)" >/dev/null 2>&1 || { printf '%s\n' "Missing viewer: install gtkwave or set GTKWAVE=/path/to/gtkwave" >&2; exit 127; }; \
	$(GTKWAVE) $(GTKWAVE_FLAGS) "$(WAVEFILE)" "$(STRESS_GTKW)" &

ifeq ($(WAVETB),simple)
  SIM_BIN := sim_simple
else ifeq ($(WAVETB),burst)
  SIM_BIN := sim_burst
else ifeq ($(WAVETB),burst-ext)
  SIM_BIN := sim_burst_ext
else ifeq ($(WAVETB),simple-ws)
  SIM_BIN := sim_simple_ws_$(WAIT_CYCLES)
else ifeq ($(WAVETB),param)
  SIM_BIN := sim_param
else ifeq ($(WAVETB),stress)
  SIM_BIN := sim_stress
else
  $(error Unknown WAVETB '$(WAVETB)'. Use: simple burst burst-ext simple-ws param stress)
endif

# Unified waves default (depends on WAVETB). Keep this target-specific so the
# explicit wave-* targets can use their own WAVEFILE defaults.
ifeq ($(WAVETB),simple)
  waves: WAVEFILE ?= waves_simple.$(WAVEFMT)
else ifeq ($(WAVETB),burst)
  waves: WAVEFILE ?= waves_burst.$(WAVEFMT)
else ifeq ($(WAVETB),burst-ext)
  waves: WAVEFILE ?= waves_burst_ext.$(WAVEFMT)
else ifeq ($(WAVETB),simple-ws)
  waves: WAVEFILE ?= waves_simple_ws.$(WAVEFMT)
else ifeq ($(WAVETB),param)
  waves: WAVEFILE ?= waves_param.$(WAVEFMT)
else ifeq ($(WAVETB),stress)
  waves: WAVEFILE ?= waves_stress.$(WAVEFMT)
endif

sim: $(SIM_BIN)
	@echo "Built $(SIM_BIN)"

# --- waves -------------------------------------------------------------------

# Dump only (DV_STANDARDS.md `waves`). Override path: make waves WAVEFILE=mytrace.fst
waves: $(SIM_BIN)
	$(VVP) $(SIM_BIN) $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

# `make wave`: one random test end to end (DV_STANDARDS.md `wave`). With the
# default WAVETB=stress it runs tb_stress_burst with a fresh random STRESS_SEED
# (printed; STRESS_SEED=<n> replays), dumps waves_stress.fst, reports PASS/FAIL
# from the log and opens GTKWave with test/tb_stress_burst.gtkw, zoomed to fit
# (test/zoom_full.tcl). Other WAVETB values dump that directed TB and open it
# without a layout. Waves open on a FAIL too; no gtkwave on PATH is a clean skip.
WAVE_SEED := $(if $(filter command line environment,$(origin STRESS_SEED)),$(STRESS_SEED),$(shell echo $$(( $$(od -An -N4 -tu4 /dev/urandom) % 2147483646 + 1 ))))
ifeq ($(WAVETB),stress)
WAVE_OUT  := waves_stress.fst
WAVE_GTKW := $(STRESS_GTKW)
else
WAVE_OUT  := waves_$(subst -,_,$(WAVETB)).fst
WAVE_GTKW :=
endif
wave:
ifeq ($(WAVETB),stress)
	@echo "[WAVE] tb_stress_burst with random seed: STRESS_SEED=$(WAVE_SEED)"
	@$(MAKE) --no-print-directory wave-stress STRESS_SEED=$(WAVE_SEED) WAVEFILE=$(WAVE_OUT) | tee waves_stress.log
	@if grep -q "STRESS PASS" waves_stress.log; then echo "[WAVE] PASS (STRESS_SEED=$(WAVE_SEED))"; \
	else echo "[WAVE] *** TEST FAILED (STRESS_SEED=$(WAVE_SEED)) — opening waves for debug ***"; fi
else
	@$(MAKE) --no-print-directory waves WAVEFMT=fst WAVEFILE=$(WAVE_OUT)
endif
	@if command -v "$(GTKWAVE)" >/dev/null 2>&1; then \
		echo "[WAVE] opening $(WAVE_OUT) $(if $(WAVE_GTKW),with $(notdir $(WAVE_GTKW)))"; \
		exec $(GTKWAVE) $(GTKWAVE_FLAGS) -S test/zoom_full.tcl "$(WAVE_OUT)" $(WAVE_GTKW); \
	else \
		echo "[WAVE] gtkwave not on PATH — dump is at $(WAVE_OUT)"; \
	fi

wave-simple: WAVEFILE ?= waves_simple.$(WAVEFMT)
wave-simple: sim_simple
	$(VVP) sim_simple $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

wave-burst: WAVEFILE ?= waves_burst.$(WAVEFMT)
wave-burst: sim_burst
	$(VVP) sim_burst $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

wave-burst-ext: WAVEFILE ?= waves_burst_ext.$(WAVEFMT)
wave-burst-ext: sim_burst_ext
	$(VVP) sim_burst_ext $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

wave-simple-ws: WAVEFILE ?= waves_simple_ws.$(WAVEFMT)
wave-simple-ws: sim_simple_ws_$(WAIT_CYCLES)
	$(VVP) sim_simple_ws_$(WAIT_CYCLES) $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

wave-param: WAVEFILE ?= waves_param.$(WAVEFMT)
wave-param: sim_param
	$(VVP) sim_param $(VVP_WAVEFLAGS) +wave +wavefile=$(WAVEFILE)

# Launch viewer after a wave-* target (simulation must have written $(WAVEFILE)).
GTK_OPEN = @printf 'Opening %s in GTKWave...\n' "$(WAVEFILE)"; \
	command -v "$(GTKWAVE)" >/dev/null 2>&1 || { printf '%s\n' "Missing viewer: install gtkwave or set GTKWAVE=/path/to/gtkwave" >&2; exit 127; }; \
	$(GTKWAVE) $(GTKWAVE_FLAGS) "$(WAVEFILE)" &

gtk-simple: WAVEFILE ?= waves_simple.$(WAVEFMT)
gtk-simple: wave-simple
	$(GTK_OPEN)

gtk-burst: WAVEFILE ?= waves_burst.$(WAVEFMT)
gtk-burst: wave-burst
	$(GTK_OPEN)

gtk-burst-ext: WAVEFILE ?= waves_burst_ext.$(WAVEFMT)
gtk-burst-ext: wave-burst-ext
	$(GTK_OPEN)

gtk-simple-ws: WAVEFILE ?= waves_simple_ws.$(WAVEFMT)
gtk-simple-ws: wave-simple-ws
	$(GTK_OPEN)

gtk-param: WAVEFILE ?= waves_param.$(WAVEFMT)
gtk-param: wave-param
	$(GTK_OPEN)

# Dispatch to gtk-simple, gtk-burst, ... (avoids duplicating per-bench rules).
gtk:
	$(MAKE) gtk-$(WAVETB)

%.pdf: %.md
	@command -v $(PANDOC) >/dev/null 2>&1 || \
		{ printf '%s\n' "Missing pandoc (https://pandoc.org/installing.html). On Debian/Ubuntu: sudo apt install pandoc texlive-latex-recommended texlive-fonts-recommended." >&2; exit 127; }
	@command -v $(PANDOC_PDF_ENGINE) >/dev/null 2>&1 || \
		{ printf '%s\n' "Missing PDF engine '$(PANDOC_PDF_ENGINE)' on PATH. Install TeX Live or set PANDOC_PDF_ENGINE=wkhtmltopdf (wkhtmltopdf must be installed)" >&2; exit 127; }
	$(PANDOC) $(PANDOC_PDF_VARS) --resource-path=$(dir $(abspath $<)):$(CURDIR) --pdf-engine=$(PANDOC_PDF_ENGINE) $< -o $@

md-pdfs: $(ALL_MD_PDF)

readme-md-pdfs: $(ALL_README_PDF)

readme-pdf: $(README_PDF)

# Custom README output path (when it is not the usual sibling of README_MD)
ifneq ($(README_PDF),$(README_PDF_DEFAULT))
$(README_PDF): $(README_MD)
	@command -v $(PANDOC) >/dev/null 2>&1 || \
		{ printf '%s\n' "Missing pandoc (https://pandoc.org/installing.html). On Debian/Ubuntu: sudo apt install pandoc texlive-latex-recommended texlive-fonts-recommended." >&2; exit 127; }
	@command -v $(PANDOC_PDF_ENGINE) >/dev/null 2>&1 || \
		{ printf '%s\n' "Missing PDF engine '$(PANDOC_PDF_ENGINE)' on PATH. Install TeX Live or set PANDOC_PDF_ENGINE=wkhtmltopdf (wkhtmltopdf must be installed)" >&2; exit 127; }
	$(PANDOC) $(PANDOC_PDF_VARS) --resource-path=$(dir $(abspath $<)):$(CURDIR) --pdf-engine=$(PANDOC_PDF_ENGINE) $< -o $@
endif

# --- standard DV gate targets (consistent with other RTL repos) --------------

# lint: iverilog -Wall across all TBs, then Verilator RTL-only lint.
# Add Verilator pass after existing iverilog checks.
lint: _lint_iverilog _lint_verilator

_lint_iverilog:
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_simple_w $(SIMPLE_TB) $(SIMPLE_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -DREAD_WAIT_CYCLES=$(WAIT_CYCLES) -o /tmp/sim_simple_ws_w $(SIMPLE_WS_TB) $(SIMPLE_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_burst_w $(BURST_TB) $(BURST_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_burst_ext_w $(BURST_EXT_TB) $(BURST_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_param_w $(PARAM_TB) $(BURST_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_regblock_w $(REGBLOCK_TB) $(REGBLOCK_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_compl_simple_w $(COMPL_SIMPLE_TB) $(SIMPLE_RTL)
	$(IVERILOG) $(IVERILOG_FLAGS) -o /tmp/sim_compl_burst_w $(COMPL_BURST_TB) $(BURST_RTL)

_lint_verilator:
	@if command -v $(VERILATOR) >/dev/null 2>&1; then \
		echo "[LINT] Verilator RTL lint..."; \
		$(VERILATOR) --lint-only -Wall -Wno-DECLFILENAME $(SIMPLE_RTL); \
		$(VERILATOR) --lint-only -Wall -Wno-DECLFILENAME $(BURST_RTL); \
		$(VERILATOR) --lint-only -Wall -Wno-DECLFILENAME $(REGBLOCK_RTL); \
	else \
		echo "[LINT] verilator not on PATH — skipping RTL lint"; \
	fi

# regress: fast CI gate — lint + directed simulation (simple + burst).
regress: _lint_iverilog _lint_verilator test-all
	@echo "[REGRESS] lint + directed sim PASSED"

# syn: T1 synthesizability gate (Yosys, OSS pathfinder — no PDK needed).
#      Synthesizes both bridge tops to generic gates and asserts the design is
#      latch-free; writes a cell/flop inventory to syn/reports/. Timing/STA/PPA
#      are collateral (syn/constraints, syn/sta) that run where a PDK exists.
#      Part of the tapeout-readiness program — see syn/SIGNOFF.md.
.PHONY: syn
syn:
	@command -v yosys >/dev/null 2>&1 || { echo "[SYN] yosys not on PATH — skipping"; exit 0; }
	@bash $(CURDIR)/syn/synth.sh

# T4 DFT scan-readiness audit (OSS pathfinder, Yosys): latch-free + no comb loops +
# scan-planning inventory. Scan insertion + ATPG are needs-license (syn/dft/DFT_PLAN.md).
.PHONY: dft
dft:
	@command -v yosys >/dev/null 2>&1 || { echo "[DFT] yosys not on PATH — skipping"; exit 0; }
	@bash $(CURDIR)/syn/dft/scan_readiness.sh

# T3 low-power UPF consistency lint (OSS pathfinder, tclsh). Power-aware sim / LEC are
# needs-license (VCS -upf; syn/lp/LP_PLAN.md).
.PHONY: lp
lp:
	@command -v tclsh >/dev/null 2>&1 || { echo "[LP] tclsh not on PATH — skipping"; exit 0; }
	@tclsh $(CURDIR)/syn/lp/upf_lint.tcl $(CURDIR)/syn/lp/axi_apb.upf

# T6 GLS (OSS pathfinder, Yosys + Icarus): zero-delay gate-level sim of the synthesized
# netlist against the self-checking directed TBs. SDF-timing GLS + real PPA are needs-pdk
# (syn/gls/T6_PLAN.md).
.PHONY: gls
gls:
	@command -v yosys >/dev/null 2>&1 || { echo "[GLS] yosys not on PATH — skipping"; exit 0; }
	@bash $(CURDIR)/syn/gls/gls.sh

# T6 PPA proxy baseline (OSS, technology-independent): generic cell/flop count + logic
# depth. Real node PPA (ns/mW/um^2) is needs-pdk (syn/ppa/PPA_PLAN.md).
.PHONY: ppa
# sky130 silicon run (needs Docker + LibreLane + network; CI: .github/workflows/silicon.yml)
.PHONY: pnr gls-sky130
pnr:
	@for t in $(or $(TOP),axi4_to_apb4_2x_simple axi4_to_apb4_2x_burst); do bash $(CURDIR)/syn/pnr/run_pnr.sh $$t || exit 1; done
gls-sky130:
	@for t in $(or $(TOP),axi4_to_apb4_2x_simple axi4_to_apb4_2x_burst); do bash $(CURDIR)/syn/pnr/gls_sky130.sh $$t || exit 1; done

ppa:
	@command -v yosys >/dev/null 2>&1 || { echo "[PPA] yosys not on PATH — skipping"; exit 0; }
	@bash $(CURDIR)/syn/ppa/ppa.sh

# T7 packaging gate (OSS pathfinder, xmllint): validates the IP-XACT (IEEE 1685-2014)
# component descriptions in pkg/ip-xact/ — well-formed + structural + a hard check that the
# model ports match the RTL (fails on drift). Full XSD validation: IPXACT_XSD=... make pkg.
.PHONY: pkg
pkg:
	@command -v xmllint >/dev/null 2>&1 || { echo "[PKG] xmllint not on PATH — skipping"; exit 0; }
	@bash $(CURDIR)/pkg/check_ipxact.sh

# T7 full XSD validation: fetch the IEEE 1685-2014 schema (needs network; tries
# Accellera, then eda.org, then a pinned GitHub copy, every file checked against
# pkg/ip-xact/schema/ieee-1685-2014.sha256), then run the pkg gate against it. Strict by default: if the schema host is
# unavailable this FAILS. With XSD_HOST_OPTIONAL=1 (PR CI only) an unavailable
# host is reported as "XSD NOT RUN" (a GitHub warning, never a pass) and the
# target exits 0; schema *validation errors* always fail. The Release workflow
# runs it strict, so no release is published without full XSD validation.
IPXACT_XSD_DIR ?= $(CURDIR)/.cache/ipxact-1685-2014
.PHONY: pkg-xsd
pkg-xsd:
	@python3 $(CURDIR)/scripts/fetch_ipxact_xsd.py $(IPXACT_XSD_DIR); rc=$$?; \
	if [ $$rc -eq 3 ] && [ "$(XSD_HOST_OPTIONAL)" = "1" ]; then \
		echo "::warning title=IP-XACT XSD NOT RUN::schema host unavailable; IP-XACT was NOT schema-validated in this run (not a pass). Releases still require it."; \
		echo "[PKG] XSD schema validation: NOT RUN (schema host unavailable) — this is 'not run', not a pass."; \
		exit 0; \
	elif [ $$rc -eq 1 ]; then \
		echo "[PKG] XSD schema validation: FAIL — schema integrity check (pinned SHA-256 mismatch)"; exit 1; \
	elif [ $$rc -ne 0 ]; then \
		echo "[PKG] XSD schema validation: FAIL — could not obtain the 1685-2014 schema (rc=$$rc)"; exit 1; \
	fi; \
	IPXACT_XSD=$(IPXACT_XSD_DIR)/index.xsd bash $(CURDIR)/pkg/check_ipxact.sh

# T7 release bundle (pkg/RELEASE.md): dist/axi4-to-2apbs-<VERSION>.tar.gz + MANIFEST.json.
# Gate reports present under syn/**/reports/ are archived in the bundle, so run
# `make syn dft gls ppa` first for a sign-off release.
RELEASE_OUT ?= dist
.PHONY: release release-verify release-check
release:
	@test -n "$(VERSION)" || { echo "usage: make release VERSION=x.y.z"; exit 2; }
	python3 $(CURDIR)/scripts/make_release.py --version $(VERSION) --out $(RELEASE_OUT) $(if $(ALLOW_DIRTY),--allow-dirty)

release-verify:
	@test -n "$(VERSION)" || { echo "usage: make release-verify VERSION=x.y.z"; exit 2; }
	python3 $(CURDIR)/scripts/make_release.py --verify $(RELEASE_OUT)/axi4-to-2apbs-$(VERSION).tar.gz

# CI check: build twice (must be byte-identical), then verify against the manifest.
release-check:
	python3 $(CURDIR)/scripts/make_release.py --version 0.0.0-ci --out /tmp/rel-a $(if $(ALLOW_DIRTY),--allow-dirty)
	python3 $(CURDIR)/scripts/make_release.py --version 0.0.0-ci --out /tmp/rel-b $(if $(ALLOW_DIRTY),--allow-dirty)
	cmp /tmp/rel-a/axi4-to-2apbs-0.0.0-ci.tar.gz /tmp/rel-b/axi4-to-2apbs-0.0.0-ci.tar.gz && echo "[REL] reproducible: two builds are byte-identical"
	python3 $(CURDIR)/scripts/make_release.py --verify /tmp/rel-a/axi4-to-2apbs-0.0.0-ci.tar.gz

COV_REPORT_HTML ?= coverage_report.html

# Performance benchmark (optimized Verilator model of the burst bridge).
PERF_DIR         := obj_dir_perf
PERF_REPORT_HTML ?= perf_report.html
PERF_METRICS     ?= perf_metrics.txt
PERF_ITERS       ?= 4000

# coverage: Verilator --coverage for all three RTL blocks.
coverage: _cov_simple _cov_burst _cov_regblock
	@echo "[COVERAGE] Done. Wrote coverage_simple.info, coverage_burst.info, coverage_regblock.info."

# cov-report: run coverage then render terminal summary + self-contained HTML report.
cov-report: coverage
	python3 $(CURDIR)/scripts/cov_report.py \
		--root $(CURDIR) \
		--out $(COV_REPORT_HTML) \
		coverage_simple.info coverage_burst.info coverage_regblock.info

# cov-html: build the coverage HTML report and open it in a browser.
cov-html: cov-report
	bash $(CURDIR)/scripts/open_report.sh $(COV_REPORT_HTML)

# perf: build an optimized Verilator model of the burst bridge, run the
#       benchmark workload, and render a terminal + self-contained HTML report
#       (simulation speed + design cycles-per-beat / sustained bandwidth).
#       Override the workload size with:  PERF_ITERS=20000 make perf
perf:
	@command -v $(VERILATOR) >/dev/null 2>&1 || { echo "[PERF] verilator not on PATH; skipping"; exit 0; }
	rm -rf $(PERF_DIR)
	$(VERILATOR) -cc $(BURST_RTL) --top-module axi4_to_apb4_2x_burst \
		--Mdir $(PERF_DIR) -Wno-DECLFILENAME -Wall -Wno-fatal -O3 -CFLAGS -O2
	$(MAKE) -C $(PERF_DIR) -f Vaxi4_to_apb4_2x_burst.mk
	g++ -O2 -o $(PERF_DIR)/sim_perf \
		sim_main_perf.cpp $(PERF_DIR)/Vaxi4_to_apb4_2x_burst__ALL.a \
		-I$(PERF_DIR) -I$(VERILATOR_INC) -I$(VERILATOR_INC)/vltstd \
		$(VERILATOR_CPP) -pthread -lm
	$(PERF_DIR)/sim_perf $(PERF_ITERS) | tee $(PERF_METRICS)
	python3 $(CURDIR)/scripts/perf_report.py $(PERF_METRICS) --out $(PERF_REPORT_HTML)

# perf-html: run the performance benchmark and open the HTML report in a browser.
perf-html: perf
	bash $(CURDIR)/scripts/open_report.sh $(PERF_REPORT_HTML)

_cov_simple:
	@command -v $(VERILATOR) >/dev/null 2>&1 || { echo "[COVERAGE] verilator not on PATH; skipping"; exit 0; }
	rm -rf $(COV_DIR_SIMPLE)
	$(VERILATOR) --coverage -cc $(SIMPLE_RTL) --top-module axi4_to_apb4_2x_simple \
		--Mdir $(COV_DIR_SIMPLE) -Wno-DECLFILENAME -Wall -Wno-fatal
	$(MAKE) -C $(COV_DIR_SIMPLE) -f Vaxi4_to_apb4_2x_simple.mk
	g++ -DVM_COVERAGE=1 -o $(COV_DIR_SIMPLE)/sim_simple \
		sim_main_simple.cpp $(COV_DIR_SIMPLE)/Vaxi4_to_apb4_2x_simple__ALL.a \
		-I$(COV_DIR_SIMPLE) -I$(VERILATOR_INC) -I$(VERILATOR_INC)/vltstd \
		$(VERILATOR_CPP) -pthread -lm
	cd $(COV_DIR_SIMPLE) && ./sim_simple
	@if command -v verilator_coverage >/dev/null 2>&1; then \
		verilator_coverage -write-info coverage_simple.info $(COV_DIR_SIMPLE)/coverage.dat; \
		echo "[COVERAGE] simple: coverage_simple.info written"; \
	else \
		echo "[COVERAGE] simple: coverage.dat in $(COV_DIR_SIMPLE) (install verilator for lcov export)"; \
	fi

_cov_burst:
	@command -v $(VERILATOR) >/dev/null 2>&1 || { echo "[COVERAGE] verilator not on PATH; skipping"; exit 0; }
	rm -rf $(COV_DIR_BURST)
	$(VERILATOR) --coverage -cc $(BURST_RTL) --top-module axi4_to_apb4_2x_burst \
		--Mdir $(COV_DIR_BURST) -Wno-DECLFILENAME -Wall -Wno-fatal
	$(MAKE) -C $(COV_DIR_BURST) -f Vaxi4_to_apb4_2x_burst.mk
	g++ -DVM_COVERAGE=1 -o $(COV_DIR_BURST)/sim_burst \
		sim_main_burst.cpp $(COV_DIR_BURST)/Vaxi4_to_apb4_2x_burst__ALL.a \
		-I$(COV_DIR_BURST) -I$(VERILATOR_INC) -I$(VERILATOR_INC)/vltstd \
		$(VERILATOR_CPP) -pthread -lm
	cd $(COV_DIR_BURST) && ./sim_burst
	@if command -v verilator_coverage >/dev/null 2>&1; then \
		verilator_coverage -write-info coverage_burst.info $(COV_DIR_BURST)/coverage.dat; \
		echo "[COVERAGE] burst: coverage_burst.info written"; \
	else \
		echo "[COVERAGE] burst: coverage.dat in $(COV_DIR_BURST) (install verilator for lcov export)"; \
	fi

_cov_regblock:
	@command -v $(VERILATOR) >/dev/null 2>&1 || { echo "[COVERAGE] verilator not on PATH; skipping"; exit 0; }
	rm -rf $(COV_DIR_RB)
	$(VERILATOR) --coverage -cc $(REGBLOCK_RTL) --top-module axi3lite_regblock \
		--Mdir $(COV_DIR_RB) -Wno-DECLFILENAME -Wall -Wno-fatal
	$(MAKE) -C $(COV_DIR_RB) -f Vaxi3lite_regblock.mk
	g++ -DVM_COVERAGE=1 -o $(COV_DIR_RB)/sim_regblock \
		sim_main_regblock.cpp $(COV_DIR_RB)/Vaxi3lite_regblock__ALL.a \
		-I$(COV_DIR_RB) -I$(VERILATOR_INC) -I$(VERILATOR_INC)/vltstd \
		$(VERILATOR_CPP) -pthread -lm
	cd $(COV_DIR_RB) && ./sim_regblock
	@if command -v verilator_coverage >/dev/null 2>&1; then \
		verilator_coverage -write-info coverage_regblock.info $(COV_DIR_RB)/coverage.dat; \
		echo "[COVERAGE] regblock: coverage_regblock.info written"; \
	else \
		echo "[COVERAGE] regblock: coverage.dat in $(COV_DIR_RB) (install verilator for lcov export)"; \
	fi

# UVM regblock targets (requires export UVM_HOME=...)
uvm-vcs-regblock-hw-reset:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_regblock_hw_reset

uvm-vcs-regblock-bit-bash:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_regblock_bit_bash

uvm-vcs-regblock-reg-access:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_regblock_reg_access

uvm-vcs-regblock-directed:
	$(MAKE) -C $(CURDIR)/uvm/vcs sim_regblock_directed

# formal: SymbiYosys formal proofs in verification/formal/.
#         Proves APB4 handshake timing, mutual exclusion, BVALID/RVALID
#         cleanup, BID/RID correctness, RLAST placement, and DECERR behavior
#         for both the simple and burst bridge variants.
formal:
	@if command -v sby >/dev/null 2>&1; then \
		$(MAKE) -C $(CURDIR)/verification/formal; \
	else \
		echo "[FORMAL] sby not found; install SymbiYosys (OSS CAD Suite) to run formal"; \
		echo "         Properties are in verification/formal/apb4_simple_props.sv"; \
		exit 0; \
	fi

# cocotb: Python-based OSS UVM-equivalent tests (Icarus + cocotb).
#         Requires: pip install cocotb  (no VCS needed).
cocotb: cocotb-regblock
	$(MAKE) -C $(CURDIR)/cocotb

cocotb-regblock:
	$(MAKE) -C $(CURDIR)/cocotb/regblock

# --- PyUVM testbench targets -------------------------------------------------
PYUVM_WAVE_FST  := $(CURDIR)/cocotb/pyuvm_waves/sim_build/axi4_to_apb4_2x_burst.fst
PYUVM_WAVE_GTKW := $(CURDIR)/cocotb/pyuvm_waves/pyuvm_burst.gtkw

# pyuvm: run the PyUVM burst testbench (directed + constrained-random).
pyuvm:
	$(MAKE) -C $(CURDIR)/cocotb/pyuvm_burst

# pyuvm-waves: run the randomized PyUVM test with waveform capture (FST).
#              Reproduce a specific trace with:  PYUVM_SEED=<n> make pyuvm-waves
pyuvm-waves:
	$(MAKE) -C $(CURDIR)/cocotb/pyuvm_waves WAVES=1
	@echo "[PYUVM] wave written: $(PYUVM_WAVE_FST)"

# pyuvm-wave-view: (re)generate the randomized trace and open it in GTKWave
#                  with the grouped-signal save file (pyuvm_burst.gtkw).
pyuvm-wave-view: pyuvm-waves
	@command -v $(GTKWAVE) >/dev/null 2>&1 || { echo "[PYUVM] $(GTKWAVE) not on PATH; open $(PYUVM_WAVE_FST) with $(PYUVM_WAVE_GTKW)"; exit 0; }
	$(GTKWAVE) $(GTKWAVE_FLAGS) $(PYUVM_WAVE_FST) $(PYUVM_WAVE_GTKW) >/dev/null 2>&1 &

# ci: comprehensive local run — regress + coverage check + UVM mirror + cocotb.
ci: regress coverage check-uvm-mirror cocotb
	@echo "[CI] All gates passed."

# --- Docker / Railway: license-free UVM on Verilator in a container ----------
# Builds an image with UVM-capable Verilator 5.050 + the bundled UVM library
# (root Dockerfile) whose entrypoint runs the full UVM gate (make -C uvm/vlt ci).
# Useful where the local host lacks the RAM for the --binary build: run it on
# Railway (or any container host) instead. See uvm/vlt/README.md.
DOCKER         ?= docker
RAILWAY        ?= railway
UVM_IMAGE      ?= ip-axi-2apbs-uvm:latest
UVM_DOCKERFILE := Dockerfile
RAILWAY_WATCH  := docker/railway-watch.sh

docker-uvm-build:
	@command -v $(DOCKER) >/dev/null 2>&1 || { echo "[DOCKER] '$(DOCKER)' not found; install Docker or Podman (or set DOCKER=)"; exit 127; }
	$(DOCKER) build -f $(UVM_DOCKERFILE) -t $(UVM_IMAGE) .

# NOTE: the --binary build is RAM-heavy; on a small (~8 GB) host this can OOM.
# The point of this path is to run it on a RAM-generous host (Railway).
docker-uvm-run: docker-uvm-build
	$(DOCKER) run --rm $(UVM_IMAGE)

railway-deploy:
	@command -v $(RAILWAY) >/dev/null 2>&1 || { echo "[RAILWAY] '$(RAILWAY)' CLI not found: https://docs.railway.com/guides/cli"; exit 127; }
	@echo "[RAILWAY] Deploying via $(UVM_DOCKERFILE) (.railway/railway.ts). Requires: railway login && railway link."
	$(RAILWAY) up

railway-logs:
	@command -v $(RAILWAY) >/dev/null 2>&1 || { echo "[RAILWAY] '$(RAILWAY)' CLI not found: https://docs.railway.com/guides/cli"; exit 127; }
	$(RAILWAY) logs

# One command, end to end: ensure the CLI is present + authenticated + linked,
# upload/build the image and run the UVM gate in the cloud, then tail the run's
# logs.  First run prompts for login/link (interactive); afterwards it is
# non-interactive.  BUILD_JOBS=1 is baked into the image, so no variables need
# setting; the ~8 GB RAM floor is a one-time dashboard setting (the service's
# Settings -> Resource Limits) — see uvm/vlt/README.md.  A green run ends with
# `PASS:` / 0 UVM_ERROR lines and the container exits 0 (Railway: "Completed").
railway-run:
	@command -v $(RAILWAY) >/dev/null 2>&1 || { echo "[RAILWAY] '$(RAILWAY)' CLI not found: https://docs.railway.com/guides/cli"; exit 127; }
	@$(RAILWAY) whoami   >/dev/null 2>&1 || $(RAILWAY) login
	@$(RAILWAY) status   >/dev/null 2>&1 || $(RAILWAY) link
	@echo "[RAILWAY] Uploading + building $(UVM_DOCKERFILE), then running the UVM gate (build logs at the URL below)..."
	$(RAILWAY) up --detach
	@echo "[RAILWAY] Deploy queued; watching for completion — returns to your prompt with PASS/FAIL when the run ends."
	@RAILWAY='$(RAILWAY)' bash $(RAILWAY_WATCH)

# Offline tests for the Docker/Railway plumbing (no Docker build, no network):
# script syntax, railway-watch classifier self-test, entrypoint dispatch/preflight
# with a mocked make, and a railway-run parse check.  Run in CI (docker-plumbing.yml).
check-docker:
	bash docker/plumbing-test.sh

# ---- Unified metrics dashboard (PLAN item 8) --------------------------------
# Aggregate coverage + UVM tops + cocotb + formal + perf, and compare/contrast
# run environments (local/container/railway/ci), into report/{metrics.json,
# report.md,report.html}.  Runs the *feasible* flows first (each tolerant of a
# missing tool); UVM per-top metrics come from uvm/vlt/obj/<top>/run.log (from a
# prior local top run, or CI/container env-*.json fragments — the heavy UVM
# --binary build itself is not run here, it OOMs an ~8 GB host).
REPORT_DIR ?= report
GEN_REPORT := scripts/gen_report.py
report:
	@mkdir -p $(REPORT_DIR)/logs
	@echo "[report] 1/4 coverage ..."
	-$(MAKE) coverage
	@echo "[report] 2/4 cocotb ..."
	-$(MAKE) cocotb
	@echo "[report] 3/4 formal ..."
	-$(MAKE) formal 2>&1 | tee $(REPORT_DIR)/logs/formal.log
	@echo "[report] 4/4 perf ..."
	-$(MAKE) perf
	@echo "[report] aggregating -> $(REPORT_DIR)/{metrics.json,report.md,report.html}"
	python3 $(GEN_REPORT) --root $(CURDIR) --out $(CURDIR)/$(REPORT_DIR)

# Advisory perf/quality gate over report/metrics.json (run after `make report`).
# NOT part of the required `ci` gate — a sim wobble / partial run must not red it.
report_check:
	python3 $(GEN_REPORT) --out $(CURDIR)/$(REPORT_DIR) --check scripts/report_thresholds.json

.PHONY: regress coverage cov-report cov-html perf perf-html pyuvm pyuvm-waves pyuvm-wave-view _cov_simple _cov_burst formal ci _lint_iverilog _lint_verilator \
	docker-uvm-build docker-uvm-run railway-deploy railway-logs railway-run check-docker report report_check

clean:
	rm -f sim_simple sim_burst sim_burst_ext sim_simple_ws_* sim_param sim_stress sim_regblock sim_compl_simple sim_compl_burst \
		waves_*.fst waves_*.vcd waves_stress.log burst.vcd param.vcd $(ALL_MD_PDF) \
		coverage_simple.info coverage_burst.info coverage_regblock.info $(COV_REPORT_HTML) \
		$(PERF_REPORT_HTML) $(PERF_METRICS)
	rm -rf $(COV_DIR_SIMPLE) $(COV_DIR_BURST) $(COV_DIR_RB) $(PERF_DIR) $(REPORT_DIR)
	$(MAKE) -C $(CURDIR)/verification/formal clean 2>/dev/null || true
	$(MAKE) -C $(CURDIR)/uvm/vcs clean 2>/dev/null || true
	$(MAKE) -C $(CURDIR)/uvm/xcelium clean 2>/dev/null || true

# Standard DV target (DV_STANDARDS.md): stress = randomized burst stress sim
.PHONY: stress
stress: test-stress

# shared swarm/infra targets (markrthomas/dv-swarm-kit)
include swarm.mk

# shared DV metrics targets: metrics dashboard rr-metrics railway-import (markrthomas/dv-swarm-kit)
include metrics/metrics.mk
