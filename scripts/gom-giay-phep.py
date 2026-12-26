#!/usr/bin/env python3
"""Gom giấy phép của mọi thư viện Rust vào THIRD-PARTY-LICENSES.txt. Chạy lại khi đổi SetupWindows/Cargo.lock."""
import collections, json, pathlib, subprocess

root = pathlib.Path(__file__).resolve().parent.parent
data = json.loads(subprocess.check_output(
    ["cargo", "metadata", "--format-version", "1", "--locked", "--filter-platform", "x86_64-pc-windows-gnu"], cwd=root / "SetupWindows"))
texts, missing = collections.defaultdict(list), []
for package in sorted(data["packages"], key=lambda p: (p["name"], p["version"])):
    if package["source"] is None:
        continue
    label = f"{package['name']} {package['version']} ({package['license'] or 'xem tệp giấy phép'}) {package['repository'] or ''}".strip()
    folder = pathlib.Path(package["manifest_path"]).parent
    files = [f for f in sorted(folder.rglob("*")) if f.is_file() and len(f.relative_to(folder).parts) <= 2
             and f.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE", "OFL", "UFL")) and f.suffix.lower() not in (".rs", ".html")]
    for file in files:
        text = "\n".join(line.rstrip() for line in file.read_text(errors="replace").strip().splitlines())
        if label not in texts[text]:
            texts[text].append(label)
    if not files:
        missing.append(f"{label}, tác giả: {', '.join(package['authors']) or 'xem kho mã nguồn'}")
line = "=" * 80
parts = ["\n".join(names) + "\n\n" + text for text, names in sorted(texts.items(), key=lambda item: item[1][0])]
if missing:
    parts.append("Các thư viện không kèm tệp giấy phép trong gói; giấy phép ghi trong ngoặc:\n" + "\n".join(missing))
(root / "THIRD-PARTY-LICENSES.txt").write_text(f"\n\n{line}\n".join(parts) + "\n")
print(f"{len(data['packages']) - 1} thư viện, {len(texts)} bản giấy phép, {len(missing)} không kèm tệp")
