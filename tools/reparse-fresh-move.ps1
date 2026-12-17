<#
  reparse-fresh-move.ps1 -- dot-sourced by tools\reparse-libraries.ps1 (-Fresh).

  Move-LibraryAside moves <db>, <db>-wal and <db>-shm to <db>.before-fresh*. When an
  editor holds the library open (SQLite opens without FILE_SHARE_DELETE, so the
  rename is refused) it writes the engine hold -- `drag-lint ide-release`, which the
  Delphi IDE plugin AND, since v158 RC-4, the VS Code extension obey by stopping
  their language server -- retries the move while they stand down, and clears the
  hold when it is done, moved or not. Before v158 -Fresh tried once and refused
  (2026-11-29 00:5x: a VS Code server held both library files).

  A half move is always undone: the library is either wholly aside or wholly back.
#>

function Move-LibraryFilesOnce([string]$Db, [string]$Aside) {
  try {
    foreach ($suffix in @('', '-wal', '-shm')) {
      if (Test-Path -LiteralPath "$Db$suffix") { [IO.File]::Move("$Db$suffix", "$Aside$suffix") }
    }
    return ''
  } catch {
    $why = $_.Exception.Message
    foreach ($suffix in @('', '-wal', '-shm')) {   # undo a half move
      if ((Test-Path -LiteralPath "$Aside$suffix") -and -not (Test-Path -LiteralPath "$Db$suffix")) { [IO.File]::Move("$Aside$suffix", "$Db$suffix") }
    }
    return $why
  }
}

function Move-LibraryAside {
  param(
    [Parameter(Mandatory)][string]$LibraryDb,
    [Parameter(Mandatory)][string]$Engine,
    [int]$HoldSeconds = 900,   # the hold only has to outlast the retries; it is cleared after them
    [int]$WaitSec = 90,        # the editors poll the hold every few seconds, then stop their server
    [int]$RetryMs = 2000
  )
  $aside = "$LibraryDb.before-fresh"
  $why = Move-LibraryFilesOnce $LibraryDb $aside
  if ($why -eq '') { return [pscustomobject]@{ Moved = $true; Held = $false; Error = '' } }
  # v159 HOLD: an OWNED hold, so the resume below ends only this run's hold -- never one a build or the owner holds.
  # An engine older than v159 refuses --owner (exit 3): fall back to the bare hold and the bare resume it knows.
  $owner = "reparse-fresh-$PID"
  & $Engine ide-release --seconds $HoldSeconds --owner $owner 2>$null | Out-Null
  $owned = ($LASTEXITCODE -eq 0)
  if (-not $owned) { & $Engine ide-release --seconds $HoldSeconds 2>$null | Out-Null }
  try {
    $t0 = Get-Date
    while (((Get-Date) - $t0).TotalSeconds -lt $WaitSec) {
      Start-Sleep -Milliseconds $RetryMs
      $why = Move-LibraryFilesOnce $LibraryDb $aside
      if ($why -eq '') { return [pscustomobject]@{ Moved = $true; Held = $true; Error = '' } }
    }
    return [pscustomobject]@{ Moved = $false; Held = $true; Error = $why }
  } finally {
    if ($owned) { & $Engine ide-release --resume --owner $owner 2>$null | Out-Null } else { & $Engine ide-release --resume 2>$null | Out-Null }
  }
}

# 1.69.1 DOCS-HOUSE2: a <db>.before-fresh is the rollback of ONE re-parse. A re-run with the same -OutDir
# resumes that run; a file left by an EARLIER re-parse (2026-12-16: a 12-04 leftover made both libraries
# re-parse in place) must not be mistaken for it. Move-LibraryAside's caller writes a marker in -OutDir
# (the aside path + its LastWriteTimeUtc ticks, which a move keeps); no marker, or a marker for another
# file, is a leftover.
function Get-FreshMarkerPath([string]$Db, [string]$OutDir) {
  Join-Path $OutDir ('fresh-' + (Split-Path -Leaf $Db) + '.marker')
}

function Write-FreshMarker([string]$Db, [string]$OutDir) {
  $aside = "$Db.before-fresh"
  $ticks = (Get-Item -LiteralPath $aside).LastWriteTimeUtc.Ticks
  [IO.File]::WriteAllText((Get-FreshMarkerPath $Db $OutDir), "$aside`r`n$ticks`r`n", (New-Object Text.ASCIIEncoding))
}

# 'none' = no .before-fresh; 'resume' = this -OutDir's run moved it; 'leftover' = anything else.
function Get-FreshAsideState([string]$Db, [string]$OutDir) {
  $aside = "$Db.before-fresh"
  if (-not (Test-Path -LiteralPath $aside)) { return 'none' }
  $marker = Get-FreshMarkerPath $Db $OutDir
  if (-not (Test-Path -LiteralPath $marker)) { return 'leftover' }
  $lines = @([IO.File]::ReadAllLines($marker))
  if ($lines.Count -lt 2) { return 'leftover' }
  $ticks = (Get-Item -LiteralPath $aside).LastWriteTimeUtc.Ticks
  if ($lines[0] -eq $aside -and $lines[1] -eq "$ticks") { return 'resume' }
  return 'leftover'
}
