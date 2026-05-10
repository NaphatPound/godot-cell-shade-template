# ============================================================
#  export_mixamo.ps1 — Mixamo-ready FBX from a .blend (PowerShell)
#
#  USAGE:
#      .\export_mixamo.ps1 -Input <path\to\input.blend> [-OutDir <dir>]
#
#  Defaults OutDir to <Input parent>\export\mixamo when omitted.
#  Probes Blender 5.x then 4.x; override with -BlenderExe.
#
#  OUTPUTS:
#      <OutDir>\character.fbx + .png textures (flat layout)
#      <OutDir>\..\<basename>_for_mixamo.zip (single upload)
# ============================================================

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)] [string] $Input,
    [Parameter(Position = 1)]                     [string] $OutDir,
    [string] $BlenderExe
)

$ErrorActionPreference = "Stop"

$inputAbs = Resolve-Path -LiteralPath $Input
if (-not $inputAbs) { throw "input not found: $Input" }

if (-not $OutDir) {
    $OutDir = Join-Path (Split-Path -Parent $inputAbs) "export\mixamo"
}
$null = New-Item -ItemType Directory -Force -Path (Split-Path -Parent $OutDir)

if (-not $BlenderExe) {
    $candidates = @(
        "D:\SteamLibrary\steamapps\common\Blender\blender.exe",
        "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe",
        "C:\Program Files\Blender Foundation\Blender 5.0\blender.exe",
        "C:\Program Files\Blender Foundation\Blender 4.3\blender.exe",
        "C:\Program Files\Blender Foundation\Blender 4.2\blender.exe"
    )
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { $BlenderExe = $c; break } }
    if (-not $BlenderExe) {
        $cmd = Get-Command blender -ErrorAction SilentlyContinue
        if ($cmd) { $BlenderExe = $cmd.Source }
    }
    if (-not $BlenderExe) { throw "blender.exe not found — pass -BlenderExe explicitly" }
}

$script = Join-Path $PSScriptRoot "blender_export_mixamo.py"
if (-not (Test-Path -LiteralPath $script)) { throw "missing script: $script" }

Write-Host "using blender: $BlenderExe"
Write-Host "input:        $inputAbs"
Write-Host "output dir:   $OutDir"

& $BlenderExe --factory-startup --background "$inputAbs" --python "$script" -- "$OutDir"
exit $LASTEXITCODE
