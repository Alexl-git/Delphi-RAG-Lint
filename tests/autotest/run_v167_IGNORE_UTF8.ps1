<#
  run_v167_IGNORE_UTF8.ps1 -- 1.67 owner ruling OD-3 (TAILS T3-06, IgnoreFiles half): a .gitignore /
  .hgignore is read BOM first, else UTF-8, else ANSI (Windows-1252) when the bytes are not valid UTF-8
  -- the rule of DRagLint.Core.Encoding.EnsureUtf8Bytes. Before: TStringList.LoadFromFile with no
  encoding read a BOM-less UTF-8 file as ANSI, so a rule naming a non-ASCII folder never matched.
  Fixture: folder index of a tree with a folder "B<a-umlaut>ckup" holding a unit, ignored by a rule in
    U1 a UTF-8 .gitignore WITHOUT a BOM            (RED before the fix)
    U2 a UTF-8 .gitignore WITH a BOM               (control: worked before)
    U3 a Windows-1252 .gitignore (invalid UTF-8)   (control: the ANSI fallback)
  plus P1 positive control: with no ignore file the unit IS indexed (the fixture can fail).
  Usage: run_v167_IGNORE_UTF8.ps1 [-Exe <drag-lint.exe>]   Exit 0 = all PASS.
#>
param([string]$Exe = '')
$ErrorActionPreference = 'Stop'
if (-not $Exe) { $Exe = Join-Path $PSScriptRoot '..\..\src\cli\Win64\Debug\drag-lint.exe' }
$Exe = (Resolve-Path $Exe).Path
$Work = Join-Path $env:TEMP ("dl_ignore_utf8_" + $PID)
$script:Fail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail) {
  if ($Ok) { Write-Host "PASS $Name" } else { Write-Host "FAIL $Name -- $Detail"; $script:Fail++ }
}
$dirName = 'B' + [char]0x00E4 + 'ckup'
$unit = "unit uKeep;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`nend.`r`n"
$hidden = "unit uHidden;`r`n`r`ninterface`r`n`r`nimplementation`r`n`r`nend.`r`n"
function New-Case([string]$Tag, [byte[]]$IgnoreBytes) {
  $root = Join-Path $Work $Tag
  $sub = Join-Path $root $dirName
  [IO.Directory]::CreateDirectory($sub) | Out-Null
  [IO.File]::WriteAllText((Join-Path $root 'uKeep.pas'), $unit, [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $sub 'uHidden.pas'), $hidden, [Text.Encoding]::ASCII)
  if ($null -ne $IgnoreBytes) { [IO.File]::WriteAllBytes((Join-Path $root '.gitignore'), $IgnoreBytes) }
  $db = Join-Path $Work "$Tag.sqlite"
  $out = (& { $ErrorActionPreference = 'Continue'; & $Exe index $root --db $db 2>&1 | ForEach-Object { "$_" } }) -join "`n"
  $q = (& { $ErrorActionPreference = 'Continue'; & $Exe sql --query "SELECT path FROM files" --db $db --json --limit 0 2>$null }) -join "`n"
  [pscustomobject]@{ Out = $out; Keep = ($q -match 'uKeep\.pas'); Hidden = ($q -match 'uHidden\.pas'); Raw = $q }
}
try {
  if (Test-Path $Work) { [IO.Directory]::Delete($Work, $true) }
  $rule = "# OD-3 fixture`n$dirName/`n"
  $utf8 = (New-Object System.Text.UTF8Encoding($false)).GetBytes($rule)
  $bom = [byte[]](0xEF, 0xBB, 0xBF) + $utf8
  $ansi = [Text.Encoding]::GetEncoding(1252).GetBytes($rule)

  $p1 = New-Case 'p1' $null
  Check 'P1 control: no ignore file -> the unit under the non-ASCII folder IS indexed' ($p1.Keep -and $p1.Hidden) $p1.Raw
  $u1 = New-Case 'u1' $utf8
  Check 'U1 UTF-8 .gitignore without BOM ignores the non-ASCII folder' ($u1.Keep -and -not $u1.Hidden) $u1.Raw
  $u2 = New-Case 'u2' $bom
  Check 'U2 UTF-8 .gitignore with BOM ignores the non-ASCII folder' ($u2.Keep -and -not $u2.Hidden) $u2.Raw
  $u3 = New-Case 'u3' $ansi
  Check 'U3 Windows-1252 .gitignore (invalid UTF-8) falls back to ANSI and ignores it' ($u3.Keep -and -not $u3.Hidden) $u3.Raw
}
finally {
  if (Test-Path $Work) { [IO.Directory]::Delete($Work, $true) }
}
if ($script:Fail -eq 0) { Write-Host 'RESULT: PASS'; exit 0 } else { Write-Host "RESULT: FAIL ($script:Fail)"; exit 1 }