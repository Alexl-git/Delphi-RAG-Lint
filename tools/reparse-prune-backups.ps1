<#
  reparse-prune-backups.ps1 -- dot-sourced by tools\reparse-libraries.ps1 (-PruneBackups).

  Each re-parse leaves the old platform libraries beside the live ones as library-Win32*.sqlite.before-<name> and
  library-Win64*.sqlite.before-<name>, about 9 GB for a pair. Only the newest pair is a way back. This file finds
  the older ones and deletes them.

  A pair = both platforms with the same compiler tag and the same <name>. The newest pair is the one whose older
  file was written last. Older than that pair = deleted, also a single file. Never deleted: the newest pair, a
  file that is as new as it, everything when no pair is whole, any name that is not such a backup, a link.
#>

# The backups of one folder. Returns objects File, Group (compiler tag), Name, Platform, Main (the database itself, not its -wal / -shm).
function Get-LibraryBackups([string]$Dir) {
  foreach ($f in [IO.DirectoryInfo]::new($Dir).GetFiles('library-Win*.sqlite.before-*')) {
    if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
    $m = [regex]::Match($f.Name, '^library-(Win32|Win64)((?:-D\d+)?)\.sqlite\.before-(.+?)(-wal|-shm)?$', 'IgnoreCase')
    if (-not $m.Success) { continue }
    [pscustomobject]@{ File = $f; Group = $m.Groups[2].Value.ToUpperInvariant(); Name = $m.Groups[3].Value.ToLowerInvariant()
      Platform = $m.Groups[1].Value.ToLowerInvariant(); Main = -not $m.Groups[4].Success }
  }
}

# What stays and what may go. Returns Keep and Delete (FileInfo lists) and Notes (why nothing goes for a group).
function Get-LibraryBackupPlan([string]$Dir) {
  $keep = [Collections.Generic.List[IO.FileInfo]]::new(); $delete = [Collections.Generic.List[IO.FileInfo]]::new(); $notes = [Collections.Generic.List[string]]::new()
  foreach ($group in @(Get-LibraryBackups $Dir | Group-Object Group)) {
    $tag = $group.Group[0].Group
    $sets = @($group.Group | Group-Object Name | ForEach-Object {
      $main = @($_.Group | Where-Object Main)
      $times = @(($main.Count -gt 0 ? $main : $_.Group) | ForEach-Object { $_.File.LastWriteTimeUtc } | Sort-Object)
      [pscustomobject]@{ Whole = (@($main | Select-Object -ExpandProperty Platform -Unique).Count -eq 2); Oldest = $times[0]; Newest = $times[-1]; Files = @($_.Group.File) } })
    $missing = @('Win32', 'Win64' | Where-Object { -not [IO.File]::Exists((Join-Path $Dir "library-$_$tag.sqlite")) })
    $pair = @($sets | Where-Object Whole | Sort-Object Oldest | Select-Object -Last 1)[0]
    if ($missing.Count -gt 0) { $notes.Add("library$tag`: the live library of $($missing -join ' and ') is not there, so every backup stays") }
    elseif ($null -eq $pair) { $notes.Add("library$tag`: no backup has both platforms, so every backup stays") }
    foreach ($s in $sets) {
      $old = $missing.Count -eq 0 -and $null -ne $pair -and $s -ne $pair -and $s.Newest -lt $pair.Oldest
      foreach ($f in $s.Files) { if ($old) { $delete.Add($f) } else { $keep.Add($f) } }
    }
  }
  return [pscustomobject]@{ Keep = $keep; Delete = $delete; Notes = $notes }
}

# '' when the report of the release check is green and newer than the newest backup, else the reason why not.
# Green = its last line is `REPARSE ACCEPTANCE: PASS` (tools\reparse_acceptance.ps1 -Out) or `RENEW DONE` (the renewal script of a release).
function Get-ReleaseCheckProblem([string]$Report, $Plan) {
  if (-not [IO.File]::Exists($Report)) { return "the report of the release check is not there: $Report" }
  $last = @([IO.File]::ReadAllLines($Report) | Where-Object { $_.Trim() -ne '' } | Select-Object -Last 1)
  if ($last.Count -eq 0 -or $last[0].Trim() -cnotin 'REPARSE ACCEPTANCE: PASS', 'RENEW DONE') { return "the release check is not green: $Report ends with '$($last -join '')'" }
  $newest = @(@($Plan.Keep) + @($Plan.Delete) | Sort-Object LastWriteTimeUtc | Select-Object -Last 1)
  if ($newest.Count -gt 0 -and [IO.File]::GetLastWriteTimeUtc($Report) -le $newest[0].LastWriteTimeUtc) { return "the report of the release check is older than $($newest[0].Name): $Report" }
  return ''
}

function Get-BackupLines($Plan) {
  $gb = { param($files) '{0:N1} GB' -f ((@($files) | Measure-Object Length -Sum).Sum / 1GB) }
  foreach ($n in $Plan.Notes) { "NOTE $n" }
  foreach ($f in ($Plan.Keep | Sort-Object Name)) { "KEEP   $($f.FullName)" }
  foreach ($f in ($Plan.Delete | Sort-Object Name)) { "DELETE $($f.FullName)" }
  "BACKUPS keep $($Plan.Keep.Count) file(s), $(& $gb $Plan.Keep); older $($Plan.Delete.Count) file(s), $(& $gb $Plan.Delete)"
}

# Writes the plan; deletes only without -DryRun and with a green report. Returns the exit code:
# 0 done (or dry run), 1 a file could not be deleted, 6 refused (no green release check).
function Invoke-PruneBackups([string]$Dir, [string]$Report, [bool]$DryRun) {
  $plan = Get-LibraryBackupPlan $Dir
  Get-BackupLines $plan | Write-Host
  if ($DryRun) { Write-Host 'DRY RUN: nothing was deleted'; return 0 }
  if ($plan.Delete.Count -eq 0) { return 0 }
  $why = Get-ReleaseCheckProblem $Report $plan
  if ($why -ne '') { Write-Host "PRUNE REFUSED, nothing was deleted: $why"; return 6 }
  $left = 0
  foreach ($f in $plan.Delete) {
    try { [IO.File]::Delete($f.FullName); Write-Host "deleted $($f.Name)" }
    catch { $left++; Write-Host "LEFT $($f.FullName): $($_.Exception.InnerException.Message ?? $_.Exception.Message)" }
  }
  Write-Host "PRUNE deleted $($plan.Delete.Count - $left) file(s), left $left"
  return [int]($left -gt 0)
}
