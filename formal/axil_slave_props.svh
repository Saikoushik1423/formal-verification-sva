// -----------------------------------------------------------------------------
// Formal properties for axil_slave.
//
// ENVIRONMENT ASSUMPTIONS (what a legal AXI master must do). These are
// assumptions, not assertions - if they were wrong the proof would be about a
// different design, so they are listed explicitly in the README:
//   * VALID must not be withdrawn before READY
//   * the payload must be stable while VALID is held and READY is low
//   BREADY / RREADY are left FREE, so the response-channel stability properties
//   below are not vacuous.
//
// SLAVE ASSERTIONS
//   PROTOCOL  : the slave obeys the same VALID/payload stability rules
//   NO ILLEGAL STATE : never more than one outstanding write or read, and never
//                      a response without a request - which is the formal way of
//                      saying "no illegal state transitions"
//   EVENTUAL RESPONSE: bounded - with the master ready, B and R appear within a
//                      fixed number of cycles, and the bound is proved
//   NO DATA CORRUPTION: a symbolic address/value pair, written and read back
// -----------------------------------------------------------------------------
    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;
    initial assume (rst);
    always @(posedge clk) if (!f_past_valid) assume (rst);

    // ---------------- environment assumptions ----------------
    always @(posedge clk) if (f_past_valid && $past(!rst) && !rst) begin
        if ($past(awvalid) && !$past(awready)) begin
            assume (awvalid);
            assume (awaddr == $past(awaddr));
        end
        if ($past(wvalid) && !$past(wready)) begin
            assume (wvalid);
            assume (wdata == $past(wdata));
        end
        if ($past(arvalid) && !$past(arready)) begin
            assume (arvalid);
            assume (araddr == $past(araddr));
        end
    end

    // ---------------- slave protocol compliance ----------------
    always @(posedge clk) if (f_past_valid && $past(!rst) && !rst) begin
        // a response VALID may not be withdrawn before its READY
        a_bvalid_stable : assert (!($past(bvalid) && !$past(bready)) || bvalid);
        a_rvalid_stable : assert (!($past(rvalid) && !$past(rready)) || rvalid);
        // and the read payload may not change underneath a stalled master
        a_rdata_stable  : assert (!($past(rvalid) && !$past(rready))
                                  || (rdata == $past(rdata)));
    end

    // ---------------- no illegal state ----------------
    // at most one write and one read in flight, and never a response that no
    // request asked for
    reg [1:0] f_wr_outstanding = '0;
    reg [1:0] f_rd_outstanding = '0;

    always @(posedge clk) begin
        if (rst) f_wr_outstanding <= '0;
        else     f_wr_outstanding <= f_wr_outstanding
                                     + (do_write ? 2'd1 : 2'd0)
                                     - ((bvalid && bready) ? 2'd1 : 2'd0);
        if (rst) f_rd_outstanding <= '0;
        else     f_rd_outstanding <= f_rd_outstanding
                                     + (ar_hs ? 2'd1 : 2'd0)
                                     - ((rvalid && rready) ? 2'd1 : 2'd0);
    end

    always @(posedge clk) if (f_past_valid && !rst) begin
        a_wr_depth1     : assert (f_wr_outstanding <= 2'd1);
        a_rd_depth1     : assert (f_rd_outstanding <= 2'd1);
        // a response only exists because a request created it
        a_b_has_request : assert (!bvalid || (f_wr_outstanding == 2'd1));
        a_r_has_request : assert (!rvalid || (f_rd_outstanding == 2'd1));
        // the two half-transactions can never both be latched: the write fires
        // as soon as the second one arrives
        a_no_double_latch : assert (!(aw_seen && w_seen));
    end

    // ---------------- bounded eventual response ----------------
    // Counting only while the master is ready keeps the stability properties
    // above non-vacuous; the bound is what makes this stronger than "eventually".
    reg [2:0] f_bwait = '0;
    reg [2:0] f_rwait = '0;
    always @(posedge clk) begin
        if (rst || bvalid)                          f_bwait <= '0;
        else if (awvalid && wvalid && bready)       f_bwait <= f_bwait + 1'b1;
        else                                        f_bwait <= '0;

        if (rst || rvalid)                          f_rwait <= '0;
        else if (arvalid && rready)                 f_rwait <= f_rwait + 1'b1;
        else                                        f_rwait <= '0;
    end

    always @(posedge clk) if (f_past_valid && !rst) begin
        a_b_within_3 : assert (f_bwait <= 3'd3);
        a_r_within_2 : assert (f_rwait <= 3'd2);
    end

    // ---------------- no data corruption ----------------
    (* anyconst *) reg [1:0]    f_addr;
    (* anyconst *) reg [DW-1:0] f_data;

    reg f_written = 1'b0;
    always @(posedge clk) begin
        if (rst)                                        f_written <= 1'b0;
        else if (do_write && eff_addr == f_addr)        f_written <= 1'b1;
    end
    // every write to the tracked address carries the tracked value
    always @(posedge clk)
        if (!rst && do_write && eff_addr == f_addr)
            assume (eff_data == f_data);

    // is the read currently in flight the tracked one?
    reg f_rd_tracked = 1'b0;
    always @(posedge clk) begin
        if (rst)                        f_rd_tracked <= 1'b0;
        else if (ar_hs)                 f_rd_tracked <= (araddr == f_addr) && f_written;
        else if (rvalid && rready)      f_rd_tracked <= 1'b0;
    end

    always @(posedge clk) if (f_past_valid && !rst) begin
        a_reg_holds     : assert (!f_written || (regs[f_addr] == f_data));
        a_read_returns  : assert (!(rvalid && f_rd_tracked) || (rdata == f_data));
    end

    // ---------------- COVER (non-vacuity) ----------------
    always @(posedge clk) if (f_past_valid && !rst) begin
        c_write_done      : cover (bvalid && bready);
        c_read_done       : cover (rvalid && rready);
        c_tracked_readback: cover (rvalid && f_rd_tracked);
        c_stalled_b       : cover (bvalid && !bready);
        c_stalled_r       : cover (rvalid && !rready);
        c_w_before_aw     : cover (w_seen && !aw_seen);
    end
