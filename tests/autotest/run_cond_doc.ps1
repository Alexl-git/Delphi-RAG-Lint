<#
  run_cond_doc.ps1 -- 1.67 COND-DOC (SPEC-COND-INDEX section 4, owner design 2026-12-04): per-project
  notes in hover / help, and the divergence line, for a unit two or more indexes compile DIFFERENTLY.

  Owner design: each project's notes stay under its project label (the autodoc tag); help and mouse
  hover show ALL projects' notes for such a unit, plus one line naming the projects and the defines
  ("two or more projects look at this code completely differently -- a bug or intent"). Autodoc never
  writes a copied vendor (library) unit.

  Fixture tests\fixtures\cond_doc: lib\LibUnit.pas (library; {$IFDEF PROJ_X} XOnly calls Foo),
  shared\SharedUnit.pas (common unit; {$IFDEF PROJ_X} XWork calls Work), shared\SharedPlain.pas (no
  conditional code), ProjA\ProjA.dproj (PROJ_X: copies LibUnit), ProjB\ProjB.dproj (no define).
  lib\ is a LIBRARY root through a registry fixture; the private library index is library-Win32.sqlite.

  I* = the instrument (the fixture really builds two different builds).
  H* = hover (CLI md / json): the contract, RED before COND-DOC.
  M* = MCP get_symbol_doc (help).  L* = LSP textDocument/hover.
  P* = --project narrows the ANSWER, not the notes (manifest sections).
  N* = controls: identical builds / a single index / plain format print what they printed before
       (byte-identical to -OldExe = a pre-COND-DOC engine when given, else [SKIP]).
  W* = document: a real --apply run never writes the copied vendor unit; positive control: it does
       write the common unit.
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = $env:DRAGLINT_COND_OLD_EXE,
  [string]$WorkDir = "$env:TEMP\draglint_cond_doc_$PID",
  [switch]$KeepWork
)
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$savedReg = $env:DRAGLINT_TEST_BDS_REGISTRY
try {
$ErrorActionPreference = 'Continue'
$script:nPass = 0; $script:nFail = 0
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
  if ($Ok) { $script:nPass++; Write-Host "[PASS] $Name" -ForegroundColor Green }
  else { $script:nFail++; Write-Host "[FAIL] $Name" -ForegroundColor Red; if ($Detail) { Write-Host "      $Detail" -ForegroundColor DarkGray } }
}
function Skip([string]$Name, [string]$Why) { Write-Host "[SKIP] $Name -- $Why" -ForegroundColor Yellow }
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
. (Join-Path $PSScriptRoot 'lib\EngineCompanions.ps1')
Assert-EngineCompanions -Exe $Exe
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_doc\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'

# The REAL platform libraries must not move (real-DB guard).
$realLibs = @(Get-ChildItem 'C:\Projects\.drag-lint' -Filter 'library-*.sqlite' -ErrorAction SilentlyContinue)
$realBefore = @($realLibs | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })

$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
$Manifest = Join-Path $Work '.drag-lint.json'
[IO.File]::WriteAllText($Manifest, '{ "settings": { "conditionalCopies": "auto" } }', [Text.Encoding]::ASCII)

function Run([string]$E, [string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $E @A 2>$null | ForEach-Object { "$_" } }) -join "`n" }
  finally { Pop-Location }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Json([string]$Text) { try { $Text | ConvertFrom-Json | ForEach-Object { $_ } } catch { $null } }
function Has([object]$Obj, [string]$Key) { ($null -ne $Obj) -and ($Obj.PSObject.Properties.Name -contains $Key) }
function FactLine([string]$Md, [string]$Prefix) {
  $l = @($Md -split "`n" | Where-Object { $_.StartsWith("- $Prefix") })   # not -like: [ProjA] is a wildcard class there
  if ($l.Count -gt 0) { $l[0] } else { '' }
}

# ---- I: private library + the two projects ----
$LibDb = Join-Path $WorkDir 'library-Win32.sqlite'
$DbA   = Join-Path $WorkDir 'ProjA.sqlite'
$DbB   = Join-Path $WorkDir 'ProjB.sqlite'
$rL = Run $Exe @('index', $Lib, '--db', $LibDb)
$rA = Run $Exe @('index', '--project', (Join-Path $Work 'ProjA\ProjA.dproj'), '--db', $DbA, '--library-db', $LibDb)
$rB = Run $Exe @('index', '--project', (Join-Path $Work 'ProjB\ProjB.dproj'), '--db', $DbB, '--library-db', $LibDb)
Check 'I1 library + ProjA (copies=1: LibUnit) + ProjB (copies=0) indexed' `
  (($rL.Code -eq 0) -and ($rA.Out -match '(?m)copies=1\s*$') -and ($rB.Out -match '(?m)copies=0\s*$')) "$($rL.Out)`n$($rA.Out)`n$($rB.Out)"
function ActiveFp([string]$Db, [string]$Leaf) {
  $o = (Run $Exe @('sql', '--query', "select b.active_fp from file_build b join files f on f.id = b.file_id where f.path like '%\$Leaf'", '--db', $Db)).Out
  $m = [regex]::Match($o, '\b[0-9a-f]{16}\b'); if ($m.Success) { $m.Value } else { '' }
}
$fpSA = ActiveFp $DbA 'SharedUnit.pas'; $fpSB = ActiveFp $DbB 'SharedUnit.pas'
$fpPA = ActiveFp $DbA 'SharedPlain.pas'; $fpPB = ActiveFp $DbB 'SharedPlain.pas'
$fpLA = ActiveFp $DbA 'LibUnit.pas'; $fpLL = ActiveFp $LibDb 'LibUnit.pas'
Check 'I2 the fixture builds differ: SharedUnit + LibUnit fingerprints differ, SharedPlain equal' `
  (($fpSA -ne '') -and ($fpSB -ne '') -and ($fpSA -ne $fpSB) -and ($fpPA -ne '') -and ($fpPA -eq $fpPB) -and ($fpLA -ne '') -and ($fpLL -ne '') -and ($fpLA -ne $fpLL)) `
  "Shared A=$fpSA B=$fpSB Plain A=$fpPA B=$fpPB Lib A=$fpLA L=$fpLL"

$All = @('--db', $DbA, '--db', $DbB, '--db', $LibDb)
$DivLib = 'Conditional code differs: ProjA (proj_x) | ProjB = library'

# ---- H: hover, the copied library unit, from ProjA ----
$hj = Run $Exe (@('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'json') + $All)
$j = Json $hj.Out
Check 'H1 json: conditional_divergence names ProjA (proj_x) and ProjB on the library build' `
  ((Has $j 'conditional_divergence') -and ($j.conditional_divergence -eq $DivLib)) $hj.Out
$pn = if (Has $j 'project_notes') { @($j.project_notes) } else { @() }
Check 'H2 json: project_notes = ProjA (copy, current) then ProjB (library), each with its facts' `
  (($pn.Count -eq 2) -and ($pn[0].label -eq 'ProjA') -and ($pn[0].build -eq 'copy') -and ($pn[0].current -eq $true) -and
   (@($pn[0].symbols) -join ',') -eq 'proj_x' -and ($pn[1].label -eq 'ProjB') -and ($pn[1].build -eq 'library') -and
   (@($pn[1].facts | Where-Object { $_ -like 'Called from:*LibRun*' }).Count -eq 1)) $hj.Out
Check 'H3 json facts: the divergence line first, then [ProjA] / [ProjB] labelled lines' `
  (($null -ne $j) -and (@($j.facts).Count -ge 3) -and ($j.facts[0] -eq $DivLib) -and
   (@($j.facts | Where-Object { $_ -like '`[ProjA`] *' }).Count -ge 1) -and (@($j.facts | Where-Object { $_ -like '`[ProjB`] Called from:*' }).Count -eq 1)) $hj.Out

$hm = Run $Exe (@('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'md') + $All)
$cfA = FactLine $hm.Out '[ProjA] Called from:'; $cfB = FactLine $hm.Out '[ProjB] Called from:'
Check 'H4 md: divergence line first; [ProjA] callers are the copy''s (XOnly, ProjA.dpr), [ProjB] the library build''s (LibRun, ProjB.dpr)' `
  (($hm.Out -match [regex]::Escape("**Analysis facts:**`n- $DivLib")) -and ($cfA -match 'XOnly') -and ($cfA -match 'ProjA\.dpr') -and ($cfA -notmatch 'ProjB\.dpr') -and
   ($cfB -match 'LibRun') -and ($cfB -match 'ProjB\.dpr') -and ($cfB -notmatch 'XOnly')) $hm.Out

# ---- H: the same unit from ProjB (the library answers; ProjA's copy is a note) ----
$hmB = Run $Exe @('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'md', '--db', $DbB, '--db', $LibDb, '--db', $DbA)
Check 'H5 md from ProjB: own build first (ProjB = library), ProjA''s copy listed with its define' `
  (($hmB.Out -match [regex]::Escape('- Conditional code differs: ProjB = library | ProjA (proj_x)')) -and
   ((FactLine $hmB.Out '[ProjB] Called from:') -match 'ProjB\.dpr') -and ((FactLine $hmB.Out '[ProjA] Called from:') -match 'XOnly')) $hmB.Out

# ---- H: a COMMON unit both projects compile, from ProjB ----
$hs = Run $Exe @('hover', '--qname', 'SharedUnit.TShared.Work', '--format', 'md', '--db', $DbB, '--db', $DbA)
$sB = FactLine $hs.Out '[ProjB] Called from:'; $sA = FactLine $hs.Out '[ProjA] Called from:'
Check 'H6 md common unit: "ProjB | ProjA (proj_x)", each project''s callers under its own label only' `
  (($hs.Out -match [regex]::Escape('- Conditional code differs: ProjB | ProjA (proj_x)')) -and ($sB -match 'ProjB\.dpr') -and ($sB -notmatch 'ProjA\.dpr|XWork') -and
   ($sA -match 'ProjA\.dpr') -and ($sA -match 'XWork')) $hs.Out
$hsj = Json (Run $Exe @('hover', '--qname', 'SharedUnit.TShared.Work', '--format', 'json', '--db', $DbB, '--db', $DbA)).Out
$spn = if (Has $hsj 'project_notes') { @($hsj.project_notes) } else { @() }
Check 'H7 json common unit: project_notes ProjB (project, current) + ProjA (project, symbols proj_x)' `
  (($spn.Count -eq 2) -and ($spn[0].label -eq 'ProjB') -and ($spn[0].build -eq 'project') -and ($spn[1].label -eq 'ProjA') -and
   ((@($spn[1].symbols) -join ',') -eq 'proj_x') -and ($spn[1].active_fp -eq $fpSA)) ($hsj | ConvertTo-Json -Depth 6 -Compress)

# ---- P: --project narrows the answer, never the notes ----
$secMan = @"
{ "settings": { "conditionalCopies": "auto" },
  "indexes": { "sections": [
    { "name": "Library", "db": "$($LibDb.Replace('\','\\'))", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] },
    { "name": "ProjA", "db": "$($DbA.Replace('\','\\'))", "include": ["ProjA\\ProjA.dproj"] },
    { "name": "ProjB", "db": "$($DbB.Replace('\','\\'))", "include": ["ProjB\\ProjB.dproj"] } ] } }
"@
[IO.File]::WriteAllText($Manifest, $secMan, [Text.Encoding]::ASCII)
$hp = Run $Exe @('hover', '--project', (Join-Path $Work 'ProjB\ProjB.dproj'), '--qname', 'SharedUnit.TShared.Work', '--format', 'md', '--no-create')
Check 'P1 hover --project ProjB: answers from ProjB, and still lists ProjA''s notes (manifest project DB, notes only)' `
  (($hp.Out -match [regex]::Escape('- Conditional code differs: ProjB | ProjA (proj_x)')) -and ((FactLine $hp.Out '[ProjB] Called from:') -match 'ProjB\.dpr') -and
   ((FactLine $hp.Out '[ProjA] Called from:') -match 'XWork')) $hp.Out
$qp = Run $Exe @('query', '--name', 'XWork', '--project', (Join-Path $Work 'ProjB\ProjB.dproj'), '--no-create')
Check 'P2 control: the --project ANSWER stays narrowed (ProjB has no XWork)' ($qp.Out -notmatch 'SharedUnit\.TShared\.XWork') $qp.Out
[IO.File]::WriteAllText($Manifest, '{ "settings": { "conditionalCopies": "auto" } }', [Text.Encoding]::ASCII)

# ---- M: MCP get_symbol_doc (help) ----
function McpDoc([string[]]$Dbs, [string]$Tag, [string]$QName) {
  $in  = Join-Path $WorkDir "$Tag.in.jsonl"; $out = Join-Path $WorkDir "$Tag.out.jsonl"; $err = Join-Path $WorkDir "$Tag.err.txt"
  $req = @('{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
           (@{ jsonrpc = '2.0'; id = 1; method = 'tools/call'; params = @{ name = 'get_symbol_doc'; arguments = @{ qname = $QName } } } | ConvertTo-Json -Compress -Depth 6))
  [IO.File]::WriteAllText($in, (($req -join "`n") + "`n"), [Text.Encoding]::ASCII)
  $argv = @('serve'); foreach ($d in $Dbs) { $argv += @('--db', "`"$d`"") }
  $p = Start-Process $Exe -ArgumentList $argv -WorkingDirectory $Work -RedirectStandardInput $in -RedirectStandardOutput $out `
         -RedirectStandardError $err -NoNewWindow -PassThru; $null = $p.Handle
  if (-not $p.WaitForExit(60000)) { $p.Kill() }
  foreach ($line in (Get-Content $out -ErrorAction SilentlyContinue)) {
    try { $r = $line | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($r.id -eq 1 -and $r.result) { return [string]$r.result.content[0].text }
  }
  ''
}
$md = McpDoc @($DbA, $DbB, $LibDb) 'mcpA' 'LibUnit.TLibThing.Foo'
$mj = Json $md
$mpn = if (Has $mj 'project_notes') { @($mj.project_notes) } else { @() }
Check 'M1 get_symbol_doc: the doc plus conditional_divergence and project_notes (ProjA copy, ProjB library) with facts' `
  (($mj.summary -eq 'Does the library work.') -and ($mj.conditional_divergence -eq $DivLib) -and ($mpn.Count -eq 2) -and
   (@($mpn[0].facts | Where-Object { $_ -like 'Called from:*XOnly*' }).Count -eq 1) -and (@($mpn[1].facts | Where-Object { $_ -like 'Called from:*LibRun*' }).Count -eq 1)) $md
$mdP = McpDoc @($DbA, $DbB, $LibDb) 'mcpP' 'SharedPlain.PlainWork'
$mjP = Json $mdP
Check 'M2 control get_symbol_doc on a unit both builds agree on: no project_notes, no divergence key' `
  (($mjP.summary -eq 'Plain shared work, identical in every build.') -and -not (Has $mjP 'project_notes') -and -not (Has $mjP 'conditional_divergence')) $mdP

# ---- L: LSP textDocument/hover on `S.Work` in ProjB.dpr (line 21, col 7) ----
function Frame($obj) {
  $s = $obj | ConvertTo-Json -Compress -Depth 12
  "Content-Length: $([Text.Encoding]::UTF8.GetByteCount($s))`r`n`r`n$s"
}
function LspHover([string[]]$Dbs, [string]$Tag, [string]$File, [int]$Line0, [int]$Col0) {
  $uri = 'file:///' + ($File -replace '\\', '/')
  $m  = Frame @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ processId = $null; rootUri = $null; capabilities = @{} } }
  $m += Frame @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; method = 'textDocument/didOpen'; params = @{ textDocument = @{ uri = $uri; languageId = 'pascal'; version = 1; text = [IO.File]::ReadAllText($File) } } }
  $m += Frame @{ jsonrpc = '2.0'; id = 2; method = 'textDocument/hover'; params = @{ textDocument = @{ uri = $uri }; position = @{ line = $Line0; character = $Col0 } } }
  $m += Frame @{ jsonrpc = '2.0'; id = 3; method = 'shutdown'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; method = 'exit'; params = @{} }
  $inF = Join-Path $WorkDir "$Tag-in.txt"; $outF = Join-Path $WorkDir "$Tag-out.txt"; $errF = Join-Path $WorkDir "$Tag-err.txt"
  [IO.File]::WriteAllText($inF, $m, [Text.Encoding]::ASCII)
  $argv = @('lsp'); foreach ($d in $Dbs) { $argv += @('--db', "`"$d`"") }
  $p = Start-Process $Exe -ArgumentList $argv -WorkingDirectory $Work -RedirectStandardInput $inF -RedirectStandardOutput $outF `
         -RedirectStandardError $errF -NoNewWindow -PassThru; $null = $p.Handle
  if (-not $p.WaitForExit(60000)) { $p.Kill() }
  $raw = [IO.File]::ReadAllText($outF)
  foreach ($mm in [regex]::Matches($raw, '\{"jsonrpc".*?(?=Content-Length:|$)', 'Singleline')) {
    try { $r = $mm.Value | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($r.id -eq 2 -and $r.result) { return [string]$r.result.contents.value }
  }
  ''
}
$lh = LspHover @($DbB, $DbA, $LibDb) 'lspB' (Join-Path $Work 'ProjB\ProjB.dpr') 20 7
Check 'L1 LSP hover (md) from ProjB on S.Work: divergence line and both projects'' labelled callers' `
  (($lh -match [regex]::Escape('Conditional code differs: ProjB | ProjA (proj_x)')) -and ($lh -match '\[ProjB\] Called from:[^\n]*ProjB\.dpr') -and
   ($lh -match '\[ProjA\] Called from:[^\n]*XWork')) $lh

# ---- N: controls -- identical builds / a single index / plain print what they printed before ----
$nPlain = Run $Exe (@('hover', '--qname', 'SharedPlain.PlainWork', '--format', 'json') + $All)
$nj = Json $nPlain.Out
Check 'N1 identical builds: no conditional_divergence, no project_notes, no labelled line' `
  (($null -ne $nj) -and -not (Has $nj 'conditional_divergence') -and -not (Has $nj 'project_notes') -and ($nPlain.Out -notmatch '\[Proj[AB]\]')) $nPlain.Out
$nOne = Run $Exe @('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'md', '--db', $DbA)
Check 'N2 one index only: no divergence line (nothing to compare)' (($nOne.Out -match 'Does the library work') -and ($nOne.Out -notmatch 'Conditional code differs')) $nOne.Out
$nPl = Run $Exe (@('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'plain') + $All)
Check 'N3 --format plain carries no notes (plain never builds facts)' (($nPl.Out -match 'Foo') -and ($nPl.Out -notmatch 'Conditional code differs|\[Proj')) $nPl.Out
if ($OldExe -and (Test-Path $OldExe)) {
  $same = $true; $diff = ''
  foreach ($c in @(
      (@('hover', '--qname', 'SharedPlain.PlainWork', '--format', 'json') + $All),
      (@('hover', '--qname', 'SharedPlain.PlainWork', '--format', 'md') + $All),
      @('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'md', '--db', $DbA),
      (@('hover', '--qname', 'LibUnit.TLibThing.Foo', '--format', 'plain') + $All),
      (@('hover', '--qname', 'SharedUnit.TShared.Work', '--format', 'plain') + $All))) {
    $n = Run $Exe $c; $o = Run $OldExe $c
    if (($n.Out -ne $o.Out) -or ($n.Out -eq '')) { $same = $false; $diff += "`n$($c -join ' ')`n NEW: $($n.Out)`n OLD: $($o.Out)" }
  }
  Check 'N4 A/B: 5 no-divergence hovers byte-identical to the pre-COND-DOC engine (and not empty)' $same $diff
} else { Skip 'N4 A/B byte-identical' 'no -OldExe / DRAGLINT_COND_OLD_EXE' }

# ---- W: document never writes the copied vendor unit ----
$libSha = (Get-FileHash (Join-Path $Lib 'LibUnit.pas') -Algorithm SHA256).Hash
$shSha  = (Get-FileHash (Join-Path $Work 'shared\SharedUnit.pas') -Algorithm SHA256).Hash
$wA = Run $Exe @('document', '--project', (Join-Path $Work 'ProjA\ProjA.dproj'), '--db', $DbA, '--apply', '--no-backup', '--document-third-party')
Check 'W1 document --apply --document-third-party ProjA: lib\LibUnit.pas (a copy of a library unit) is byte-identical' `
  ((Get-FileHash (Join-Path $Lib 'LibUnit.pas') -Algorithm SHA256).Hash -eq $libSha) $wA.Out
$shText = [IO.File]::ReadAllText((Join-Path $Work 'shared\SharedUnit.pas'))
Check 'W2 positive control: the same run DID write the common unit (managed block with ProjA''s callers)' `
  (((Get-FileHash (Join-Path $Work 'shared\SharedUnit.pas') -Algorithm SHA256).Hash -ne $shSha) -and ($shText -match 'drag-lint:auto BEGIN') -and ($shText -match 'main block \(ProjA\.dpr\)')) $wA.Out

# ---- R: real-DB guard ----
$realAfter = @($realLibs | ForEach-Object { $_.Refresh(); "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })
Check 'R1 the real platform libraries are untouched (size + mtime)' (($realBefore -join ';') -eq ($realAfter -join ';'))

Write-Host ''
Write-Host "run_cond_doc: $script:nPass pass / $script:nFail fail"
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
}
finally {
  $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
  if ((-not $KeepWork) -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: work dir kept ($($_.Exception.Message))" } }
}
