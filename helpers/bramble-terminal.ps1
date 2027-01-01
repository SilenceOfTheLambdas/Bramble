# Lets Bramble know when a command fails, or when a long one finishes.
# To use it, add this line to your PowerShell profile (notepad $PROFILE):
#   . "C:\path\to\bramble-terminal.ps1"
# Nothing about the command is passed on, only "fail" or "done".
if (-not $global:BramblePrompt) {
    $global:BramblePrompt = $function:prompt
    $global:BrambleLast = (Get-History -Count 1).Id
    function global:prompt {
        $ok = $?
        $code = $global:LASTEXITCODE
        $last = Get-History -Count 1
        if ($last -and $last.Id -ne $global:BrambleLast) {
            $global:BrambleLast = $last.Id
            $took = ($last.EndExecutionTime - $last.StartExecutionTime).TotalSeconds
            # A mistyped command fails at once, and is not worth a remark.
            $word = if (-not $ok -and $took -ge 2) { 'fail' } elseif ($took -ge 30) { 'done' }
            $events = "$env:APPDATA\Godot\app_userdata\Bramble\events"
            if ($word -and (Test-Path $events)) { Set-Content "$events\$(Get-Random).txt" $word }
        }
        $global:LASTEXITCODE = $code
        & $global:BramblePrompt
    }
}
