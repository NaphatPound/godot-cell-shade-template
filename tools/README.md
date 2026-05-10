---
title: tools — Mixamo Export Helpers
type: docs
created: 2026-05-10
tags: [blender, mixamo, fbx, vroid, mtoon]
---

# tools/

Utilities for getting **VRoid / MToon-style anime characters into Mixamo with their colors intact.**

The problem this solves: Mixamo's auto-rigger reads the FBX's per-material `DiffuseTexture` slot. When the source `.blend` uses MToon / VRoid custom shader node groups, Blender's FBX exporter can't trace `Base Color` back to a single image and writes **no** diffuse texture. Result: model uploads fine but appears flat-grey in Mixamo.

## What's here

| File | Role |
|---|---|
| `blender_export_mixamo.py` | The actual exporter — runs *inside* Blender via `--python`. Flattens every material to `Image Texture → Principled BSDF.Base Color`, writes textures flat next to the FBX, zips the result. |
| `export_mixamo.bat` | One-line Windows wrapper. Probes Blender 5.x first then 4.x. |
| `export_mixamo.ps1` | Same but for PowerShell, with named parameters. |

## Quick start

### Batch (cmd.exe / Windows Run dialog)

```bat
tools\export_mixamo.bat path\to\character.blend
```

Default output → `<blend_dir>\export\mixamo\` + `<blend_dir>\export\mixamo_for_mixamo.zip`.

Override the output directory:

```bat
tools\export_mixamo.bat path\to\character.blend D:\rigging\arrisa
```

### PowerShell

```powershell
.\tools\export_mixamo.ps1 -Input path\to\character.blend
.\tools\export_mixamo.ps1 -Input path\to\character.blend -OutDir D:\rigging\arrisa
.\tools\export_mixamo.ps1 -Input path\to\character.blend -BlenderExe "D:\Blender\blender.exe"
```

### Direct (no wrappers)

```bat
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" --factory-startup ^
    --background path\to\character.blend ^
    --python tools\blender_export_mixamo.py ^
    -- D:\rigging\arrisa
```

The `--` separator hands `D:\rigging\arrisa` to the python script as `sys.argv[1]`.

## What gets produced

```
<OutDir>\
    character.fbx                # geometry + clean Principled materials
    _01.png _02.png ... _25.png  # numbered VRoid textures, flat
    N00_000_Hair_00_nml.png      # other PNGs, flat
    ...
<OutDir parent>\<OutDir name>_for_mixamo.zip   # single upload for Mixamo
```

Upload the **zip** to Mixamo → Upload Character. Textures stay attached through the auto-rig and download.

## Pipeline (what the python script does)

1. `bpy.ops.file.pack_all()` so packed-only image data is in memory.
2. **Material flatten** — for every material, score every Image Texture node found in its tree:
   - `+30` if name contains `MainTex/Diffuse/Albedo/BaseColor`
   - `+8`  if name contains `Body/Face/Hair/Cloth/Skin/Eye`
   - `+12` if material name appears in image name
   - `+6`  for numbered `_NN.png` (VRoid convention)
   - `+4`  if connected anywhere
   - `+0..6` proportional to image size
   - `-50` if name contains `Normal/Nrm/ORM/Metal/Rough/MatCap/Shader_None/Outline`
   
   Highest-scoring image becomes the new Principled BSDF's `Base Color`. Alpha is also wired through so eyelash / brow cutouts don't show as white squares.
3. Save every image to `<OutDir>` as PNG with a sanitized filename, repoint each Image data-block's `filepath` to that location.
4. Export FBX with `path_mode='AUTO'`, `embed_textures=False` (Mixamo strips embedded textures).
5. Zip everything in `<OutDir>` into `<OutDir>_for_mixamo.zip`.

## Tweaking the heuristic

If a specific material picks the wrong image, edit `score_image()` in `blender_export_mixamo.py` — add a positive keyword for the right texture's name, or a negative one for the false positive.

## Troubleshooting

- **"could not find blender.exe"** — edit the probe list in `export_mixamo.bat` (or pass `-BlenderExe` to `.ps1`).
- **`Failed to read blend file ... not a blend file`** — your `.blend` was saved with a Blender newer than the wrapper found. The script auto-prefers Blender 5.x; install one if you only have 4.x. The character.blend in this repo is a Blender 5.x file.
- **Mixamo still grey** — re-run with the `--factory-startup` flag (already on); if still grey, the affected material's `pick_main_image()` returned `None`. Check the script's stdout for `unmatched: [...]` and add the material's preferred texture name as a positive keyword.
- **`unpack_all()`** is no longer called — this version writes images via `image.save()` after retargeting `filepath_raw`, which works for both packed and disk-backed images and avoids the on-disk requirement of `path_mode='COPY'`.
