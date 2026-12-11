package UcieFormalTop;

import D2DIf::*;
import UcieProto::*;
import UcieLink::*;

interface UcieFormalIfc;
  method Action stepState(Bool sbDone, Bool trainDone, Bool alignDone, Bool retrainReq);
  method Action enqTx(Bit#(1) vcId, Bit#(32) payload, Bool last);
  (* always_ready, always_enabled *) method Action txCredit(Bool ret);
  (* always_ready *) method Bool     txValid;
  (* always_ready *) method Bit#(16) txCrc;
  (* always_ready *) method UInt#(8)  cred0;
  (* always_ready *) method Bool     isActive;

  (* always_ready *) method Bit#(16) computeCrc32(Bit#(32) d);
  (* always_ready *) method Bool     verifyCrc32(Bit#(32) d, Bit#(16) c);
  (* always_ready *) method Bit#(32) roundtripHdr(Bit#(32) raw);
endinterface

(* synthesize *)
module mkUcieFormalTop(UcieFormalIfc);
  UcieLinkIfc#(32, 2) dut <- mkUcieLink(4);

  method Action stepState(Bool sbDone, Bool trainDone, Bool alignDone, Bool retrainReq) =
    dut.stepState(sbDone, trainDone, alignDone, retrainReq);
  method Action enqTx(Bit#(1) vcId, Bit#(32) payload, Bool last) =
    dut.enqTx(vcId, 2'd0, payload, last);
  method Action txCredit(Bool ret) = dut.tx.credit(ret);
  method Bool     txValid  = dut.tx.valid;
  method Bit#(16) txCrc    = dut.txCrc;
  method UInt#(8) cred0    = dut.credits(0);
  method Bool     isActive = ucieIsActive(dut.linkState);

  method Bit#(16) computeCrc32(Bit#(32) d) = ucieComputeCrc32(d);
  method Bool     verifyCrc32(Bit#(32) d, Bit#(16) c) = ucieVerifyCrc32(d, c);
  method Bit#(32) roundtripHdr(Bit#(32) raw) = packUcieHdr(unpackUcieHdr(raw));
endmodule

endpackage
