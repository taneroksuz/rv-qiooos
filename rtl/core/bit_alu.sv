import wires::*;
import functions::*;

module bit_alu (
  input  bit_alu_in_type  bit_alu_in,
  output bit_alu_out_type bit_alu_out
);
  timeunit 1ns;
  timeprecision 1ps;

  logic [31:0] rdata1;
  logic [31:0] rdata2;
  logic [31:0] result;

  logic [ 1:0] index;
  logic [ 0:0] shadd;
  logic [ 0:0] minmax;
  logic [ 0:0] op_signed;
  logic [32:0] sum;
  logic [ 0:0] less;
  logic [31:0] res_minmax;

  logic [ 4:0] rot_amt;
  logic [31:0] res_rot;
  logic [31:0] cnt_in;
  logic [31:0] mask;
  logic [31:0] operand;
  logic [ 0:0] zbs;

  zba_op_type bit_zba;
  zbb_op_type bit_zbb;
  zbs_op_type bit_zbs;

  always_comb begin

    rdata1 = bit_alu_in.rdata1;
    rdata2 = multiplexer(bit_alu_in.imm, bit_alu_in.rdata2, bit_alu_in.sel);

    bit_zba = bit_alu_in.bit_op.bit_zba;
    bit_zbb = bit_alu_in.bit_op.bit_zbb;
    bit_zbs = bit_alu_in.bit_op.bit_zbs;

    index     = {bit_zba.bit_sh2add | bit_zba.bit_sh3add, bit_zba.bit_sh1add | bit_zba.bit_sh3add};
    shadd     = bit_zba.bit_sh1add | bit_zba.bit_sh2add | bit_zba.bit_sh3add;
    minmax    = bit_zbb.bit_max | bit_zbb.bit_maxu | bit_zbb.bit_min | bit_zbb.bit_minu;
    op_signed = bit_zbb.bit_max | bit_zbb.bit_min;

    sum  = {1'b0, rdata1 << index} + {1'b0, rdata2 ^ {32{minmax}}} + {32'b0, minmax};
    less = (rdata1[31] ^ rdata2[31]) ? (op_signed ? rdata1[31] : rdata2[31]) : ~sum[32];

    res_minmax = ((less ^ (bit_zbb.bit_min | bit_zbb.bit_minu)) == 1) ? rdata2 : rdata1;

    rot_amt = bit_zbb.bit_rol ? (5'd0 - rdata2[4:0]) : rdata2[4:0];
    res_rot = 32'({rdata1, rdata1} >> rot_amt);

    cnt_in = bit_zbb.bit_clz ? bit_rev1(rdata1) : rdata1;

    mask = 32'b1 << rdata2[4:0];

    zbs     = bit_zbs.bit_bclr | bit_zbs.bit_binv | bit_zbs.bit_bset;
    operand = (zbs == 1) ? mask : ~rdata2;

    result = {32{shadd}} & sum[31:0];
    result = result | ({32{bit_zbb.bit_andn | bit_zbs.bit_bclr}} & rdata1 & (operand ^ {32{zbs}}));
    result = result | ({32{bit_zbb.bit_orn | bit_zbs.bit_bset}} & (rdata1 | operand));
    result = result | ({32{bit_zbb.bit_xnor | bit_zbs.bit_binv}} & (rdata1 ^ operand));
    result = result | ({32{bit_zbb.bit_clz | bit_zbb.bit_ctz}} & bit_ctz(cnt_in));
    result = result | ({32{bit_zbb.bit_cpop}} & bit_cpop(rdata1));
    result = result | ({32{minmax}} & res_minmax);
    result = result | ({32{bit_zbb.bit_orcb}} & bit_orcb(rdata1));
    result = result | ({32{bit_zbb.bit_rev8}} & bit_rev8(rdata1));
    result = result | ({32{bit_zbb.bit_rol | bit_zbb.bit_ror}} & res_rot);
    result = result | ({32{bit_zbb.bit_sextb}} & bit_sextb(rdata1));
    result = result | ({32{bit_zbb.bit_sexth}} & bit_sexth(rdata1));
    result = result | ({32{bit_zbb.bit_zexth}} & bit_zexth(rdata1));
    result = result | {31'b0, bit_zbs.bit_bext & res_rot[0]};

    bit_alu_out.result = result;

  end

endmodule
