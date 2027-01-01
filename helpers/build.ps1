# Builds hotkey.exe with the C# compiler that comes with Windows.
$compiler = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
# For asking Windows which apps are playing something.
$windows = "$env:WINDIR\System32\WinMetadata"
$runtime = Get-ChildItem "$env:WINDIR\Microsoft.NET\assembly\GAC_MSIL\System.Runtime" -Recurse -Filter System.Runtime.dll | Select-Object -First 1
& $compiler /nologo /optimize /target:winexe "/reference:$windows\Windows.Foundation.winmd" "/reference:$windows\Windows.Media.winmd" "/reference:$($runtime.FullName)" "/out:$PSScriptRoot\hotkey.exe" "$PSScriptRoot\hotkey.cs"
exit $LASTEXITCODE
