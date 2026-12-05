# run_post_edit_hook_guard.ps1 -- guard for the PostToolUse hook draglint-post-edit.js (INBOX-claude-mcp-integration-152 s1).
# Contract: findings only on the lines the edit changed; kill switch DRAGLINT_POST_EDIT_OFF=1; 20 s timeout
# (DRAGLINT_POST_EDIT_TIMEOUT_MS) and a missing exe/DB are SILENT (exit 0, no output). Runs against a private
# scratch project (a .dproj stub + a DB indexed from the scratch folder), never a real project DB.
# The hook lives in the user's ~\.claude\hooks (outside the repo): SKIP (exit 0) when node or the hook is absent.
param(
    [string]$Exe  = '',
    [string]$Hook = '',
    [string]$WorkDir = ''
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $Exe)  { $Exe  = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
if (-not $Hook) {
    foreach ($c in @((Join-Path $env:USERPROFILE '.claude\hooks\draglint-post-edit.js'),
                     (Join-Path $env:USERPROFILE '.claude-dl\hooks\draglint-post-edit.js'))) {
        if (Test-Path -LiteralPath $c) { $Hook = $c; break }
    }
}
if (-not $WorkDir) { $WorkDir = Join-Path $env:TEMP ('drag-lint-post-edit-hook-' + $PID) }
if (-not (Get-Command node -ErrorAction SilentlyContinue) -or -not $Hook -or -not (Test-Path -LiteralPath $Hook)) {
    Write-Host 'SKIP: node or draglint-post-edit.js not present'; exit 0
}
$fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
    if ($ok) { Write-Host "  [PASS] $name" } else { Write-Host "  [FAIL] $name $detail"; $script:fail++ }
}
function Invoke-Hook([string]$newString, [hashtable]$extraEnv = @{}) {
    $file = Join-Path $WorkDir 'PEProbe.pas'
    $p = @{ tool_name = 'Edit'; tool_input = @{ file_path = $file; old_string = 'x'; new_string = $newString };
            tool_response = @{ filePath = $file } } | ConvertTo-Json -Compress
    $saved = @{}
    $env:DRAGLINT_POST_EDIT_EXE = $Exe
    foreach ($k in $extraEnv.Keys) { $saved[$k] = [Environment]::GetEnvironmentVariable($k); Set-Item "Env:$k" $extraEnv[$k] }
    try { return (($p | & { $ErrorActionPreference = 'Continue'; $input | node $Hook 2>&1 | ForEach-Object { "$_" } }) | Out-String) }
    finally {
        Remove-Item Env:DRAGLINT_POST_EDIT_EXE -ErrorAction SilentlyContinue
        foreach ($k in $extraEnv.Keys) { if ($null -eq $saved[$k]) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue } else { Set-Item "Env:$k" $saved[$k] } }
    }
}
try {
    New-Item -ItemType Directory -Force (Join-Path $WorkDir '_D-RAG') | Out-Null
    $src = "unit PEProbe;`r`ninterface`r`nprocedure A;`r`nprocedure B;`r`nimplementation`r`nuses SysUtils;`r`n" +
           "procedure A;`r`nbegin`r`n  raise Exception.Create('a');`r`nend;`r`n" +
           "procedure B;`r`nbegin`r`n  raise Exception.Create('b');`r`nend;`r`nend.`r`n"
    [IO.File]::WriteAllText((Join-Path $WorkDir 'PEProbe.pas'), $src, [Text.Encoding]::ASCII)
    [IO.File]::WriteAllText((Join-Path $WorkDir 'probe.dproj'), '<Project/>', [Text.Encoding]::ASCII)
    & { $ErrorActionPreference = 'Continue'; & $Exe index $WorkDir --db (Join-Path $WorkDir '_D-RAG\probe.sqlite') *> $null }
    $lineA = "  raise Exception.Create('a');"
    $lineB = "  raise Exception.Create('b');"

    $oB = Invoke-Hook $lineB
    Check 'H1 edit of line 13 reports line 13'            ($oB -match 'PEProbe\.pas:13:\d+ \[warning\] raise-bare-exception') $oB
    Check 'H2 ... and NOT the unchanged line 9 finding'   ($oB -notmatch 'PEProbe\.pas:9:') $oB
    $oA = Invoke-Hook $lineA
    Check 'H3 control: edit of line 9 reports line 9'     ($oA -match 'PEProbe\.pas:9:\d+ ') $oA
    Check 'H4 ... and NOT line 13'                        ($oA -notmatch 'PEProbe\.pas:13:') $oA
    $oOff = Invoke-Hook $lineB @{ DRAGLINT_POST_EDIT_OFF = '1' }
    Check 'H5 kill switch DRAGLINT_POST_EDIT_OFF=1 is silent' ([string]::IsNullOrWhiteSpace($oOff)) $oOff
    $oTo = Invoke-Hook $lineB @{ DRAGLINT_POST_EDIT_TIMEOUT_MS = '1' }
    Check 'H6 lint timeout is silent (never blocks)'      ([string]::IsNullOrWhiteSpace($oTo)) $oTo
    $oNone = Invoke-Hook 'no such text anywhere'
    Check 'H7 edit text not found in file -> silent'      ([string]::IsNullOrWhiteSpace($oNone)) $oNone
}
finally {
    if (Test-Path -LiteralPath $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
}
if ($fail -eq 0) { Write-Host 'PASS'; exit 0 } else { Write-Host "FAIL ($fail)"; exit 1 }