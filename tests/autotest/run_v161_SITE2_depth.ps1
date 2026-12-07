# v161 SITE2 (G-77 S4): `drag-lint site` depth -- per-symbol callers, impact, DFM wiring, tables touched, the
# collaboration (has-a) chart and incremental regeneration. The two acceptance checks of the G77 plan S4:
#   B1 facts on a sample page equal `query find-callers --resolved` / `impact` output (and `wiring` for the DFM rows);
#   B2 an incremental run after one edited unit rewrites only that unit's pages and their direct neighbours (count
#      asserted), and its tree is byte-identical to a fresh full run (POSITIVE CONTROL: an unchanged re-run rewrites 0).
# Fixture: tests\fixtures\site2 (SiteCore is called by SiteUse and by the SiteForm button handler; SiteFar is unrelated).
# Runs under Windows PowerShell 5.1 and pwsh 7.
param([string] $Exe = '',
      [string] $Dot = '')
if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe" }
$ErrorActionPreference = 'Stop'
$script:Failed = $false
function Check([string]$Name, [bool]$Ok, [string]$Detail='') {
  Write-Host ("  [{0}] {1} {2}" -f $(if ($Ok) {'PASS'} else {'FAIL'}), $Name, $Detail) -ForegroundColor $(if ($Ok) {'Green'} else {'Red'})
  if (-not $Ok) { $script:Failed = $true }
}
if (-not (Test-Path $Exe)) { Write-Host "FATAL: exe not found: $Exe" -ForegroundColor Red; exit 2 }
$Dot = if ($Dot) { $Dot } else { [string](& "$PSScriptRoot\lib\DotExe.ps1") }
if (-not $Dot -or -not (Test-Path -LiteralPath $Dot)) { Write-Host "[SKIP] Graphviz dot.exe not found (set DRAGLINT_DOT or install Graphviz; tried: $Dot) -- runner skipped" -ForegroundColor Yellow; exit 0 }
$Exe = (Resolve-Path $Exe).Path
$work = Join-Path $env:TEMP ('draglint_site2_' + [guid]::NewGuid().ToString('N'))

function Run([string[]]$ArgList) {
  $psi = New-Object Diagnostics.ProcessStartInfo $Exe
  $psi.Arguments = ($ArgList | ForEach-Object { if ($_ -match '[\s"]') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  $psi.EnvironmentVariables['DRAGLINT_DOT'] = $Dot
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync(); $p.WaitForExit()
  return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}

function TreeHashes([string]$Root) {
  $rootFull = (Resolve-Path $Root).Path.TrimEnd('\')
  return @(Get-ChildItem $Root -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
    $_.FullName.Substring($rootFull.Length) + '|' + (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash })
}
function SameTree([string]$A, [string]$B) { return ((TreeHashes $A) -join "`n") -eq ((TreeHashes $B) -join "`n") }

# page url (units/X.html) -> "<sha256>|<last write ticks>"
function PageStamps([string]$Root) {
  $m = @{}
  foreach ($d in 'units', 'types') {
    foreach ($f in @(Get-ChildItem (Join-Path $Root $d) -Filter *.html -File -ErrorAction SilentlyContinue)) {
      $m["$d/$($f.Name)"] = (Get-FileHash -Algorithm SHA256 -LiteralPath $f.FullName).Hash + '|' + $f.LastWriteTimeUtc.Ticks
    }
  }
  return $m
}

function MemberBlock([string]$Html, [string]$Anchor) {
  return [regex]::Match($Html, '(?s)<section class="member" id="' + [regex]::Escape($Anchor) + '">.*?</section>').Value
}
function PageCallers([string]$Block) {
  return @([regex]::Matches($Block, '<li class="caller" data-caller="([^"]*)" data-line="(\d+)"') |
    ForEach-Object { $_.Groups[1].Value + '@' + $_.Groups[2].Value } | Sort-Object)
}
function PageImpact([string]$Block) {
  return @([regex]::Matches($Block, 'data-depth="(\d+)" data-callers="(\d+)" data-units="(\d+)"') |
    ForEach-Object { $_.Groups[1].Value + ':' + $_.Groups[2].Value + ':' + $_.Groups[3].Value })
}
function VerbCallers([string]$Db, [string]$Name, [string]$Target) {
  $r = Run @('query', 'find-callers', '--resolved', '--name', $Name, '--db', $Db, '--json')
  $rows = @($r.Out | ConvertFrom-Json | ForEach-Object { $_ })
  return @($rows | Where-Object { $_.target_qname -eq $Target -and $_.confidence -ne 'callback' } |
    ForEach-Object { $_.caller_qname + '@' + $_.line } | Sort-Object)
}
function VerbImpact([string]$Db, [string]$QName) {
  $r = Run @('impact', '--qname', $QName, '--db', $Db, '--format', 'json')
  $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ }
  return @($j.levels | ForEach-Object { "$($_.depth):$($_.callers):$($_.units)" })
}
$SummaryRx = 'site: (\d+) page\(s\) written, (\d+) unchanged, (\d+) removed; (\d+) chart\(s\) laid out, (\d+) reused'

try {
  New-Item -ItemType Directory $work | Out-Null
  Copy-Item "$PSScriptRoot\..\fixtures\site2\*" $work -Recurse
  $db = "$work\site2.sqlite"
  $r = Run @('index', '--project', "$work\SiteFix2.dproj", '--db', $db)
  Check 'fixture indexed' ((Test-Path $db) -and $r.Exit -eq 0) "exit=$($r.Exit)"

  $out1 = "$work\site1"
  $r = Run @('site', '--db', $db, '--output', $out1)
  Check 'site exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) err=$($r.Err.Trim())"
  $m = [regex]::Match($r.Out, $SummaryRx)
  Check 'first run: 9 pages written, 0 unchanged, 13 charts laid out (unit 1 chart, type 2)' ($m.Success -and
    $m.Groups[1].Value -eq '9' -and $m.Groups[2].Value -eq '0' -and $m.Groups[4].Value -eq '13' -and
    $m.Groups[5].Value -eq '0') $r.Out.Trim()

  # ---- B1: callers + impact equal the verbs ----
  $store = [IO.File]::ReadAllText("$out1\types\SiteCore.TStore.html")
  $load = MemberBlock $store 'm-Load'
  $vc = VerbCallers $db 'Load' 'SiteCore.TStore.Load'
  $pc = PageCallers $load
  Check 'B1 POSITIVE CONTROL: find-callers names 2 callers of TStore.Load' ($vc.Count -eq 2) ($vc -join ', ')
  Check 'B1 TStore.Load callers on the page = find-callers --resolved (caller + site line)' ((($pc -join ',') -eq ($vc -join ',')) -and $pc.Count -eq 2) "page=[$($pc -join ', ')] verb=[$($vc -join ', ')]"
  $vi = VerbImpact $db 'SiteCore.TStore.Load'
  $pi = PageImpact $load
  Check 'B1 TStore.Load impact on the page = impact --format json levels' (($vi.Count -gt 0) -and (($pi -join ',') -eq ($vi -join ','))) "page=[$($pi -join ', ')] verb=[$($vi -join ', ')]"
  $unitCore = [IO.File]::ReadAllText("$out1\units\SiteCore.html")
  $mk = MemberBlock $unitCore 'm-MakeStore'
  Check 'B1 unit-level MakeStore callers on the unit page = find-callers' (((PageCallers $mk) -join ',') -eq ((VerbCallers $db 'MakeStore' 'SiteCore.MakeStore') -join ',') -and (PageCallers $mk).Count -eq 1) ((PageCallers $mk) -join ', ')
  Check 'B1 a caller links to its own member block' ($load -match '<a href="\.\./types/SiteUse\.TRunner\.html#m-Run">SiteUse\.TRunner\.Run</a>')
  $norm = MemberBlock $store 'm-Normalize'
  Check 'private Normalize is not listed (its caller Load is not shown twice)' ($norm -eq '')
  $save = MemberBlock $store 'm-Save'
  Check 'a routine nobody calls but one: Save lists exactly TRunner.Run' (((PageCallers $save) -join ',') -eq ((VerbCallers $db 'Save' 'SiteCore.TStore.Save') -join ',')) ((PageCallers $save) -join ', ')
  $far = [IO.File]::ReadAllText("$out1\types\SiteFar.TFar.html")
  $idle = MemberBlock $far 'm-Idle'
  Check 'POSITIVE CONTROL: an uncalled routine says so and lists no caller / impact' (($idle -match 'no caller') -and (PageCallers $idle).Count -eq 0 -and (PageImpact $idle).Count -eq 0)

  # ---- DFM wiring ----
  $form = [IO.File]::ReadAllText("$out1\types\SiteForm.TSiteForm.html")
  $click = MemberBlock $form 'm-Button1Click'
  Check 'DFM: the handler names its event (symbol fact)' ($click -match 'data-event="Button1\.OnClick"')
  $w = Run @('wiring', '--qname', 'SiteForm.TSiteForm', '--db', $db)
  $wv = @([regex]::Matches($w.Out, '(\w+) <- [^\r\n]*?([^\\/\r\n]+\.dfm):(\d+)') | ForEach-Object { $_.Groups[1].Value + '@' + $_.Groups[2].Value + ':' + $_.Groups[3].Value })
  $wp = @([regex]::Matches($form, '<li class="wiring" data-handler="([^"]*)" data-file="([^"]*)" data-line="(\d+)"') | ForEach-Object { $_.Groups[1].Value + '@' + $_.Groups[2].Value + ':' + $_.Groups[3].Value })
  Check 'DFM: the form page wiring list = wiring --qname (handler, dfm, line)' (($wv.Count -eq 1) -and (($wp -join ',') -eq ($wv -join ','))) "page=[$($wp -join ', ')] verb=[$($wv -join ', ')]"
  Check 'POSITIVE CONTROL: a class with no DFM has no wiring list' ($store -notmatch 'class="wiring"')

  # ---- tables touched ----
  Check 'tables: Load reads CUSTOMERS' ($load -match 'data-reads="CUSTOMERS" data-writes=""')
  Check 'tables: Save writes ORDERS' ($save -match 'data-reads="" data-writes="ORDERS"')
  Check 'tables: the type page sums its members (reads CUSTOMERS, writes ORDERS)' ($store -match '(?s)<h2>Tables touched</h2>.*?data-reads="CUSTOMERS" data-writes="ORDERS"')
  Check 'POSITIVE CONTROL: a routine without SQL shows no tables row' ($idle -notmatch 'data-reads=')

  # ---- collaboration (has-a) chart ----
  $runner = [IO.File]::ReadAllText("$out1\types\SiteUse.TRunner.html")
  $svgs = @([regex]::Matches($store, '(?s)<svg\b.*?</svg>') | ForEach-Object Value)
  Check 'type page: two charts (inheritance + collaboration)' ($svgs.Count -eq 2)
  Check 'collaboration: TStore is held by TRunner and TSiteForm (chart links)' ($svgs.Count -eq 2 -and ($svgs[1] -match 'xlink:href="\.\./types/SiteUse\.TRunner\.html"') -and ($svgs[1] -match 'xlink:href="\.\./types/SiteForm\.TSiteForm\.html"'))
  $rs = @([regex]::Matches($runner, '(?s)<svg\b.*?</svg>') | ForEach-Object Value)
  Check 'collaboration: TRunner has a TStore (private field FStore counts)' ($rs.Count -eq 2 -and ($rs[1] -match 'xlink:href="\.\./types/SiteCore\.TStore\.html"') -and ($runner -match '(?s)class="rel has".*?FStore'))
  $unitFar = [IO.File]::ReadAllText("$out1\units\SiteFar.html")
  Check 'unit page: still one chart' (([regex]::Matches($unitFar, '<svg\b')).Count -eq 1)

  # ---- outside-project nodes (WEBSITE 1.60 report): grey, and no '?' kind in the tooltip ----
  # node label -> @{ Fill; Tip } from one chart's svg (graphviz writes the fill lower-case)
  function SvgNodes([string]$Svg) {
    $map = @{}
    foreach ($m in [regex]::Matches($Svg, '(?s)<g id="node\d+" class="node">(.*?)</text>')) {
      $chunk = $m.Groups[1].Value
      $label = [regex]::Match($chunk, '<text[^>]*>([^<]*)$').Groups[1].Value
      $map[$label] = @{ Fill = [regex]::Match($chunk, '<path fill="([^"]*)"').Groups[1].Value
                        Tip  = [System.Net.WebUtility]::HtmlDecode([regex]::Match($chunk, 'xlink:title="([^"]*)"').Groups[1].Value) }
    }
    $map
  }
  $unitForm = [IO.File]::ReadAllText("$out1\units\SiteForm.html")
  $un = SvgNodes ([regex]::Match($unitForm, '(?s)<svg\b.*?</svg>').Value)
  Check 'outside: a unit outside the project (Vcl.Forms) is drawn grey' ($un.ContainsKey('Vcl.Forms') -and $un['Vcl.Forms'].Fill -eq '#f3f4f6') "fill=$($un['Vcl.Forms'].Fill)"
  Check 'POSITIVE CONTROL: a project unit on the same side (SiteCore) stays amber' ($un.ContainsKey('SiteCore') -and $un['SiteCore'].Fill -eq '#fef6ec') "fill=$($un['SiteCore'].Fill)"
  Check 'POSITIVE CONTROL: the outside unit keeps its known prefix in the tooltip' ($un['Vcl.Forms'].Tip -match '^interface uses, line \d+ \(outside the project\)$') "tip=$($un['Vcl.Forms'].Tip)"
  $tn = SvgNodes ([regex]::Match($form, '(?s)<svg\b.*?</svg>').Value)
  Check 'outside: an ancestor outside the project (TForm) is drawn grey' ($tn.ContainsKey('TForm') -and $tn['TForm'].Fill -eq '#f3f4f6') "fill=$($tn['TForm'].Fill)"
  Check 'outside: an ancestor of unknown kind has no "?" prefix in its tooltip' ($tn['TForm'].Tip -eq '(outside the project)') "tip=$($tn['TForm'].Tip)"
  Check 'POSITIVE CONTROL: the focus node of the type page is not grey' ($tn.ContainsKey('SiteForm.TSiteForm') -and $tn['SiteForm.TSiteForm'].Fill -eq '#e2f1ef') "fill=$($tn['SiteForm.TSiteForm'].Fill)"

  # ---- B2: incremental ----
  $before = PageStamps $out1
  Start-Sleep -Milliseconds 1100   # a rewrite must show in the write time
  $r = Run @('site', '--db', $db, '--output', $out1)
  $m = [regex]::Match($r.Out, $SummaryRx)
  Check 'B2 POSITIVE CONTROL: an unchanged re-run rewrites 0 pages and lays out 0 charts' ($m.Success -and $m.Groups[1].Value -eq '0' -and $m.Groups[2].Value -eq '9' -and $m.Groups[4].Value -eq '0' -and $m.Groups[5].Value -eq '13') $r.Out.Trim()
  $same = PageStamps $out1
  Check 'B2 unchanged re-run: every page keeps its bytes and its write time' ((($before.Keys | Where-Object { $before[$_] -ne $same[$_] }).Count -eq 0) -and $same.Count -eq 9)

  # edit ONE unit: a remark line under TRunner.Run's summary shifts Run's declaration and both call sites
  $useFile = "$work\SiteUse.pas"
  $src = [IO.File]::ReadAllText($useFile)
  $src = $src.Replace("    /// <summary>Loads, then saves order 7.</summary>`r`n", "    /// <summary>Loads, then saves order 7.</summary>`r`n    /// <remarks>Edited by the runner.</remarks>`r`n")
  [IO.File]::WriteAllText($useFile, $src, [Text.Encoding]::ASCII)
  $r = Run @('index', '--project', "$work\SiteFix2.dproj", '--db', $db)
  Check 'edited unit reindexed' ($r.Exit -eq 0) "exit=$($r.Exit)"
  Start-Sleep -Milliseconds 1100
  [IO.File]::WriteAllText("$out1\types\Gone.TStale.html", 'stale page of a type that no longer exists')
  $r = Run @('site', '--db', $db, '--output', $out1)
  $m = [regex]::Match($r.Out, $SummaryRx)
  $after = PageStamps $out1
  $changed = @($after.Keys | Where-Object { $before.ContainsKey($_) -and $before[$_] -ne $after[$_] } | Sort-Object)
  # the edited unit's type page (Run's doc + line), and its direct neighbours: SiteCore.TStore (Load / Save call
  # lines) and the SiteCore unit page (MakeStore call line). The SiteUse unit page shows nothing that moved.
  $expected = @('types/SiteCore.TStore.html', 'types/SiteUse.TRunner.html', 'units/SiteCore.html')
  Check 'B2 incremental after one edited unit: 3 pages rewritten (count from the summary)' ($m.Success -and $m.Groups[1].Value -eq '3' -and $m.Groups[2].Value -eq '6' -and $m.Groups[3].Value -eq '1') $r.Out.Trim()
  Check 'B2 exactly the edited unit''s pages and its direct neighbours changed' (($changed -join ',') -eq ($expected -join ',')) ($changed -join ', ')
  Check 'B2 SiteFar and SiteForm pages untouched (bytes and write time)' (($before['units/SiteFar.html'] -eq $after['units/SiteFar.html']) -and ($before['types/SiteForm.TSiteForm.html'] -eq $after['types/SiteForm.TSiteForm.html']))
  Check 'B2 a page of a symbol that no longer exists is removed' (-not (Test-Path "$out1\types\Gone.TStale.html"))
  $out2 = "$work\site2"
  $r2 = Run @('site', '--db', $db, '--output', $out2, '--full')
  Check 'B2 --full lays out every chart again' ([regex]::Match($r2.Out, $SummaryRx).Groups[4].Value -eq '13') $r2.Out.Trim()
  Check 'B2 the incremental tree is byte-identical to a fresh full run' (SameTree $out1 $out2)
  Copy-Item $out2 "$work\site2b" -Recurse
  [IO.File]::AppendAllText("$work\site2b\units\SiteFar.html", ' ')
  Check 'B2 POSITIVE CONTROL: the tree comparer sees a one-byte change' (-not (SameTree $out2 "$work\site2b"))
  $load2 = MemberBlock ([IO.File]::ReadAllText("$out1\types\SiteCore.TStore.html")) 'm-Load'
  Check 'B1 after the edit: callers still equal find-callers (moved line)' ((((PageCallers $load2) -join ',') -eq ((VerbCallers $db 'Load' 'SiteCore.TStore.Load') -join ',')) -and (((PageCallers $load2) -join ',') -ne ($pc -join ','))) ((PageCallers $load2) -join ', ')

  $all = (Get-ChildItem $out1 -Recurse -File | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join ''
  Check '7-bit ASCII output' (-not ($all -cmatch '[^\x00-\x7F]'))
} finally {
  if (Test-Path $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:Failed) { Write-Host 'run_v161_SITE2_depth: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_v161_SITE2_depth: PASS' -ForegroundColor Green
exit 0
