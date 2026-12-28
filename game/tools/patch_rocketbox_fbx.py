#!/usr/bin/env python3
"""Rewrite Rocketbox FBX external texture paths to this project's textures.

Rocketbox FBX exports may store path strings as ASCII or UTF-16LE. Replacements
preserve the encoded string length so binary FBX offsets remain valid.
"""
from pathlib import Path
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

replaced = 0
for encoding in ("ascii", "utf-16le"):
    working = data
    encoding_replaced = 0

    for source_name, target_name in texture_map.items():
        found = False
        for extension in ("tga", "png", "jpg", "jpeg"):
            old_text = (
                f"../../temp/Humans/with_opacity_version/{avatar_id}/textures/"
                f"{avatar_id}_{source_name}.{extension}"
            )
            old = old_text.encode(encoding)
            if old not in working:
                continue

            new_text = f"assets/characters/{character_folder}/{target_name}"
            new = new_text.encode(encoding)
            padding = len(old) - len(new)
            if padding < 0:
                raise SystemExit(f"Replacement path is longer than source path: {new_text}")

            pad_unit = len("/./".encode(encoding)) - len("/".encode(encoding))
            while padding >= pad_unit:
                new = new.replace("/".encode(encoding), "/./".encode(encoding), 1)
                padding -= pad_unit
            if padding:
                new = new.replace("/".encode(encoding), "//".encode(encoding), 1)

            if len(new) != len(old):
                raise SystemExit("Internal error: replacement path length changed")

            working = working.replace(old, new)
            encoding_replaced += 1
            found = True
            break

        if not found:
            # Try the next encoding before deciding this texture is missing.
            continue

    if encoding_replaced:
        data = working
        replaced = encoding_replaced
        break

if not replaced:
    raise SystemExit(
        f"{fbx_path}: no external texture paths for {avatar_id} found in ASCII or UTF-16LE"
    )

if replaced < 7:
    raise SystemExit(f"{fbx_path}: only {replaced}/7 expected texture references were patched")

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {replaced} texture references for {avatar_id}")
