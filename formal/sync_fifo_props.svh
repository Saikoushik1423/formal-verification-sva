// -----------------------------------------------------------------------------
// Formal properties for sync_fifo.
//
// SAFETY        : pointer/count invariants, no overflow, no underflow, and the
//                 full/empty flags agree with the occupancy.
// DATA INTEGRITY: the symbolic-value proof. The solver picks an arbitrary data
//                 value and an arbitrary absolute write index; whenever that
//                 index is written the data is CONSTRAINED to be that value, and
//                 the obligation is that the same value comes out at the right
//                 place. Because both the value and the index are universally
//                 quantified, this proves the FIFO never corrupts OR REORDERS
//                 any entry - far stronger than checking one sequence.
// -----------------------------------------------------------------------------
    reg f_past_valid = 1'b0;
    always @(posedge clk) f_past_valid <= 1'b1;
    initial assume (rst);
    always @(posedge clk) if (!f_past_valid) assume (rst);

    // The occupancy must be computed at the pointers' own width. Writing
    // `(wptr - rptr) <= DEPTH` directly does NOT work: comparing against a
    // 32-bit `int` parameter makes the comparison context 32 bits wide, which
    // propagates INTO the subtraction, so the modular wrap that the design
    // relies on becomes 0 - 5 = 4294967291 and the property fails against
    // perfectly correct RTL. The bug was in the property, not the design.
    wire [PW:0] f_occupancy = wptr - rptr;

    // ---------------- SAFETY ----------------
    always @(posedge clk) if (f_past_valid && !rst) begin
        a_count_matches : assert (count == f_occupancy);
        a_count_bound   : assert (count <= DEPTH);
        a_empty_flag    : assert (empty == (count == 0));
        a_full_flag     : assert (full  == (count == DEPTH));
        // the pointers never diverge by more than the depth: this is the
        // invariant that makes "cannot overflow" a proof rather than a hope
        a_no_overflow   : assert (f_occupancy <= DEPTH);
    end

    // a push into a full FIFO or a pop from an empty one must be IGNORED, not
    // allowed to corrupt the pointers
    always @(posedge clk) if (f_past_valid && !rst && $past(!rst)) begin
        a_push_full_ignored : assert (!($past(push) && $past(full))
                                      || (wptr == $past(wptr)));
        a_pop_empty_ignored : assert (!($past(pop) && $past(empty))
                                      || (rptr == $past(rptr)));
    end

    // ---------------- DATA INTEGRITY ----------------
    (* anyconst *) reg [W-1:0] f_data;
    (* anyconst *) reg [PW:0]  f_index;

    always @(posedge clk)
        if (!rst && push && !full && wptr == f_index)
            assume (din == f_data);

    // "the tracked entry is currently in the FIFO": its distance from the read
    // pointer is less than the occupancy
    wire [PW:0] f_pos      = f_index - rptr;
    wire        f_inflight = (f_pos < count);

    always @(posedge clk) if (f_past_valid && !rst) begin
        a_tracked_held : assert (!f_inflight || (mem[f_index[PW-1:0]] == f_data));
        a_tracked_out  : assert (!(f_inflight && (rptr == f_index))
                                 || (dout == f_data));
    end

    // ---------------- COVER (non-vacuity) ----------------
    always @(posedge clk) if (f_past_valid && !rst) begin
        c_fill_full   : cover (full);
        c_drain_empty : cover (empty && $past(!empty));
        c_tracked_out : cover (f_inflight && (rptr == f_index) && pop);
        c_simul_rw    : cover (push && pop && !full && !empty);
    end
