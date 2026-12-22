"""Packs models/source/*.glb into models/WildHunt_Models.glb (one import for everything).

Needs: pip install trimesh pillow numpy
Layout matters: ModelLibrary.lua works out the forward direction from it. Animal i stands
in front (-Z) of rifle i, and everything faces -Z. Rifles 2-5 are recoloured copies of
Rifle1 until models/source/Rifle2.glb ... exist.
"""
import os
import numpy as np, trimesh
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models")
ANIMALS = ["Rabbit", "Fox", "Deer", "Boar", "Bear"]
# Degrees around Y that turn each source file to face -Z (default: animals face +Z, rifles +X)
TURN = {}
TEXTURE = 512
RECOLOUR = {  # level: (barrel, wood), matching the rifle colours in GameConfig
    2: ((70, 155, 255), (120, 78, 48)),
    3: ((185, 95, 255), (70, 50, 60)),
    4: ((255, 190, 40), (90, 50, 35)),
    5: ((255, 60, 125), (45, 40, 60)),
}

def load(name):
    path = os.path.join(ROOT, "source", name + ".glb")
    if not os.path.exists(path):
        return None
    scene = trimesh.load(path)
    parts = scene.dump() if hasattr(scene, "dump") else [scene]
    assert len(parts) == 1, f"{name}: expected one mesh, got {len(parts)}"
    mesh = parts[0]
    assert len(mesh.faces) <= 10000, f"{name}: too many triangles"
    return mesh

def recolour(mesh, barrel, wood):
    """Tint the barrel and the wood, keeping the shading already in the texture."""
    image = mesh.visual.material.baseColorTexture.convert("RGB")
    w, h = image.size
    pixels = np.asarray(image).astype(float)
    # Barrel = triangles in the front third, above the wooden fore-end (source faces +X)
    low, size = mesh.bounds[0], mesh.extents
    f = (mesh.triangles_center - low) / size
    is_barrel = (f[:, 0] > 0.85) | ((f[:, 0] > 0.66) & (f[:, 1] > 0.545))
    mask = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(mask)
    uv = mesh.visual.uv * [w, -h] + [0, h]
    for face in mesh.faces[is_barrel]:
        draw.polygon([tuple(p) for p in uv[face]], fill=255, outline=255)
    barrel_mask = np.asarray(mask.filter(ImageFilter.MaxFilter(5))) > 0
    light = pixels.mean(axis=2, keepdims=True)
    wooden = (pixels[..., 0] - pixels[..., 2] > 45) & ~barrel_mask
    out = pixels.copy()
    for m, colour in ((barrel_mask, barrel), (wooden, wood)):
        shade = np.clip(light / np.median(light[m]), 0.6, 1.25)
        out[m] = (shade * np.array(colour))[m]
    copy = mesh.copy()
    copy.visual.material = mesh.visual.material.copy()
    copy.visual.material.baseColorTexture = Image.fromarray(np.clip(out, 0, 255).astype("uint8"))
    return copy

def main():
    scene = trimesh.Scene()
    items = [(n, i, 0, 180) for i, n in enumerate(ANIMALS)]
    items += [(f"Rifle{i + 1}", i, 1, 90) for i in range(5)]
    for name, column, row, turn in items:
        mesh = load(name)
        if mesh is None and row == 1 and column + 1 in RECOLOUR:
            mesh = recolour(load("Rifle1"), *RECOLOUR[column + 1])
        if mesh is None:
            print("missing", name)
            continue
        mesh.apply_transform(trimesh.transformations.rotation_matrix(np.radians(TURN.get(name, turn)), [0, 1, 0]))
        # 5 units long, centred on its spot
        mesh.apply_translation(-mesh.bounds.mean(axis=0))
        mesh.apply_scale(5 / mesh.extents[2])
        mesh.apply_translation([(column - 2) * 7, mesh.extents[1] / 2, row * 9])
        material = mesh.visual.material
        material.name = name
        material.baseColorTexture = material.baseColorTexture.convert("RGB").resize((TEXTURE, TEXTURE), Image.LANCZOS)
        material.metallicFactor, material.roughnessFactor = 0.0, 1.0
        scene.add_geometry(mesh, node_name=name, geom_name=name)
        print(name, len(mesh.faces), "triangles")
    scene.export(os.path.join(ROOT, "WildHunt_Models.glb"), include_normals=True)

main()
