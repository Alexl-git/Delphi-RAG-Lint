#Requires -Version 7.3
<#
  apply-github-2.0.ps1 -- takes the maturity warnings off the GitHub project when 2.0.0 is out.

    pwsh -NoProfile -File tools\release\apply-github-2.0.ps1            (dry run, the default)
    pwsh -NoProfile -File tools\release\apply-github-2.0.ps1 -Apply     (writes to GitHub)

  What it changes
    1. The notes of the 0.x and 1.x releases: only the sentences listed in $Rules
       ("Alpha: expect breaking changes until 2.0." and the like) are removed.
       Titles, tags, file names, dates and every other word stay.
    2. The status line of the published wiki page Home, when it still says "Status: alpha".
       The new line is the one of docs\wiki\Home.md. After a full tools\publish-wiki.ps1
       there is nothing left to do here.

  Safety
    * Every run first writes the original texts to a NEW folder (-OutDir) and reads them back.
      before\<tag>.md / after\<tag>.md show each change; undo\<tag>.json restores one release:
        gh api -X PATCH repos/<owner>/<name>/releases/<id> --input undo\<tag>.json
      (the exact command of each release is in undo\README.txt).
    * -Apply refuses to start while the release v2.0.0 is missing or is not the Latest one.
    * A second run finds nothing to change. A run that stopped half way can be repeated.
    * An edited release never becomes the Latest one; this is checked at the end.

  Exit codes: 0 = done (or nothing to do), 1 = refused or at least one write failed.
  -GhExe and -WikiUrl exist for the test against a stub.
#>
[CmdletBinding()]
param(
  [switch]$Apply,
  [switch]$DryRun,
  [string]$Repo    = 'Alexl-git/Delphi-RAG-Lint',
  [string]$OutDir  = (Join-Path $env:LOCALAPPDATA ('drag-lint\github-2.0\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))),
  [string]$GhExe   = 'gh',
  [string]$WikiUrl = ''
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Apply -and $DryRun) { Write-Host 'Give -Apply or -DryRun, not both.'; exit 1 }
if ($WikiUrl -eq '') { $WikiUrl = "https://github.com/$Repo.wiki.git" }
$MinRelease = 'v2.0.0'
$Utf8 = [Text.UTF8Encoding]::new($false)
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

# Pattern -> replacement, in this order. (?m): ^ and $ are line ends; \r? keeps CRLF notes whole.
# A dot stands for a dash or sign that is not ASCII.
$Rules = @(
  @(' ?Alpha: expect breaking changes until 2\.0\.', ''),
  @('(?m)^Alpha\. (?=\*\*)', ''),
  @('Alpha prerelease\. (?=Self-contained)', ''),
  @('(?m)^- Alpha prerelease -- expect breaking changes until v1\.0\.\r?\n', ''),
  @(' \*\*Alpha prerelease\.\*\*', ''),
  @(' Alpha -- expect breaking changes until v1\.0\.', ''),
  @('(?m)(?<=INSTALL\.md\.) Alpha\.(?=\r?$)', ''),
  @('(?<=\*\*v0\.69\.0-alpha\*\*) \(prerelease\)', ''),
  @('(?m)^Early work in progress [^\r\n]{1,8}expect breaking changes until v1\.0\.\r?\n(\r?\n)?', ''),
  @('\*\*[^\r\n*]{1,4}Alpha / work in progress\.\*\* Early alpha under active development . expect rough edges and breaking changes\. ', ''),
  @(' Not recommended for unattended/production use\.', ''),
  @('(?m)^- Alpha; Windows only;', '- Windows only;'),
  @('(?m)^Alpha snapshot of', 'Snapshot of'),
  @('(?m)^[^\r\n*]{1,4}\*\*Alpha\*\* . under active daily development; expect rough edges and breaking changes\. Not for unattended/production use\.\r?\n(\r?\n)?', ''),
  @('(?m)^WARNING: Alpha -- expect rough edges\. ', ''),
  @('(?m)^WARNING: Alpha\. The linter is under active development; metric/', 'Metric/'),
  @('(?m)^Alpha release\. (?=CLI-only)', ''),
  @(' The project is still pre-1\.0 \(expect breaking changes until v1\.0\), but releases are now marked as full rather than pre-release\.', '')
)
# What a reader would still take as a warning; version names such as 1.70.0-alpha do not count.
$Warning = '(?i)(?<![\d.x]-)\balpha (prerelease|release|snapshot|/)|(?<![\d.x]-)\balpha[.:;]|\balpha\b.{0,8}expect|until (v1\.0|2\.0)\b|expect (rough|breaking)'

# Runs gh and returns its output decoded as UTF-8, whatever the code page of the console is.
function Invoke-GhText([string[]]$Arguments) {
  $psi = [Diagnostics.ProcessStartInfo]::new($GhExe)
  foreach ($a in $Arguments) { $psi.ArgumentList.Add($a) }
  $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.UseShellExecute = $false
  $psi.StandardOutputEncoding = $Utf8; $psi.StandardErrorEncoding = $Utf8
  $p = [Diagnostics.Process]::Start($psi)
  $err = $p.StandardError.ReadToEndAsync()
  $out = $p.StandardOutput.ReadToEnd()
  $p.WaitForExit()
  if ($p.ExitCode -ne 0) { throw "gh $($Arguments -join ' ') failed: $($err.Result.Trim())" }
  return $out
}

function Save-Text([string]$Path, [string]$Text) {
  [IO.Directory]::CreateDirectory((Split-Path -Parent $Path)) | Out-Null
  [IO.File]::WriteAllText($Path, $Text, $Utf8)
  if ([IO.File]::ReadAllText($Path, $Utf8) -cne $Text) { throw "the saved copy differs: $Path" }
}

function Invoke-Git([string[]]$Arguments) {
  $out = & git @Arguments 2>&1
  if ($LASTEXITCODE -ne 0) { throw "git $($Arguments[0]) failed: $out" }
  return $out
}

function Get-LatestTag { return (Invoke-GhText @('api', "repos/$Repo/releases/latest") | ConvertFrom-Json).tag_name }

$mode = if ($Apply) { 'APPLY' } else { 'DRY RUN' }
Write-Host "apply-github-2.0: $mode on $Repo"
if (Test-Path -LiteralPath $OutDir) { Write-Host "REFUSED: $OutDir exists; saved originals are never overwritten."; exit 1 }

# ---- 0 save the originals ----------------------------------------------------------
$raw = Invoke-GhText @('api', "repos/$Repo/releases?per_page=100", '--paginate')
Save-Text (Join-Path $OutDir 'releases.json') $raw
Save-Text (Join-Path $OutDir 'repository.json') (Invoke-GhText @('api', "repos/$Repo"))
$releases = @($raw | ConvertFrom-Json)
$latest = Get-LatestTag
Write-Host "originals: $OutDir"
Write-Host "releases: $($releases.Count), Latest: $latest"

if ($Apply -and $latest -ne $MinRelease) {
  Write-Host "REFUSED: $MinRelease must be published and be the Latest release first. Nothing was changed."
  exit 1
}

# ---- 1 the release notes -----------------------------------------------------------
$changed = 0; $written = 0; $failed = 0
$left = [Collections.Generic.List[string]]::new()
$undoLines = [Collections.Generic.List[string]]::new()
foreach ($r in $releases) {
  if ($r.tag_name -notmatch '^v[01]\.') { continue }
  $old = [string]$r.body
  $new = $old
  foreach ($rule in $Rules) { $new = [regex]::Replace($new, $rule[0], $rule[1]) }
  foreach ($m in [regex]::Matches($new, $Warning)) { $left.Add("$($r.tag_name): $($m.Value)") }
  if ($new -ceq $old) { continue }
  $changed++
  Save-Text (Join-Path $OutDir "before\$($r.tag_name).md") $old
  Save-Text (Join-Path $OutDir "after\$($r.tag_name).md") $new
  # make_latest defaults to true on an update: without this an old release would become Latest.
  Save-Text (Join-Path $OutDir "undo\$($r.tag_name).json") (@{ body = $old; make_latest = 'false' } | ConvertTo-Json)
  $undoLines.Add("gh api -X PATCH repos/$Repo/releases/$($r.id) --input `"$(Join-Path $OutDir "undo\$($r.tag_name).json")`"")
  Save-Text (Join-Path $OutDir 'undo\README.txt') ($undoLines -join "`r`n")
  Write-Host ("  {0,-16} {1} -> {2} characters" -f $r.tag_name, $old.Length, $new.Length)
  if (-not $Apply) { continue }
  $body = Join-Path $OutDir "send\$($r.tag_name).json"
  Save-Text $body (@{ body = $new; make_latest = 'false' } | ConvertTo-Json)
  try {
    $null = Invoke-GhText @('api', '-X', 'PATCH', "repos/$Repo/releases/$($r.id)", '--input', $body)
    $written++
  } catch { $failed++; Write-Host "  FAILED $($r.tag_name): $_" -ForegroundColor Red }
}

# ---- 2 the status line of the published wiki ---------------------------------------
$wikiState = 'nothing to do'
try {
  $clone = Join-Path $OutDir 'wiki'
  $null = Invoke-Git @('-c', 'core.autocrlf=false', 'clone', '--quiet', '--depth', '1', $WikiUrl, $clone)
  $homeFile = Join-Path $clone 'Home.md'
  $text = [IO.File]::ReadAllText($homeFile, $Utf8)
  Save-Text (Join-Path $OutDir 'before\wiki-Home.md') $text
  $rx = '(?m)^\*\*Status: alpha\*\*[^\r\n]*'
  if ([regex]::IsMatch($text, $rx)) {
    $line = [regex]::Match([IO.File]::ReadAllText((Join-Path $RepoRoot 'docs\wiki\Home.md')), '(?m)^\*\*Current release: [^\r\n]*').Value
    if ($line -eq '') { throw 'docs\wiki\Home.md has no "Current release" line' }
    $newHome = [regex]::Replace($text, $rx, { param($m) $line })
    Save-Text (Join-Path $OutDir 'after\wiki-Home.md') $newHome
    if (-not $Apply) { $wikiState = 'would replace the status line of Home' }
    elseif ($line.Contains('-alpha')) { throw 'docs\wiki\Home.md still names an -alpha version; run featuregen build --all on the 2.0.0 tree first' }
    else {
      [IO.File]::WriteAllText($homeFile, $newHome, $Utf8)
      $null = Invoke-Git @('-C', $clone, '-c', 'core.autocrlf=false', 'commit', '--quiet', '-m', 'docs(wiki): status line for 2.0', '--', 'Home.md')
      $null = Invoke-Git @('-C', $clone, 'push', '--quiet')
      $wikiState = 'status line of Home replaced'
    }
  }
} catch { $failed++; $wikiState = "FAILED: $_" }

# ---- 3 check and summary -----------------------------------------------------------
if ($Apply) {
  $now = Get-LatestTag
  if ($now -ne $latest) { $failed++; Write-Host "FAILED: Latest moved from $latest to $now; run: gh release edit $latest --repo $Repo --latest" -ForegroundColor Red }
}
Write-Host ''
Write-Host "SUMMARY ($mode)"
Write-Host "  release notes to change : $changed"
Write-Host "  release notes written   : $written"
Write-Host "  wiki                    : $wikiState"
Write-Host "  warnings left in notes  : $($left.Count)"
$left | ForEach-Object { Write-Host "    $_" }
Write-Host "  failures                : $failed"
Write-Host "  originals and proposals : $OutDir"
if (-not $Apply) { Write-Host '  Nothing was changed on GitHub. Give -Apply to write.' }
exit $(if ($failed -gt 0) { 1 } else { 0 })
