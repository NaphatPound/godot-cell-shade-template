@echo off
rem ============================================================
rem  export_mixamo.bat Ã¢â‚¬â€ one-line Mixamo-ready FBX from a .blend
rem
rem  USAGE:
rem      export_mixamo.bat <path\to\input.blend> [output_dir] [overrides.json]
rem
rem  If [output_dir] is omitted, default is:
rem      <input_dir>\export\mixamo
rem
rem  [overrides.json] (optional) â€” JSON file mapping
rem      { "Material Name": "Image Name", ... }
rem  to force specific texture picks. Run once without it to generate
rem      <output_dir>\_overrides_template.json
rem  edit, then re-run with that file.
rem
rem  OUTPUT:
rem      <output_dir>\character.fbx     + .png textures (flat)
rem      <output_dir>\_manifest.txt     + _overrides_template.json
rem      <output_dir>\..\<name>_for_mixamo.zip   (single upload)
rem
rem  HOW IT WORKS:
rem      Probes for Blender 5.x first (newer .blend formats), falls
rem      back to 4.x. Runs blender --background with the python script
rem      tools\blender_export_mixamo.py which flattens MToon / VRoid
rem      materials to Principled BSDF + a single base-color image so
rem      Mixamo's auto-rigger keeps the colors.
rem ============================================================

setlocal EnableDelayedExpansion

if "%~1"=="" (
    echo usage: %~n0 ^<input.blend^> [output_dir]
    exit /b 2
)

set "INPUT=%~f1"
if not exist "%INPUT%" (
    echo error: input file not found: %INPUT%
    exit /b 2
)

if "%~2"=="" (
    set "OUTDIR=%~dp1export\mixamo"
) else (
    set "OUTDIR=%~f2"
)

rem ---- locate Blender, newest first ----
set "BLENDER="
for %%P in (
    "D:\SteamLibrary\steamapps\common\Blender\blender.exe"
    "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe"
    "C:\Program Files\Blender Foundation\Blender 5.0\blender.exe"
    "C:\Program Files\Blender Foundation\Blender 4.3\blender.exe"
    "C:\Program Files\Blender Foundation\Blender 4.2\blender.exe"
) do (
    if exist %%~P (
        set "BLENDER=%%~P"
        goto :found
    )
)
where blender >nul 2>&1 && for /f "delims=" %%B in ('where blender') do (
    set "BLENDER=%%B"
    goto :found
)
echo error: could not find blender.exe Ã¢â‚¬â€ edit BLENDER probe list in this script
exit /b 3

:found
echo using blender: !BLENDER!
echo input:        !INPUT!
echo output dir:   !OUTDIR!

set "SCRIPT=%~dp0blender_export_mixamo.py"
if not exist "%SCRIPT%" (
    echo error: script not found alongside batch: %SCRIPT%
    exit /b 4
)

if "%~3"=="" (
    "!BLENDER!" --factory-startup --background "!INPUT!" --python "!SCRIPT!" -- "!OUTDIR!"
) else (
    "!BLENDER!" --factory-startup --background "!INPUT!" --python "!SCRIPT!" -- "!OUTDIR!" --overrides "%~f3"
)
exit /b !ERRORLEVEL!
