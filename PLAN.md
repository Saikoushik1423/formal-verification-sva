# PLAN — Project 9: `formal-verification-sva`

Formal property verification of three RTL blocks with **SymbiYosys**, covering
the three property classes the brief names: **no data corruption**, **no illegal
state transitions**, and **eventual grant/response**.

---

## 1. Design under proof

Three blocks were chosen so that each carries a different *kind* of property,
rather than three variations of the same proof:

| Design | Property class it carries |
|---|---|
| `rr_arbiter` — round-robin arbiter, N requesters | **eventual grant** (liveness) plus one-hot / work-conserving safety |
| `sync_fifo` — synchronous FIFO | **no data corruption** (and no reordering) plus occupancy invariants |
| `axil_slave` — AXI4-Lite register slave | **no illegal state transitions** (handshake legality, outstanding depth) plus **eventual response** and read-back integrity |

## 2. Tool decision, established by measurement

`sby` is not packaged; it is built from the YosysHQ source tree. Solvers
available: `yosys-smtbmc` with **z3** and **yices**, plus **abc** (PDR/IC3).

**Yosys's open-source Verilog frontend does not accept concurrent SVA at all** —
`assert property (@(posedge clk) a |-> b);` is a syntax error. Full SVA needs the
commercial Verific frontend. Probing established that Yosys *does* support the
canonical SymbiYosys subset: immediate `assert` / `assume` / `cover` inside
clocked `always` blocks, plus `$past`, `$stable`, `$rose`, `$onehot0` and
`(* anyconst *)`. That subset is fully expressive for safety and bounded
liveness, which is everything proved here.

So: properties are written in that form and **executed**; the concurrent-SVA form
of the same properties ships alongside in `*_sva.svh`, clearly marked as not
compiled.

## 3. Structure

Properties live **inside** the RTL under `` `ifdef FORMAL ``, included from their
own file, rather than in a separate wrapper that reaches in with `dut.<signal>`.
That is not a style preference — see the README's "hierarchical reference trap".

```
rtl/<design>.sv              RTL + `include "<design>_props.svh"` under `ifdef FORMAL
formal/<design>_props.svh    the properties that are actually proved
formal/<design>_sva.svh      the same properties as concurrent SVA (not compiled)
formal/<design>.sby          tasks: prove / bmc / cover (+ bug, bug_safety)
```

## 4. Tasks

| task | mode | what it establishes |
|---|---|---|
| `prove` | k-induction or PDR | **unbounded** proof — the property holds for all time |
| `bmc` | bounded model check | fast counterexample hunting to a fixed depth |
| `cover` | cover | the states the assertions talk about are **reachable**, so the proofs are not vacuous |
| `bug` | bmc on deliberately broken RTL | **must FAIL** — proves the properties have teeth |
| `bug_safety` | prove, same broken RTL, liveness compiled out | **must PASS** — proves the bug is invisible to safety alone |

## 5. Pass / fail criteria (exact)

1. Every design's `prove` task returns **PASS with an unbounded method**
   (k-induction or PDR), not merely a bounded BMC pass.
2. Every `cover` statement is **reached**, and the step at which it was reached
   is recorded. An unreached cover means the corresponding assertion may be
   vacuous and must be reported as such.
3. The `bug` task must **FAIL**, naming the assertion that caught it.
4. The `bug_safety` task must **PASS**, demonstrating that every safety property
   still holds on the broken design — i.e. that only the liveness property
   catches it.
5. `results/formal_report.txt` is generated from SymbiYosys's own logs and lists
   every property by name, the engine used, and the method by which each result
   was obtained.
6. Every limitation is written down: bounded rather than unbounded liveness, any
   parameter reduction used to make a proof tractable, and the fact that
   concurrent SVA was not what ran.
