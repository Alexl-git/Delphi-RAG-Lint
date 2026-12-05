<#
  run_v166_GATE_B_rename_proof.ps1 -- GATE-B (1.66): the three rename paths on the PROVED build of GATE-A.

  `rename --apply`, the `lint --fix` naming rename (NamingFix) and the multi-project rename (MultiProjectRename) reach
  the disk through ApplyGated, so GATE-A's build proof (`{$MESSAGE HINT 'dlgp-..'}` per rewritten unit, REFUSED
  (not-compiled) when build 2 did not compile it) must hold for them. The LSP `textDocument/rename` never wrote and
  never built: with `renameCompileGate: true` (initializationOptions or the drag-lint settings section) it now builds
  the proved edits on a scratch MIRROR of the client project before it replies, and refuses the rename when that
  build fails or does not compile the renamed units. It still writes nothing: the client applies the WorkspaceEdit.

  FIXTURE (real msbuild, under %TEMP%, engine COPY with its own manifest; no real DB is read or written):
    shared\uShared.pas  TShared.Compute
    A\A.dproj           uShared + uA (calls Compute, has a local my_count); A.sqlite built from A
    C\C.dproj           its OWN copy C\uShared.pas + uC: builds clean, never compiles shared\uShared.pas or A\uA.pas
    B\B.dproj           (m1 only) uShared + uB (calls Compute); B.sqlite built; the manifest names A and B
  CASES
    p1  rename --apply on A's index, --project C: C builds before and after, but never compiled the rewritten units.
        REFUSED (not-compiled), exit 1, sources byte-identical.          RED on 1.64: exit 0, written.
    p2  POSITIVE CONTROL --project A: exit 0, renamed, the proof line names 2 files.  RED on 1.64: no proof line.
    n1  lint --fix local-var-casing (NamingFix) in uA, --project C: not-compiled, exit 1, uA byte-identical.
    n2  POSITIVE CONTROL same fix, --project A: exit 0, my_count renamed, proof line.
    m1  multi-project rename: uB is compiled ONLY by B (an AlsoProject): applied, uB renamed, proof line names 3 files
        (the proof reads every after-build's log, not Project's alone).
    l1  LSP rename with renameCompileGate on a stale index (uLate.pas added to A after indexing calls Compute):
        the static proof passes, the mirror build fails -> error -32803 naming the compile gate; no source changed.
    l2  CONTROL: the same request without the option replies a WorkspaceEdit (only a build catches l1).
    l3  POSITIVE CONTROL: option on, fresh lab: a WorkspaceEdit (uShared + uA); no source changed, no mirror left.
    l4  option on, the client project does not compile the renamed unit (C): -32803 naming not-compiled.
  RED on the lane base (lane/v166-gate-a 8509754bb): 4 FAIL (l1 x2, l3 proved line, l4) / 17 pass -- p/n/m pass there,`r`n  GATE-A's proof is inherited. On 1.64.0-alpha: 11 FAIL (p1, p2 proof, n1, n2, m1 proof and the LSP cases).
  Needs RAD Studio; SKIPs (exit 0) without it.
#>
[CmdletBinding()]
param(
  [string]$EngineDir = '',
  [string]$Exe       = '',
  [string]$RsVars    = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat',
  [string]$Only      = ''
)
if ($Exe -and -not $EngineDir) { $EngineDir = Split-Path $Exe }
if (-not $EngineDir) { $EngineDir = "$PSScriptRoot\..\..\src\cli\Win64\Debug" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false; $script:Passed = 0; $script:FailCount = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  $s = if ($Ok) { 'PASS' } else { 'FAIL' }; $c = if ($Ok) { 'Green' } else { 'Red' }
  Write-Host ("  [{0}] {1}" -f $s, $Name) -ForegroundColor $c
  if ($Ok) { $script:Passed++ } else {
    $script:FailCount++; $script:Failed = $true
    if ($Detail) { Write-Host ('      ' + $Detail.Substring(0, [Math]::Min(1500, $Detail.Length))) -ForegroundColor DarkGray }
  }
}
function Want([string]$Case) { return (-not $Only) -or ($Only -split ',' -contains $Case) }
if (-not (Test-Path $RsVars)) { Write-Host "SKIP: no rsvars.bat ($RsVars)" -ForegroundColor Yellow; exit 0 }
function WriteAscii([string]$Path, [string[]]$Lines) {
  [IO.File]::WriteAllText($Path, (($Lines -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
}
function Txt([string]$Path) { [IO.File]::ReadAllText($Path) }

$EngineDir = (Resolve-Path $EngineDir).Path
$Repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$work = Join-Path $env:TEMP ('draglint-gateb-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
$eng  = Join-Path $work 'eng'
New-Item -ItemType Directory -Force $eng | Out-Null
foreach ($f in 'drag-lint.exe', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll', 'sqlite3.dll', 'casts.castlib') {
  if (Test-Path "$EngineDir\$f") { Copy-Item "$EngineDir\$f" "$eng\$f" }
}
Copy-Item (Join-Path $Repo 'rules') "$eng\rules" -Recurse
$DlExe = Join-Path $eng 'drag-lint.exe'
function Run([string[]]$EngArgs) {
  Push-Location $work
  try { $o = ($null | & { $ErrorActionPreference = 'Continue'; $input | & $DlExe @EngArgs 2>&1 | ForEach-Object { "$_" } } | Out-String); $script:LastExit = $LASTEXITCODE } finally { Pop-Location }
  return $o
}
$libDir = Join-Path $work 'libsrc'; New-Item -ItemType Directory -Force $libDir | Out-Null
Copy-Item (Join-Path $Repo 'tests\fixtures\refactor\rename\libstub\LibStub.pas') $libDir
$Lib = Join-Path $work 'lib.sqlite'
$null = Run @('index', $libDir, '--db', $Lib, '--library-db', 'none')
$DprojTemplate = Txt (Join-Path $Repo 'tests\fixtures\refactor\rename\PrecRen.dproj')

# A project P in Dir: uShared from SharedRel (relative to Dir) + u<P>.
function Write-Project([string]$Dir, [string]$P, [string]$Guid, [string]$SharedRel = '..\shared\uShared.pas', [string[]]$Extra = @()) {
  $x = $DprojTemplate -replace 'PrecRen', $P -replace '\{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44\}', "{$Guid}"
  $x = $x -replace '(?m)^\s*<DCCReference Include="RnTypes\.pas"/>\r?\n', '' -replace '(?m)^\s*<DCCReference Include="RnUse\.pas"/>\r?\n', ''
  $refs = "<DCCReference Include=`"$SharedRel`"/>`r`n        <DCCReference Include=`"u$P.pas`"/>`r`n        "
  foreach ($e in $Extra) { $refs += "<DCCReference Include=`"$e.pas`"/>`r`n        " }
  $x = $x -replace '<DelphiCompile ', ($refs + '<DelphiCompile ')
  [IO.File]::WriteAllText("$Dir\$P.dproj", $x, [Text.Encoding]::ASCII)
  $uses = @("  uShared in '$SharedRel',")
  foreach ($e in $Extra) { $uses += "  $e in '$e.pas'," }
  $uses += "  u$P in 'u$P.pas';"
  WriteAscii "$Dir\$P.dpr" (@("program $P;", '', '{$APPTYPE CONSOLE}', '', 'uses') + $uses + @('', 'begin', "  Writeln(u$P.Get);", 'end.'))
}
function UnitUser([string]$Name, [string[]]$Body) {
  return @("unit $Name;", '', 'interface', '', 'function Get: Integer;', '', 'implementation', '', 'uses', '  uShared;', '',
    'function Get: Integer;', 'var', '  S: TShared;', '  my_count: Integer;', 'begin', '  my_count:= 1;', '  Inc(my_count);',
    '  S:= TShared.Create;') + $Body + @('  S.Free;', 'end;', '', 'end.')
}
$SharedText = @('unit uShared;', '', 'interface', '', 'type', '  TShared = class', '  public', '    function Compute: Integer;', '  end;', '',
  'implementation', '', 'function TShared.Compute: Integer;', 'begin', '  Result:= 42;', 'end;', '', 'end.')

function Write-Manifest([string]$Root, [string[]]$Names) {
  $j = $Root -replace '\\', '\\'
  $secs = @()
  foreach ($n in $Names) { $secs += "  { `"name`": `"$n`", `"include`": [`"$j\\$n\\$n.dproj`"], `"db`": `"$j\\$n.sqlite`" }" }
  WriteAscii "$eng\drag-lint.json" @('{ "indexes": { "sections": [', ($secs -join ",`r`n"), ']}}')
}
# Fresh lab: A (indexed) and C (own uShared copy, never indexed); B only with -WithB.
function New-Lab([string]$Name, [switch]$WithB) {
  $root = Join-Path $work $Name
  New-Item -ItemType Directory -Force "$root\shared", "$root\A", "$root\C" | Out-Null
  WriteAscii "$root\shared\uShared.pas" $SharedText
  WriteAscii "$root\A\uA.pas" (UnitUser 'uA' @('  Result:= S.Compute + my_count;'))
  Write-Project "$root\A" 'A' 'A1A1A1A1-0000-4000-8000-0000000000A1'
  WriteAscii "$root\C\uShared.pas" $SharedText
  WriteAscii "$root\C\uC.pas" (UnitUser 'uC' @('  Result:= S.Compute + my_count;'))
  Write-Project "$root\C" 'C' 'C3C3C3C3-0000-4000-8000-0000000000C3' 'uShared.pas'
  if ($WithB) {
    New-Item -ItemType Directory -Force "$root\B" | Out-Null
    WriteAscii "$root\B\uB.pas" (UnitUser 'uB' @('  Result:= S.Compute;'))
    Write-Project "$root\B" 'B' 'B2B2B2B2-0000-4000-8000-0000000000B2'
    Write-Manifest $root @('A', 'B')
    $null = Run @('index', '--project', "$root\B\B.dproj", '--db', "$root\B.sqlite", '--library-db', 'none')
  } else {
    WriteAscii "$eng\drag-lint.json" @('{ "indexes": { "sections": [] } }')
  }
  $null = Run @('index', '--project', "$root\A\A.dproj", '--db', "$root\A.sqlite", '--library-db', 'none')
  return $root
}
function Sources([string]$Root) {
  $s = ''
  foreach ($f in Get-ChildItem $Root -Recurse -File -Include *.pas, *.dpr | Sort-Object FullName) { $s += $f.FullName + '|' + (Txt $f.FullName) }
  return $s
}
function RenameApply([string]$Root, [string]$Project) {
  return Run @('rename', '--kind', 'symbol', '--name', 'uShared.TShared.Compute', '--to', 'Tally', '--db', "$Root\A.sqlite",
    '--library-db', $Lib, '--project', $Project, '--build-timeout', '600', '--apply', '--no-backup', '--rsvars', $RsVars)
}
function NamingFix([string]$Root, [string]$Project) {
  return Run @('lint', '--in', "$Root\A\uA.pas", '--db', "$Root\A.sqlite", '--library-db', $Lib, '--enable', 'local-var-casing',
    '--fix', '--fix-rule', 'local-var-casing', '--apply', '--no-backup', '--rsvars', $RsVars, '--project', $Project, '--build-timeout', '600')
}
$ProofRx = 'compile gate: proof: build 2 compiled every rewritten source file \((\d+)\)'

# ---- LSP: one session, one rename request, the reply's result or error.
function Frame($o) {
  $j = $o | ConvertTo-Json -Compress -Depth 10
  return "Content-Length: $([Text.Encoding]::UTF8.GetByteCount($j))`r`n`r`n$j"
}
function LspRename([string]$Root, [hashtable]$InitOpt, [string]$File, [int]$Line0, [int]$Col0, [string]$NewName) {
  $uri = 'file:///' + ($File -replace '\\', '/')
  $init = @{ processId = $null; rootUri = $null; capabilities = @{} }
  if ($InitOpt) { $init.initializationOptions = $InitOpt }
  $m  = Frame @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = $init }
  $m += Frame @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; id = 11; method = 'textDocument/rename'; params = @{ textDocument = @{ uri = $uri }; position = @{ line = $Line0; character = $Col0 }; newName = $NewName } }
  $m += Frame @{ jsonrpc = '2.0'; id = 2; method = 'shutdown'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; method = 'exit'; params = @{} }
  $inF = Join-Path $Root 'lsp-in.txt'; $outF = Join-Path $Root 'lsp-out.txt'; $errF = Join-Path $Root 'lsp-err.txt'
  [IO.File]::WriteAllText($inF, $m, [Text.Encoding]::ASCII)
  $env:DRAGLINT_RENAME_TEST_UNGATED = '1'  # the proof's library seam (no library in the session), as run_lsp_rename_guard
  try {
    Start-Process $DlExe -ArgumentList @('lsp', '--db', "$Root\A.sqlite") -WorkingDirectory $Root `
      -RedirectStandardInput $inF -RedirectStandardOutput $outF -RedirectStandardError $errF -NoNewWindow -Wait | Out-Null
  } finally { Remove-Item Env:\DRAGLINT_RENAME_TEST_UNGATED -ErrorAction SilentlyContinue }
  $r = @{ res = $null; err = $null; raw = "--stderr--`n" + (Txt $errF) }
  foreach ($mm in [regex]::Matches((Txt $outF), '\{"jsonrpc".*?(?=Content-Length:|$)', 'Singleline')) {
    try { $o = $mm.Value.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($o.id -eq 11) { $r.raw = $mm.Value.Trim() + "`n" + $r.raw; if ($null -ne $o.error) { $r.err = $o.error; Write-Host "      reply: $($o.error.message)" -ForegroundColor DarkGray } else { $r.res = $o.result } }
  }
  return $r
}
function DeclPos([string]$Root) {
  $lines = [IO.File]::ReadAllLines("$Root\shared\uShared.pas")
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*function Compute') { return @($i, $lines[$i].IndexOf('Compute')) } }
  return @(-1, -1)
}
function MirrorCount { @(Get-ChildItem $env:TEMP -Directory -Filter 'drag-lint-lsp-rename-*' -ErrorAction SilentlyContinue).Count }

try {
  Write-Host '== GATE-B: rename / NamingFix / multi-project rename on the proved build ==' -ForegroundColor Cyan
  if (Want 'p1') {
    $p = New-Lab 'p1'; $h = Sources $p
    $o = RenameApply $p "$p\C\C.dproj"
    Check 'p1 --project C (never compiles the renamed units): exit 1, REFUSED not-compiled' ($script:LastExit -eq 1 -and $o -match 'not-compiled') $o
    Check 'p1 rolled back: every source byte-identical' ((Sources $p) -ceq $h)
  }
  if (Want 'p2') {
    $p = New-Lab 'p2'
    $o = RenameApply $p "$p\A\A.dproj"
    Check 'p2 POSITIVE CONTROL --project A: exit 0, renamed' ($script:LastExit -eq 0 -and (Txt "$p\shared\uShared.pas") -cmatch 'function Tally' -and (Txt "$p\A\uA.pas") -cmatch 'S\.Tally') $o
    $m = [regex]::Match($o, $ProofRx)
    Check 'p2 the proof line names the 2 rewritten files' ($m.Success -and $m.Groups[1].Value -eq '2') $o
    Check 'p2 no proof directive left in a written file' ((Sources $p) -notmatch 'dlgp-')
  }
  if (Want 'n1') {
    $p = New-Lab 'n1'; $h = Sources $p
    $o = NamingFix $p "$p\C\C.dproj"
    Check 'n1 NamingFix --project C: exit 1, not-compiled' ($script:LastExit -eq 1 -and $o -match 'not-compiled') $o
    Check 'n1 uA byte-identical' ((Sources $p) -ceq $h)
  }
  if (Want 'n2') {
    $p = New-Lab 'n2'
    $o = NamingFix $p "$p\A\A.dproj"
    Check 'n2 POSITIVE CONTROL NamingFix --project A: exit 0, my_count renamed, proof line' ($script:LastExit -eq 0 -and (Txt "$p\A\uA.pas") -cnotmatch 'my_count' -and $o -match $ProofRx) $o
  }
  if (Want 'm1') {
    $p = New-Lab 'm1' -WithB
    $o = RenameApply $p "$p\A\A.dproj"
    Check 'm1 multi-project: exit 0, uB (compiled only by B) renamed' ($script:LastExit -eq 0 -and (Txt "$p\B\uB.pas") -cmatch 'S\.Tally') $o
    $m = [regex]::Match($o, $ProofRx)
    Check 'm1 the proof counts uB from B''s after-build: 3 files' ($m.Success -and $m.Groups[1].Value -eq '3') $o
  }
  if (Want 'l1') {
    $p = New-Lab 'l1'
    # stale index: uLate joins A after indexing and calls Compute -- the static proof cannot see it
    WriteAscii "$p\A\uLate.pas" @('unit uLate;', '', 'interface', '', 'function Late: Integer;', '', 'implementation', '', 'uses', '  uShared;', '',
      'function Late: Integer;', 'var', '  S: TShared;', 'begin', '  S:= TShared.Create;', '  Result:= S.Compute;', '  S.Free;', 'end;', '', 'end.')
    Write-Project "$p\A" 'A' 'A1A1A1A1-0000-4000-8000-0000000000A1' '..\shared\uShared.pas' @('uLate')
    $h = Sources $p; $mc = MirrorCount
    $d = DeclPos $p
    $r = LspRename $p @{ project = "$p\A\A.dproj"; renameCompileGate = $true } "$p\shared\uShared.pas" $d[0] $d[1] 'Tally'
    Check 'l1 LSP + renameCompileGate, stale index: error -32803 naming the compile gate' ($null -ne $r.err -and $r.err.code -eq -32803 -and $r.err.message -match 'compile gate' -and $r.err.message -match 'compile-error') $r.raw
    Check 'l1 the error names the file the build failed in (tree path, not the mirror)' ($null -ne $r.err -and $r.err.message -match 'uLate' -and $r.err.message -notmatch '\\mirror\\') $r.raw
    Check 'l1 no source changed' ((Sources $p) -ceq $h)
    Check 'l1 the mirror is deleted' ((MirrorCount) -le $mc)
    $r = LspRename $p @{ project = "$p\A\A.dproj" } "$p\shared\uShared.pas" $d[0] $d[1] 'Tally'
    Check 'l2 CONTROL: without the option the same rename replies a WorkspaceEdit' ($null -eq $r.err -and $null -ne $r.res -and $null -ne $r.res.changes) $r.raw
  }
  if (Want 'l3') {
    $p = New-Lab 'l3'; $h = Sources $p; $mc = MirrorCount
    $d = DeclPos $p
    $r = LspRename $p @{ project = "$p\A\A.dproj"; renameCompileGate = $true } "$p\shared\uShared.pas" $d[0] $d[1] 'Tally'
    $uris = if ($null -ne $r.res -and $null -ne $r.res.changes) { @($r.res.changes.PSObject.Properties.Name) } else { @() }
    Check 'l3 POSITIVE CONTROL: option on, valid rename: a WorkspaceEdit for uShared and uA' ($null -eq $r.err -and ($uris -match 'uShared\.pas').Count -eq 1 -and ($uris -match 'uA\.pas').Count -eq 1) $r.raw
    Check 'l3 the server says the gate proved it (stderr)' ($r.raw -match 'rename compile gate: proved') $r.raw
    Check 'l3 no source changed (the client applies the edit)' ((Sources $p) -ceq $h)
    Check 'l3 the mirror is deleted' ((MirrorCount) -le $mc)
  }
  if (Want 'l4') {
    $p = New-Lab 'l4'; $h = Sources $p
    $d = DeclPos $p
    $r = LspRename $p @{ project = "$p\C\C.dproj"; renameCompileGate = $true } "$p\shared\uShared.pas" $d[0] $d[1] 'Tally'
    Check 'l4 client project C never compiles the renamed units: -32803 naming not-compiled' ($null -ne $r.err -and $r.err.code -eq -32803 -and $r.err.message -match 'not-compiled') $r.raw
    Check 'l4 no source changed' ((Sources $p) -ceq $h)
  }
} finally {
  Write-Host ("{0} passed, {1} failed" -f $script:Passed, $script:FailCount)
  try { [IO.Directory]::Delete($work, $true) } catch { Write-Host "note: $work not deleted" }
}
if ($script:Failed) { exit 1 } else { exit 0 }
