// Concurrent-SVA form of the axil_slave properties, for a tool with a full SVA
// frontend. NOT COMPILED HERE - see ../README.md.
`ifdef FULL_SVA
    default disable iff (rst);
    // environment
    m_aw_stable : assume property (@(posedge clk)
        (awvalid && !awready) |=> awvalid && $stable(awaddr));
    m_w_stable  : assume property (@(posedge clk)
        (wvalid && !wready)  |=> wvalid  && $stable(wdata));
    m_ar_stable : assume property (@(posedge clk)
        (arvalid && !arready) |=> arvalid && $stable(araddr));
    // slave protocol
    p_bvalid_stable : assert property (@(posedge clk)
        (bvalid && !bready) |=> bvalid);
    p_rvalid_stable : assert property (@(posedge clk)
        (rvalid && !rready) |=> rvalid && $stable(rdata));
    // eventual response, unbounded - the form a liveness-capable tool can take
    p_b_eventually  : assert property (@(posedge clk)
        do_write |-> s_eventually (bvalid && bready));
    p_r_eventually  : assert property (@(posedge clk)
        ar_hs |-> s_eventually (rvalid && rready));
    // and the bounded form, which is what the open-source flow proves
    p_b_within      : assert property (@(posedge clk)
        (awvalid && wvalid && bready) |-> ##[1:3] bvalid);
    p_r_within      : assert property (@(posedge clk)
        (arvalid && rready) |-> ##[1:2] rvalid);
    // data integrity
    p_read_returns  : assert property (@(posedge clk)
        (rvalid && f_rd_tracked) |-> (rdata == f_data));
`endif
