# Builds hotkey.exe with the C# compiler that comes with Windows.
$compiler = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $compiler /nologo /optimize /target:winexe "/out:$PSScriptRoot\hotkey.exe" "$PSScriptRoot\hotkey.cs"
exit $LASTEXITCODE
