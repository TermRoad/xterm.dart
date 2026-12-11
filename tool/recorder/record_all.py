#!/usr/bin/env python3
"""Records real programs (vim, less, htop, tmux, a shell) for test/conformance. Needs Docker.

Each scenario runs under a pseudo-terminal in tool/recorder's image. Its output is saved as
test/conformance/recordings/<name>.bin, and recordings.json lists its screen size and
checkpoints: byte offsets after each step. Each checkpoint is a conformance case (the output up
to it), so the screen is compared partway through, not just at the end.

Recordings aren't reproducible (htop shows live processes, timing varies), and needn't be: they're
inputs, committed as they are. Re-record only to add or change a scenario:

    python3 tool/recorder/record_all.py            # every scenario
    python3 tool/recorder/record_all.py vim less   # some
Then run tool/vterm-ref/generate.py.
"""

import base64
import json
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = ROOT / "test" / "conformance" / "recordings"
INDEX = OUT / "recordings.json"
IMAGE = "xterm-recorder"

ESC = "\x1b"
CTRL_B = "\x02"
CTRL_D = "\x04"
CTRL_F = "\x06"

SCENARIOS = {
    "vim": {
        "command": ["vim", "sample.py"],
        "steps": [
            {"wait": 2.0, "checkpoint": "open"},
            {"send": CTRL_D, "wait": 0.8, "checkpoint": "half-page-down"},
            {"send": "gg/Point\r", "wait": 0.8, "checkpoint": "search"},
            {"send": "oé 中文 naïve\tend" + ESC, "wait": 0.8, "checkpoint": "insert"},
            {"send": "Vjj", "wait": 0.8, "checkpoint": "visual"},
            {"send": ESC + ":vsplit\r", "wait": 0.8, "checkpoint": "vsplit"},
            {"send": ":set nowrap\r" + "40|", "wait": 0.8, "checkpoint": "nowrap"},
            {"send": ":qa!\r", "wait": 1.0, "checkpoint": "quit"},
        ],
    },
    "less": {
        "command": ["less", "-R", "sample.py"],
        "steps": [
            {"wait": 1.5, "checkpoint": "open"},
            {"send": " ", "wait": 0.8, "checkpoint": "page-down"},
            {"send": "/LINE_040\r", "wait": 0.8, "checkpoint": "search"},
            {"send": "-S\r", "wait": 0.8, "checkpoint": "chop-long-lines"},
            {"send": "G", "wait": 0.8, "checkpoint": "end"},
            {"send": "q", "wait": 1.0, "checkpoint": "quit"},
        ],
    },
    "htop": {
        "command": ["htop", "--no-mouse"],
        "steps": [
            {"wait": 2.5, "checkpoint": "open"},
            {"send": "t", "wait": 1.5, "checkpoint": "tree"},
            {"send": "\x1bOR", "wait": 1.5, "checkpoint": "sort-menu"},
            {"send": ESC, "wait": 1.0},
            {"send": "q", "wait": 1.0, "checkpoint": "quit"},
        ],
    },
    "tmux": {
        "command": ["tmux", "-f", ".tmux.conf", "new-session", "sh"],
        "steps": [
            {"wait": 2.0, "checkpoint": "open"},
            {"send": "printf '\\033[1;31mbold red\\033[0m \\033[38;5;208morange\\033[0m 你好\\n'\r",
             "wait": 1.0, "checkpoint": "colours"},
            {"send": CTRL_B + "%", "wait": 1.0, "checkpoint": "split-right"},
            {"send": "seq 1 40\r", "wait": 1.0, "checkpoint": "scroll-in-pane"},
            {"send": CTRL_B + "\"", "wait": 1.0, "checkpoint": "split-down"},
            {"send": "echo bottom pane\r", "wait": 1.0, "checkpoint": "echo"},
            {"send": "exit\r", "wait": 1.0},
            {"send": "exit\r", "wait": 1.0},
            {"send": "exit\r", "wait": 1.5, "checkpoint": "quit"},
        ],
    },
    "shell": {
        "command": ["sh"],
        "steps": [
            {"wait": 1.0, "checkpoint": "prompt"},
            {"send": "ls -la --color=always /etc | head -30\r", "wait": 1.0, "checkpoint": "ls-colour"},
            {"send": "printf 'wide: 你好世界 combining: e\\314\\201 emoji: \\360\\237\\230\\200 done\\n'\r",
             "wait": 1.0, "checkpoint": "unicode"},
            {"send": "printf '%0200d\\n' 0\r", "wait": 1.0, "checkpoint": "long-line"},
            {"send": "clear\r", "wait": 1.0, "checkpoint": "clear"},
            {"send": "printf 'a\\tb\\tc\\rX\\033[5CY\\n'\r", "wait": 1.0, "checkpoint": "tabs-and-moves"},
        ],
    },
}


def record(name: str) -> dict:
    scenario = {"cols": 80, "rows": 24, **SCENARIOS[name]}
    out = subprocess.run(
        ["docker", "run", "--rm", "-i", "--network", "none", IMAGE],
        input=json.dumps(scenario).encode(), capture_output=True, check=True,
    ).stdout
    result = json.loads(out)
    (OUT / f"{name}.bin").write_bytes(base64.b64decode(result["output"]))
    return {"cols": result["cols"], "rows": result["rows"], "file": f"{name}.bin",
            "checkpoints": result["checkpoints"]}


def main() -> int:
    names = sys.argv[1:] or list(SCENARIOS)
    unknown = [n for n in names if n not in SCENARIOS]
    if unknown:
        print(f"record_all.py: unknown scenarios {unknown}", file=sys.stderr)
        return 1
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["docker", "build", "-q", "-t", IMAGE, str(HERE)], check=True, stdout=subprocess.DEVNULL)
    index = json.loads(INDEX.read_text()) if INDEX.exists() else {}
    for name in names:
        index[name] = record(name)
        size = (OUT / index[name]["file"]).stat().st_size
        print(f"record_all.py: {name}: {size} bytes, {len(index[name]['checkpoints'])} checkpoints")
    lines = [f"  {json.dumps(n)}: {json.dumps(index[n], separators=(', ', ': '))}" for n in sorted(index)]
    INDEX.write_text("{\n" + ",\n".join(lines) + "\n}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
