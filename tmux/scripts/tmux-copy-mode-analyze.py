#!/usr/bin/env python3
"""Summarise a tmux capture-pane -e dump for copy-mode crash forensics."""
from __future__ import annotations

import pathlib
import re
import sys
import unicodedata

ESC_CSI_RE = re.compile(rb"\x1b\[[0-?]*[ -/]*[@-~]")
ESC_OSC_RE = re.compile(rb"\x1b\][^\x07]*(?:\x07|\x1b\\)", re.S)
ESC_DCS_RE = re.compile(rb"\x1bP.*?(?:\x1b\\)", re.S)
ESC_APC_RE = re.compile(rb"\x1b_.*?(?:\x1b\\)", re.S)
ESC_PM_RE = re.compile(rb"\x1b\^.*?(?:\x1b\\)", re.S)
ANSI_RE = re.compile(rb"\x1b(?:\[[0-?]*[ -/]*[@-~]|\][^\x07]*(?:\x07|\x1b\\)|P.*?\x1b\\|_.*?\x1b\\|\^.*?\x1b\\|[@-Z\\-_])", re.S)

path = pathlib.Path(sys.argv[1])
data = path.read_bytes()
text = data.decode("utf-8", "replace")
stripped_bytes = ANSI_RE.sub(b"", data)
stripped = stripped_bytes.decode("utf-8", "replace")
lines = stripped.splitlines()
raw_lines = data.splitlines()

replacement = text.count("\ufffd")
non_ascii = sum(1 for ch in stripped if ord(ch) > 127)
combining = sum(1 for ch in stripped if unicodedata.combining(ch))
wide = sum(1 for ch in stripped if unicodedata.east_asian_width(ch) in {"W", "F"})
controls = sum(1 for ch in stripped if ord(ch) < 32 and ch not in "\n\r\t")
max_chars = max((len(l) for l in lines), default=0)
max_bytes = max((len(l.encode("utf-8", "replace")) for l in lines), default=0)
max_raw_bytes = max((len(l) for l in raw_lines), default=0)
long_lines = sum(1 for l in lines if len(l) > 1000)
very_long_lines = sum(1 for l in lines if len(l) > 4000)

osc = ESC_OSC_RE.findall(data)
csi_count = len(ESC_CSI_RE.findall(data))
dcs_count = len(ESC_DCS_RE.findall(data))
apc = ESC_APC_RE.findall(data)
pm_count = len(ESC_PM_RE.findall(data))
osc8 = sum(1 for x in osc if x.startswith(b"\x1b]8;"))
osc52 = sum(1 for x in osc if x.startswith(b"\x1b]52;"))
osc1337 = sum(1 for x in osc if x.startswith(b"\x1b]1337;"))
kitty_graphics = sum(1 for x in apc if x.startswith(b"\x1b_G"))

suspects = []
if replacement:
    suspects.append(f"invalid_utf8_replacement={replacement}")
if very_long_lines:
    suspects.append(f"very_long_lines={very_long_lines}")
elif long_lines:
    suspects.append(f"long_lines={long_lines}")
if max_raw_bytes > 20000:
    suspects.append(f"max_raw_line_bytes={max_raw_bytes}")
if osc8:
    suspects.append(f"osc8_hyperlinks={osc8}")
if osc52:
    suspects.append(f"osc52_clipboard={osc52}")
if osc1337:
    suspects.append(f"osc1337={osc1337}")
if kitty_graphics:
    suspects.append(f"kitty_graphics={kitty_graphics}")
if dcs_count:
    suspects.append(f"dcs={dcs_count}")
if combining > 1000:
    suspects.append(f"many_combining={combining}")
if wide > 2000:
    suspects.append(f"many_wide={wide}")

print(
    "capture_metrics "
    f"bytes={len(data)} lines={len(lines)} raw_lines={len(raw_lines)} "
    f"max_chars={max_chars} max_bytes={max_bytes} max_raw_bytes={max_raw_bytes} "
    f"non_ascii={non_ascii} wide={wide} combining={combining} controls={controls} replacement={replacement} "
    f"csi={csi_count} osc={len(osc)} osc8={osc8} osc52={osc52} osc1337={osc1337} "
    f"dcs={dcs_count} apc={len(apc)} kitty_graphics={kitty_graphics} pm={pm_count} "
    f"suspects={','.join(suspects) if suspects else 'none'}"
)

# Print the top longest stripped lines with a short preview. Useful without opening captures.
for i, line in sorted(enumerate(lines, 1), key=lambda x: len(x[1]), reverse=True)[:3]:
    preview = line[:180].replace("\t", "\\t")
    print(f"long_line line={i} chars={len(line)} preview={preview!r}")
