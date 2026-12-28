#!/usr/bin/env python3
"""Rewrite Rocketbox FBX external texture paths to this project's textures.

Rocketbox FBX files contain Windows absolute and relative legacy paths. The
replacement strings preserve their byte lengths so binary FBX offsets stay valid.
"""
from pathlib import Path
import sys

if len(sys.argv) != 4:
    raise SystemExit("usage: patch_rocketbox_fbx.py <fbx-path> <avatar-id> <project-character-folder>")

fbx_path = Path(sys.argv[1])
avatar_id = sys.argv[2]
character_folder = sys.argv[3]
data = fbx_path.read_bytes()
bs = chr(92)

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
    old_names = []
    for extension in ("tga", "png", "jpg", "jpeg"):
        tail = f"Humans{bs}with_opacity_version{bs}{avatar_id}{bs}textures{bs}{avatar_id}_{source_name}.{extension}"
        old_names.extend([
            f"D:{bs}temp{bs}{tail}",
            f"..{bs}..{bs}..{bs}..{bs}..{bs}temp{bs}{tail}",
            f"../../../../..{bs}temp{bs}{tail}",
            f"../../temp/Humans/with_opacity_version/{avatar_id}/textures/{avatar_id}_{source_name}.{extension}",
        ])

    new_text = f"assets/characters/{character_folder}/{target_name}"
    for old_text in old_names:
        for encoding in ("ascii", "utf-16le"):
            old = old_text.encode(encoding)
            if old not in data:
                continue

            new = new_text.encode(encoding)
            padding = len(old) - len(new)
            if padding < 0:
                raise SystemExit(f"Replacement path is longer than source path: {new_text}")

            slash = "/".encode(encoding)
            dot_segment = "/./".encode(encoding)
            duplicate_slash = "//".encode(encoding)
            pad_unit = len(dot_segment) - len(slash)
            while padding >= pad_unit:
                new = new.replace(slash, dot_segment, 1)
                padding -= pad_unit
            if padding:
                new = new.replace(slash, duplicate_slash, 1)

            if len(new) != len(old):
                raise SystemExit("Internal error: replacement path length changed")

            data = data.replace(old, new)
            replaced.add(source_name)

if len(replaced) != 7:
    missing = ", ".join(sorted(set(texture_map) - replaced))
    raise SystemExit(f"{fbx_path}: failed to patch all texture references; missing: {missing}")

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {len(replaced)} texture maps for {avatar_id}")
