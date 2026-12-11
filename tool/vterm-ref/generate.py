#!/usr/bin/env python3
"""Regenerates test/conformance/expected.json: what libvterm, the reference terminal, shows for
each case in test/conformance/cases.json and each checkpoint of the recordings in
test/conformance/recordings (a case named rec/<recording>/<checkpoint>: the recording's bytes up
to it). Needs Docker. Never edit expected.json by hand.

    python3 tool/vterm-ref/generate.py            # rewrite expected.json
    python3 tool/vterm-ref/generate.py --check    # fail if it isn't what libvterm gives
"""

import json
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CASES = ROOT / "test" / "conformance" / "cases.json"
EXPECTED = ROOT / "test" / "conformance" / "expected.json"
RECORDINGS = ROOT / "test" / "conformance" / "recordings"
IMAGE = "xterm-vterm-ref"


def all_cases() -> list:
    """The hand-written cases, then one per recording checkpoint, each as (name, cols, rows, bytes)."""
    cases = [(c["name"], c["cols"], c["rows"], c["input"].encode("utf-8")) for c in json.loads(CASES.read_text())]
    index = RECORDINGS / "recordings.json"
    if index.exists():
        for name, rec in json.loads(index.read_text()).items():
            data = (RECORDINGS / rec["file"]).read_bytes()
            for checkpoint, offset in rec["checkpoints"]:
                cases.append((f"rec/{name}/{checkpoint}", rec["cols"], rec["rows"], data[:offset]))
    return cases


def main() -> int:
    cases = all_cases()
    names = [c[0] for c in cases]
    if len(set(names)) != len(names):
        print("generate.py: duplicate case names in cases.json", file=sys.stderr)
        return 1

    subprocess.run(["docker", "build", "-q", "-t", IMAGE, str(HERE)], check=True, stdout=subprocess.DEVNULL)
    stream = bytearray()
    for _, cols, rows, data in cases:
        stream += f"{cols} {rows} {len(data)}\n".encode() + data
    out = subprocess.run(
        ["docker", "run", "--rm", "-i", "--network", "none", IMAGE],
        input=bytes(stream), capture_output=True, check=True,
    ).stdout.decode("utf-8").splitlines()
    if len(out) != len(cases):
        print(f"generate.py: {len(cases)} cases but {len(out)} screens", file=sys.stderr)
        return 1

    lines = [f"  {json.dumps(name)}: {json.dumps(json.loads(screen), ensure_ascii=True, separators=(',', ':'))}"
             for name, screen in zip(names, out)]
    text = "{\n" + ",\n".join(lines) + "\n}\n"
    if "--check" in sys.argv[1:]:
        if EXPECTED.read_text() != text:
            print("generate.py: expected.json differs from what libvterm gives; run generate.py", file=sys.stderr)
            return 1
        print(f"generate.py: expected.json matches libvterm ({len(cases)} cases)")
        return 0
    EXPECTED.write_text(text)
    print(f"generate.py: wrote {len(cases)} screens to {EXPECTED.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
