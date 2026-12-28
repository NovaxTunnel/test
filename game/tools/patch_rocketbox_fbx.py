#!/usr/bin/env python3
"""Rewrite Rocketbox FBX external texture paths to this project's licensed textures.

The FBX files contain legacy paths outside the Godot project root. Keep each
replacement byte-for-byte the same length so both ASCII and binary FBX files
remain structurally valid without re-serializing the FBX container.
"""
from pathlib import Path
import sys

if len(sys.argv) != 4:
    raise SystemExit("usage: patch_rocketbox_fbx.py <fbx-path> <rocketbox-id> <project-character-folder>")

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

replaced = []
for source_name, target_name in texture_map.items():
    old = f"../../temp/Humans/with_opacity_version/{avatar_id}/textures/{avatar_id}_{source_name}.tga".encode()
    new = f"assets/characters/{character_folder}/{target_name}".encode()

    if old not in data:
        raise SystemExit(f"Expected FBX texture reference was not found: {old.decode()}")

    if len(new) > len(old):
        raise SystemExit(f"Replacement path is longer than source path: {new.decode()}")

    # Add harmless current-directory path segments to preserve the FBX string length.
    padding = len(old) - len(new)
    while padding >= 2:
        new = new.replace(b"/", b"/./", 1)
        padding -= 2
    if padding:
        new = new.replace(b"/", b"//", 1)

    if len(new) != len(old):
        raise SystemExit("Internal error: replacement path length changed")

    data = data.replace(old, new)
    replaced.append(source_name)

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {len(replaced)} texture references -> project textures")
