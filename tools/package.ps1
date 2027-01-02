# Builds Bramble as a normal Windows program, in build\windows and as a zip.
#
#   pwsh tools\package.ps1 [-Godot <path to Godot 4.8>]
#
# Needs Godot's export templates (in Godot: Editor > Manage Export Templates).
param([string]$Godot = 'C:\Projects\Godot_v4.8-stable_win64_console.exe')
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$out = Join-Path $project 'build\windows'

if (Get-Process Bramble -ErrorAction SilentlyContinue | Where-Object Path -eq "$out\Bramble.exe") {
    throw 'The packaged Bramble is running. Close it first.'
}
New-Item -ItemType Directory -Force $out | Out-Null
Get-ChildItem $out | Remove-Item -Recurse

& $Godot --headless --path $project --import | Out-Null
& $Godot --headless --path $project --export-release Windows "$out\Bramble.exe"
if ($LASTEXITCODE -or -not (Test-Path "$out\Bramble.exe")) { throw 'The export failed.' }
Copy-Item "$project\helpers\hotkey.exe" $out  # found next to the program: see src/system/hotkey.gd
Copy-Item "$project\helpers\tell.cmd", "$project\helpers\bramble-terminal.ps1" $out

$zip = Join-Path $project 'build\Bramble-windows.zip'
Compress-Archive -Path "$out\*" -DestinationPath $zip -Force
Get-ChildItem $out, $zip | ForEach-Object { '{0}  {1:n1} MB' -f $_.Name, ($_.Length / 1MB) }
