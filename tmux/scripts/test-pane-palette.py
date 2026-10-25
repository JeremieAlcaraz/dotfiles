#!/usr/bin/env python3
"""Teste les réponses OSC 4 sur un serveur jetable sans client Kitty."""
import importlib.util
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True


def worker(output):
    import select
    import termios
    import tty

    fd = sys.stdin.fileno()
    saved = termios.tcgetattr(fd)
    try:
        tty.setraw(fd)
        os.write(1, b"".join(f"\x1b]4;{i};?\x1b\\".encode() for i in range(256)))
        data = b""
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            if select.select([fd], [], [], 0.1)[0]:
                data += os.read(fd, 65536)
            if len(re.findall(rb"\x1b\]4;\d+;rgb:[0-9a-f/]+\x1b\\", data)) == 256:
                break
        Path(output).write_text(json.dumps(data.decode()))
    finally:
        termios.tcsetattr(fd, termios.TCSANOW, saved)


def main():
    script = Path(__file__).with_name("pane-palette.py")
    spec = importlib.util.spec_from_file_location("palette", script)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    colors = module.palette()
    assert len(colors) == 256
    theme = script.parents[2] / "kitty/themes/catppuccin-frappe.conf"
    ansi = dict(re.findall(r"^color(\d+)\s+#([0-9a-f]{6})", theme.read_text(), re.M))
    assert colors[:16] == [ansi[str(i)] for i in range(16)]
    with tempfile.TemporaryDirectory(prefix="tmux-palette-test-") as directory:
        socket = str(Path(directory) / "socket")
        output = str(Path(directory) / "replies.json")
        tmux = ["tmux", "-S", socket]
        env = dict(os.environ)
        env.pop("TMUX", None)
        def run(*args, **kwargs):
            return subprocess.run(tmux + list(args), env=env, check=True, capture_output=True, **kwargs)
        try:
            run("-f", "/dev/null", "new-session", "-d", "-s", "test", "sleep 30")
            config = subprocess.check_output([sys.executable, str(script)])
            run("source-file", "-", input=config)
            assert len(run("show-options", "-gw", "pane-colours").stdout.splitlines()) == 256
            command = shlex.join([sys.executable, str(Path(__file__).resolve()), "--worker", output])
            run("new-window", "-d", "-t", "test:", command)
            deadline = time.monotonic() + 6
            while not Path(output).exists() and time.monotonic() < deadline:
                time.sleep(0.05)
            data = json.loads(Path(output).read_text())
            replies = re.findall(r"\x1b\]4;(\d+);rgb:([0-9a-f/]+)\x1b\\", data)
            assert len(replies) == 256, len(replies)
            assert {int(index) for index, _ in replies} == set(range(256))
            assert re.sub(r"\x1b\]4;\d+;rgb:[0-9a-f/]+\x1b\\", "", data) == ""
            for index, rgb in replies:
                expected = colors[int(index)]
                components = [int(part, 16) for part in rgb.split("/")]
                # tmux emits either two- or four-digit RGB components.
                normalized = [value >> 8 if len(part) == 4 else value for value, part in zip(components, rgb.split("/"))]
                assert normalized == [int(expected[i:i+2], 16) for i in (0, 2, 4)]
            print("PASS: 256 réponses OSC 4 locales, complètes et exactes, sans terminal externe ; ANSI identiques à Kitty.")
        finally:
            subprocess.run(tmux + ["kill-server"], env=env, capture_output=True)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--worker":
        worker(sys.argv[2])
    else:
        main()
