module ucie_props (
  input logic        clk,
  input logic        rst_n,
  input logic        en_step,
  input logic        sb_done,
  input logic        train_done,
  input logic        align_done,
  input logic        retrain_req,
  input logic        en_tx,
  input logic        tx_vc,
  input logic [31:0] tx_pay,
  input logic        tx_last,
  input logic        cred_ret,
  input logic [31:0] test_word,
  input logic [4:0]  flip_idx,
  input logic [31:0] raw_hdr
);
  logic        tx_valid, is_active, crc_ok, crc_flip_ok;
  logic [15:0] tx_crc, comp_crc;
  logic [7:0]  cred0;
  logic [31:0] rt_hdr;
  logic [2:0]  cyc;
  logic [31:0] flipped;

  assign flipped = test_word ^ (32'd1 << flip_idx);

  mkUcieFormalTop dut (
    .CLK(clk),
    .RST_N(rst_n),
    .EN_stepState(en_step),
    .stepState_sbDone(sb_done),
    .stepState_trainDone(train_done),
    .stepState_alignDone(align_done),
    .stepState_retrainReq(retrain_req),
    .RDY_stepState(),
    .EN_enqTx(en_tx),
    .enqTx_vcId(tx_vc),
    .enqTx_payload(tx_pay),
    .enqTx_last(tx_last),
    .RDY_enqTx(),
    .txCredit_ret(cred_ret),
    .txValid(tx_valid),
    .txCrc(tx_crc),
    .cred0(cred0),
    .isActive(is_active),
    .computeCrc32_d(test_word),
    .computeCrc32(comp_crc),
    .verifyCrc32_d(flipped),
    .verifyCrc32_c(comp_crc),
    .verifyCrc32(crc_flip_ok),
    .roundtripHdr_raw(raw_hdr),
    .roundtripHdr(rt_hdr)
  );

  initial cyc = 3'd0;
  always @(*) assume (rst_n == (cyc != 3'd0));

  always @(posedge clk) begin
    cyc <= (cyc == 3'd7) ? 3'd7 : (cyc + 3'd1);
  end

  always @(posedge clk) if (rst_n) begin
    p_crc16_single_bit_detect: assert (crc_flip_ok == 1'b0);
    p_hdr_bijection:           assert (rt_hdr == raw_hdr);
    p_tx_gated_until_active:   assert (is_active || tx_valid == 1'b0);
    p_credit_bounded:          assert (cred0 <= 8'd4);
  end
endmodule
