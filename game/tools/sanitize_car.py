#!/usr/bin/env python3
"""Removes third-party trademarks and English lettering from the CC BY Car Concept textures."""
import io, json, os, struct
from PIL import Image, ImageDraw

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "vehicles", "concept", "CarConcept.glb")

data = open(PATH, "rb").read()
jlen = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + jlen])
binary = data[20 + jlen + 8:]


def edit(index, img):
    if index == 3:      # logo atlas; other parts sample its black background, so keep it black
        return Image.new("RGB", img.size, (3, 2, 4))
    if index == 10:     # tyre side wall print
        return Image.new("RGB", img.size, (30, 30, 30))
    if index == 11:     # embossed tyre lettering (normal map)
        return Image.new("RGB", img.size, (128, 128, 255))
    if index == 6:      # dashboard captions
        out = img.convert("RGB")
        ImageDraw.Draw(out).rectangle([0, int(out.height * 0.80), out.width, int(out.height * 0.945)], fill=(0, 0, 0))
        return out
    return None


replaced = {}
for i, image in enumerate(gltf["images"]):
    view = gltf["bufferViews"][image["bufferView"]]
    start = view.get("byteOffset", 0)
    new = edit(i, Image.open(io.BytesIO(binary[start:start + view["byteLength"]])))
    if new is not None:
        buf = io.BytesIO()
        new.save(buf, "PNG")
        image["mimeType"] = "image/png"
        replaced[image["bufferView"]] = buf.getvalue()

out = bytearray()
for i, view in enumerate(gltf["bufferViews"]):
    start = view.get("byteOffset", 0)
    chunk = replaced.get(i, binary[start:start + view["byteLength"]])
    out += b"\0" * (-len(out) % 4)
    view["byteOffset"] = len(out)
    view["byteLength"] = len(chunk)
    out += chunk
out += b"\0" * (-len(out) % 4)
gltf["buffers"][0]["byteLength"] = len(out)
js = json.dumps(gltf, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
total = 12 + 8 + len(js) + 8 + len(out)
with open(PATH, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, total))
    f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
    f.write(struct.pack("<II", len(out), 0x004E4942) + bytes(out))
print("sanitised", len(replaced), "textures")
