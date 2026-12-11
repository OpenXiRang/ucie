# ucie

OpenXiRang `L3a` protocol codec for UCIe 2.0 Die-to-Die (`D2DIf`) links.

- `UcieProto.bs` (BH): UCIe link-training state machine (`Reset -> SbInit -> Train -> Active -> Retrain`), `UcieHdr` flit header packing, and CRC-16-CCITT framing over `xrmath/Gf2`.
- `UcieLink.bsv` (BSV): Parameterized `D2DTx`/`D2DRx` link engine with `xrchan/StreamSkid` buffering, per-VC credit accounting, and RX CRC-16 lane-error detection.
