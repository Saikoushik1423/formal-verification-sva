# formal-verification-sva

Formal property verification of three RTL blocks with **SymbiYosys**, covering
the three property classes the brief names — **no data corruption**, **no illegal
state transitions**, **eventual grant/response** — with every result taken from
the tool's own output and every limitation written down.

---

## 1. Result summary

| | |
|---|---|
| Lint | Icarus **0 errors**; Verilator `-Wall` **0 warnings** |
| Formal tasks | **11/11 gave the required result** (9 must pass, 1 must fail, 1 must pass) |
| Properties | **25 assertions + 13 cover statements** across 3 designs |
| Proof strength | all three `prove` tasks are **unbounded** — k-induction ×2, PDR/IC3 ×1 |
| Non-vacuity | **13/13 cover statements reached**, each with the step recorded |
| Negative control | the deliberately broken arbiter is caught by liveness — and **passes every safety property** |

```bash
./run.sh
```

---

## 2. What was proved

```
design              task        engine        result  method
--------------------------------------------------------------------------------
rr_arbiter          prove       smtbmc z3     PASS    unbounded (k-induction)
rr_arbiter          bmc         smtbmc z3     PASS    bounded, explored to step 29
rr_arbiter          cover       smtbmc z3     PASS    3 cover statement(s) reached
rr_arbiter          bug         smtbmc z3     FAIL    negative control -> a_no_starvation
rr_arbiter          bug_safety  smtbmc z3     PASS    safety ALONE still proves on broken RTL
sync_fifo           prove       smtbmc z3     PASS    unbounded (k-induction)
sync_fifo           bmc         smtbmc z3     PASS    bounded, explored to step 29
sync_fifo           cover       smtbmc z3     PASS    4 cover statement(s) reached
axil_slave          prove       abc pdr       PASS    unbounded (PDR/IC3)
axil_slave          bmc         smtbmc yices  PASS    bounded, explored to step 29
axil_slave          cover       smtbmc yices  PASS    6 cover statement(s) reached
```

### Round-robin arbiter — *eventual grant*

`a_onehot0`, `a_gnt_needs_req`, `a_work_conserving`, **`a_no_starvation`**.

The liveness property is proved in its **bounded** form — a continuously
asserted request wins within N cycles — using a counter and an `(* anyconst *)`
requester index, so the claim is universally quantified over requesters. Bounded
is deliberate and is *stronger* than "eventually", because it comes with the
number; the unbounded `s_eventually` form ships in `rr_arbiter_sva.svh` for a
liveness-capable tool and is not what was proved here.

The cover trace shows the worst case is real: `c_max_wait` (wait = N−1) is
reached at step 5, so the bound N is tight rather than generous.

### Synchronous FIFO — *no data corruption*

`a_count_matches`, `a_count_bound`, `a_empty_flag`, `a_full_flag`,
`a_no_overflow`, `a_push_full_ignored`, `a_pop_empty_ignored`, plus the two that
matter most: **`a_tracked_held`** and **`a_tracked_out`**.

Data integrity is the symbolic-value proof. The solver picks an arbitrary data
value **and** an arbitrary absolute write index; whenever *that* index is written
the data is constrained to be *that* value, and the obligation is that the same
value emerges at the right place. Because both are universally quantified, this
proves the FIFO never corrupts **or reorders** any entry — a far stronger
statement than checking one sequence, and it is proved unbounded by k-induction.

### AXI4-Lite slave — *no illegal state transitions*, *eventual response*

12 assertions: VALID/payload stability on both response channels; **at most one
outstanding write and one outstanding read**; **no response without a request**;
the two write half-transactions can never both be latched; **bounded response**
(B within 3 cycles, R within 2, with the master ready); and read-back data
integrity over a symbolic address/value pair.

The master-side rules are **assumptions**, not assertions, and they are listed
explicitly in the report — if the assumptions were wrong the proof would be about
a different design. `BREADY`/`RREADY` are deliberately left free so the response
stability properties are not vacuous, which the `c_stalled_b` / `c_stalled_r`
covers confirm.

---

## 3. Proving the properties have teeth

A formal run whose properties never fire proves nothing, so the arbiter carries a
deliberate bug. `+define+INJECT_BUG` freezes the priority pointer, turning it
into a **fixed-priority** arbiter:

```systemverilog
`ifdef INJECT_BUG
    ptr <= '0;          // priority never advances
`else
    if (rst)      ptr <= '0;
    else if (any) ptr <= win;
`endif
```

Two tasks run against that broken design, and `run_formal.sh` requires both
outcomes:

| task | required | actual |
|---|---|---|
| `bug` — BMC with all properties | **FAIL** | FAIL, `a_no_starvation` at step 6 |
| `bug_safety` — prove, liveness compiled out | **PASS** | **PASS by k-induction** |

That second line is the point. **Every safety property still proves on the broken
arbiter** — the grant is still one-hot, still goes to a requester, still
work-conserving. A formal sign-off that only proved safety would have shipped a
starving arbiter.

---

## 4. Honest disclaimers

These are reproduced from `results/formal_report.txt`, which is generated by the
run:

**1. Concurrent SVA is not what ran.** Yosys's open-source Verilog frontend
rejects `assert property` outright:

```
$ yosys -p "read -formal x.sv" ...
x.sv:2: ERROR: syntax error, unexpected '@'
```

Full SVA needs the commercial Verific frontend. Everything here uses immediate
assertions in clocked `always` blocks — the canonical SymbiYosys form — which is
fully expressive for safety and bounded liveness. The concurrent-SVA form of
every property ships alongside in `formal/*_sva.svh`, guarded by `` `ifdef
FULL_SVA `` and clearly marked as not compiled.

**2. Liveness is bounded, not unbounded.** See the arbiter section above.

**3. The AXI slave is proved at DW=8, not DW=32.** Every property is about
control — handshakes, outstanding counts, response latency — and the
data-integrity property is over a symbolic value, so it is width-independent by
construction. At DW=32 the SMT instance grew large enough that z3 stopped making
progress (it ran nine minutes without converging); `chparam -set DW 8` plus the
abc/PDR engine proves it in under a second. The reduction is in the `.sby` file,
not hidden.

**4. BMC depth is finite.** The `bmc` tasks explore to depth 30 and prove nothing
beyond it. They are there because they find counterexamples fast; the `prove`
tasks carry the unbounded results, and all three passed.

---

## 5. Two traps worth recording

### The hierarchical-reference trap

The first structure put the properties in a separate wrapper module that reached
into the DUT as `dut.wptr`, `dut.mem`. It produced a counterexample against
provably correct RTL.

Yosys does **not** resolve those references — it silently creates a fresh
**1-bit implicit wire** named `dut.wptr` and leaves it free. The trace showed it
plainly: alongside the real 3-bit `wptr_1` there was a 1-bit `wptr`, and the
property was comparing the FIFO's occupancy against a free variable.

The fix, and the reason the canonical SymbiYosys style exists, is to put the
properties **inside** the module under `` `ifdef FORMAL ``. They still live in
their own file (`formal/<design>_props.svh`); only the include site moves.

### The width-context trap

`a_no_overflow` failed at step 10 on a correct FIFO. The property was

```systemverilog
assert ((wptr - rptr) <= DEPTH);        // WRONG
```

`DEPTH` is a 32-bit `int`, so the comparison's context is 32 bits — and Verilog
propagates that width *into* the subtraction. The modular wrap the design relies
on became `0 - 5 = 4294967291`, which is indeed greater than 4. Computing the
occupancy at the pointers' own width first:

```systemverilog
wire [PW:0] f_occupancy = wptr - rptr;
assert (f_occupancy <= DEPTH);          // right
```

Both traps produced counterexamples against correct RTL, which is the failure
mode that costs the most time in formal work: the tool is right, the property is
wrong, and the trace looks like a design bug.

---

## 6. Layout & how to run

```
formal-verification-sva/
├── PLAN.md  README.md  Makefile  run.sh  run_formal.sh  collect_results.py
├── rtl/
│   ├── rr_arbiter.sv     + `include "rr_arbiter_props.svh"` under `ifdef FORMAL
│   ├── sync_fifo.sv
│   └── axil_slave.sv
├── formal/
│   ├── *_props.svh       the properties that are actually proved
│   ├── *_sva.svh         the same properties as concurrent SVA (not compiled)
│   └── *.sby             prove / bmc / cover (+ bug, bug_safety)
└── results/
    ├── formal_report.txt every property, engine, method and disclaimer
    └── sby_*.log         SymbiYosys's raw output
```

```bash
./run.sh                                  # everything
make lint ; make formal ; make report
cd formal && sby -f sync_fifo.sby prove   # one proof
```

Requires SymbiYosys, which is not packaged:
```bash
git clone --depth 1 https://github.com/YosysHQ/sby
cd sby && make install PREFIX=$HOME/.local && pip install click
```

---

## 7. What this demonstrates

- **Formal used for what formal is for.** Three designs chosen so each carries a
  different property class, an unbounded proof for every one, and a symbolic
  data-integrity argument that covers all values and all positions rather than
  one stimulus.
- **Results that state their own strength.** Every row says whether it came from
  k-induction, PDR or bounded BMC; every cover statement is checked for
  reachability so no proof is quietly vacuous; and every reduction used to make a
  proof tractable is written down.
- **A negative control that makes the point.** The broken arbiter passes every
  safety property and is caught only by liveness — which is the argument for
  writing liveness properties at all, demonstrated rather than asserted.
