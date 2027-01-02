# Runs the tests, several at a time. Small windows come and go on the desktop meanwhile.
#
#   pwsh tests\run.ps1                       all of them
#   pwsh tests\run.ps1 petting pouncing      only these files
#   pwsh tests\run.ps1 throwing:left         only this case
#   pwsh tests\run.ps1 -Save                 also keep a trace of all he does, in build\traces
#   pwsh tests\run.ps1 -Compare              fail if he does anything differently from those traces
#
# Save, change the code without meaning to change Bramble, then Compare. Traces depend on the
# size of the screens, so they are only good on the computer that made them.
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(ValueFromRemainingArguments)][string[]]$Only,
    [switch]$Save, [switch]$Compare,
    [int]$AtOnce = [math]::Clamp([Environment]::ProcessorCount - 4, 2, 8), [int]$Seconds = 90,
    [string]$Godot = 'C:\Projects\Godot_v4.8-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
$kept = Join-Path $project 'build\traces'
$work = Join-Path $project 'build\tests'
New-Item -ItemType Directory -Force $kept, $work | Out-Null

$all = foreach ($file in Get-ChildItem $PSScriptRoot -Filter *.gd | Sort-Object Name) {
    $list = [regex]::Match((Get-Content $file -Raw), '(?s)const CASES := \[(.*?)\]')
    foreach ($case in [regex]::Matches($list.Groups[1].Value, '"(\w+)"')) { "$($file.BaseName):$($case.Groups[1].Value)" }
}
$chosen = if ($Only) { $all | Where-Object { $_ -in $Only -or $_.Split(':')[0] -in $Only } } else { $all }
if (-not $chosen) { throw "No such test: $Only" }

$clock = [Diagnostics.Stopwatch]::StartNew()
$results = $chosen | ForEach-Object -ThrottleLimit $AtOnce -Parallel {
    $file, $case = $_.Split(':')
    $name = "$file-$case"
    $out = "$using:work\$name"
    $arguments = @('--path', "`"$using:project`"", '--audio-driver', 'Dummy', '--disable-vsync', '--disable-render-loop', '--fixed-fps', '60',
        '--script', "res://tests/$file.gd", '--', $case, "`"$out.trace`"")
    $run = Start-Process $using:Godot -ArgumentList $arguments -PassThru -NoNewWindow -RedirectStandardOutput "$out.out" -RedirectStandardError "$out.err"
    $run.PriorityClass = 'BelowNormal'
    $problems = @()
    if (-not $run.WaitForExit($using:Seconds * 1000)) { $run.Kill($true); $run.WaitForExit(); $problems += 'did not finish' }
    $said = @(Get-Content "$out.out", "$out.err")
    $problems += $said | Where-Object { $_ -cmatch '^FAILED|SCRIPT ERROR|^ERROR' -and $_ -notmatch 'still in use at exit' } | Select-Object -First 3
    if (-not $problems -and 'CASE OK' -notin $said) { $problems += 'ended early' }
    $skipped = $said -match '^SKIPPED'
    if (-not $problems -and (Test-Path "$out.trace")) {
        $trace = "$using:kept\$name.trace"
        if ($using:Save) { Copy-Item "$out.trace" $trace -Force }
        elseif ($using:Compare -and $file -ne 'starting') {
            if (-not (Test-Path $trace)) { $problems += 'has no saved trace' }
            else {
                $then = [IO.File]::ReadAllLines($trace); $now = [IO.File]::ReadAllLines("$out.trace")
                for ($i = 0; $i -lt [math]::Max($then.Count, $now.Count); $i++) {
                    if ($then[$i] -cne $now[$i]) { $problems += "differs from frame $($i + 1)`n      then: $($then[$i])`n      now:  $($now[$i])"; break }
                }
            }
        }
    }
    [pscustomobject]@{ Name = $_; Problems = $problems; Skipped = $skipped }
}
$failed = @($results | Where-Object { $_.Problems } | Sort-Object Name)
foreach ($result in $failed) { "FAILED $($result.Name)"; $result.Problems | ForEach-Object { "    $_" } }
$results | Where-Object { $_.Skipped } | ForEach-Object { "skipped $($_.Name)" }
'{0} of {1} passed in {2:n0} s' -f ($results.Count - $failed.Count), $results.Count, $clock.Elapsed.TotalSeconds
exit [int]($failed.Count -gt 0)
