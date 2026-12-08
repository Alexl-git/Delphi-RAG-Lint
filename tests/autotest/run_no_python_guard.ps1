<#
  run_no_python_guard.ps1 -- v168 PY-ZERO. The repo is python-free: no .ps1 / .bat / .pas under
  tests\ tools\ build\ src\ may INVOKE python (REAL: `& python ..`, `python -c`, `python $script`,
  `python.exe`, `Get-Command python`, `Start-Process python`, `py -I`, `Python314`). A MENTION (a comment
  line, or a Write-Host / Check message that merely names python) is allowed.
  Positive control: a temp file holding `& python -c 1` MUST be reported; a temp file holding only a
  comment naming python MUST NOT. A guard that cannot fail is reported as a FAIL.
  Run from any CWD, pwsh 7. Exit 0 = all pass.
#>
[CmdletBinding()]
param([string]$Root = '')
$ErrorActionPreference = 'Stop'
# resolved in the body: $PSScriptRoot is empty inside param() under Windows PowerShell 5 -File (run_v152_BK-TOOLING2B P1)
if (-not $Root) { $Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$script:pass = 0; $script:fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  [PASS] $Name" -ForegroundColor Green }
  else { $script:fail++; Write-Host "  [FAIL] $Name $Detail" -ForegroundColor Red }
}
# The patterns are built from pieces so this file does not trip itself.
$py = 'py' + 'thon'
$real = '(&\s*\$?\(?' + $py + '|^\s*' + $py + '(\.exe)?\s+[-$"''@(]|[(=;{|]\s*' + $py + '(\.exe)?\s+[-$"''@(]' +
  '|Get-Command\s+' + $py + '|Start-Process\s+' + $py + '|\b' + $py + '3?\s+-[IcmuB]\b|' + 'C:\\P' + 'ython3\d+' +
  '|\bpy\s+-I\b|\|\s*py\s+-|\$pyExe\s*=\s*''' + $py + '''|\b' + $py + '(3)?\.exe\b)'
function Find-Real([string[]]$Files) {
  foreach ($f in $Files) {
    $n = 0; $inBlock = $false
    foreach ($line in [IO.File]::ReadLines($f)) {
      $n++
      $t = $line.Trim()
      if ($f -like '*.ps1') {
        if ($t -match '^<#') { $inBlock = $true }
        if ($inBlock) { if ($t -match '#>') { $inBlock = $false }; continue }
      }
      if ($t -match '^(#|//|\{|\(\*|REM\b|::)') { continue }
      if ($t -match '^(Write-Host|Write-Output|Check\s|Write-Warning)') { continue }
      if ($t -match $real) { [pscustomobject]@{ File = $f; Line = $n; Text = $t } }
    }
  }
}
$scan = @('tests', 'tools', 'build', 'src') | ForEach-Object { Join-Path $Root $_ } | Where-Object { Test-Path $_ }
$files = @(Get-ChildItem $scan -Recurse -File -Include *.ps1, *.bat, *.pas -ErrorAction SilentlyContinue |
  Where-Object { $_.FullName -ne $PSCommandPath -and $_.FullName -notmatch '\\(third_party|node_modules|\.git)\\' }).FullName
Write-Host "scanned $($files.Count) files under tests tools build src"

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('nopyguard-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
  $pos = Join-Path $tmp 'pos.ps1'; [IO.File]::WriteAllText($pos, "& $py -c 1`r`n")
  $neg = Join-Path $tmp 'neg.ps1'; [IO.File]::WriteAllText($neg, "# needs $py no more`r`nWrite-Host 'no $py here'`r`n")
  Check 'positive control: "& python -c 1" is reported' (@(Find-Real @($pos)).Count -eq 1)
  Check 'negative control: comment / message mentions are allowed' (@(Find-Real @($neg)).Count -eq 0)
} finally { [IO.Directory]::Delete($tmp, $true) }

$hits = @(Find-Real $files)
foreach ($h in $hits) { Write-Host ("    {0}:{1}: {2}" -f $h.File.Substring($Root.Length + 1), $h.Line, $h.Text.Substring(0, [Math]::Min(100, $h.Text.Length))) }
Check "no file invokes $py ($($hits.Count) REAL hits)" ($hits.Count -eq 0)
Write-Host "run_no_python_guard: pass=$script:pass fail=$script:fail"
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
