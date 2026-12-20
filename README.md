<div align="center">

<h1>ucie</h1>

<p>
  <a href="https://github.com/OpenXiRang/xrspec"><img alt="spec" src="https://img.shields.io/badge/xrspec-v2.0.0-4C6A92?style=flat-square"></a>
  <img alt="layer" src="https://img.shields.io/badge/layer-L3a-2E3440?style=flat-square">
</p>

<p><sub>UCIe 2.0 Die-to-Die (<code>D2DIf</code>) protocol codec and credit-based link engine.</sub></p>

</div>

---

### Modules

| File | Purpose |
| :--: | :--: |
| `hwsrc/UcieProto.bs` | Link-training FSM (`Reset -> SbInit -> Train -> Active -> Retrain`), flit header, CRC-16-CCITT |
| `hwsrc/UcieLink.bsv` | Parameterized `D2DTx`/`D2DRx` engine with `StreamSkid`, per-VC credits, and RX CRC check |

### Verify

```console
$ ran test ucie
```

### License

Licensed under [MIT](LICENSE-MIT), [Apache-2.0](LICENSE-APACHE), or [MulanPSL-2.0](LICENSE-MULAN).
