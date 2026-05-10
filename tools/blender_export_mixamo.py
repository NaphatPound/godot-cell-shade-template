"""
blender_export_mixamo.py — Mixamo-friendly FBX export from a .blend.

Usage (called by Blender, NOT by Python directly):
    blender --background INPUT.blend --python blender_export_mixamo.py -- OUT_DIR

Args after the `--` separator:
    OUT_DIR (required) — folder to write character.fbx + flat .png textures.
                          Will be wiped + recreated on each run.
                          A sibling `<OUT_DIR>/../<basename>_for_mixamo.zip`
                          is created next to OUT_DIR.

Pipeline:
    1. pack_all() — guarantees image data lives inside the .blend.
    2. flatten materials — every material is rebuilt as
       Image Texture -> Principled BSDF.Base Color -> Material Output
       so the FBX exporter writes a real diffuse_texture reference for it.
       The "right" image is chosen by a name + size + connectivity heuristic.
    3. write all images flat into OUT_DIR with sanitized .png filenames and
       repoint each Image data-block's filepath to that location.
    4. export FBX with path_mode='AUTO', embed_textures=False — Mixamo
       strips embedded data, so we ship textures as siblings instead.
    5. zip OUT_DIR into <OUT_DIR>/../<OUT_DIR_BASENAME>_for_mixamo.zip
       so it's a single drag-and-drop upload.
"""

import bpy
import os
import shutil
import sys
import zipfile


def parse_args() -> dict:
    # Blender forwards everything after `--` to the script unchanged.
    if "--" in sys.argv:
        argv = sys.argv[sys.argv.index("--") + 1 :]
    else:
        argv = []
    if not argv:
        raise SystemExit("usage: blender --background IN.blend --python this.py -- OUT_DIR [--overrides FILE]")
    out_dir = os.path.abspath(argv[0])
    overrides_path = None
    if "--overrides" in argv:
        i = argv.index("--overrides")
        if i + 1 < len(argv):
            overrides_path = os.path.abspath(argv[i + 1])
    return {"out_dir": out_dir, "overrides_path": overrides_path}


def load_overrides(path):
    """Optional JSON: { "Material Name": "Image Name", ... } — exact match wins
    over the trace-then-heuristic resolver. Use this to fix mis-picked textures
    after reading the manifest the script writes on every run."""
    if not path or not os.path.exists(path):
        return {}
    import json
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        return {}
    return {str(k): str(v) for k, v in data.items()}


# ---------------------- material → main image resolution ----------------- #
#
# Two-tier:
#   1. trace_main_image() walks the actual shader graph from Material Output
#      → Surface backwards, descending into Group nodes (MToon, VRM 1.0,
#      ShaderNodeBsdfPrincipled, common Mix/Math passthroughs) until it
#      hits an Image Texture node on a "main color" input. This is the
#      authoritative answer because it matches what the artist wired.
#   2. pick_main_image() is a name/size heuristic kept as a fallback when
#      tracing dead-ends (e.g., a material with only constant inputs).

# Socket names commonly used as the "diffuse / base color" input across
# Principled BSDF, MToon (VRM 0.x add-on), VRM 1.0 add-on, Honoka shaders,
# and a few stock pass-through nodes. Order matters — earlier wins on ties.
# MToon-specific sockets are listed FIRST so they beat the generic "Color"
# input (which on MToon group nodes is sometimes `_ShadeColor`, not
# `_MainTex`). Generic "Color" / "Color1" / "A" are the last-resort tier.
MAIN_COLOR_SOCKET_NAMES = (
    "_MainTex", "MainTex", "Main Texture", "Main Tex",
    "Lit Color, Alpha", "Lit Color", "Lit Texture",
    "Base Color", "BaseColor", "_BaseMap", "BaseMap",
    "Diffuse", "Diffuse Color", "Albedo", "Albedo Texture",
    "Color", "Color1", "A",
)

# Node group identifiers (matched against bl_idname AND tree name) that we
# treat as "diffuse-bearing" — descend into them.
GROUP_PASSTHROUGH = ("ShaderNodeGroup", "ShaderNodeBsdfPrincipled")
PASSTHROUGH_NODES = (
    "MIX_RGB", "MIX", "MATH", "GAMMA", "HUE_SAT", "BRIGHTCONTRAST",
    "INVERT", "RGB_CURVE", "VALTORGB", "BSDF_DIFFUSE", "BSDF_TRANSPARENT",
    "ADD_SHADER", "MIX_SHADER", "EMISSION",
)


def _trace_socket(socket, depth: int, trail=None):
    if trail is None:
        trail = []
    if depth > 24 or socket is None or not socket.is_linked:
        return None
    from_node = socket.links[0].from_node

    if from_node.type == "TEX_IMAGE" and from_node.image is not None and from_node.image.size[0] > 0:
        trail.append(("TEX_IMAGE", from_node.image.name))
        return from_node.image

    if from_node.type == "GROUP":
        trail.append(("GROUP", from_node.node_tree.name if from_node.node_tree else "?"))
        for name in MAIN_COLOR_SOCKET_NAMES:
            inp = from_node.inputs.get(name)
            if inp is not None and inp.is_linked:
                img = _trace_socket(inp, depth + 1, trail)
                if img is not None:
                    trail.append(("via socket", name))
                    return img
        for inp in from_node.inputs:
            if inp.is_linked and getattr(inp, "type", "") in ("RGBA", "VALUE"):
                img = _trace_socket(inp, depth + 1, trail)
                if img is not None:
                    trail.append(("via fallback socket", inp.name))
                    return img

    if from_node.type == "BSDF_PRINCIPLED":
        trail.append(("BSDF_PRINCIPLED", from_node.name))
        for name in MAIN_COLOR_SOCKET_NAMES:
            inp = from_node.inputs.get(name)
            if inp is not None and inp.is_linked:
                img = _trace_socket(inp, depth + 1, trail)
                if img is not None:
                    trail.append(("via socket", name))
                    return img

    if from_node.type in PASSTHROUGH_NODES:
        trail.append((from_node.type, from_node.name))
        for inp in from_node.inputs:
            if inp.is_linked and getattr(inp, "type", "") == "RGBA":
                img = _trace_socket(inp, depth + 1, trail)
                if img is not None:
                    return img
        for inp in from_node.inputs:
            if inp.is_linked:
                img = _trace_socket(inp, depth + 1, trail)
                if img is not None:
                    return img

    return None


def trace_main_image(mat, trail=None):
    if not mat.use_nodes or mat.node_tree is None:
        return None
    output = next(
        (n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output),
        None,
    )
    if output is None:
        output = next((n for n in mat.node_tree.nodes if n.type == "OUTPUT_MATERIAL"), None)
    if output is None:
        return None
    return _trace_socket(output.inputs.get("Surface"), 0, trail)


# Heuristic fallback (filename patterns + size + connectivity).
NEGATIVE_KEYWORDS = (
    "normal", "_nrm", "_nml", "_n_", "_n.", "nrm.",
    "metal", "rough", "_orm", "specular", "ao", "occlusion",
    "matcap", "shader_none", "thumbnail", "viewer", "_mask",
    "emission", "_em.", "outline", "edge", "rim",
)
POSITIVE_KEYWORDS_HARD = (
    "maintex", "diffuse", "albedo", "basecolor", "base_color", "color_map",
)
POSITIVE_KEYWORDS_SOFT = (
    "body", "face", "hair", "cloth", "skin", "outfit", "eye", "tex",
)


def score_image(img, node, mat) -> int:
    name = img.name.lower()
    score = 0
    if any(k in name for k in POSITIVE_KEYWORDS_HARD):
        score += 30
    if any(k in name for k in POSITIVE_KEYWORDS_SOFT):
        score += 8
    if any(k in name for k in NEGATIVE_KEYWORDS):
        score -= 50
    base = os.path.splitext(name)[0]
    if base.startswith("_") and base[1:].isdigit():
        score += 6
    score += min(int((img.size[0] * img.size[1]) ** 0.5 / 256.0), 6)
    if any(link.from_node is node for link in mat.node_tree.links):
        score += 4
    mat_base = mat.name.split(".")[0].lower()
    if len(mat_base) >= 3 and mat_base in name:
        score += 12
    return score


def pick_main_image(mat):
    """Heuristic fallback used when shader-graph tracing returns None."""
    if not mat.use_nodes:
        return None
    candidates = []
    for node in mat.node_tree.nodes:
        if node.type != "TEX_IMAGE" or node.image is None:
            continue
        if node.image.size[0] == 0:
            continue
        candidates.append((score_image(node.image, node, mat), node.image))
    if not candidates:
        return None
    candidates.sort(key=lambda x: -x[0])
    return candidates[0][1]


def resolve_main_image(mat):
    """Trace the graph; fall back to the heuristic. Returns (image, source-tag, trail)."""
    trail = []
    img = trace_main_image(mat, trail)
    if img is not None:
        return img, "trace", trail
    img = pick_main_image(mat)
    if img is not None:
        return img, "guess", []
    return None, "none", []


def rebuild_material(mat, image) -> None:
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if "Alpha" in bsdf.inputs:
        # Cutout-alpha layers (eyelash, brows on top of face) need this so
        # Mixamo doesn't render them as opaque white squares.
        nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    out.location = (320, 0)
    bsdf.location = (0, 0)
    tex.location = (-320, 0)


# ---------------------- image saving (flat, in OUT_DIR) ------------------- #


def sanitize(name: str) -> str:
    base = os.path.splitext(os.path.basename(name))[0]
    return "".join(c if (c.isalnum() or c in "._-") else "_" for c in base)


def save_images_flat(out_dir: str) -> int:
    """Repoint every image's filepath into OUT_DIR and write a .png."""
    written = 0
    seen = set()
    for img in bpy.data.images:
        if img.size[0] == 0 or img.size[1] == 0:
            continue
        base = sanitize(img.name)
        target = os.path.join(out_dir, base + ".png")
        suffix = 1
        while target.lower() in seen:
            suffix += 1
            target = os.path.join(out_dir, f"{base}_{suffix}.png")
        seen.add(target.lower())
        img.filepath_raw = target
        img.file_format = "PNG"
        try:
            img.save()
            written += 1
        except RuntimeError as e:
            print(f"  ! image save skipped for {img.name}: {e}")
    return written


# ---------------------- main ---------------------------------------------- #


def list_images_in_material(mat):
    """Return every (Image, node_label) referenced by the material's tree."""
    out = []
    if mat.use_nodes and mat.node_tree is not None:
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image is not None and n.image.size[0] > 0:
                out.append((n.image, n.label or n.name))
    return out


def write_manifest(out_dir, picks):
    """Write a human-readable manifest of picked images + every alternative
    image referenced by each material. Use it to spot mis-picks and copy a
    correct mapping into an `overrides.json` file passed via --overrides."""
    import json
    text_path = os.path.join(out_dir, "_manifest.txt")
    json_path = os.path.join(out_dir, "_overrides_template.json")
    template = {}
    with open(text_path, "w", encoding="utf-8") as f:
        f.write("# material -> picked image  (alternatives in [])\n")
        f.write("# How to fix a wrong pick:\n")
        f.write("#   1. copy _overrides_template.json -> overrides.json\n")
        f.write("#   2. change the value of the wrong material to the right image name\n")
        f.write("#   3. re-run:  export_mixamo.bat <input.blend> <out_dir> overrides.json\n\n")
        for mat_name, picked, alts, trail in picks:
            alt_names = [a for a in alts if a != picked]
            f.write(f"{mat_name}\n")
            f.write(f"    picked   : {picked}\n")
            if alt_names:
                f.write(f"    options  : {', '.join(alt_names)}\n")
            if trail:
                f.write(f"    via      : {' -> '.join(f'{k}:{v}' for k, v in trail)}\n")
            f.write("\n")
            template[mat_name] = picked
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(template, f, indent=2, ensure_ascii=False)
    print(f"manifest -> {text_path}")
    print(f"override template -> {json_path}")


def main() -> None:
    args = parse_args()
    out_dir: str = args["out_dir"]
    out_fbx = os.path.join(out_dir, "character.fbx")
    zip_path = os.path.join(
        os.path.dirname(out_dir.rstrip("\\/")),
        os.path.basename(out_dir.rstrip("\\/")) + "_for_mixamo.zip",
    )
    overrides = load_overrides(args.get("overrides_path"))
    if overrides:
        print(f"loaded {len(overrides)} material overrides from {args['overrides_path']}")

    if os.path.exists(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    try:
        bpy.ops.file.pack_all()
    except Exception as e:
        print(f"pack_all() warning: {e}")

    print(f"materials before flatten: {len(bpy.data.materials)}")
    flattened, unmatched, traced, guessed, overridden = 0, [], 0, 0, 0
    picks = []  # for the manifest
    for mat in bpy.data.materials:
        if mat.users == 0:
            continue
        alts = [img.name for img, _ in list_images_in_material(mat)]
        img = None
        source = "none"
        trail = []
        if mat.name in overrides:
            wanted = overrides[mat.name]
            img = bpy.data.images.get(wanted)
            if img is None:
                for candidate in (wanted, wanted + ".png", os.path.splitext(wanted)[0]):
                    img = bpy.data.images.get(candidate)
                    if img is not None:
                        break
            if img is not None:
                source = "override"
                overridden += 1
        if img is None:
            img, source, trail = resolve_main_image(mat)
        if img is None:
            unmatched.append(mat.name)
            picks.append((mat.name, "(none)", alts, []))
            continue
        picks.append((mat.name, img.name, alts, trail))
        print(f"  [{source:8s}] {mat.name:40s} -> {img.name}")
        if source == "trace":
            traced += 1
        elif source == "guess":
            guessed += 1
        mat.use_nodes = True
        rebuild_material(mat, img)
        flattened += 1
    print(
        f"flattened {flattened} materials  "
        f"(override={overridden}, trace={traced}, guess={guessed}); unmatched: {unmatched}"
    )

    written = save_images_flat(out_dir)
    print(f"wrote {written} images to {out_dir}")

    for obj in bpy.data.objects:
        obj.hide_set(False)
        obj.hide_viewport = False
        obj.hide_select = False
    bpy.ops.object.select_all(action="SELECT")

    n_mesh = sum(1 for o in bpy.data.objects if o.type == "MESH")
    n_arm = sum(1 for o in bpy.data.objects if o.type == "ARMATURE")
    print(f"objects: meshes={n_mesh} armatures={n_arm}")

    bpy.ops.export_scene.fbx(
        filepath=out_fbx,
        use_selection=False,
        use_visible=False,
        use_active_collection=False,
        object_types={"MESH", "ARMATURE", "EMPTY"},
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        bake_space_transform=False,
        mesh_smooth_type="FACE",
        use_subsurf=False,
        use_mesh_modifiers=True,
        use_mesh_edges=False,
        use_tspace=True,
        use_custom_props=False,
        add_leaf_bones=False,
        primary_bone_axis="Y",
        secondary_bone_axis="X",
        use_armature_deform_only=False,
        armature_nodetype="NULL",
        bake_anim=False,
        path_mode="AUTO",
        embed_textures=False,
        batch_mode="OFF",
        axis_forward="-Z",
        axis_up="Y",
    )

    write_manifest(out_dir, picks)
    files = sorted(os.listdir(out_dir))
    print(f"final files in {out_dir}: {len(files)}")

    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for root, _dirs, files_in in os.walk(out_dir):
            for fname in files_in:
                full = os.path.join(root, fname)
                rel = os.path.relpath(full, out_dir)
                z.write(full, arcname=rel)
    print(f"created mixamo zip -> {zip_path} ({os.path.getsize(zip_path)} bytes)")


if __name__ == "__main__":
    main()
