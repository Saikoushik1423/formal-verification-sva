// -----------------------------------------------------------------------------
// sync_fifo : synchronous FIFO, DEPTH a power of two.
// -----------------------------------------------------------------------------
`default_nettype none
module sync_fifo #(
    parameter int W     = 8,
    parameter int DEPTH = 4
) (
    input  wire          clk,
    input  wire          rst,
    input  wire          push,
    input  wire [W-1:0]  din,
    input  wire          pop,
    output wire [W-1:0]  dout,
    output wire          full,
    output wire          empty,
    output wire [$clog2(DEPTH+1)-1:0] count
);
    localparam int PW = $clog2(DEPTH);

    logic [W-1:0] mem [DEPTH];
    logic [PW:0]  wptr, rptr;

    assign empty = (wptr == rptr);
    assign full  = (wptr[PW] != rptr[PW]) && (wptr[PW-1:0] == rptr[PW-1:0]);
    assign count = wptr - rptr;
    assign dout  = mem[rptr[PW-1:0]];

    always_ff @(posedge clk) begin
        if (rst) begin
            wptr <= '0;
            rptr <= '0;
        end else begin
            if (push && !full) begin
                mem[wptr[PW-1:0]] <= din;
                wptr              <= wptr + 1'b1;
            end
            if (pop && !empty) rptr <= rptr + 1'b1;
        end
    end

`ifdef FORMAL
    `include "sync_fifo_props.svh"
`endif
endmodule
`default_nettype wire
