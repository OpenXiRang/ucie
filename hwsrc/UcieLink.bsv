package UcieLink;

import Vector::*;
import D2DIf::*;
import Stream::*;
import StreamChan::*;
import UcieProto::*;

interface UcieLinkIfc#(numeric type fw, numeric type vc);
  interface D2DTx#(fw) tx;
  interface D2DRx#(fw) rx;
  method Action stepState(Bool sbDone, Bool trainDone, Bool alignDone, Bool retrainReq);
  method Action enqTx(Bit#(TLog#(vc)) vcId, Bit#(2) linkId, Bit#(fw) payload, Bool last);
  method Action deqRx;
  (* always_ready, always_enabled *) method Action setRxCrc(Bit#(16) crc);
  (* always_ready *) method UcieLinkState linkState;
  (* always_ready *) method UInt#(8)      credits(Bit#(TLog#(vc)) vcId);
  (* always_ready *) method Bit#(16)      txCrc;
  (* always_ready *) method Bit#(32)      rxCrcErrs;
  (* always_ready *) method Bool          rxValid;
  (* always_ready *) method D2DFlit#(fw)  rxFlit;
endinterface

module mkUcieLink#(Integer credDepth)(UcieLinkIfc#(fw, vc))
    provisos (Add#(1, _vc, vc), Add#(_vcPad, TLog#(vc), 4), Add#(32, _pw, fw), Mul#(TDiv#(fw, 8), 8, fw));

  Reg#(UcieLinkState)                 st       <- mkReg(LsReset);
  Vector#(vc, Reg#(UInt#(8)))         creds    <- replicateM(mkReg(fromInteger(credDepth)));
  Reg#(Bit#(4))                       txVcR    <- mkReg(0);
  Reg#(Bit#(2))                       txLinkR  <- mkReg(0);
  Reg#(Bit#(4))                       rxVcR    <- mkReg(0);
  Reg#(Bit#(2))                       rxLinkR  <- mkReg(0);
  Reg#(Bit#(32))                      errCnt   <- mkReg(0);
  Reg#(Bool)                          laneErrR <- mkReg(False);

  StreamSkid#(fw, TDiv#(fw, 8))       txSkid   <- mkStreamSkid;
  StreamSkid#(fw, TDiv#(fw, 8))       rxSkid   <- mkStreamSkid;

  Wire#(Maybe#(Tuple4#(Bit#(TLog#(vc)), Bit#(2), Bit#(fw), Bool))) txInW <- mkDWire(tagged Invalid);
  Wire#(Bool)          txCredRetW <- mkDWire(False);
  Wire#(Maybe#(D2DFlit#(fw))) rxInW <- mkDWire(tagged Invalid);
  Wire#(Bit#(16))      rxCrcW     <- mkDWire(0);
  Wire#(Bool)          rxDeqW     <- mkDWire(False);
  Wire#(Maybe#(UcieLinkState)) nextStW <- mkDWire(tagged Invalid);

  Bool active = ucieIsActive(st);
  Bool txFire = active && txSkid.src.valid;

  rule drive_tx_skid;
    Bool doTxPush = False;
    Bit#(fw) txPay = 0;
    Bool txLst = False;
    if (txInW matches tagged Valid .t) begin
      match {.vcId, .lk, .p, .lst} = t;
      if (active && creds[vcId] > 0 && txSkid.snk.ready) begin
        doTxPush = True;
        txPay = p;
        txLst = lst;
      end
    end
    txSkid.snk.beat(doTxPush, Beat { data: txPay, keep: '1, last: txLst });
    txSkid.src.ready(active);
  endrule

  rule drive_rx_skid;
    Bool doRxPush = False;
    Bit#(fw) rxPay = 0;
    Bool rxLst = False;
    if (rxInW matches tagged Valid .rf) begin
      Bool crcOk = ucieVerifyCrc32(truncate(rf.payload), rxCrcW);
      if (crcOk && rxSkid.snk.ready) begin
        doRxPush = True;
        rxPay = rf.payload;
        rxLst = rf.last;
      end
    end
    rxSkid.snk.beat(doRxPush, Beat { data: rxPay, keep: '1, last: rxLst });
    rxSkid.src.ready(rxDeqW);
  endrule

  rule upd_state;
    if (nextStW matches tagged Valid .ns)
      st <= ns;

    Bool txTake = False;
    Bit#(TLog#(vc)) txVcIdx = 0;
    if (txInW matches tagged Valid .t) begin
      match {.vcId, .lk, .p, .lst} = t;
      if (active && creds[vcId] > 0 && txSkid.snk.ready) begin
        txTake  = True;
        txVcIdx = vcId;
        txVcR   <= zeroExtend(vcId);
        txLinkR <= lk;
      end
    end

    for (Integer i = 0; i < valueOf(vc); i = i + 1) begin
      Bool dec = txTake && (txVcIdx == fromInteger(i));
      Bool inc = (i == 0) && txCredRetW && (creds[0] < fromInteger(credDepth) || dec);
      if (dec && !inc)
        creds[i] <= creds[i] - 1;
      else if (inc && !dec && creds[i] < fromInteger(credDepth))
        creds[i] <= creds[i] + 1;
    end

    if (rxInW matches tagged Valid .rf) begin
      Bool crcOk = ucieVerifyCrc32(truncate(rf.payload), rxCrcW);
      if (!crcOk) begin
        errCnt   <= errCnt + 1;
        laneErrR <= True;
      end else if (rxSkid.snk.ready) begin
        rxVcR    <= rf.vc;
        rxLinkR  <= rf.linkId;
        laneErrR <= False;
      end
    end
  endrule

  interface D2DTx tx;
    method Bool valid = txFire;
    method D2DFlit#(fw) flit = D2DFlit {
      vc: txVcR,
      linkId: txLinkR,
      payload: txSkid.src.data.data,
      last: txSkid.src.data.last
    };
    method Action credit(Bool ret);
      txCredRetW <= ret;
    endmethod
    method D2DSideband sideband = D2DSideband {
      linkUp: active,
      rxCredit: rxSkid.snk.ready,
      laneErr: laneErrR,
      linkState: zeroExtend(pack(st))
    };
  endinterface

  interface D2DRx rx;
    method Action rx(Bool v, D2DFlit#(fw) f);
      rxInW <= v ? tagged Valid f : tagged Invalid;
    endmethod
    method Bool creditRet = rxDeqW && rxSkid.src.valid;
    method D2DSideband sideband = D2DSideband {
      linkUp: active,
      rxCredit: rxSkid.snk.ready,
      laneErr: laneErrR,
      linkState: zeroExtend(pack(st))
    };
  endinterface

  method Action stepState(Bool sbDone, Bool trainDone, Bool alignDone, Bool retrainReq);
    nextStW <= tagged Valid ucieNextState(st, sbDone, trainDone, alignDone, retrainReq);
  endmethod

  method Action enqTx(Bit#(TLog#(vc)) vcId, Bit#(2) linkId, Bit#(fw) payload, Bool last);
    txInW <= tagged Valid tuple4(vcId, linkId, payload, last);
  endmethod

  method Action deqRx;
    rxDeqW <= True;
  endmethod

  method Action setRxCrc(Bit#(16) crc);
    rxCrcW <= crc;
  endmethod

  method UcieLinkState linkState = st;
  method UInt#(8) credits(Bit#(TLog#(vc)) vcId) = creds[vcId];
  method Bit#(16) txCrc = ucieComputeCrc32(truncate(txSkid.src.data.data));
  method Bit#(32) rxCrcErrs = errCnt;
  method Bool rxValid = rxSkid.src.valid;
  method D2DFlit#(fw) rxFlit = D2DFlit {
    vc: rxVcR,
    linkId: rxLinkR,
    payload: rxSkid.src.data.data,
    last: rxSkid.src.data.last
  };
endmodule

endpackage
