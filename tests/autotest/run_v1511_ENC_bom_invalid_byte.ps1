# v1511 ENC (B07): lint of a UTF-8-BOM file that carries an invalid UTF-8 byte must not die FATAL EEncodingError.
# Usage: pwsh -File tests/autotest/run_v1511_ENC_bom_invalid_byte.ps1 -Exe <exe> -DbPath <db copy>
[CmdletBinding()]
param(
    [string] $Exe = '',
    [string] $DbPath,
    [string] $WorkDir = "$env:TEMP\drag-lint-v1511-enc-$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
# H01-AUTOWRAP (v152 DDFIX5): the work dir is removed in the finally below; DL_KEEP_WORKDIR=1 keeps it.
. (Join-Path $PSScriptRoot 'lib\WorkDirCleanup.ps1')
try {
if (-not $Exe) { $Exe = (Join-Path $PSScriptRoot '..\..\src\cli\Win64\Debug\drag-lint.exe') }
if (-not (Test-Path $Exe)) { $Exe = (Join-Path $PSScriptRoot '..\..\third_party\dll-win64\drag-lint.exe') }  # build output first like the F3 runners; deployed engine only as fallback
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
    Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail)
    if (-not $Ok) { $script:Failed = $true }
}
# No -DbPath: lint the loose file with no --db (read-only; the battery passes neither flag).
$DbArgs = @(if ($DbPath) { @('--db', $DbPath) } else { @() })
if (-not $Exe -or -not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe"; exit 2 }
New-Item -ItemType Directory -Force $WorkDir | Out-Null
$f = Join-Path $WorkDir 'BomBad.pas'
$lines = [Text.Encoding]::ASCII.GetBytes("unit BomBad;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`n// x")
$bytes = [byte[]](0xEF,0xBB,0xBF) + $lines + [byte[]](0xE9) + [Text.Encoding]::ASCII.GetBytes("y`r`n`r`nend.`r`n")
[IO.File]::WriteAllBytes($f, $bytes)
$out = (& { $ErrorActionPreference = 'Continue'; & $Exe lint $f @DbArgs 2>&1 | ForEach-Object { "$_" } } | Out-String)
$code = $LASTEXITCODE
# 1.67 FIXWAVE F8: the engine's stderr NOTE legitimately names EEncodingError; only the FATAL shape fails (the class at a line start, or the word FATAL)
$FatalRx = '(?im)^\s*(EEncodingError\b|.*\bFATAL\b)'
Check 'no FATAL / EEncodingError (fatal shape)' ($out -notmatch $FatalRx) ($out.Substring(0,[Math]::Min(120,$out.Length)))
Check 'control: the fatal shape is detected, the NOTE shape is not' (('FATAL: x' -match $FatalRx) -and ("Unhandled
EEncodingError: bad" -match $FatalRx) -and -not ("note: invalid byte (EEncodingError avoided)" -match $FatalRx))
Check 'exit code 0 or 1' (($code -eq 0) -or ($code -eq 1)) "exit=$code"
if ($script:Failed) { Write-Host 'FAILED'; exit 1 }
Write-Host 'PASSED'; exit 0
} finally { Remove-WorkDir $WorkDir -Keep:($env:DL_KEEP_WORKDIR -eq '1') }
