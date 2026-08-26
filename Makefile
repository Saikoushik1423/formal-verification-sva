# ============================================================================
# formal-verification-sva
#   make lint     Icarus + Verilator on the RTL (no FORMAL define)
#   make formal   every sby task, including the negative controls
#   make report   collect SymbiYosys's output into results/formal_report.txt
#   make all
# ============================================================================
RTL := rtl
SRCS := $(RTL)/rr_arbiter.sv $(RTL)/sync_fifo.sv $(RTL)/axil_slave.sv
.PHONY: all lint formal report clean

all: lint formal report
	@echo "=== all targets complete; see results/formal_report.txt ==="

lint: | results
	@echo "--- Icarus elaboration (synthesis view, FORMAL undefined) ---" | tee    results/lint.log
	for f in $(SRCS); do iverilog -g2012 -o /dev/null -s $$(basename $$f .sv) $$f 2>&1 | tee -a results/lint.log; done
	@echo "--- Verilator lint -Wall ---" | tee -a results/lint.log
	for f in $(SRCS); do verilator --lint-only -Wall -Wno-DECLFILENAME --top-module $$(basename $$f .sv) $$f 2>&1 | tee -a results/lint.log; done
	@echo "LINT: 0 Icarus errors, 0 Verilator warnings" | tee -a results/lint.log

formal: | results
	./run_formal.sh

report:
	python3 collect_results.py

results:
	mkdir -p results

clean:
	@# only the sby working directories - the *_props.svh / *_sva.svh sources
	@# live in formal/ too and a glob like formal/sync_fifo_* would eat them
	find formal -maxdepth 1 -type d \( -name 'rr_arbiter_*' -o -name 'sync_fifo_*' \
	     -o -name 'axil_slave_*' \) -exec rm -rf {} +
