<#
  HermeticEngine.ps1 -- 150 H1 item 1. Dot-source, then: $Exe = Get-HermeticEngine $Exe
  A machine drag-lint.json beside the exe names the real platform libraries and outranks a
  guard's fixtures. Get-HermeticEngine returns $Exe untouched when no drag-lint.json sits
  beside it; otherwise it returns an engine copy WITHOUT the manifest (exe, dlls, rules\)
  in %TEMP%\drag-lint-hermetic\<key>, cached by exe size+mtime + rules\ count/size/newest mtime, shared by every guard (keeps the newest 3 keys, H01)
  (built in a private dir, then moved into place, so parallel guards do not race).
  TEMPISO 1.70: every caller leases its entry (an empty lease-<pid> file in it) and the eviction skips an
  entry with a lease of a LIVE pid: with ~18 lanes on one machine each lane's engine is a key of its own,
  and another lane's eviction deleted the copy a running DLTester pointed at.
  -Root <dir>: a PRIVATE copy at <dir>\hermetic-engine, no shared cache, no eviction; the caller owns <dir>
  and deletes it (run_dltester.ps1 passes its per-run work folder).
#>
function Copy-EngineCompanions {
  param([string] $From, [string] $To)
  Get-ChildItem -LiteralPath $From -File | Where-Object { $_.Name -match '\.(exe|dll|castlib)$' -and $_.Name -notmatch '\.bak' } |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $To }
  if (Test-Path -LiteralPath (Join-Path $From 'rules')) { Copy-Item -LiteralPath (Join-Path $From 'rules') -Destination $To -Recurse }
}

# 1.71: the copy is always called drag-lint.exe. When the caller named another file (<dir>\other.exe), THAT file becomes it;
# before, the folder's own drag-lint.exe was returned and the run judged another engine without a word.
function Copy-NamedEngine {
  param([string] $Src, [string] $To)
  if ((Split-Path -Leaf $Src) -ne 'drag-lint.exe') { Copy-Item -LiteralPath $Src -Destination (Join-Path $To 'drag-lint.exe') -Force }
}

function Test-HermeticLeaseLive {
  param([string] $Entry)
  foreach ($l in @(Get-ChildItem -LiteralPath $Entry -File -Filter 'lease-*' -ErrorAction SilentlyContinue)) {
    $n = 0
    if ([int]::TryParse($l.Name.Substring(6), [ref]$n) -and (Get-Process -Id $n -ErrorAction SilentlyContinue)) { return $true }
  }
  return $false
}

function Get-HermeticEngine {
  param([Parameter(Mandatory)][string] $Exe, [string] $Root = '')
  $src = (Resolve-Path -LiteralPath $Exe).Path
  $dir = Split-Path -Parent $src
  if (-not (Test-Path -LiteralPath (Join-Path $dir 'drag-lint.json'))) { return $src }
  if ($Root) {
    $own = Join-Path $Root 'hermetic-engine'
    if (-not (Test-Path -LiteralPath (Join-Path $own 'drag-lint.exe'))) {
      [IO.Directory]::CreateDirectory($own) | Out-Null
      Copy-EngineCompanions $dir $own
      Copy-NamedEngine $src $own
    }
    $ownExe = Join-Path $own 'drag-lint.exe'
    if (-not (Test-Path -LiteralPath $ownExe)) { throw "Get-HermeticEngine: no engine copy at $ownExe (made from $src)" }
    return $ownExe
  }
  $fi  = Get-Item -LiteralPath $src
  # rules\ is part of the key (RMU FOUND, v151): a rules\*.scm edit beside the SAME exe must
  # not be served from a cache built with the old rule files.
  $rf  = @(Get-ChildItem -LiteralPath (Join-Path $dir 'rules') -File -Recurse -ErrorAction SilentlyContinue)
  $rk  = '{0}-{1}-{2}' -f $rf.Count, ($rf | Measure-Object -Property Length -Sum).Sum, [long](($rf | ForEach-Object { $_.LastWriteTimeUtc.Ticks } | Measure-Object -Maximum).Maximum)
  $key = '{0}-{1}-r{2}' -f $fi.Length, $fi.LastWriteTimeUtc.Ticks, $rk
  if ($fi.Name -ne 'drag-lint.exe') { $key += '-' + $fi.BaseName }  # never an entry made from the drag-lint.exe beside it
  $root = Join-Path ([IO.Path]::GetTempPath()) 'drag-lint-hermetic'
  $dest = Join-Path $root $key
  $out  = Join-Path $dest 'drag-lint.exe'
  $lease = 'lease-' + $PID
  # Lease BEFORE the existence check: an eviction that runs between the check and the lease would delete a hit.
  if (Test-Path -LiteralPath $dest) { try { [IO.File]::WriteAllText((Join-Path $dest $lease), '') } catch { $null = $_ } }
  # 1.52.3 TESTS-ENV: an entry can be INCOMPLETE (a parallel H01 eviction that hit locked files
  # leaves a half-deleted dir whose exe survives): the cached exe then dies 0xC0000135 and the
  # runners only print "index failed". Heal: copy back every companion the source dir has and the
  # entry lacks (exe/dll/castlib by name, every rules\ file by relative path); a copy that fails is skipped, never thrown.
  if (Test-Path -LiteralPath $out) {
    $want = @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name -match '\.(exe|dll|castlib)$' -and $_.Name -notmatch '\.bak' })
    foreach ($w in $want) {
      if (-not (Test-Path -LiteralPath (Join-Path $dest $w.Name))) {
        try { Copy-Item -LiteralPath $w.FullName -Destination $dest -ErrorAction Stop } catch { $null = $_ }
      }
    }
    $rsrc = Join-Path $dir 'rules'
    if (Test-Path -LiteralPath $rsrc) {
      foreach ($rf2 in @(Get-ChildItem -LiteralPath $rsrc -File -Recurse)) {
        $rel = $rf2.FullName.Substring($rsrc.Length).TrimStart('\')
        $dst = Join-Path (Join-Path $dest 'rules') $rel
        if (-not (Test-Path -LiteralPath $dst)) {
          try { [IO.Directory]::CreateDirectory((Split-Path -Parent $dst)) | Out-Null; Copy-Item -LiteralPath $rf2.FullName -Destination $dst -ErrorAction Stop } catch { $null = $_ }
        }
      }
    }
    return $out
  }
  # 1.69: an entry WITHOUT its exe blocks the move below, and this function then returned a path that is not there. Clear it first.
  if (Test-Path -LiteralPath $dest) { try { [IO.Directory]::Delete($dest, $true) } catch { $null = $_ } }
  [IO.Directory]::CreateDirectory($root) | Out-Null
  $tmp = Join-Path $root ('tmp-' + [guid]::NewGuid().ToString('N'))
  [IO.Directory]::CreateDirectory($tmp) | Out-Null
  Copy-EngineCompanions $dir $tmp
  Copy-NamedEngine $src $tmp
  [IO.File]::WriteAllText((Join-Path $tmp $lease), '')
  try { [IO.Directory]::Move($tmp, $dest) } catch { [IO.Directory]::Delete($tmp, $true) }
  if (Test-Path -LiteralPath $dest) { try { [IO.File]::WriteAllText((Join-Path $dest $lease), '') } catch { $null = $_ } }
  if (-not (Test-Path -LiteralPath $out)) { throw "Get-HermeticEngine: no engine copy at $out (made from $src); another engine must not stand in for it" }
  # H01: every engine rebuild adds a ~100 MB key dir; keep the newest 3 (by creation), evict the rest -- but never an
  # entry a live process leased (TEMPISO 1.70: an engine file is not locked between two runs, so "in use = locked" was false).
  @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'tmp-*' } |
    Sort-Object CreationTimeUtc -Descending | Select-Object -Skip 3 | Where-Object { -not (Test-HermeticLeaseLive $_.FullName) }) | ForEach-Object {
      try { [IO.Directory]::Delete($_.FullName, $true) } catch { $null = $_ }
    }
  return $out
}

# LENG v158: every engine launched from a guard that dot-sources this helper runs in no-hard-error-popup mode (a missing DLL = exit code, not a dialog).
$dlEc = Join-Path $PSScriptRoot 'EngineCompanions.ps1'; if (Test-Path -LiteralPath $dlEc) { . $dlEc; [void](Set-NoErrorPopup) }
