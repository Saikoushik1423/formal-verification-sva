// -----------------------------------------------------------------------------
// axil_slave : minimal AXI4-Lite register slave.
//
// Small on purpose: the point is to prove the HANDSHAKE rules and the
// eventual-response property, and a 4-register file is enough state to make
// those non-trivial while staying inside k-induction's reach.
// -----------------------------------------------------------------------------
`default_nettype none
module axil_slave #(
    parameter int DW = 32,
    parameter int NREG = 4
) (
    input  wire            clk,
    input  wire            rst,

    input  wire            awvalid,
    output wire            awready,
    input  wire [1:0]      awaddr,
    input  wire            wvalid,
    output wire            wready,
    input  wire [DW-1:0]   wdata,
    output logic           bvalid,
    input  wire            bready,

    input  wire            arvalid,
    output wire            arready,
    input  wire [1:0]      araddr,
    output logic           rvalid,
    output logic [DW-1:0]  rdata,
    input  wire            rready
);
    logic [DW-1:0] regs [NREG];
    logic          aw_seen, w_seen;
    logic [1:0]    aw_addr_q;
    logic [DW-1:0] w_data_q;

    assign awready = !aw_seen && !bvalid;
    assign wready  = !w_seen  && !bvalid;
    assign arready = !rvalid;

    wire aw_hs = awvalid && awready;
    wire w_hs  = wvalid  && wready;
    wire ar_hs = arvalid && arready;

    wire [1:0]    eff_addr = aw_seen ? aw_addr_q : awaddr;
    wire [DW-1:0] eff_data = w_seen  ? w_data_q  : wdata;
    wire do_write = (aw_seen || aw_hs) && (w_seen || w_hs) && !bvalid;

    integer i;
    always_ff @(posedge clk) begin
        if (rst) begin
            aw_seen <= 1'b0;
            w_seen  <= 1'b0;
            bvalid  <= 1'b0;
            rvalid  <= 1'b0;
            rdata   <= '0;
            for (i = 0; i < NREG; i = i + 1) regs[i] <= '0;
        end else begin
            if (aw_hs) aw_addr_q <= awaddr;
            if (w_hs)  w_data_q  <= wdata;

            if (do_write) begin
                aw_seen        <= 1'b0;
                w_seen         <= 1'b0;
                bvalid         <= 1'b1;
                regs[eff_addr] <= eff_data;
            end else begin
                if (aw_hs) aw_seen <= 1'b1;
                if (w_hs)  w_seen  <= 1'b1;
            end
            if (bvalid && bready) bvalid <= 1'b0;

            if (ar_hs) begin
                rvalid <= 1'b1;
                rdata  <= regs[araddr];
            end else if (rvalid && rready) begin
                rvalid <= 1'b0;
            end
        end
    end

`ifdef FORMAL
    `include "axil_slave_props.svh"
`endif
endmodule
`default_nettype wire
