#!/usr/bin/env python3
"""Rewrite Rocketbox FBX texture references to sibling texture files.

Godot resolves FBX texture paths relative to the FBX file's directory. Keep
each replacement byte-for-byte the original length so FBX binary offsets stay
valid, while using harmless ./ path components for padding.
"""
from pathlib import Path
import re
import sys

if len(sys.argv) != 4:
    raise SystemExit("usage: patch_rocketbox_fbx.py <fbx-path> <avatar-id> <project-character-folder>")

fbx_path = Path(sys.argv[1])
avatar_id = sys.argv[2]
character_folder = sys.argv[3]  # Retained for the existing build script interface.
data = fbx_path.read_bytes()

texture_map = {
    "body_color": "body_color.jpg",
    "body_specular": "body_color.jpg",
    "body_normal": "body_normal.png",
    "head_color": "head_color.jpg",
    "head_specular": "head_color.jpg",
    "head_normal": "head_normal.png",
    "opacity_color": "opacity_color.tga" if character_folder == "m3" else "opacity_color.png",
}

replaced = set()
for source_name, target_name in texture_map.items():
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

    # The source FBX sits beside body_color.jpg, head_color.jpg, etc.
    # A full res://assets/... path is incorrectly prefixed by Godot's FBX
    # importer with the FBX directory, producing duplicated path segments.
    for match in reversed(matches):
        old = match.group(0)
        new = target_name.encode("ascii")
        padding = len(old) - len(new)
        if padding < 0:
            raise SystemExit(f"Replacement filename is longer than source path: {target_name}")

        if padding % 2:
            new = b".//" + new
            padding -= 3
        while padding:
            new = b"./" + new
            padding -= 2

        if len(new) != len(old):
            raise SystemExit("Internal error: replacement path length changed")
        data = data[:match.start()] + new + data[match.end():]

    replaced.add(source_name)

if len(replaced) != 7:
    missing = ", ".join(sorted(set(texture_map) - replaced))
    raise SystemExit(f"{fbx_path}: failed to patch all texture references; missing: {missing}")

fbx_path.write_bytes(data)
print(f"Patched {fbx_path}: {len(replaced)} texture maps for {avatar_id} ({character_folder})")
