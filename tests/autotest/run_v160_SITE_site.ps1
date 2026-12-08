# v160 SITE (G-77 S3): `drag-lint site` -- the API reference site MVP. The four acceptance checks of the G77 plan S3:
#   A1 page count = indexed units + classes / interfaces (from `sql`), 0 dead internal links, every page offline;
#   A2 a symbol with <exception cref> and <remarks> renders both (POSITIVE CONTROL: a member without them has neither);
#   A3 two runs on an unchanged index give byte-identical trees (POSITIVE CONTROL: the comparer sees a one-byte change);
#   A4 docs / registry: covered by run_docs_sync_guard.ps1 and run_feature_registry_guard.ps1 (INT applies the docs).
# Plus: DocInsight markup, one chart per page, refusals and exit codes, --max-pages.
# -BigDb <index>: also runs A1 + A3 on a real project index (the drag-lint project; slow, not in the battery).
# Runs under Windows PowerShell 5.1 and pwsh 7.
param([string] $Exe = '',
      [string] $Dot = '',
      [string] $BigDb = '')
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
$work = Join-Path $env:TEMP ('draglint_site_' + [guid]::NewGuid().ToString('N'))

function Run([string[]]$ArgList) {
  $psi = New-Object Diagnostics.ProcessStartInfo $Exe
  $psi.Arguments = ($ArgList | ForEach-Object { if ($_ -match '[\s"]') { '"' + $_ + '"' } else { $_ } }) -join ' '
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  $psi.EnvironmentVariables['DRAGLINT_DOT'] = $Dot
  $p = [Diagnostics.Process]::Start($psi)
  $o = $p.StandardOutput.ReadToEndAsync(); $e = $p.StandardError.ReadToEndAsync(); $p.WaitForExit()
  return @{ Exit = $p.ExitCode; Out = $o.Result; Err = $e.Result }
}

# `sql --json` rows are POSITIONAL arrays: rows[0][0]
function SqlCount([string]$Db, [string]$Query) {
  $r = Run @('sql', '--db', $Db, '--json', '--query', $Query)
  $j = $r.Out | ConvertFrom-Json | ForEach-Object { $_ }
  return [int]$j.rows[0][0]
}
$PageCountSql = "SELECT COUNT(DISTINCT lower(qualified_name)) FROM symbols WHERE kind IN ('unit','program','library','package','class','interface')"

function PageFiles([string]$Root) {
  return @(Get-ChildItem -Path (Join-Path $Root 'units'), (Join-Path $Root 'types') -Filter *.html -File -ErrorAction SilentlyContinue)
}

# every relative href / src / xlink:href of every page, and every url of the search index, must name an existing
# file, and a #fragment an id in that file. Returns the dead links.
function DeadLinks([string]$Root) {
  $dead = New-Object System.Collections.Generic.List[string]
  $ids = @{}
  function IdsOf([string]$Path) {
    if (-not $ids.ContainsKey($Path)) {
      $h = [IO.File]::ReadAllText($Path)
      $set = @{}; foreach ($m in [regex]::Matches($h, '\bid="([^"]+)"')) { $set[$m.Groups[1].Value] = $true }
      $ids[$Path] = $set
    }
    return $ids[$Path]
  }
  function CheckOne([string]$From, [string]$Base, [string]$Link) {
    if ($Link -match '^(draglint|https?|mailto|javascript):') { return }
    $link = $Link.Replace('&amp;', '&')
    $file = $link; $frag = ''
    $at = $link.IndexOf('#'); if ($at -ge 0) { $file = $link.Substring(0, $at); $frag = $link.Substring($at + 1) }
    $target = if ($file -eq '') { $From } else { [IO.Path]::GetFullPath((Join-Path $Base $file.Replace('/', '\'))) }
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { $dead.Add("$From -> $Link"); return }
    if ($frag -and $target -like '*.html' -and -not (IdsOf $target).ContainsKey($frag)) { $dead.Add("$From -> $Link (no id)") }
  }
  foreach ($f in @(Get-ChildItem $Root -Recurse -Filter *.html -File)) {
    # inline script text builds markup from data (the hub search); its links are the search index, checked below
    $h = [regex]::Replace([IO.File]::ReadAllText($f.FullName), '(?s)<script>.*?</script>', '')
    foreach ($m in [regex]::Matches($h, '(?:\bhref|\bsrc|xlink:href)="([^"]*)"')) { CheckOne $f.FullName $f.DirectoryName $m.Groups[1].Value }
  }
  $js = Join-Path $Root 'search-index.json'
  if (Test-Path $js) {
    foreach ($e in @(([IO.File]::ReadAllText($js) | ConvertFrom-Json | ForEach-Object { $_ }))) { CheckOne $js $Root $e.u }
  }
  return ,$dead.ToArray()
}

function TreeHashes([string]$Root) {
  $rootFull = (Resolve-Path $Root).Path.TrimEnd('\')
  return @(Get-ChildItem $Root -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
    $_.FullName.Substring($rootFull.Length) + '|' + (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash })
}
function SameTree([string]$A, [string]$B) { return ((TreeHashes $A) -join "`n") -eq ((TreeHashes $B) -join "`n") }

function OfflineProblems([string]$Root) {
  $bad = @()
  foreach ($f in @(Get-ChildItem $Root -Recurse -File -Include *.html)) {
    $h = [IO.File]::ReadAllText($f.FullName)
    if ($h -match '(?:\bsrc|\bhref)\s*=\s*"(?:https?:)?//') { $bad += $f.Name }
  }
  foreach ($f in @(Get-ChildItem $Root -File -Include *.css, *.js -Recurse)) {
    $t = [IO.File]::ReadAllText($f.FullName)
    if ($t -match 'url\(\s*[''"]?https?:' -or $t -match '@import' -or $t -match '\bfetch\(') { $bad += $f.Name }
  }
  return ,$bad
}

try {
  New-Item -ItemType Directory $work | Out-Null
  Copy-Item "$PSScriptRoot\..\fixtures\site\*" $work -Recurse
  $db = "$work\site.sqlite"
  $r = Run @('index', '--project', "$work\SiteFix.dproj", '--db', $db)
  Check 'fixture indexed' ((Test-Path $db) -and $r.Exit -eq 0) "exit=$($r.Exit)"

  # ---- usage and refusals ----
  $r = Run @('site')
  Check 'no --db / --project: exit 2' ($r.Exit -eq 2) "exit=$($r.Exit) err=$($r.Err.Trim())"
  $r = Run @('site', '--db', $db)
  Check 'no --output: exit 2' ($r.Exit -eq 2) "exit=$($r.Exit)"
  $r = Run @('site', '--db', $db, '--output', "$work\x", '--bogus')
  Check 'unknown flag: exit 3' ($r.Exit -eq 3) "exit=$($r.Exit)"
  $r = Run @('site', '--db', $db, '--output', "$work\x", '--max-pages', '0')
  Check '--max-pages 0: exit 2' ($r.Exit -eq 2) "exit=$($r.Exit)"
  $r = Run @('site', '--db', "$work\none.sqlite", '--output', "$work\x")
  Check 'missing index: exit 2' ($r.Exit -eq 2) "exit=$($r.Exit)"
  New-Item -ItemType Directory "$work\foreign" | Out-Null
  [IO.File]::WriteAllText("$work\foreign\keep.txt", 'mine')
  $r = Run @('site', '--db', $db, '--output', "$work\foreign")
  Check 'non-empty folder without the site marker: exit 2, nothing written or removed' (($r.Exit -eq 2) -and (Test-Path "$work\foreign\keep.txt") -and -not (Test-Path "$work\foreign\index.html")) "exit=$($r.Exit) err=$($r.Err.Trim())"

  # ---- run 1 ----
  $out1 = "$work\site1"
  $r = Run @('site', '--db', $db, '--output', $out1)
  Check 'site exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) out=$($r.Out.Trim()) err=$($r.Err.Trim())"

  # A1: page count from sql
  $expected = SqlCount $db $PageCountSql
  $pages = PageFiles $out1
  Check 'A1 POSITIVE CONTROL: the fixture has 8 page symbols (3 units + 5 classes / interfaces)' ($expected -eq 8) "sql=$expected"
  Check 'A1 page count = indexed units + classes / interfaces (sql)' ($pages.Count -eq $expected) "pages=$($pages.Count) sql=$expected"
  Check 'A1 the summary line names the count' ($r.Out -match "site: $expected page\(s\)") $r.Out.Trim()
  Check 'hub written' (Test-Path "$out1\index.html")
  $dead = DeadLinks $out1
  Check 'A1 0 dead internal links (pages, hub, search index)' (($pages.Count -gt 0) -and ($dead.Count -eq 0)) (($dead | Select-Object -First 5) -join ' ; ')
  # positive control: one dead link planted into a copy is found
  Copy-Item $out1 "$work\deadcopy" -Recurse
  $pf = (PageFiles "$work\deadcopy")[0].FullName
  [IO.File]::AppendAllText($pf, '<a href="../types/No.Such.Page.html">x</a><a href="#no-such-id">y</a>')
  Check 'A1 POSITIVE CONTROL: the link checker finds 2 planted dead links' ((DeadLinks "$work\deadcopy").Count -eq 2)
  $off = OfflineProblems $out1
  Check 'A1 every page opens offline: no remote script, style, image or fetch' ($off.Count -eq 0) ($off -join ', ')
  $hub = [IO.File]::ReadAllText("$out1\index.html")
  [IO.File]::AppendAllText("$work\deadcopy\index.html", '<script src="https://cdn.example.invalid/x.js"></script>')
  Check 'A1 POSITIVE CONTROL: the offline check sees a planted remote script' ((OfflineProblems "$work\deadcopy").Count -eq 1)

  # one chart per unit page, two per type page (1.61 G-77 S4 adds the collaboration chart), viewer v1
  $noChart = @($pages | Where-Object { ([regex]::Matches([IO.File]::ReadAllText($_.FullName), '<svg\b')).Count -ne $(if ($_.Directory.Name -eq 'types') { 2 } else { 1 }) })
  Check 'one chart (svg) per unit page, two per type page' ($noChart.Count -eq 0) (($noChart | ForEach-Object Name) -join ', ')
  $b = [IO.File]::ReadAllText("$out1\units\SiteB.html")
  Check 'page loads the shared viewer v1 and the site css' (($b -match '<script src="\.\./viewer\.js">') -and ($b -match 'href="\.\./site\.css"') -and ([IO.File]::ReadAllText("$out1\viewer.js") -match 'var VIEWER = 1;'))
  $svgB = [regex]::Match($b, '(?s)<svg\b.*?</svg>').Value
  Check 'unit chart: uses -> sibling page link (recentre = link)' ($svgB -match 'xlink:href="\.\./units/SiteA\.html"')
  Check 'unit chart: the focus opens its declaration (draglint://)' ($svgB -match 'xlink:href="draglint://open\?file=[^"]*SiteB\.pas&amp;line=1"')
  $leaf = [IO.File]::ReadAllText("$out1\types\SiteB.TFixLeaf.html")
  $svgL = [regex]::Match($leaf, '(?s)<svg\b.*?</svg>').Value
  Check 'type chart: ancestor and descendant link to their pages' (($svgL -match 'xlink:href="\.\./types/SiteA\.TFixBase\.html"') -and ($svgL -match 'xlink:href="\.\./types/SiteB\.THidden\.html"'))

  # A2: exceptions + remarks, with a positive control
  $base = [IO.File]::ReadAllText("$out1\types\SiteA.TFixBase.html")
  $load = [regex]::Match($base, '(?s)<section class="member" id="m-Load">.*?</section>').Value
  $save = [regex]::Match($base, '(?s)<section class="member" id="m-Save">.*?</section>').Value
  Check 'A2 Load renders its <exception cref> (EFixError, linked)' ($load -match '(?s)class="doc-exc".*?<a href="\.\./types/SiteA\.EFixError\.html">EFixError</a>.*?The store cannot be read') ($load.Length)
  Check 'A2 Load renders its <remarks> (para, see cref linked)' ($load -match '(?s)class="doc-remarks".*?<p>Not thread-safe; see <a href="\.\./types/SiteB\.TFixLeaf\.html">SiteB\.TFixLeaf</a>')
  Check 'A2 POSITIVE CONTROL: Save (summary only) renders neither' ($save -and ($save -match 'Saves the shape') -and ($save -notmatch 'doc-exc') -and ($save -notmatch 'doc-remarks'))
  Check 'DocInsight: summary <c> -> code, params, returns' (($load -match 'Loads the shape named <code>pName</code>') -and ($load -match '(?s)class="doc-params".*?<code>pName</code> The shape name') -and ($load -match '(?s)class="doc-returns".*?True when the shape was found'))
  Check 'DocInsight: type remarks on the type page' ($base -match '(?s)<main class="site">\s*<div class="doc">.*?class="doc-remarks".*?Ownership: the caller frees it')
  Check 'private members not listed, but counted' (($base -notmatch 'id="m-FName"') -and ($base -match '1 private member\(s\) not listed'))
  Check 'a short cref resolves (TFixBase on SiteB.TFixLeaf)' ($leaf -match 'inherits <a href="\.\./types/SiteA\.TFixBase\.html">TFixBase</a>')
  Check 'paramref and an entity render (CountShapes)' ($b -match 'Counts the shapes of <code>pList</code> &lt;= FIX_MAX')
  Check 'unit page lists interface declarations only (CountShapes, FIX_MAX; not THidden)' (($b -match 'id="m-CountShapes"') -and ($b -match 'id="m-FIX_MAX"') -and ($b -notmatch 'id="m-THidden"'))
  Check 'an implementation-section class still gets its page' ((Test-Path "$out1\types\SiteB.THidden.html") -and ([IO.File]::ReadAllText("$out1\types\SiteB.THidden.html") -match 'section <b>implementation</b>'))
  $idx = @([IO.File]::ReadAllText("$out1\search-index.json") | ConvertFrom-Json | ForEach-Object { $_ })
  Check 'search index: every page and listed member' ((@($idx | Where-Object { $_.k -in 'unit','program','class','interface' }).Count -eq $expected) -and (@($idx | Where-Object { $_.q -eq 'SiteA.TFixBase.Load' }).Count -eq 1))
  Check 'hub tree nests the classes under their unit' ($hub -match '(?s)<li><a href="units/SiteA\.html">SiteA</a>.*?<ul>.*?<a href="types/SiteA\.TFixBase\.html">TFixBase</a>')
  $all = (Get-ChildItem $out1 -Recurse -File | ForEach-Object { [IO.File]::ReadAllText($_.FullName) }) -join ''
  Check '7-bit ASCII output' (-not ($all -cmatch '[^\x00-\x7F]'))
  $node = Get-Command node -ErrorAction SilentlyContinue
  if ($node) {
    $js = [regex]::Match($hub, '(?s)<script>(.*?)</script>').Groups[1].Value
    [IO.File]::WriteAllText("$work\hub.js", $js)
    $ok = $true
    foreach ($f in "$work\hub.js", "$out1\viewer.js", "$out1\search-index.js") {
      $null = & { $ErrorActionPreference = 'Continue'; & node --check $f 2>&1 }; if ($LASTEXITCODE -ne 0) { $ok = $false }
    }
    Check 'hub script, viewer.js and search-index.js parse (node --check)' $ok
  }

  # A3: determinism
  $out2 = "$work\site2"
  $r2 = Run @('site', '--db', $db, '--output', $out2)
  Check 'A3 second run exits 0' ($r2.Exit -eq 0) "exit=$($r2.Exit)"
  Check 'A3 two runs on an unchanged index: byte-identical trees' (SameTree $out1 $out2)
  $r3 = Run @('site', '--db', $db, '--out', $out1)  # the --out alias
  Check 'A3 a re-run over its own site (marker) replaces it, byte-identical' (($r3.Exit -eq 0) -and (SameTree $out1 $out2)) "exit=$($r3.Exit)"
  Copy-Item $out2 "$work\site2b" -Recurse
  $pf = (PageFiles "$work\site2b")[0].FullName
  [IO.File]::AppendAllText($pf, ' ')
  Check 'A3 POSITIVE CONTROL: the tree comparer sees a one-byte change' (-not (SameTree $out2 "$work\site2b"))

  # --max-pages
  $out3 = "$work\site3"
  $r = Run @('site', '--db', $db, '--output', $out3, '--max-pages', '3')
  Check '--max-pages 3: three pages, a note, 0 dead links' (($r.Exit -eq 0) -and ((PageFiles $out3).Count -eq 3) -and ($r.Out -match '3 of 8 page') -and ((DeadLinks $out3).Count -eq 0)) "exit=$($r.Exit) pages=$((PageFiles $out3).Count)"

  # REVFIX-161 (REV-161 Site DotHash + EngineVersion): a chart's SVG is reused only from a page THIS engine wrote -- the
  # same DOT drawn by another engine version may render differently. Control first: a second run reuses every chart.
  $rr = Run @('site', '--db', $db, '--output', $out1)
  $m = [regex]::Match($rr.Out, '(\d+) chart\(s\) laid out, (\d+) reused')
  Check 'R1 control: a second run into the same folder lays out nothing and reuses every chart' (($rr.Exit -eq 0) -and $m.Success -and ($m.Groups[1].Value -eq '0') -and ([int]$m.Groups[2].Value -gt 0)) $rr.Out.Trim()
  # pages written by another engine: no data-engine attribute (as 1.60 / 1.61-pre wrote them), or another version
  foreach ($pf in (PageFiles $out1)) {
    $h = [IO.File]::ReadAllText($pf.FullName)
    [IO.File]::WriteAllText($pf.FullName, ($h -replace ' data-engine="[^"]*"', ''), [Text.UTF8Encoding]::new($false))
  }
  $rr = Run @('site', '--db', $db, '--output', $out1)
  $m = [regex]::Match($rr.Out, '(\d+) chart\(s\) laid out, (\d+) reused')
  Check 'R2 pages another engine wrote: every chart is laid out again, none reused' (($rr.Exit -eq 0) -and $m.Success -and ($m.Groups[2].Value -eq '0') -and ([int]$m.Groups[1].Value -gt 0)) $rr.Out.Trim()
  # --project resolves the index (here: the _D-RAG default beside the project, which is absent -> exit 2 names it)
  $r = Run @('site', '--project', "$work\SiteFix.dproj", '--output', "$work\x2")
  Check '--project without its index: exit 2 naming the index command' (($r.Exit -eq 2) -and ($r.Err -match 'drag-lint index --project')) "exit=$($r.Exit)"

  if ($BigDb) {
    Write-Host "  -- big index: $BigDb" -ForegroundColor Cyan
    $big1 = "$work\big1"; $big2 = "$work\big2"
    $t = [Diagnostics.Stopwatch]::StartNew()
    $r = Run @('site', '--db', $BigDb, '--output', $big1)
    $t.Stop()
    Check 'BIG site exits 0' ($r.Exit -eq 0) "exit=$($r.Exit) $([int]$t.Elapsed.TotalSeconds) s err=$($r.Err.Trim())"
    $exp = SqlCount $BigDb $PageCountSql
    $n = (PageFiles $big1).Count
    Check 'BIG A1 page count = indexed units + classes / interfaces (sql)' ($n -eq $exp) "pages=$n sql=$exp"
    $d = DeadLinks $big1
    Check 'BIG A1 0 dead internal links' ($d.Count -eq 0) (($d | Select-Object -First 5) -join ' ; ')
    $o = OfflineProblems $big1
    Check 'BIG A1 offline' ($o.Count -eq 0) ($o -join ', ')
    $r = Run @('site', '--db', $BigDb, '--output', $big2)
    Check 'BIG A3 byte-identical second run' (($r.Exit -eq 0) -and (SameTree $big1 $big2))
  }
} finally {
  if (Test-Path $work) { [IO.Directory]::Delete($work, $true) }
}
if ($script:Failed) { Write-Host 'run_v160_SITE_site: FAIL' -ForegroundColor Red; exit 1 }
Write-Host 'run_v160_SITE_site: PASS' -ForegroundColor Green
exit 0
