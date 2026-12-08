<#
  run_forward_stub_is_not_a_class.ps1 -- a forward declaration is NOT a class.

  Spec: docs\superpowers\specs\2026-09-17-forward-stub-is-not-a-class-design.md
  Owner ruling 2026-09-16: "Account only for the real one and ignore the forward
  declaration. If someone hovers over the stub, show a link to the real one; if
  AI or a user searches, return the real one."

  MEASURED BEFORE THE FIX (engine 1.15.0-alpha): `query --name TFoo --exact`
  printed two identical-looking rows; `hover --qname fw.TFoo` picked the stub
  and rendered nothing but the name; ClassMetrics anchored too-many-children on
  the stub's line.

  CASES (each task of the plan adds its block; S-numbers are the spec's EARS
  criteria):
    A  query --exact --json / text    S1 S2 S3 S7 + RED CONTROL (real TFoo removed)
    B  hover --qname + LSP hover      S4
    C  lint-all too-many-children     S5
    D  outline text/json              S6

  POSITIVE CONTROLS. TOnlyStub (lone stub) and TEmpty (empty class) must each
  come back ONCE and count as classes -- the ruling's own control ("a class
  with NO full declaration in the unit is still a class"). The RED fixture
  drops the real TFoo: forward_line must then be ABSENT, which is what makes
  the S1 assertion capable of failing.

  `sql --json` rows are POSITIONAL -- this guard never reads them; every JSON it
  parses is a `query`/`outline`/`hover` object array with named fields.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$WorkDir = "$env:TEMP\draglint_fwdstub_guard_$PID"
)
# Defaults that need the script path are resolved HERE, not in param(): Windows PowerShell 5 run with
# -File leaves $PSScriptRoot/$MyInvocation empty inside an advanced script's param block (Repo became C:\).
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
try {
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check($n, $ok, $d = '') {
  $s = if ($ok) { 'PASS' } else { 'FAIL' }
  $c = if ($ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1} {2}" -f $s, $n, $d) -ForegroundColor $c
  if (-not $ok) { $script:Failed = $true }
}
function WriteAnsi($path, $text) {
  $t = ($text -replace "`r`n", "`n") -replace "`n", "`r`n"
  [System.IO.File]::WriteAllText($path, $t, (New-Object System.Text.ASCIIEncoding))
}
# `query`/`outline` print a trailing "(loaded defaults ...)" note on stderr and
# may print a stale-index note; take stdout only and cut at the last ']'.
function ParseJsonArray([string]$raw) {
  $end = $raw.LastIndexOf(']')
  if ($end -lt 0) { return @() }
  return @(($raw.Substring(0, $end + 1) | ConvertFrom-Json | ForEach-Object { $_ }) | ForEach-Object { $_ })
}

if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
Write-Host ("engine: " + (& { $ErrorActionPreference = 'Continue'; & $Exe --version 2>$null } | Select-Object -First 1))

if (Test-Path $WorkDir) { [System.IO.Directory]::Delete($WorkDir, $true) }
New-Item -ItemType Directory $WorkDir | Out-Null
$srcDir = Join-Path $WorkDir 'src';     New-Item -ItemType Directory $srcDir | Out-Null
$redDir = Join-Path $WorkDir 'src_red'; New-Item -ItemType Directory $redDir | Out-Null

# ---------------------------------------------------------------- fixture ----
# One unit: a class stub + real (TFoo), an interface stub + real (IFoo), a lone
# stub (TOnlyStub), an empty class (TEmpty), a consumer referencing TFoo BEFORE
# its real declaration, and 11 kids of TFoo so too-many-children (threshold 10)
# fires on exactly one class in CASE C.
$kids = (1..11 | ForEach-Object { "  TKid$_ = class(TFoo)`n  end;" }) -join "`n"
$fixture = @"
unit fwstub;

interface

type
  TFoo = class;
  IFoo = interface;
  TOnlyStub = class;
  TEmpty = class end;

  TConsumer = class
  private
    FOwner: TFoo;
  public
    property Owner: TFoo read FOwner;
  end;

  TFoo = class(TObject)
  private
    FValue: Integer;
  public
    procedure Bump;
    property Value: Integer read FValue;
  end;

  IFoo = interface
    ['{5D1B2C3E-0F47-4A8B-9C2D-1E3F4A5B6C7D}']
    procedure Ping;
  end;

$kids

implementation

procedure TFoo.Bump;
begin
  Inc(FValue);
end;

end.
"@
WriteAnsi (Join-Path $srcDir 'fwstub.pas') $fixture
# RED fixture: the real TFoo is gone (and so are its kids, which would not compile
# without it) -- the stub is now a LONE stub and must come back as a class.
$red = @"
unit fwstub;

interface

type
  TFoo = class;
  IFoo = interface;
  TOnlyStub = class;
  TEmpty = class end;

  TConsumer = class
  private
    FOwner: TFoo;
  public
    property Owner: TFoo read FOwner;
  end;

  IFoo = interface
    ['{5D1B2C3E-0F47-4A8B-9C2D-1E3F4A5B6C7D}']
    procedure Ping;
  end;

implementation

end.
"@
WriteAnsi (Join-Path $redDir 'fwstub.pas') $red

$lines = [System.IO.File]::ReadAllLines((Join-Path $srcDir 'fwstub.pas'))
function Line1Of([string]$needle) {   # 1-based line of the first line containing $needle
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Contains($needle)) { return $i + 1 } }
  return -1
}
$stubLine     = Line1Of 'TFoo = class;'
$realLine     = Line1Of 'TFoo = class(TObject)'
$iStubLine    = Line1Of 'IFoo = interface;'
# the real interface's line is 'IFoo = interface' with NO semicolon -- a Contains()
# probe would hit the stub first, so match the trimmed line exactly
$iRealLine = -1
for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq 'IFoo = interface') { $iRealLine = $i + 1; break } }
$onlyStubLine = Line1Of 'TOnlyStub = class;'
$emptyLine    = Line1Of 'TEmpty = class end;'
$consumerLine = Line1Of 'FOwner: TFoo;'
Check 'fixture anchors located' (($stubLine -gt 0) -and ($realLine -gt $stubLine) -and ($iStubLine -gt 0) -and ($iRealLine -gt $iStubLine) -and ($onlyStubLine -gt 0) -and ($emptyLine -gt 0)) `
  "stub=$stubLine real=$realLine istub=$iStubLine ireal=$iRealLine only=$onlyStubLine empty=$emptyLine"
if ($script:Failed) { Write-Host 'FAIL (fixture)' -ForegroundColor Red; exit 1 }

$db    = Join-Path $WorkDir 'fw.sqlite'
$dbRed = Join-Path $WorkDir 'fw_red.sqlite'
Push-Location $WorkDir
try {
  & { $ErrorActionPreference = 'Continue'; & $Exe index $srcDir --db $db    2>&1 | ForEach-Object { "$_" } } | Out-Null
  & { $ErrorActionPreference = 'Continue'; & $Exe index $redDir --db $dbRed 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'both indexes built' ((Test-Path $db) -and (Test-Path $dbRed))

  # ============================================================= CASE A =====
  Write-Host ''
  Write-Host 'CASE A: query --exact folds the stub into the real declaration' -ForegroundColor Cyan
  $foo = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --name TFoo --exact --json --db $db 2>$null } | Out-String)) | Where-Object { $_.qualified_name -eq 'fwstub.TFoo' })
  Check 'S1: exactly ONE fwstub.TFoo row' ($foo.Count -eq 1) "rows=$($foo.Count)"
  if ($foo.Count -ge 1) {
    Check 'S1: the row is the REAL declaration'   ($foo[0].start_line -eq $realLine) "start_line=$($foo[0].start_line) real=$realLine"
    Check 'S1: forward_line = the stub''s line'   ($foo[0].forward_line -eq $stubLine) "forward_line=$($foo[0].forward_line) stub=$stubLine"
    Check 'S1: heritage survives (it is the real row)' ($foo[0].heritage -eq 'TObject') "heritage=$($foo[0].heritage)"
  }
  $ifoo = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --name IFoo --exact --json --db $db 2>$null } | Out-String)) | Where-Object { $_.qualified_name -eq 'fwstub.IFoo' })
  Check 'S7: exactly ONE fwstub.IFoo row' ($ifoo.Count -eq 1) "rows=$($ifoo.Count)"
  if ($ifoo.Count -ge 1) {
    Check 'S7: kind interface, the real row'     (($ifoo[0].kind -eq 'interface') -and ($ifoo[0].start_line -eq $iRealLine)) "kind=$($ifoo[0].kind) start_line=$($ifoo[0].start_line)"
    Check 'S7: forward_line = the interface stub''s line' ($ifoo[0].forward_line -eq $iStubLine) "forward_line=$($ifoo[0].forward_line)"
  }
  $only = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --name TOnlyStub --exact --json --db $db 2>$null } | Out-String)))
  Check 'S2 POSITIVE CONTROL: lone TOnlyStub returned once, as a class' (($only.Count -eq 1) -and ($only[0].kind -eq 'class')) "rows=$($only.Count)"
  if ($only.Count -ge 1) { Check 'S2: no forward_line on a lone stub' (($null -eq $only[0].forward_line) -or ($only[0].forward_line -eq 0)) "forward_line=$($only[0].forward_line)" }
  $empty = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --name TEmpty --exact --json --db $db 2>$null } | Out-String)))
  Check 'S3 POSITIVE CONTROL: TEmpty returned once, as a class' (($empty.Count -eq 1) -and ($empty[0].kind -eq 'class')) "rows=$($empty.Count)"
  if ($empty.Count -ge 1) { Check 'S3: no forward_line on an empty class' (($null -eq $empty[0].forward_line) -or ($empty[0].forward_line -eq 0)) }
  # qualified-name path (hover, document, refactor use this one)
  $q = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --qname fwstub.TFoo --exact --json --db $db 2>$null } | Out-String)) | Where-Object { $_.qualified_name -eq 'fwstub.TFoo' })
  Check 'S1 via --qname: one row, the real one, forward_line set' (($q.Count -eq 1) -and ($q[0].start_line -eq $realLine) -and ($q[0].forward_line -eq $stubLine)) "rows=$($q.Count)"
  # text table
  $txt = (& { $ErrorActionPreference = 'Continue'; & $Exe query --name TFoo --exact --db $db 2>$null } | Out-String)
  $fooLines = @($txt -split "`r?`n" | Where-Object { $_ -match '\bfwstub\.TFoo\b' -and $_ -notmatch 'fwstub\.TFoo\.' })
  Check 'text: one fwstub.TFoo row' ($fooLines.Count -eq 1) "rows=$($fooLines.Count)"
  # 1.56 TS-N: every text row ends in the place token (` place=<p>`), so the forward marker is the last field before it.
if ($fooLines.Count -ge 1) { Check "text: row ends with 'forward at line $stubLine place=project'" ($fooLines[0] -match "forward at line $stubLine place=project\s*$") "got: [$($fooLines[0])]" }
  $txtEmpty = (& { $ErrorActionPreference = 'Continue'; & $Exe query --name TEmpty --exact --db $db 2>$null } | Out-String)
  Check 'text: no forward marker on TEmpty' ($txtEmpty -notmatch 'forward at line')

  # RED CONTROL -- the real TFoo removed: the stub is now LONE and must be a class
  Write-Host ''
  Write-Host 'CASE A-red: without the real TFoo the stub is a lone stub (S2), so S1 would go red here' -ForegroundColor Cyan
  $redFoo = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe query --name TFoo --exact --json --db $dbRed 2>$null } | Out-String)) | Where-Object { $_.qualified_name -eq 'fwstub.TFoo' })
  Check 'red: one fwstub.TFoo row (the stub itself)' ($redFoo.Count -eq 1) "rows=$($redFoo.Count)"
  if ($redFoo.Count -ge 1) {
    Check 'red: it is the stub line'               ($redFoo[0].start_line -eq $stubLine)
    Check 'red: forward_line ABSENT (nothing to fold into)' (($null -eq $redFoo[0].forward_line) -or ($redFoo[0].forward_line -eq 0)) "forward_line=$($redFoo[0].forward_line)"
  }
}
finally { Pop-Location }

# ============================================================= CASE B =====
function Frame($obj) {
  $j = $obj | ConvertTo-Json -Compress -Depth 10
  $n = [System.Text.Encoding]::UTF8.GetByteCount($j)
  return "Content-Length: $n`r`n`r`n$j"
}
# Drives `lsp --stdio` exactly as run_hover_member_guard.ps1 does; returns the
# hover markdown, '' for a null result, '<no-reply>' when id 2 never answered.
function Get-HoverValue([string]$Db, [string]$File, [int]$Line0, [int]$Char0) {
  $uri = 'file:///' + ($File -replace '\\', '/')
  $msgs  = Frame @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ processId = $null; rootUri = $null; capabilities = @{} } }
  $msgs += Frame @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
  $msgs += Frame @{ jsonrpc = '2.0'; id = 2; method = 'textDocument/hover';
                    params = @{ textDocument = @{ uri = $uri }; position = @{ line = $Line0; character = $Char0 } } }
  $msgs += Frame @{ jsonrpc = '2.0'; id = 3; method = 'shutdown'; params = @{} }
  $inF = Join-Path $WorkDir 'lsp_in.txt'; $outF = Join-Path $WorkDir 'lsp_out.txt'; $errF = Join-Path $WorkDir 'lsp_err.txt'
  [System.IO.File]::WriteAllText($inF, $msgs, (New-Object System.Text.ASCIIEncoding))
  Start-Process $Exe -ArgumentList @('lsp', '--db', $Db) -WorkingDirectory $WorkDir `
    -RedirectStandardInput $inF -RedirectStandardOutput $outF -RedirectStandardError $errF -NoNewWindow -Wait | Out-Null
  $raw = [System.IO.File]::ReadAllText($outF)
  foreach ($m in [regex]::Matches($raw, '\{"jsonrpc".*?(?=Content-Length:|$)', 'Singleline')) {
    try { $o = $m.Value.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($o.id -eq 2) { if ($null -eq $o.result) { return '' }; return [string]$o.result.contents.value }
  }
  return '<no-reply>'
}

Push-Location $WorkDir
try {
  Write-Host ''
  Write-Host 'CASE B: hover renders the REAL declaration' -ForegroundColor Cyan
  $hj = (& { $ErrorActionPreference = 'Continue'; & $Exe hover --qname fwstub.TFoo --db $db --format json 2>$null } | Out-String)
  $ho = $null; try { $ho = $hj.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch {}
  Check 'S4: hover --qname fwstub.TFoo answered JSON' ($null -ne $ho) "got: [$($hj.Substring(0, [Math]::Min(120, $hj.Length)))]"
  if ($ho) {
    Check 'S4: def_line is the REAL declaration, not the stub' ($ho.def_line -eq $realLine) "def_line=$($ho.def_line) real=$realLine stub=$stubLine"
    Check 'S4: kind class' ($ho.kind -eq 'class')
  }
  $hji = (& { $ErrorActionPreference = 'Continue'; & $Exe hover --qname fwstub.IFoo --db $db --format json 2>$null } | Out-String)
  $hoi = $null; try { $hoi = $hji.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch {}
  Check 'S7: hover --qname fwstub.IFoo def_line is the real interface' (($null -ne $hoi) -and ($hoi.def_line -eq $iRealLine)) "def_line=$($hoi.def_line)"

  $fixFile = Join-Path $srcDir 'fwstub.pas'
  # positional: cursor INSIDE 'TFoo' on the stub's line (0-based for LSP)
  $stubCol0 = $lines[$stubLine - 1].IndexOf('TFoo') + 1
  $hStub = Get-HoverValue $db $fixFile ($stubLine - 1) $stubCol0
  Check 'S4: positional hover on the stub line answers' (($hStub -ne '') -and ($hStub -ne '<no-reply>')) "got: [$hStub]"
  Check "S4: lead line 'forward declaration -> line $realLine'" ($hStub -match "^_forward declaration -> line ${realLine}_") "got: [$hStub]"
  Check 'S4: it describes the real TFoo (its line appears)' ($hStub -match "line $realLine") "got: [$hStub]"
  # cursor on the REAL declaration: no lead line
  $realCol0 = $lines[$realLine - 1].IndexOf('TFoo') + 1
  $hReal = Get-HoverValue $db $fixFile ($realLine - 1) $realCol0
  Check 'S4 control: hover on the real declaration has NO forward lead line' (($hReal -ne '') -and ($hReal -notmatch 'forward declaration')) "got: [$hReal]"
  # cursor on the consumer's field type, declared BEFORE the real TFoo: resolves to the real one
  $consCol0 = $lines[$consumerLine - 1].IndexOf('TFoo') + 1
  $hCons = Get-HoverValue $db $fixFile ($consumerLine - 1) $consCol0
  Check 'S4: a use of TFoo before its real declaration hovers the real one' (($hCons -match "line $realLine") -and ($hCons -notmatch "line $stubLine\b")) "got: [$hCons]"
  # POSITIVE CONTROL for the probe: the lone stub hovers as itself
  $onlyCol0 = $lines[$onlyStubLine - 1].IndexOf('TOnlyStub') + 2
  $hOnly = Get-HoverValue $db $fixFile ($onlyStubLine - 1) $onlyCol0
  Check 'S2 control: lone TOnlyStub hovers as a class on its own line, no lead line' (($hOnly -match 'TOnlyStub') -and ($hOnly -notmatch 'forward declaration')) "got: [$hOnly]"
}
finally { Pop-Location }

# ============================================================= CASE C =====
Push-Location $WorkDir
try {
  Write-Host ''
  Write-Host 'CASE C: ClassMetrics measures the real TFoo once, the stub never' -ForegroundColor Cyan
  $la = (& { $ErrorActionPreference = 'Continue'; & $Exe lint-all --db $db --quiet 2>$null } | Out-String)
  $tmc = @($la -split "`r?`n" | Where-Object { $_ -match 'too-many-children' })
  Check 'S5 POSITIVE CONTROL: too-many-children fires (11 kids > threshold 10)' ($tmc.Count -ge 1) "rows=$($tmc.Count)"
  Check 'S5: it fires exactly ONCE (the target measured once)' ($tmc.Count -eq 1) "rows=$($tmc.Count)"
  if ($tmc.Count -ge 1) {
    $anch = if ($tmc[0] -match '\.pas:(\d+):') { [int]$Matches[1] } else { -1 }
    Check "S5: anchored on the REAL TFoo (line $realLine), not the stub (line $stubLine)" ($anch -eq $realLine) "anchored=$anch got: [$($tmc[0])]"
  }
}
finally { Pop-Location }

# ============================================================= CASE D =====
Push-Location $WorkDir
try {
  Write-Host ''
  Write-Host 'CASE D: outline lists both rows and tags the stub' -ForegroundColor Cyan
  $fixFile = Join-Path $srcDir 'fwstub.pas'
  $oj = @(ParseJsonArray ((& { $ErrorActionPreference = 'Continue'; & $Exe outline --file $fixFile --db $db --format json 2>$null } | Out-String)))
  $ofoo = @($oj | Where-Object { $_.qname -eq 'fwstub.TFoo' } | Sort-Object line)
  Check 'S6: outline keeps BOTH fwstub.TFoo rows' ($ofoo.Count -eq 2) "rows=$($ofoo.Count)"
  if ($ofoo.Count -eq 2) {
    Check "S6: stub row (line $stubLine) carries forward_target_line = $realLine" (($ofoo[0].line -eq $stubLine) -and ($ofoo[0].forward_target_line -eq $realLine)) "line=$($ofoo[0].line) forward_target_line=$($ofoo[0].forward_target_line)"
    Check 'S6: real row has NO forward_target_line' ($null -eq $ofoo[1].forward_target_line) "got=$($ofoo[1].forward_target_line)"
  }
  $oifoo = @($oj | Where-Object { $_.qname -eq 'fwstub.IFoo' } | Sort-Object line)
  Check 'S6/S7: interface stub row tagged too' (($oifoo.Count -eq 2) -and ($oifoo[0].forward_target_line -eq $iRealLine)) "rows=$($oifoo.Count) tag=$($oifoo[0].forward_target_line)"
  $oonly = @($oj | Where-Object { $_.qname -eq 'fwstub.TOnlyStub' })
  Check 'S2 control: lone stub listed once, untagged' (($oonly.Count -eq 1) -and ($null -eq $oonly[0].forward_target_line))
  $oempty = @($oj | Where-Object { $_.qname -eq 'fwstub.TEmpty' })
  Check 'S3 control: empty class listed once, untagged' (($oempty.Count -eq 1) -and ($null -eq $oempty[0].forward_target_line))
  $ot = (& { $ErrorActionPreference = 'Continue'; & $Exe outline --file $fixFile --db $db 2>$null } | Out-String)
  $otFoo = @($ot -split "`r?`n" | Where-Object { $_ -match '\s+fwstub\.TFoo\s' })
  Check 'S6 text: two TFoo rows' ($otFoo.Count -eq 2) "rows=$($otFoo.Count)"
  Check "S6 text: the stub row ends with '[forward -> line $realLine]'" (@($otFoo | Where-Object { $_ -match "^\S+\s+fwstub\.TFoo\s+$stubLine\s+\[forward -> line $realLine\]\s*$" }).Count -eq 1) "got: [$($otFoo -join ' | ')]"
  Check 'S6 text: the real row is untagged' (@($otFoo | Where-Object { $_ -match "\s$realLine\s*$" }).Count -eq 1) "got: [$($otFoo -join ' | ')]"
}
finally { Pop-Location }

# ============================================================= CASE E =====
# Completion is the one reader spec section 4 lists that goes through
# FindSymbolsByPrefix (LSP.Completion.pas, bare-identifier branch), not the
# by-name readers CASE A covers. MEASURED BEFORE THE FIX (2026-09-20): typing
# `TFo` offered TWO `TFoo` items -- the stub and the real one.
#
# Drives `textDocument/completion` the way Get-HoverValue drives hover. The
# server reads an unopened document from DISK (TLiveDocuments.Readable falls
# back to TFile.Exists), so no didOpen is needed. The probe IS indexed, into
# $dbE beside a copy of the fixture: since 5ba03b06 (LSP-1 CORE, owner ruling D1)
# a file no store owns is answered from an ephemeral index + the platform library
# only, so an unindexed probe would never reach the fixture's db. Returns the labels of every item; '<no-reply>' when id 2
# never answered.
function Get-CompletionLabels([string]$Db, [string]$File, [int]$Line0, [int]$Char0) {
  $uri = 'file:///' + ($File -replace '\\', '/')
  $msgs  = Frame @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ processId = $null; rootUri = $null; capabilities = @{} } }
  $msgs += Frame @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
  $msgs += Frame @{ jsonrpc = '2.0'; id = 2; method = 'textDocument/completion';
                    params = @{ textDocument = @{ uri = $uri }; position = @{ line = $Line0; character = $Char0 } } }
  $msgs += Frame @{ jsonrpc = '2.0'; id = 3; method = 'shutdown'; params = @{} }
  $inF = Join-Path $WorkDir 'lsp_cmp_in.txt'; $outF = Join-Path $WorkDir 'lsp_cmp_out.txt'; $errF = Join-Path $WorkDir 'lsp_cmp_err.txt'
  [System.IO.File]::WriteAllText($inF, $msgs, (New-Object System.Text.ASCIIEncoding))
  Start-Process $Exe -ArgumentList @('lsp', '--db', $Db) -WorkingDirectory $WorkDir `
    -RedirectStandardInput $inF -RedirectStandardOutput $outF -RedirectStandardError $errF -NoNewWindow -Wait | Out-Null
  $raw = [System.IO.File]::ReadAllText($outF)
  foreach ($m in [regex]::Matches($raw, '\{"jsonrpc".*?(?=Content-Length:|$)', 'Singleline')) {
    try { $o = $m.Value.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($o.id -eq 2) {
      if ($null -eq $o.result) { return @() }
      $items = if ($null -ne $o.result.items) { $o.result.items } else { $o.result }
      return @($items | ForEach-Object { [string]$_.label })
    }
  }
  return @('<no-reply>')
}

Push-Location $WorkDir
try {
  Write-Host ''
  Write-Host 'CASE E: completion (FindSymbolsByPrefix) offers the real TFoo once' -ForegroundColor Cyan
  $probeDir = Join-Path $WorkDir 'probe'; New-Item -ItemType Directory $probeDir | Out-Null
  $probe = @"
unit fwprobe;

interface

uses fwstub;

implementation

procedure Probe;
var
  X: TFoo;
begin
  X:= TFo
  X:= TOnly
end;

end.
"@
  $probeFile = Join-Path $probeDir 'fwprobe.pas'
  WriteAnsi $probeFile $probe
  Copy-Item (Join-Path $srcDir 'fwstub.pas') (Join-Path $probeDir 'fwstub.pas')
  $dbE = Join-Path $WorkDir 'fwprobe.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $probeDir --db $dbE 2>&1 | ForEach-Object { "$_" } } | Out-Null
  Check 'probe index built (owns the probe)' (Test-Path $dbE)
  $pl = [System.IO.File]::ReadAllLines($probeFile)
  $fooLine0 = -1; $onlyLine0 = -1
  for ($i = 0; $i -lt $pl.Count; $i++) {
    if ($pl[$i] -eq '  X:= TFo')   { $fooLine0  = $i }
    if ($pl[$i] -eq '  X:= TOnly') { $onlyLine0 = $i }
  }
  Check 'probe anchors located' (($fooLine0 -ge 0) -and ($onlyLine0 -ge 0)) "foo=$fooLine0 only=$onlyLine0"
  # caret at END of the line, right after the typed prefix (0-based character = line length)
  $labels = @(Get-CompletionLabels $dbE $probeFile $fooLine0 $pl[$fooLine0].Length)
  Check 'completion answered' (($labels.Count -ge 1) -and ($labels[0] -ne '<no-reply>')) "labels=[$($labels -join ',')]"
  $fooItems = @($labels | Where-Object { $_ -eq 'TFoo' })
  Check 'S1 completion: exactly ONE TFoo item for prefix TFo (stub folded)' ($fooItems.Count -eq 1) "TFoo items=$($fooItems.Count) labels=[$($labels -join ',')]"
  # POSITIVE CONTROL: a lone stub is a class and is offered once -- proves the
  # probe reaches the prefix reader and that the fold drops only PAIRED stubs.
  $labelsOnly = @(Get-CompletionLabels $dbE $probeFile $onlyLine0 $pl[$onlyLine0].Length)
  $onlyItems = @($labelsOnly | Where-Object { $_ -eq 'TOnlyStub' })
  Check 'S2 control: exactly ONE TOnlyStub item for prefix TOnly' ($onlyItems.Count -eq 1) "TOnlyStub items=$($onlyItems.Count) labels=[$($labelsOnly -join ',')]"
}
finally { Pop-Location }

Write-Host ''
if ($script:Failed) { Write-Host 'FAIL' -ForegroundColor Red; exit 1 } else { Write-Host 'PASS' -ForegroundColor Green; exit 0 }
} finally {
  # D23: this run's scratch is $PID-suffixed; remove it so per-run folders do not pile up in TEMP.
  foreach ($d23 in @("$env:TEMP\draglint_fwdstub_guard_$PID")) { if (Test-Path -LiteralPath $d23) { Remove-Item -LiteralPath $d23 -Recurse -Force -ErrorAction SilentlyContinue } }
}
