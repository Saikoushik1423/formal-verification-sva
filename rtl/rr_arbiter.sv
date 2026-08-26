// -----------------------------------------------------------------------------
// rr_arbiter : round-robin arbiter, N requesters, one grant per cycle.
//
// Priority rotates to just after the last winner, so a continuously asserted
// request cannot be passed over more than N-1 times. Proving that bound - rather
// than asserting it in a comment - is what Project 9 is about.
// -----------------------------------------------------------------------------
`default_nettype none
module rr_arbiter #(
    parameter int N = 4
) (
    input  wire          clk,
    input  wire          rst,
    input  wire [N-1:0]  req,
    output logic [N-1:0] gnt
);
    localparam int IDXW = (N > 1) ? $clog2(N) : 1;
    logic [IDXW-1:0] ptr;
    logic [IDXW-1:0] win;
    logic            any;

    // two passes - strictly after the pointer, then wrapping - which is plain
    // comparator logic rather than a rotate, and easy for the solver
    always_comb begin
        gnt = '0;
        win = '0;
        any = 1'b0;
        for (int i = 0; i < N; i++)
            if (!any && req[i] && (IDXW'(i) > ptr)) begin
                any = 1'b1; win = IDXW'(i); gnt[i] = 1'b1;
            end
        for (int i = 0; i < N; i++)
            if (!any && req[i] && (IDXW'(i) <= ptr)) begin
                any = 1'b1; win = IDXW'(i); gnt[i] = 1'b1;
            end
    end

    always_ff @(posedge clk) begin
`ifdef INJECT_BUG
        // INJECTED BUG: the priority pointer never advances, so this degrades to
        // a FIXED-priority arbiter. Every safety property still holds - the
        // grant is still one-hot, still goes to a requester, still work
        // conserving - and only the liveness property catches it. That is the
        // whole argument for proving liveness as well as safety.
        ptr <= '0;
`else
        if (rst)      ptr <= '0;
        else if (any) ptr <= win;
`endif
    end

`ifdef FORMAL
    `include "rr_arbiter_props.svh"
`endif
endmodule
`default_nettype wire
