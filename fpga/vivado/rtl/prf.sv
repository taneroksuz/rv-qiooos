import configure::*;
import wires::*;
import functions::*;

module prf_bank (
  input  logic                     clock,
  input  logic                     wren,
  input  logic [PRF_ADDR_BITS-1:0] waddr,
  input  logic [             31:0] wdata,
  input  logic [PRF_ADDR_BITS-1:0] raddr[0:2*ISSUE_WIDTH-1],
  output logic [             31:0] rdata[0:2*ISSUE_WIDTH-1]
);
  timeunit 1ns;
  timeprecision 1ps;

  (* ram_style = "distributed" *) logic [31:0] data[0:PRF_DEPTH-1] = '{default: '0};

  always_ff @(posedge clock) begin
    if (wren == 1) begin
      data[waddr] <= wdata;
    end
  end

  for (genvar i = 0; i < 2 * ISSUE_WIDTH; i++) begin : g_read
    assign rdata[i] = data[raddr[i]];
  end

endmodule

module prf (
  input  logic        reset,
  input  logic        clock,
  input  prf_in_type  prf_in,
  output prf_out_type prf_out
);
  timeunit 1ns;
  timeprecision 1ps;

  typedef struct packed {
    logic [PRF_WPORTS-1:0][0:0]                  wen;
    logic [PRF_WPORTS-1:0][PRF_ADDR_BITS-1:0]    waddr;
    logic [PRF_WPORTS-1:0][31:0]                 wdata;
    logic [ISSUE_WIDTH-1:0][0:0]                 aen;
    logic [ISSUE_WIDTH-1:0][PRF_ADDR_BITS-1:0]   aaddr;
    logic [2*ISSUE_WIDTH-1:0][PRF_ADDR_BITS-1:0] raddr;
    logic [2*ISSUE_WIDTH-1:0][31:0]              rdata;
    logic [2*ISSUE_WIDTH-1:0][0:0]               rready;
    logic [PRF_DEPTH-1:0]                        ready_next;
    logic [PRF_DEPTH-1:0]                        wset;
    logic [PRF_DEPTH-1:0]                        aclr;
  } prf_reg_type;

  localparam LAST_BITS = $clog2(PRF_WPORTS);

  logic [PRF_DEPTH-1:0] ready;

  logic [    LAST_BITS-1:0] last      [    0:PRF_DEPTH-1] = '{default: '0};
  logic [PRF_ADDR_BITS-1:0] bank_raddr[0:2*ISSUE_WIDTH-1];
  logic [             31:0] bank_rdata[   0:PRF_WPORTS-1]                  [0:2*ISSUE_WIDTH-1];

  prf_reg_type v;

  for (genvar i = 0; i < 2 * ISSUE_WIDTH; i++) begin : g_raddr
    assign bank_raddr[i] = prf_in.raddr[i];
  end

  for (genvar w = 0; w < PRF_WPORTS; w++) begin : g_bank
    prf_bank prf_bank_comp (
      .clock(clock),
      .wren (prf_in.wren[w] && (prf_in.waddr[w] != '0)),
      .waddr(prf_in.waddr[w]),
      .wdata(prf_in.wdata[w]),
      .raddr(bank_raddr),
      .rdata(bank_rdata[w])
    );
  end

  always_comb begin
    for (int w = 0; w < PRF_WPORTS; w++) begin
      v.wen[w]   = prf_in.wren[w] && (prf_in.waddr[w] != '0);
      v.waddr[w] = prf_in.waddr[w];
      v.wdata[w] = prf_in.wdata[w];
    end

    for (int a = 0; a < ISSUE_WIDTH; a++) begin
      v.aen[a]   = prf_in.aren[a] && (prf_in.aaddr[a] != '0);
      v.aaddr[a] = prf_in.aaddr[a];
    end

    for (int i = 0; i < 2 * ISSUE_WIDTH; i++) begin
      v.raddr[i] = prf_in.raddr[i];
    end

    prf_out = init_prf_out;

    for (int i = 0; i < 2 * ISSUE_WIDTH; i++) begin
      v.rdata[i]  = bank_rdata[last[v.raddr[i]]][i];
      v.rready[i] = ready[v.raddr[i]];
      for (int w = 0; w < PRF_WPORTS; w++) begin
        if (v.wen[w] && (v.waddr[w] == v.raddr[i])) begin
          v.rdata[i]  = v.wdata[w];
          v.rready[i] = 1'b1;
        end
      end
      for (int a = 0; a < ISSUE_WIDTH; a++) begin
        if (v.aen[a] && (v.aaddr[a] == v.raddr[i])) begin
          v.rready[i] = 1'b0;
        end
      end
    end

    for (int i = 0; i < 2 * ISSUE_WIDTH; i++) begin
      prf_out.rdata[i]  = v.rdata[i];
      prf_out.rready[i] = v.rready[i];
    end

    for (int j = 0; j < PRF_DEPTH; j++) begin
      v.wset[j] = 1'b0;
      v.aclr[j] = 1'b0;
      for (int w = 0; w < PRF_WPORTS; w++) begin
        if (v.wen[w] && (v.waddr[w] == PRF_ADDR_BITS'(unsigned'(j)))) begin
          v.wset[j] = 1'b1;
        end
      end
      for (int a = 0; a < ISSUE_WIDTH; a++) begin
        if (v.aen[a] && (v.aaddr[a] == PRF_ADDR_BITS'(unsigned'(j)))) begin
          v.aclr[j] = 1'b1;
        end
      end
      v.ready_next[j] = (ready[j] | v.wset[j]) & ~v.aclr[j];
    end
  end

  always_ff @(posedge clock) begin
    if (reset == 0) begin
      for (int i = 0; i < PRF_DEPTH; i++) begin
        ready[i] <= (i < ARCH_REGS);
      end
    end
    else begin
      ready <= v.ready_next;
    end
  end

  always_ff @(posedge clock) begin
    for (int w = 0; w < PRF_WPORTS; w++) begin
      if (v.wen[w]) begin
        last[v.waddr[w]] <= LAST_BITS'(w);
      end
    end
  end

endmodule
