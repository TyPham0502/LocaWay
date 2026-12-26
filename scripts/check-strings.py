#!/usr/bin/env python3
"""Tìm câu có trong code mà chưa có trong App/Localizable.xcstrings.
Build cho Simulator với -derivedDataPath build-sim trước, rồi chạy: python3 scripts/check-strings.py"""
import glob, json, pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent
used = set()
for path in glob.glob(f"{root}/build-sim/Build/Intermediates.noindex/LocaWay.build/*/LocaWay*.build/**/*.stringsdata", recursive=True):
    for entries in json.load(open(path)).get("tables", {}).values():
        used |= {entry["key"] for entry in entries}
if not used:
    sys.exit("Chưa build cho Simulator.")
known = set(json.load(open(root / "App/Localizable.xcstrings"))["strings"])
missing = sorted(used - known)
print("\n".join(missing) or f"Đủ: {len(used)} câu trong code đều đã có bản dịch.")
sys.exit(1 if missing else 0)
