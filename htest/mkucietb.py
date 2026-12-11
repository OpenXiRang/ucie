"""ucie testbench config generator."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".")
out.mkdir(parents=True, exist_ok=True)
k = (json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}).get("knobs", {})
fw = int(k.get("fw", 32))
vc = int(k.get("vc", 2))

(out / "UcieCfg.bsv").write_text(
    "package UcieCfg;\n\n"
    f"typedef {fw} FW;\n"
    f"typedef {vc} VC;\n\n"
    "endpackage\n", encoding="utf-8")
