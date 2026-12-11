package UcieTb;

import UcieCfg::*;
import D2DIf::*;
import UcieProto::*;
import UcieLink::*;

(* synthesize *)
module mkUcieTb(Empty);
  UcieLinkIfc#(FW, VC) uut <- mkUcieLink(4);

  Reg#(Bit#(8))        ph       <- mkReg(0);
  Reg#(Bit#(16))       cyc      <- mkReg(0);
  Reg#(Bool)           bad      <- mkReg(False);
  Reg#(Bit#(FW))       gotPay   <- mkReg(0);

  Reg#(Bool)           wireV    <- mkReg(False);
  Reg#(D2DFlit#(FW))   wireF    <- mkReg(unpack(0));
  Reg#(Bit#(16))       wireCrc  <- mkReg(0);
  Reg#(Bool)           wireCred <- mkReg(False);

  rule drive_wire_in;
    uut.rx.rx(wireV, wireF);
    uut.setRxCrc(wireCrc);
    uut.tx.credit(wireCred);
  endrule

  rule cap_wire_out;
    wireV    <= uut.tx.valid;
    wireF    <= uut.tx.flit;
    wireCrc  <= uut.txCrc;
    wireCred <= uut.rx.creditRet;
  endrule

  rule tick;
    cyc <= cyc + 1;
    if (cyc > 400) begin
      $display("FAIL UcieTb timeout at phase %0d", ph);
      $finish(1);
    end
  endrule

  rule step;
    case (ph)
      // Link training FSM progression Reset -> SbInit -> Train -> Active
      0: action
           if (uut.linkState != LsReset) bad <= True;
           uut.stepState(True, False, False, False);
           ph <= 1;
         endaction
      1: action
           if (uut.linkState != LsSbInit) bad <= True;
           uut.stepState(False, True, False, False);
           ph <= 2;
         endaction
      2: action
           if (uut.linkState != LsTrain) bad <= True;
           uut.stepState(False, False, True, False);
           ph <= 3;
         endaction
      3: action
           if (uut.linkState != LsActive || uut.credits(0) != 4) bad <= True;
           uut.enqTx(0, 2'd1, 'hCAFE_BABE, True);
           ph <= 4;
         endaction
      4: action
           // Credit decremented to 3 while flit sits in TX skid
           if (uut.credits(0) != 3) bad <= True;
           ph <= 5;
         endaction
      5: action
           if (uut.rxValid) begin
             gotPay <= uut.rxFlit.payload;
             uut.deqRx;
             ph <= 6;
           end
         endaction
      6: action
           Bool wrong = (gotPay != 'hCAFE_BABE) || (uut.rxCrcErrs != 0);
           if (gotPay != 'hCAFE_BABE) begin
             $display("FAIL UcieTb loopback payload %h != CAFE_BABE", gotPay);
           end
           if (wrong) bad <= True;
           // Retrain transitions Active -> Retrain -> Active
           uut.stepState(False, False, False, True);
           ph <= 7;
         endaction
      7: action
           if (uut.linkState != LsRetrain) bad <= True;
           uut.stepState(False, True, False, False);
           ph <= 8;
         endaction
      8: action
           UcieHdr h = UcieHdr { rsvd: 0, crc16: ucieComputeCrc32(32'h12345678), last: True, seqNum: 6'd7, linkId: 2'd2, vc: 4'd1 };
           if (uut.linkState != LsActive || unpackUcieHdr(packUcieHdr(h)) != h ||
               !ucieVerifyCrc32(32'h12345678, h.crc16) ||
               ucieVerifyCrc32(32'h12345678 ^ 32'h0000_0001, h.crc16)) begin
             bad <= True;
           end
           ph <= 9;
         endaction
      default: action
                 if (bad) $display("FAILED");
                 else $display("PASS UcieTb: link training, D2DIf loopback, credits, and CRC-16 passed");
                 $finish(bad ? 1 : 0);
               endaction
    endcase
  endrule
endmodule

endpackage
