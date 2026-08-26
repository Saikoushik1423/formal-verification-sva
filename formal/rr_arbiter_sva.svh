// Concurrent-SVA form of the rr_arbiter properties, for a tool with a full SVA
// frontend (Verific-based Yosys, VCS, Questa, Xcelium, JasperGold).
//
// NOT COMPILED HERE - the open-source Yosys frontend rejects `assert property`
// outright ("syntax error, unexpected '@'"). Shipped so the properties are
// readable in the form a commercial formal tool would take; what is actually
// proved is the immediate-assertion form in rr_arbiter_props.svh.
`ifdef FULL_SVA
    default disable iff (rst);

    p_onehot0         : assert property (@(posedge clk) $onehot0(gnt));
    p_gnt_needs_req   : assert property (@(posedge clk) (gnt & ~req) == '0);
    p_work_conserving : assert property (@(posedge clk) (|req) == (|gnt));

    // unbounded liveness, which a liveness-capable tool can express directly
    p_eventual_grant  : assert property (@(posedge clk)
        req[f_tracked] |-> s_eventually gnt[f_tracked]);

    // the bounded form - this is the one the open-source flow proves, via a
    // counter, because it is both provable by k-induction and more useful
    p_grant_within_n  : assert property (@(posedge clk)
        req[f_tracked] |-> ##[1:N] gnt[f_tracked]);

    c_tracked_granted : cover property (@(posedge clk) gnt[f_tracked]);
    c_all_requesting  : cover property (@(posedge clk) &req);
`endif
