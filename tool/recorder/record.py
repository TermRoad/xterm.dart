"""Runs one scenario under a pseudo-terminal and writes its output to stdout as JSON:
{"cols", "rows", "output" (base64 of every byte the program wrote), "checkpoints": [[name, offset]]}.

A scenario is a list of steps read from stdin as JSON: {"cols", "rows", "command": [...],
"steps": [{"send": text, "wait": seconds, "checkpoint": name}]}. After each step's wait, the
output so far is marked with the step's checkpoint name, if it has one.
"""

import base64
import fcntl
import json
import os
import pty
import select
import struct
import sys
import termios
import time


def main() -> None:
    scenario = json.load(sys.stdin)
    cols, rows = scenario["cols"], scenario["rows"]
    pid, fd = pty.fork()
    if pid == 0:
        os.execvp(scenario["command"][0], scenario["command"])
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
    output = bytearray()
    checkpoints = []

    def drain(seconds: float) -> None:
        end = time.monotonic() + seconds
        while (left := end - time.monotonic()) > 0:
            ready, _, _ = select.select([fd], [], [], left)
            if not ready:
                continue
            try:
                chunk = os.read(fd, 65536)
            except OSError:
                return
            if not chunk:
                return
            output.extend(chunk)

    for step in scenario["steps"]:
        if "send" in step:
            os.write(fd, step["send"].encode("utf-8"))
        drain(step.get("wait", 0.5))
        if "checkpoint" in step:
            checkpoints.append([step["checkpoint"], len(output)])

    try:
        os.kill(pid, 9)
    except ProcessLookupError:
        pass
    json.dump({"cols": cols, "rows": rows, "output": base64.b64encode(bytes(output)).decode(),
               "checkpoints": checkpoints}, sys.stdout)


main()
