#!/usr/bin/env python3
"""Rewrite Rocketbox FBX external texture paths to this project's textures.

The FBX files contain legacy Windows absolute and relative paths. Replacements
preserve each encoded string length so binary FBX offsets remain valid.
"""
from pathlib import Path
import re
import sys

if len(sys.argv) != 4:
    raise SystemExit("usage: patch_rocketbox_fbx.py <fbx-path> <avatar-id> <project-character-folder>")

fbx_path = Path(sys.argv[1])
avatar_id = sys.argv[2]
character_folder = sys.argv[3]
data = fbx_path.read_bytes()

texture_map = {
    "body_color": "body_color.jpg",
    "body_specular": "body_color.jpg",
    "body_normal": "body_normal.png",
    "head_color": "head_color.jpg",
    "head_specular": "head_color.jpg",
    "head_normal": "head_normal.png",
    "opacity_color": "opacity_color.png",
}

replaced = set()
for source_name, target_name in texture_map.items():
    # Match D:\temp\..., ..\..\..\temp\..., ../../temp/... and
    # their optional res:// prefixes without assuming a fixed parent depth.
    old_pattern = (
        rb"(?:res://)?(?:[A-Za-z]:[\\/])?(?:\.\.[\\/])*temp[\\/]+Humans[\\/]+"
        rb"with_opacity_version[\\/]+"
        + re.escape(avatar_id.encode())
        + rb"[\\/]+textures[\\/]+"
        + re.escape(f"{avatar_id}_{source_name}".encode())
        + rb"\.(?:tga|png|jpg|jpeg)"
    )

    matches = list(re.finditer(old_pattern, data))
    if not matches:
        continue

    new_text = f"assets/characters/{character_folder}/{target_name}"
    for match in reversed(matches):
        old = match.group(0)
        new = new_text.encode("ascii")
        padding = len(old) - len(new)
        if padding < 0:
            raise SystemExit(f"Replacement path is longer than source path: {new_text}")

        while padding >= 2:
            new = new.replace(b"/", b"/./", 1)
            padding -= 2
        if padding:
            new = new.replace(b"/", b"//", 1)

        if len(new) != len(old):
            raise SystemExit("Internal error: replacement path length changed")
        data = data[:match.start()] + new + data[match.end():]

    replaced.add(source_name)

if len(replaced) != 7:
    missing = ", ".join(sorted(set(texture_map) - replaced))
    raise SystemExit(f"{fbx_path}: failed to patch all texture references; missing: {missing}")

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {len(replaced)} texture maps for {avatar_id}")
