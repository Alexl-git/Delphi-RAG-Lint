<#
  run_v165_ORMQ.ps1 -- lane ORMQ165 (ORM-redo tools T13 + T14).
  T13: `query regions` counts / lists the indexed symbols per {$REGION} id of a unit (DB-RAD regions), by declaration
       OR implementation line, locals and parameters left out; --region filters by id (a bare "DB-RAD 2" matches
       "DB-RAD 2 hash=..."), --list names the symbols.
  T14: `query find-callers --name X --receiver-type <mask>` keeps only the resolved call sites whose RECEIVER's static
       type matches the mask (call_edges.receiver_type_symbol_id; no extraction change).
  Positive controls: the unfiltered resolved callers are 3 (so a filter that drops nothing fails), and a mask matching
  no type gives 0 rows and exit 1.
  Builds a 1-unit fixture index in a temp dir and runs the engine given by -Exe (default: the worktree build).
  Exit 0 only when every check passes.
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$Exe = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
$work = Join-Path $env:TEMP "drag-lint-v165-ormq-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:fail = 0
function Check($ok, $what) { if ($ok) { Write-Host "  ok   $what" } else { Write-Host "  FAIL $what" -ForegroundColor Red; $script:fail++ } }
function Run([string[]]$CliArgs) {
  $out = & { $ErrorActionPreference = 'Continue'; & $Exe @CliArgs 2>$null | ForEach-Object { "$_" } }
  $script:code = $LASTEXITCODE
  return ($out | Out-String)
}
function Rows([string]$Text) {
  if (-not $Text.Trim()) { return ,@() }
  try { return ,@($Text | ConvertFrom-Json | ForEach-Object { $_ } | Where-Object { $null -ne $_ }) } catch { return ,@() }
}
try {
  if (-not (Test-Path -LiteralPath $Exe)) { Write-Host "V165 ORMQ: FAIL -- engine not found: $Exe" -ForegroundColor Red; exit 1 }
  $L = @('unit uOrmq;', '', 'interface', '', 'type',
    '  TGenFoo = class', '  public', '    procedure Assign(ASrc: TGenFoo);', '  end;',
    '  TGenBar = class(TGenFoo)', '  end;',
    '  THand = class', '  public', '    procedure Assign(ASrc: THand);', '  end;', '',
    'procedure UseAll;', '', 'implementation', '',
    "{`$REGION 'DB-RAD 1 hash=aa11'}", 'procedure TGenFoo.Assign(ASrc: TGenFoo);', 'begin', 'end;', '{$ENDREGION}', '',
    'procedure THand.Assign(ASrc: THand);', 'begin', "{`$REGION 'DB-RAD 3 hash=cc33'}", '{$ENDREGION}', 'end;', '',
    "{`$REGION 'DB-RAD 2 hash=bb22'}", 'procedure UseAll;', 'var', '  F, G: TGenFoo;', '  B: TGenBar;', '  H, K: THand;',
    'begin', '  F.Assign(G);', '  B.Assign(F);', '  H.Assign(K);', 'end;', '{$ENDREGION}', '', 'end.')
  $fx = Join-Path $work 'fx'; New-Item -ItemType Directory -Path $fx -Force | Out-Null
  $pas = Join-Path $fx 'uOrmq.pas'
  [IO.File]::WriteAllText($pas, (($L -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $db = Join-Path $work 'fx.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> (Join-Path $work 'index.log') | ForEach-Object { "$_" } }
  Check ($LASTEXITCODE -eq 0) 'fixture indexed'

  Write-Host 'T14 find-callers --receiver-type'
  $all = Run @('query', 'find-callers', '--name', 'Assign', '--resolved', '--db', $db, '--json')
  $allRows = (Rows $all)
  Check ($allRows.Count -eq 3) "control: 3 resolved Assign sites unfiltered (got $($allRows.Count))"
  $g = Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'TGen*', '--db', $db, '--json')
  Check ($script:code -eq 0) "TGen* exit 0 (got $script:code)"
  $gRows = (Rows $g)
  Check ($gRows.Count -eq 2) "TGen* keeps 2 sites (got $($gRows.Count))"
  Check ((@($gRows | ForEach-Object { $_.line }) -join ',') -eq '40,41') "TGen* sites are lines 40,41 (got $(@($gRows | ForEach-Object { $_.line }) -join ','))"
  Check ((@($gRows | ForEach-Object { $_.receiver_type }) -join ',') -eq 'TGenFoo,TGenBar') 'receiver_type is TGenFoo then TGenBar'
  Check (@($gRows | Where-Object { $_.caller_qname -eq 'uOrmq.UseAll' }).Count -eq 2) 'caller_qname is uOrmq.UseAll'
  Check (@($gRows | Where-Object { $_.target_qname -eq 'uOrmq.TGenFoo.Assign' }).Count -eq 2) 'TGenBar receiver still resolves to TGenFoo.Assign'
  $h = Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'thand', '--db', $db)
  Check ($h -match 'uOrmq\.pas:42:\d+\s+uOrmq\.UseAll\s+->\s+uOrmq\.THand\.Assign\s+receiver THand') "text row for THand (case-insensitive mask) at line 42"
  Check ($h -match '1 caller\(s\) with receiver type matching "thand"') 'text total line names the mask'
  Check ($h -match '2 other-type') 'text total counts the 2 other-type sites'
  $q = Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'uOrmq.TGenBar', '--db', $db, '--json')
  Check ((Rows $q).Count -eq 1) 'qualified mask uOrmq.TGenBar keeps 1 site'
  $n = Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'TNone*', '--db', $db, '--json')
  Check (($script:code -eq 1) -and ($n.Trim() -match '^\[\s*\]$')) "no match: [] and exit 1 (got exit $script:code)"

  Write-Host 'T14 MCP find_callers receiver_type'
  $in = Join-Path $work 'mcp.in'; $out = Join-Path $work 'mcp.out'; $err = Join-Path $work 'mcp.err'
  $req = @('{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"find_callers","arguments":{"name":"Assign","receiver_type":"TGen*"}}}')
  [IO.File]::WriteAllText($in, (($req -join "`n") + "`n"), [Text.Encoding]::ASCII)
  $proc = Start-Process $Exe -ArgumentList 'serve', '--db', "`"$db`"" -WorkingDirectory $work -RedirectStandardInput $in -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
  $null = $proc.Handle
  if (-not $proc.WaitForExit(60000)) { $proc.Kill(); Check $false 'MCP serve ended within 60 s' }
  $reply = @(Get-Content -LiteralPath $out | Where-Object { $_ -match '"id":\s*1\b' }) | Select-Object -First 1
  $txt = if ($reply) { (($reply | ConvertFrom-Json | ForEach-Object { $_ }).result.content | ForEach-Object { $_.text }) -join "`n" } else { '' }
  Check ($txt -match '2 caller\(s\) with receiver type matching "TGen\*"') "MCP find_callers receiver_type TGen* gives 2 sites (got: $($txt -replace "`r?`n", ' | '))"
  Write-Host 'T13 query regions'
  $rj = Run @('query', 'regions', '--file', $pas, '--db', $db, '--json')
  Check ($script:code -eq 0) "regions exit 0 (got $script:code)"
  $regs = (Rows $rj)
  Check ($regs.Count -eq 3) "3 regions (got $($regs.Count))"
  if ($regs.Count -eq 3) {
    Check (($regs[0].id -eq 'DB-RAD 1 hash=aa11') -and ($regs[0].key -eq 'DB-RAD 1') -and ($regs[0].start_line -eq 21) -and ($regs[0].end_line -eq 25)) 'region 1: id, key, span 21-25'
    Check ($regs[0].symbol_count -eq 1) "region 1 holds 1 symbol (TGenFoo.Assign impl; param left out) (got $($regs[0].symbol_count))"
    Check ($regs[2].symbol_count -eq 1) "region 2 (listed third, regions open in file order) holds 1 symbol (UseAll impl; locals left out) (got $($regs[2].symbol_count))"
    Check ($null -eq $regs[0].symbols) 'no symbols array without --list'
    Check (($regs[1].key -eq 'DB-RAD 3') -and ($regs[1].symbol_count -eq 0) -and ($regs[1].inside -eq 'uOrmq.THand.Assign')) 'region 3 (body fragment) holds 0 symbols, inside uOrmq.THand.Assign'
    Check ($null -eq $regs[0].inside) 'region 1 (whole routine) has no inside key'
  }
  $one = Run @('query', 'regions', '--file', 'uOrmq.pas', '--region', 'DB-RAD 2', '--list', '--db', $db, '--json')
  $o = (Rows $one)
  Check ($o.Count -eq 1) "--region 'DB-RAD 2' (bare file name) gives 1 region (got $($o.Count))"
  if ($o.Count -eq 1) {
    Check ((@($o[0].symbols | ForEach-Object { $_.qualified_name }) -join ',') -eq 'uOrmq.UseAll') '--list names uOrmq.UseAll'
    Check ((@($o[0].symbols | ForEach-Object { $_.where }) -join ',') -eq 'impl') 'UseAll is in the region by its implementation'
  }
  $t = Run @('query', 'regions', '--file', $pas, '--list', '--db', $db)
  Check ($t -match 'uOrmq\.pas:21-25\s+DB-RAD 1 hash=aa11\s+1 symbol\(s\)') 'text row for region 1'
  Check ($t -match '\s+method\s+uOrmq\.TGenFoo\.Assign\s+:22\s+\[impl\]') 'text --list row for TGenFoo.Assign'
  Check ($t -match '3 region\(s\), 2 symbol\(s\)') 'text total line'
  $none = Run @('query', 'regions', '--file', $pas, '--region', 'DB-RAD 9', '--db', $db, '--json')
  Check (($script:code -eq 1) -and ($none.Trim() -match '^\[\s*\]$')) "control: unknown region id gives [] and exit 1 (got exit $script:code)"

  Write-Host 'T14 library-bound sites (refs.external_target, no call_edges row)'
  $lib = Join-Path $work 'lib'; $app = Join-Path $work 'app'; New-Item -ItemType Directory -Path $lib,$app -Force | Out-Null
  [IO.File]::WriteAllText((Join-Path $lib 'uOrmqLib.pas'), ((@('unit uOrmqLib;', 'interface', 'type', '  TLibList = class', '  public',
    '    procedure Assign(ASrc: TLibList);', '  end;', 'implementation', 'procedure TLibList.Assign(ASrc: TLibList);', 'begin', 'end;', 'end.') -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  [IO.File]::WriteAllText((Join-Path $app 'uOrmqApp.pas'), ((@('unit uOrmqApp;', 'interface', 'procedure Go;', 'implementation', 'uses uOrmqLib;',
    'procedure Go;', 'var', '  L, M: TLibList;', 'begin', '  L.Assign(M);', 'end;', 'end.') -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $libDb = Join-Path $work 'lib.sqlite'; $appDb = Join-Path $work 'app.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $lib --db $libDb *> $null }
  & { $ErrorActionPreference = 'Continue'; & $Exe index $app --db $appDb --library-db $libDb *> $null }
  Check ($LASTEXITCODE -eq 0) 'app indexed with --library-db'
  $x = Rows (Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'TLibList', '--db', $appDb, '--json'))
  Check ($x.Count -eq 1) "library-bound L.Assign kept once (got $($x.Count))"
  if ($x.Count -eq 1) {
    Check (($x[0].target_qname -eq 'uOrmqLib.TLibList.Assign') -and ($x[0].confidence -eq 'external') -and ($x[0].line -eq 10) -and ($x[0].caller_qname -eq 'uOrmqApp.Go')) 'library row: target uOrmqLib.TLibList.Assign, confidence external, line 10, caller uOrmqApp.Go'
  }
  $xo = Run @('query', 'find-callers', '--name', 'Assign', '--receiver-type', 'TOther', '--db', $appDb)
  Check ($xo -match '1 other-type') 'control: the library site counts as other-type for a different mask'
  if ($script:fail -gt 0) { Write-Host "V165 ORMQ: FAIL ($script:fail)" -ForegroundColor Red; exit 1 }
  Write-Host 'V165 ORMQ: PASS' -ForegroundColor Green; exit 0
} finally {
  if (Test-Path -LiteralPath $work) { [IO.Directory]::Delete($work, $true) }
}