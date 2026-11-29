<#
  run_v156_NITSX.ps1 -- 1.56 lane NITS-X (REV-1 nits 8 and 9): call_literal_args tells the truth.

  Indexes tests\fixtures\v156-nitsx (uNitsX.pas) into a scratch DB and checks, through `sql --json`
  (rows are POSITIONAL arrays; mapped onto columns[].name below):
    N8  lit_kind of an identifier argument: 'const' only when THIS file declares the root name as
        a constant, an enum member or (dotted) an enum type: LOCAL_CONST, TYPED_CONST, cGreen,
        TMode.mB. 'ident' for a name the file does not declare: Application, Screen.ActiveForm,
        OTHER_UNIT_CONST, TOther.oX. No row for the parameter DS.
    N9  value of a string argument is the DECODED text (compared as hex(value), so a control
        character cannot hide in the JSON): 'A'#13'B' = A CR B, 'it''s' = it's, #13#10 = CR LF,
        'x'#$41 = xA, and a triple-quoted multi-line literal = its lines without the delimiter
        lines and without the closing delimiter's indentation (no quote inside the body: the
        preprocessor blanks those before the parse, NeutralizeMultilineStrings).
  Positive control: the rows `Take(LOCAL_CONST)` = const and `Say('plain')` = string pass on an
  engine WITHOUT the fix too (run with -Exe <base engine>): the table is filled and the query
  works there, so the N8 ident rows and the N9 concatenation rows fail for the right reason.

  Run from a NEUTRAL CWD (C:\TEMP), pwsh 7.
#>
[CmdletBinding()]
param([string]$Exe = '', [switch]$KeepScratch)

$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Host 'run_v156_NITSX: needs pwsh 7' -ForegroundColor Red; exit 2 }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
if ($Exe -eq '') {
  $Exe = Join-Path $repo 'src\cli\Win64\Debug\drag-lint.exe'
  if (-not (Test-Path $Exe)) { $Exe = Join-Path $repo 'third_party\dll-win64\drag-lint.exe' }
}
if (-not (Test-Path $Exe)) { Write-Host "run_v156_NITSX: no engine at $Exe" -ForegroundColor Red; exit 2 }
$fxSrc = Join-Path $repo 'tests\fixtures\v156-nitsx'
$work  = Join-Path $env:TEMP ('dl-v156-nitsx-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null

$script:fail = 0
$script:pass = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:pass++; Write-Host "  PASS  $Name  $Detail" -ForegroundColor Green }
  else     { $script:fail++; Write-Host "  FAIL  $Name  $Detail" -ForegroundColor Red }
}

# One SELECT -> array of PSCustomObject (columns by name). A failed query returns an EMPTY array.
function Lane-Sql([string]$Db, [string]$Query) {
  $raw = & { $ErrorActionPreference = 'Continue'; & $Exe sql --query $Query --db $Db --json 2>$null }
  if ($LASTEXITCODE -ne 0 -or -not $raw) { return }
  try { $j = ($raw -join "`n") | ConvertFrom-Json | ForEach-Object { $_ } } catch { return }
  $cols = @($j.columns | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.name } })
  $out = New-Object System.Collections.Generic.List[object]
  foreach ($r in @($j.rows)) {
    $o = [ordered]@{}
    for ($i = 0; $i -lt $cols.Count; $i++) { $o[$cols[$i]] = $r[$i] }
    $out.Add([pscustomobject]$o)
  }
  return $out.ToArray()
}

function HexOf([string]$Text) { return (([Text.Encoding]::UTF8.GetBytes($Text) | ForEach-Object { $_.ToString('X2') }) -join '') }

try {
  $fx = Join-Path $work 'fx'
  Copy-Item -Recurse $fxSrc $fx
  $db  = Join-Path $work 'nitsx.sqlite'
  $log = Join-Path $work 'index.log'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> $log }
  Check 'index exit 0' ($LASTEXITCODE -eq 0) "rc=$LASTEXITCODE"

  $c = @(Lane-Sql $db ("SELECT a.callee_name AS callee, a.lit_kind AS lk, a.value AS val, hex(a.value) AS hx " +
                       "FROM call_literal_args a ORDER BY a.file_id, a.ordinal"))
  $take = @($c | Where-Object { $_.callee -eq 'Take' })
  $say  = @($c | Where-Object { $_.callee -eq 'Say' })

  Write-Host 'positive control (passes on the base engine too)'
  Check 'control: Take(LOCAL_CONST) is a const row' (@($take | Where-Object { ($_.val -eq 'LOCAL_CONST') -and ($_.lk -eq 'const') }).Count -eq 1)
  Check "control: Say('plain') is a string row" (@($say | Where-Object { ($_.val -eq 'plain') -and ($_.lk -eq 'string') }).Count -eq 1)

  Write-Host 'N8 kind of an identifier argument'
  $wantKind = [ordered]@{
    'LOCAL_CONST' = 'const'; 'TYPED_CONST' = 'const'; 'cGreen' = 'const'; 'TMode.mB' = 'const'
    'Application' = 'ident'; 'Screen.ActiveForm' = 'ident'; 'OTHER_UNIT_CONST' = 'ident'; 'TOther.oX' = 'ident'
  }
  foreach ($name in $wantKind.Keys) {
    $r = @($take | Where-Object { $_.val -eq $name })
    $got = if ($r.Count -eq 1) { "$($r[0].lk)" } else { "rows=$($r.Count)" }
    Check "N8 Take($name) = $($wantKind[$name])" (($r.Count -eq 1) -and ($r[0].lk -eq $wantKind[$name])) "got=$got"
  }
  Check 'N8 Take rows total = 8 (no row for the parameter DS)' ($take.Count -eq $wantKind.Count) ("n=$($take.Count): " + (($take | ForEach-Object { "$($_.lk)|$($_.val)" }) -join ' ; '))
  Check 'N8 lit_kind is one of string / number / const / ident' (($c.Count -gt 0) -and (@($c | Where-Object { $_.lk -notin 'string', 'number', 'const', 'ident' }).Count -eq 0))

  Write-Host 'N9 decoded value of a string argument'
  $cr = [string][char]13
  $lf = [string][char]10
  $wantVal = [ordered]@{
    "concat 'A'#13'B'"      = "A${cr}B"
    "doubled quote 'it''s'" = "it's"
    'control only #13#10'   = "$cr$lf"
    "hex code 'x'#`$41"     = 'xA'
    'plain'                 = 'plain'
    'triple-quoted'         = "first$cr$lf  second"
  }
  $gotHex = @($say | ForEach-Object { "$($_.lk)|$($_.hx)" })
  foreach ($name in $wantVal.Keys) {
    $h = HexOf $wantVal[$name]
    Check "N9 $name -> $h" ($gotHex -contains "string|$h")
  }
  Check 'N9 Say rows total = 6, all string' (($say.Count -eq $wantVal.Count) -and (@($say | Where-Object { $_.lk -ne 'string' }).Count -eq 0)) ("n=$($say.Count): " + ($gotHex -join ' ; '))
}
finally {
  if (-not $KeepScratch) { try { [IO.Directory]::Delete($work, $true) } catch { } }
  else { Write-Host "scratch kept: $work" }
}

Write-Host ''
Write-Host "run_v156_NITSX: pass=$script:pass fail=$script:fail" -ForegroundColor $(if ($script:fail -eq 0) { 'Green' } else { 'Red' })
if ($script:fail -ne 0) { exit 1 }
exit 0
