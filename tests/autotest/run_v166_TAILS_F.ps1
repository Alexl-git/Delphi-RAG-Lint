<#
  run_v166_TAILS_F.ps1 -- lane TAILS166-F: `query regions` survives a file another process holds open (N13).
  Builds a 1-unit fixture index, checks `query regions` gives 1 region (positive control), then locks the unit
  with FileShare.None: the run must not crash on the locked file and must name it on stderr.
  Run: pwsh -File tests\autotest\run_v166_TAILS_F.ps1 [-Exe <drag-lint.exe>]
#>
[CmdletBinding()]
param([string]$Repo = '', [string]$Exe = '')
if (-not $Repo) { $Repo = (Resolve-Path "$PSScriptRoot\..\..").Path }
if (-not $Exe) { $Exe = Join-Path $Repo 'src\cli\Win64\Debug\drag-lint.exe' }
$ErrorActionPreference = 'Stop'
$work = Join-Path $env:TEMP "drag-lint-v166-tails-f-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$script:fail = 0
function Check($ok, $what) { if ($ok) { Write-Host "  ok   $what" } else { Write-Host "  FAIL $what" -ForegroundColor Red; $script:fail++ } }
$lock = $null
try {
  $L = @('unit uLock;', '', 'interface', '', 'procedure P;', '', 'implementation', '',
    "{`$REGION 'DB-RAD 1'}", 'procedure P;', 'begin', 'end;', '{$ENDREGION}', '', 'end.')
  $fx = Join-Path $work 'fx'; New-Item -ItemType Directory -Path $fx -Force | Out-Null
  $pas = Join-Path $fx 'uLock.pas'
  [IO.File]::WriteAllText($pas, (($L -join "`r`n") + "`r`n"), [Text.Encoding]::ASCII)
  $db = Join-Path $work 'fx.sqlite'
  & { $ErrorActionPreference = 'Continue'; & $Exe index $fx --db $db *> (Join-Path $work 'index.log') | ForEach-Object { "$_" } }
  Check ($LASTEXITCODE -eq 0) 'fixture indexed'
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe query regions --file uLock.pas --db $db --json 2>&1 | ForEach-Object { "$_" } } | Out-String
  Check (($LASTEXITCODE -eq 0) -and ($o -match 'DB-RAD 1')) "N13 control: 1 region while the file is free (exit $LASTEXITCODE)"
  $lock = [IO.File]::Open($pas, 'Open', 'Read', 'None')
  $o = & { $ErrorActionPreference = 'Continue'; & $Exe query regions --file uLock.pas --db $db --json 2>&1 | ForEach-Object { "$_" } } | Out-String
  $code = $LASTEXITCODE
  Check (($code -eq 0) -or ($code -eq 1)) "N13 locked file: exit 0 or 1, not a crash (got $code)"
  Check (($o -match 'uLock\.pas') -and ($o -match 'WARNING')) "N13 locked file: a warning names the file (got: $($o -replace "`r?`n", ' | '))"

  # N12: MCP find_callers receiver_type answers from EVERY served database, not only the first.
  function UnitText([string]$name) {
    $U = @("unit $name;", '', 'interface', '', 'type', '  TGenFoo = class', '  public', '    procedure Assign(ASrc: TGenFoo);', '  end;', '',
      'procedure UseAll;', '', 'implementation', '', 'procedure TGenFoo.Assign(ASrc: TGenFoo);', 'begin', 'end;', '',
      'procedure UseAll;', 'var', '  F, G: TGenFoo;', 'begin', '  F.Assign(G);', 'end;', '', 'end.')
    return (($U -join "`r`n") + "`r`n")
  }
  $dbs = @()
  foreach ($n in 'uMcpOne', 'uMcpTwo') {
    $d = Join-Path $work $n; New-Item -ItemType Directory -Path $d -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $d "$n.pas"), (UnitText $n), [Text.Encoding]::ASCII)
    $q = Join-Path $work "$n.sqlite"
    & { $ErrorActionPreference = 'Continue'; & $Exe index $d --db $q *> (Join-Path $work "$n.index.log") | ForEach-Object { "$_" } }
    Check ($LASTEXITCODE -eq 0) "N12 fixture $n indexed"
    $dbs += $q
  }
  $in = Join-Path $work 'mcp.in'; $out = Join-Path $work 'mcp.out'; $err = Join-Path $work 'mcp.err'
  $req = @('{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"find_callers","arguments":{"name":"Assign","receiver_type":"TGen*"}}}')
  [IO.File]::WriteAllText($in, (($req -join "`n") + "`n"), [Text.Encoding]::ASCII)
  $proc = Start-Process $Exe -ArgumentList 'serve', '--db', "`"$($dbs[0])`"", '--db', "`"$($dbs[1])`"" -WorkingDirectory $work -RedirectStandardInput $in -RedirectStandardOutput $out -RedirectStandardError $err -NoNewWindow -PassThru
  $null = $proc.Handle
  if (-not $proc.WaitForExit(60000)) { $proc.Kill(); Check $false 'MCP serve ended within 60 s' }
  $reply = @(Get-Content -LiteralPath $out | Where-Object { $_ -match '"id":\s*1\b' }) | Select-Object -First 1
  $txt = if ($reply) { (($reply | ConvertFrom-Json | ForEach-Object { $_ }).result.content | ForEach-Object { $_.text }) -join "`n" } else { '' }
  Check ((Get-Content -LiteralPath $err -Raw) -match 'serving 2 database') 'N12 control: the server serves both databases'
  Check ($txt -match '2 caller\(s\) with receiver type matching "TGen\*"') "N12 receiver_type finds the site of EACH database (2 callers, one per database; got: $($txt -replace "`r?`n", ' | '))"}
catch { Check $false "no exception: $($_.Exception.Message)" }
finally {
  if ($lock) { $lock.Dispose() }
  try { [IO.Directory]::Delete($work, $true) } catch { }
}
Write-Host ("v166 TAILS-F: fail={0}" -f $script:fail)
if ($script:fail -gt 0) { exit 1 } else { exit 0 }
