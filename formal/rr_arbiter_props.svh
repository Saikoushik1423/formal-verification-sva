// -----------------------------------------------------------------------------
// Formal properties for rr_arbiter. Included INTO the module under `ifdef FORMAL
// so they see the internal state directly - see ../README.md, "the hierarchical
// reference trap", for why a separate wrapper reaching in with dut.<signal>
// silently does the wrong thing under Yosys.
//
// SAFETY   : grant is one-hot-or-zero; never granted to a non-requester; the
//            arbiter is work-conserving.
// LIVENESS : a continuously asserted request is granted within N cycles.
//            BOUNDED, and proved as a safety property with a counter - which is
//            stronger than "eventually", because it comes with the number.
// -----------------------------------------------------------------------------
    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;
    initial assume (rst);
    always @(posedge clk) if (!f_past_valid) assume (rst);

    // ---------------- SAFETY ----------------
    always @(posedge clk) if (f_past_valid && !rst) begin
        a_onehot0         : assert ($onehot0(gnt));
        a_gnt_needs_req   : assert ((gnt & ~req) == '0);
        a_work_conserving : assert ((|req) == (|gnt));
    end

    // ---------------- BOUNDED LIVENESS ----------------
    (* anyconst *) reg [IDXW-1:0] f_tracked;
    localparam int FCW = $clog2(N + 2);

    reg [FCW-1:0] f_wait = '0;
    always @(posedge clk) begin
        if (rst)                                     f_wait <= '0;
        else if (!req[f_tracked] || gnt[f_tracked])  f_wait <= '0;
        else                                         f_wait <= f_wait + 1'b1;
    end

`ifndef NO_LIVENESS
    always @(posedge clk) if (f_past_valid && !rst) begin
        // a request held continuously wins within N cycles
        a_no_starvation : assert (f_wait < FCW'(N));
    end
`endif

    // ---------------- COVER (non-vacuity) ----------------
    always @(posedge clk) if (f_past_valid && !rst) begin
        c_tracked_granted : cover (gnt[f_tracked]);
        c_all_requesting  : cover (&req);
        c_max_wait        : cover (f_wait == FCW'(N - 1));
    end
