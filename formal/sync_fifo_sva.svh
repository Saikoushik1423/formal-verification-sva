// Concurrent-SVA form of the sync_fifo properties, for a tool with a full SVA
// frontend (Verific-based Yosys, VCS, Questa, Xcelium, JasperGold).
// NOT COMPILED HERE - the open-source Yosys frontend rejects `assert property`.
`ifdef FULL_SVA
    default disable iff (rst);
    p_count_matches : assert property (@(posedge clk) count == f_occupancy);
    p_count_bound   : assert property (@(posedge clk) count <= DEPTH);
    p_empty_flag    : assert property (@(posedge clk) empty == (count == 0));
    p_full_flag     : assert property (@(posedge clk) full  == (count == DEPTH));
    p_push_full     : assert property (@(posedge clk)
        (push && full) |=> $stable(wptr));
    p_pop_empty     : assert property (@(posedge clk)
        (pop && empty) |=> $stable(rptr));
    p_tracked_held  : assert property (@(posedge clk)
        f_inflight |-> (mem[f_index[PW-1:0]] == f_data));
    p_tracked_out   : assert property (@(posedge clk)
        (f_inflight && rptr == f_index) |-> (dout == f_data));
    c_fill_full     : cover property (@(posedge clk) full);
    c_simul_rw      : cover property (@(posedge clk) push && pop && !full && !empty);
`endif
