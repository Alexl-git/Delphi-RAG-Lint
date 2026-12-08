<#
  run_cond_read.ps1 -- 1.67 COND-READ (SPEC-COND-INDEX section 3): the shadow rule of the MERGING
  readers. `index --project` may hold a library unit as a conditional COPY (project_copies, lane
  COND-SEL): same absolute path as the library index, parsed with the project's defines. A reader
  that merges every database it reads must answer a copied unit ONCE, from the project copy -- the
  library row of that file is dropped -- and keep the library's answers for every other file.

  Fixture tests\fixtures\cond_read: lib\LibUnit.pas ({$IFDEF PROJ_X} XOnly; LibRun calls Foo in
  BOTH builds), lib\LibUser.pas (only uses LibUnit), ProjA (PROJ_X -> LibUnit is copied),
  ProjB (no define -> no copy). lib\ is a LIBRARY root through a registry fixture; the private
  library index is named library-Win32.sqlite so `place` says library.

  I* = the instrument.  R* = ProjA + library (the contract; RED before COND-READ).
  B* = ProjB + library (no copy: the library answers).  C* = control: the same ProjA index with its
  project_copies row deleted answers twice again (proves the filter keys on the row, not luck).
  P* = positive control: setting off -> no copy, the library answers.
  A* = A/B with -OldExe (or env DRAGLINT_COND_OLD_EXE = the pre-COND-READ engine): on indexes with
  NO copy the two engines print byte-identical answers. Without it A* print [SKIP].
#>
[CmdletBinding()]
param(
  [string]$Exe     = '',
  [string]$OldExe  = $env:DRAGLINT_COND_OLD_EXE,
  [string]$WorkDir = "$env:TEMP\draglint_cond_read_$PID",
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
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Exe = (Resolve-Path $Exe).Path
. (Join-Path $PSScriptRoot 'lib\EngineCompanions.ps1')
Assert-EngineCompanions -Exe $Exe
if (Test-Path $WorkDir) { [IO.Directory]::Delete($WorkDir, $true) }
$Work = Join-Path $WorkDir 'fx'
New-Item -ItemType Directory $Work -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot '..\fixtures\cond_read\*') $Work -Recurse
$Lib = Join-Path $Work 'lib'

# The REAL platform libraries must not move (real-DB guard).
$realLibs = @(Get-ChildItem 'C:\Projects\.drag-lint' -Filter 'library-*.sqlite' -ErrorAction SilentlyContinue)
$realBefore = @($realLibs | ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })

$regFix = Join-Path $WorkDir 'bds-registry.json'
$libPath = @{ 'Search Path' = $Lib; 'Browsing Path' = '' }
[IO.File]::WriteAllText($regFix, (@{ '37.0' = @{ RootDir = 'C:\NoStudio'; Library = @{ Win32 = $libPath; Win64 = $libPath }; 'Environment Variables' = @{} } } | ConvertTo-Json -Depth 6))
$env:DRAGLINT_TEST_BDS_REGISTRY = $regFix
$Manifest = Join-Path $Work '.drag-lint.json'
function SetCopies([string]$Value) {
  [IO.File]::WriteAllText($Manifest, ('{ "settings": { "conditionalCopies": "' + $Value + '" } }'), [Text.Encoding]::ASCII)
}

function Run([string]$E, [string[]]$A) {
  Push-Location $Work
  try { $out = (& { $ErrorActionPreference = 'Continue'; & $E @A 2>$null | ForEach-Object { "$_" } }) -join "`n" }
  finally { Pop-Location }
  [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Json([string]$Text) { try { , @($Text | ConvertFrom-Json | ForEach-Object { $_ }) } catch { , @() } }
function Count([string]$Text, [string]$Pattern) { ([regex]::Matches($Text, $Pattern)).Count }

# ---- I: private library + the two projects ----
$LibDb = Join-Path $WorkDir 'library-Win32.sqlite'
$rL = Run $Exe @('index', $Lib, '--db', $LibDb)
Check 'I1 private library index over lib\ built' ($rL.Code -eq 0) $rL.Out
SetCopies 'auto'
$DbA = Join-Path $WorkDir 'projA.sqlite'
$DbB = Join-Path $WorkDir 'projB.sqlite'
$rA = Run $Exe @('index', '--project', (Join-Path $Work 'ProjA.dproj'), '--db', $DbA, '--library-db', $LibDb)
$rB = Run $Exe @('index', '--project', (Join-Path $Work 'ProjB.dproj'), '--db', $DbB, '--library-db', $LibDb)
Check 'I2 ProjA holds LibUnit as a copy (copies=1), ProjB none (copies=0)' `
  (($rA.Out -match '(?m)copies=1\s*$') -and ($rB.Out -match '(?m)copies=0\s*$')) "$($rA.Out)`n$($rB.Out)"

$ProjAdpr = Join-Path $Work 'ProjA.dpr'
$LibUnitPas = Join-Path $Lib 'LibUnit.pas'

# ---- the reader battery, one set of answers per database list ----
function QueryRows([string[]]$Dbs, [string]$Name) {
  $a = @('query', '--name', $Name, '--exact', '--json'); foreach ($d in $Dbs) { $a += @('--db', $d) }
  Json (Run $Exe $a).Out
}
function FindCallersPlain([string[]]$Dbs) {
  $a = @('query', 'find-callers', '--name', 'Foo'); foreach ($d in $Dbs) { $a += @('--db', $d) }
  (Run $Exe $a).Out
}
function FindCallersResolved([string[]]$Dbs) {
  $a = @('query', 'find-callers', '--name', 'Foo', '--resolved', '--json'); foreach ($d in $Dbs) { $a += @('--db', $d) }
  Json (Run $Exe $a).Out
}
function UsagesJson([string[]]$Dbs) {
  $a = @('usages', '--name', 'Foo', '--scope', 'everywhere', '--json'); foreach ($d in $Dbs) { $a += @('--db', $d) }
  $t = (Run $Exe $a).Out
  try { $t | ConvertFrom-Json | ForEach-Object { $_ } } catch { $null }
}

# MCP: one serve session, find_symbol by name.
function Mcp([string[]]$Dbs, [string]$Tag, [string]$Name) {
  $in  = Join-Path $WorkDir "$Tag.in.jsonl"; $out = Join-Path $WorkDir "$Tag.out.jsonl"; $err = Join-Path $WorkDir "$Tag.err.txt"
  $req = @('{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
           (@{ jsonrpc = '2.0'; id = 1; method = 'tools/call'; params = @{ name = 'find_symbol'; arguments = @{ name = $Name } } } | ConvertTo-Json -Compress -Depth 6))
  [IO.File]::WriteAllText($in, (($req -join "`n") + "`n"), [Text.Encoding]::ASCII)
  $argv = @('serve'); foreach ($d in $Dbs) { $argv += @('--db', "`"$d`"") }
  $p = Start-Process $Exe -ArgumentList $argv -WorkingDirectory $Work -RedirectStandardInput $in -RedirectStandardOutput $out `
         -RedirectStandardError $err -NoNewWindow -PassThru; $null = $p.Handle
  if (-not $p.WaitForExit(60000)) { $p.Kill() }
  foreach ($line in (Get-Content $out -ErrorAction SilentlyContinue)) {
    try { $j = $line | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($j.id -eq 1 -and $j.result) { return [string]$j.result.content[0].text }
  }
  ''
}

# LSP: one session; definition on `T.Foo` in ProjA.dpr (line 16, col 7) and workspace/symbol TLibThing.
function Frame($obj) {
  $j = $obj | ConvertTo-Json -Compress -Depth 12
  "Content-Length: $([Text.Encoding]::UTF8.GetByteCount($j))`r`n`r`n$j"
}
function Lsp([string[]]$Dbs, [string]$Tag, [string]$File, [int]$Line0, [int]$Col0) {
  $uri = 'file:///' + ($File -replace '\\', '/')
  $m  = Frame @{ jsonrpc = '2.0'; id = 1; method = 'initialize'; params = @{ processId = $null; rootUri = $null; capabilities = @{} } }
  $m += Frame @{ jsonrpc = '2.0'; method = 'initialized'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; method = 'textDocument/didOpen'; params = @{ textDocument = @{ uri = $uri; languageId = 'pascal'; version = 1; text = [IO.File]::ReadAllText($File) } } }
  $m += Frame @{ jsonrpc = '2.0'; id = 2; method = 'textDocument/definition'; params = @{ textDocument = @{ uri = $uri }; position = @{ line = $Line0; character = $Col0 } } }
  $m += Frame @{ jsonrpc = '2.0'; id = 3; method = 'workspace/symbol'; params = @{ query = 'TLibThing' } }
  $m += Frame @{ jsonrpc = '2.0'; id = 4; method = 'shutdown'; params = @{} }
  $m += Frame @{ jsonrpc = '2.0'; method = 'exit'; params = @{} }
  $inF = Join-Path $WorkDir "$Tag-in.txt"; $outF = Join-Path $WorkDir "$Tag-out.txt"; $errF = Join-Path $WorkDir "$Tag-err.txt"
  [IO.File]::WriteAllText($inF, $m, [Text.Encoding]::ASCII)
  $argv = @('lsp'); foreach ($d in $Dbs) { $argv += @('--db', "`"$d`"") }
  $p = Start-Process $Exe -ArgumentList $argv -WorkingDirectory $Work -RedirectStandardInput $inF -RedirectStandardOutput $outF `
         -RedirectStandardError $errF -NoNewWindow -PassThru; $null = $p.Handle
  if (-not $p.WaitForExit(60000)) { $p.Kill() }
  $raw = [IO.File]::ReadAllText($outF)
  $res = @{ Def = $null; Ws = $null }
  foreach ($x in [regex]::Matches($raw, '\{"jsonrpc".*?(?=Content-Length:|$)', 'Singleline')) {
    try { $o = $x.Value.Trim() | ConvertFrom-Json | ForEach-Object { $_ } } catch { continue }
    if ($o.id -eq 2) { $res.Def = @($o.result) }
    if ($o.id -eq 3) { $res.Ws  = @($o.result | Where-Object { $_.name -eq 'TLibThing' }) }
  }
  $res
}

$AL = @($DbA, $LibDb)
$BL = @($DbB, $LibDb)
# The LSP answers a file from its context set: the project index + the library of the ACTIVE platform (an explicit
# --db library-<platform>, else the machine's central defaults). Both platform names point at the private library, so the
# session never reaches a real library whatever platform this machine makes active.
$LibDb64 = Join-Path $WorkDir 'library-Win64.sqlite'
Copy-Item $LibDb $LibDb64
$ALx = @($DbA, $LibDb, $LibDb64)
$BLx = @($DbB, $LibDb, $LibDb64)

# ---- R: ProjA + library ----
$q = QueryRows $AL 'TLibThing'
Check 'R1 query --name TLibThing (ProjA + library): ONE row, place project' `
  (($q.Count -eq 1) -and ($q[0].place -eq 'project')) "rows=$($q.Count) places=$(($q | ForEach-Object { $_.place }) -join ',')"
$q = QueryRows $AL 'XOnly'
Check 'R2 query --name XOnly: the PROJ_X-only member is answered (from the copy)' (($q.Count -eq 1) -and ($q[0].place -eq 'project')) "rows=$($q.Count)"
$q = QueryRows $AL 'Foo'
Check 'R3 query --name Foo: one declaration, not one per database' (($q.Count -eq 1) -and ($q[0].place -eq 'project')) "rows=$($q.Count)"
$fc = FindCallersPlain $AL
Check 'R4 find-callers Foo (plain): the call inside the copied unit once; the library-only caller (LibUser) kept; 4 in all' `
  (((Count $fc 'LibUnit\.pas:39:7') -eq 1) -and ((Count $fc 'LibUser\.pas:20:7') -eq 1) -and ($fc -match '(?m)^4 caller\(s\)')) $fc
$fr = FindCallersResolved $AL
$frRun = @($fr | Where-Object { $_.caller_qname -eq 'LibUnit.LibRun' })
$frUse = @($fr | Where-Object { $_.caller_qname -eq 'LibUser.UseThing' })
Check 'R5 find-callers Foo --resolved: 4 rows, LibRun once, LibUser.UseThing kept' `
  (($fr.Count -eq 4) -and ($frRun.Count -eq 1) -and ($frUse.Count -eq 1)) "rows=$($fr.Count) librun=$($frRun.Count) usething=$($frUse.Count)"
$u = UsagesJson $AL
Check 'R6 usages Foo --scope everywhere: one declaration, 4 call sites' `
  (($null -ne $u) -and (@($u.declarations).Count -eq 1) -and (@($u.calls).Count -eq 4)) "decls=$(@($u.declarations).Count) calls=$(@($u.calls).Count)"
$h = Run $Exe @('hover', '--qname', 'LibUnit.TLibThing.XOnly', '--db', $DbA, '--db', $LibDb, '--format', 'json')
Check 'R7 hover LibUnit.TLibThing.XOnly (first-hit): answered from the project copy' (($h.Code -eq 0) -and ($h.Out -match '"qname":"LibUnit\.TLibThing\.XOnly"')) $h.Out
$ta = Run $Exe @('typeat', "${ProjAdpr}:18:7", '--db', $DbA, '--db', $LibDb, '--format', 'json')
Check 'R8 typeat ProjA.dpr:18:7 (first-hit) resolves the copy-only XOnly' ($ta.Out -match '"resolved":"LibUnit\.TLibThing\.XOnly"') $ta.Out
$cx = Run $Exe @('context', '--task', 'modify LibUnit.TLibThing', '--db', $DbA, '--library-db', $LibDb, '--format', 'json')
Check 'R9 context modify LibUnit.TLibThing: the class surface is the project build (XOnly)' (($cx.Code -eq 0) -and ($cx.Out -match 'XOnly')) ($cx.Out.Substring(0, [Math]::Min(400, $cx.Out.Length)))
$ol = Run $Exe @('outline', '--file', $LibUnitPas, '--db', $DbA, '--db', $LibDb)
Check 'R13 outline --file LibUnit.pas (first-hit, membership order): the project build (XOnly listed)' (($ol.Code -eq 0) -and ($ol.Out -match 'XOnly')) $ol.Out
$mc = Mcp $AL 'mcpA' 'TLibThing'
Check 'R10 MCP find_symbol TLibThing: one row' ((Count $mc 'LibUnit\.TLibThing(?![.\w])') -eq 1) $mc
$ls = Lsp $ALx 'lspA' $ProjAdpr 15 6
Check 'R11 LSP definition on T.Foo: one location (the copy), not one per database' `
  ((@($ls.Def).Count -eq 1) -and ([string]$ls.Def[0].uri -match 'LibUnit\.pas$')) "def=$(@($ls.Def).Count)"
Check 'R12 LSP workspace/symbol TLibThing: one entry (both library names shadowed)' (@($ls.Ws).Count -eq 1) "ws=$(@($ls.Ws).Count)"

# ---- B: ProjB + library (no copy: the library answers, once) ----
$q = QueryRows $BL 'TLibThing'
Check 'B1 ProjB: query --name TLibThing = one row, place library' (($q.Count -eq 1) -and ($q[0].place -eq 'library')) "rows=$($q.Count)"
$q = QueryRows $BL 'XOnly'
Check 'B2 ProjB: XOnly does not exist in the library build' ($q.Count -eq 0) "rows=$($q.Count)"
$fcB = FindCallersPlain $BL
Check 'B3 ProjB: find-callers Foo keeps the library call sites (LibRun, UseThing) and the project one: 3' `
  (((Count $fcB 'LibUnit\.pas:39:7') -eq 1) -and ((Count $fcB 'LibUser\.pas:20:7') -eq 1) -and ($fcB -match '(?m)^3 caller\(s\)')) $fcB
$mcB = Mcp $BL 'mcpB' 'TLibThing'
Check 'B4 ProjB: MCP find_symbol TLibThing = one row' ((Count $mcB 'LibUnit\.TLibThing(?![.\w])') -eq 1) $mcB
$lsB = Lsp $BLx 'lspB' (Join-Path $Work 'ProjB.dpr') 15 6
Check 'B5 ProjB: LSP definition on T.Foo = one location, in the library unit' ((@($lsB.Def).Count -eq 1) -and ([string]$lsB.Def[0].uri -match 'LibUnit\.pas$')) "def=$(@($lsB.Def).Count)"

# ---- C: control -- the same ProjA index without its project_copies row ----
if (-not ('CondReadSqlite' -as [type])) {
  Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class CondReadSqlite {
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int OpenV2(byte[] f, out IntPtr db, int flags, IntPtr vfs);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int ExecFn(IntPtr db, byte[] sql, IntPtr cb, IntPtr arg, out IntPtr err);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int CloseFn(IntPtr db);
  static byte[] Z(string s) { return Encoding.UTF8.GetBytes(s + "\0"); }
  public static int Exec(string dll, string file, string sql) {
    IntPtr lib = NativeLibrary.Load(dll);
    var open  = Marshal.GetDelegateForFunctionPointer<OpenV2>(NativeLibrary.GetExport(lib, "sqlite3_open_v2"));
    var exec  = Marshal.GetDelegateForFunctionPointer<ExecFn>(NativeLibrary.GetExport(lib, "sqlite3_exec"));
    var close = Marshal.GetDelegateForFunctionPointer<CloseFn>(NativeLibrary.GetExport(lib, "sqlite3_close"));
    IntPtr db; IntPtr err;
    int rc = open(Z(file), out db, 2 /* SQLITE_OPEN_READWRITE */, IntPtr.Zero);
    if (rc != 0) return rc;
    try { return exec(db, Z(sql), IntPtr.Zero, IntPtr.Zero, out err); }
    finally { close(db); }
  }
}
"@
}
$DbAc = Join-Path $WorkDir 'projA-norow.sqlite'
Copy-Item $DbA $DbAc
$rc = [CondReadSqlite]::Exec((Join-Path (Split-Path $Exe) 'sqlite3.dll'), $DbAc, 'DELETE FROM project_copies')
$ACL = @($DbAc, $LibDb)
$q = QueryRows $ACL 'TLibThing'
Check 'C1 control (row deleted): query --name TLibThing answers twice again (project + library)' (($rc -eq 0) -and ($q.Count -eq 2)) "rc=$rc rows=$($q.Count)"
$fcC = FindCallersPlain $ACL
Check 'C2 control: find-callers Foo lists the LibRun site twice again (5)' (((Count $fcC 'LibUnit\.pas:39:7') -eq 2) -and ($fcC -match '(?m)^5 caller\(s\)')) $fcC
$mcC = Mcp $ACL 'mcpC' 'TLibThing'
Check 'C3 control: MCP find_symbol TLibThing = 2 rows' ((Count $mcC 'LibUnit\.TLibThing(?![.\w])') -eq 2) $mcC
$lsC = Lsp @($DbAc, $LibDb, $LibDb64) 'lspC' $ProjAdpr 15 6
Check 'C4 control: LSP definition = 2 locations' (@($lsC.Def).Count -eq 2) "def=$(@($lsC.Def).Count)"

# ---- P: setting off -> no copy, the library answers ----
SetCopies 'off'
$DbAo = Join-Path $WorkDir 'projA-off.sqlite'
$rAo = Run $Exe @('index', '--project', (Join-Path $Work 'ProjA.dproj'), '--db', $DbAo, '--library-db', $LibDb)
$q = QueryRows @($DbAo, $LibDb) 'TLibThing'
Check 'P1 conditionalCopies off: no copy (copies=off), query --name TLibThing = the library row' `
  (($rAo.Out -match '(?m)copies=off\s*$') -and ($q.Count -eq 1) -and ($q[0].place -eq 'library')) "rows=$($q.Count)`n$($rAo.Out)"
$q = QueryRows @($DbAo, $LibDb) 'XOnly'
Check 'P2 conditionalCopies off: XOnly is not found (the library build answers)' ($q.Count -eq 0) "rows=$($q.Count)"

# ---- A: A/B against the pre-COND-READ engine on indexes with NO copy ----
if ($OldExe -and (Test-Path $OldExe)) {
  $verbs = @(
    @('query', '--name', 'TLibThing', '--json'), @('query', '--name', 'Foo', '--json'), @('query', 'find-callers', '--name', 'Foo'),
    @('query', 'find-callers', '--name', 'Foo', '--resolved', '--json'), @('usages', '--name', 'Foo', '--scope', 'everywhere', '--json'),
    @('query', '--name-like', 'Lib', '--json'), @('query', '--all', '--kind', 'class', '--json'), @('resolve-uses', '--name', 'TLibThing'))
  foreach ($set in @(@{ Tag = 'ProjB'; Dbs = $BL }, @{ Tag = 'ProjA-off'; Dbs = @($DbAo, $LibDb) }, @{ Tag = 'ProjA-norow'; Dbs = $ACL })) {
    $diff = @()
    foreach ($v in $verbs) {
      $a = $v; foreach ($d in $set.Dbs) { $a += @('--db', $d) }
      $new = Run $Exe $a; $old = Run $OldExe $a
      if (($new.Out -ne $old.Out) -or ($new.Code -ne $old.Code)) { $diff += ($v -join ' ') }
      elseif ($new.Out.Trim().Length -lt 20) { $diff += ('EMPTY ' + ($v -join ' ')) } # an empty answer on both sides proves nothing
    }
    Check "A1 $($set.Tag): $($verbs.Count) reader answers byte-identical to the pre-COND-READ engine" ($diff.Count -eq 0) ($diff -join ' | ')
  }
} else { Write-Host '[SKIP] A1 (no -OldExe)' -ForegroundColor Yellow }

# ---- real-DB guard ----
$realAfter = @($realLibs | ForEach-Object { $_.Refresh(); "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" })
Check 'I3 real platform libraries untouched (size + mtime)' (($realBefore -join ';') -eq ($realAfter -join ';'))

Write-Host ''
Write-Host "run_cond_read: $($script:nPass) passed, $($script:nFail) failed"
if ($script:nFail -gt 0) { exit 1 } else { exit 0 }
}
finally {
  $env:DRAGLINT_TEST_BDS_REGISTRY = $savedReg
  if (-not $KeepWork -and (Test-Path $WorkDir)) { try { [IO.Directory]::Delete($WorkDir, $true) } catch { Write-Host "note: could not delete $WorkDir" } }
}
