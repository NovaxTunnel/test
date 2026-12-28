#!/usr/bin/env python3
"""Rewrite Rocketbox FBX external texture paths to this project's textures.

The FBX files contain legacy paths outside the Godot project root. Keep each
replacement byte-for-byte the same length so binary FBX offsets remain valid.
"""
from pathlib import Path
import re
import sys

if len(sys.argv) != 4:
    raise SystemExit("usage: patch_rocketbox_fbx.py <fbx-path> <expected-avatar-id> <project-character-folder>")

fbx_path = Path(sys.argv[1])
expected_avatar_id = sys.argv[2]
character_folder = sys.argv[3]
data = fbx_path.read_bytes()

avatar_ids = set(re.findall(
    rb"(?:\.\./){1,4}temp/Humans/with_opacity_version/([^/\x00]+)/textures/",
    data,
))
if not avatar_ids:
    print(f"{fbx_path}: no legacy external texture paths; keeping source materials")
    raise SystemExit(0)
if expected_avatar_id.encode() not in avatar_ids:
    found = ", ".join(sorted(x.decode(errors="replace") for x in avatar_ids))
    raise SystemExit(f"{fbx_path}: expected avatar ID {expected_avatar_id}, found {found}")

texture_map = {
    "body_color": "body_color.jpg",
    "body_specular": "body_color.jpg",
    "body_normal": "body_normal.png",
    "head_color": "head_color.jpg",
    "head_specular": "head_color.jpg",
    "head_normal": "head_normal.png",
    "opacity_color": "opacity_color.png",
}

replaced = 0
for source_name, target_name in texture_map.items():
    pattern = re.compile(
        rb"((?:\.\./){1,4}temp/Humans/with_opacity_version/"
        + re.escape(expected_avatar_id.encode())
        + rb"/textures/[^/\x00]*_"
        + source_name.encode()
        + rb"\.(?:tga|png|jpg|jpeg))"
    )
    matches = [m.group(1) for m in pattern.finditer(data)]
    if not matches:
        raise SystemExit(f"{fbx_path}: no source reference found for {source_name}")

    new = f"assets/characters/{character_folder}/{target_name}".encode()
    for old in set(matches):
        if len(new) > len(old):
            raise SystemExit(f"Replacement path is longer than source path: {new.decode()}")

        replacement = new
        padding = len(old) - len(replacement)
        while padding >= 2:
            replacement = replacement.replace(b"/", b"/./", 1)
            padding -= 2
        if padding:
            replacement = replacement.replace(b"/", b"//", 1)

        if len(replacement) != len(old):
            raise SystemExit("Internal error: replacement path length changed")
        data = data.replace(old, replacement)
        replaced += 1

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {replaced} texture references for {expected_avatar_id}")
