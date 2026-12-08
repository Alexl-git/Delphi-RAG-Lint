# Driven GUI check for the engine progress window (feat/engine-1206-adoption, Task 4,
# 2026-09-30; re-load check job C6): a slow property-tree load shows TEngineWaitForm, one Cancel closes it and
# stops the WHOLE block load (no second window for the To tree), and a fast load shows
# nothing at all. Section 3 (N7/N11): a Save (File|Save by menu path, and a real Ctrl+S) issued under the
# progress window is refused and reported, not run or queued; the book stays byte-identical.
# Usage: pwsh -File drive-engine-wait.ps1 -Exe <path\ConvRulesEditor.exe>  (put a frozen drag-lint.exe beside it).
# Writes its fixture books under a fresh %TEMP%\enginewait-<id> folder and deletes it on exit.
param([string]$Exe, [string]$ProjectDb = 'C:\Projects\DB\ORM3\CLIENT\_D-RAG\Micronite2027.sqlite')
Add-Type -TypeDefinition @'
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class W {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc p, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", EntryPoint="SendMessageW")] public static extern IntPtr Send(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendS(IntPtr h, uint m, IntPtr w, string l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, EntryPoint="SendMessageW")] public static extern IntPtr SendSB(IntPtr h, uint m, IntPtr w, StringBuilder l);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool i, uint pid);
  [DllImport("kernel32.dll")] static extern IntPtr VirtualAllocEx(IntPtr p, IntPtr a, UIntPtr s, uint t, uint pr);
  [DllImport("kernel32.dll")] static extern bool VirtualFreeEx(IntPtr p, IntPtr a, UIntPtr s, uint t);
  [DllImport("kernel32.dll")] static extern bool ReadProcessMemory(IntPtr p, IntPtr a, byte[] b, UIntPtr s, out UIntPtr got);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public struct RECT { public int L, T, R, B; }
  public static List<IntPtr> Tops(uint pid) { var r = new List<IntPtr>(); EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) r.Add(h); return true; }, IntPtr.Zero); return r; }
  public static List<IntPtr> Kids(IntPtr parent) { var r = new List<IntPtr>(); EnumChildWindows(parent, (h, l) => { r.Add(h); return true; }, IntPtr.Zero); return r; }
  public static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
  // Two messages (length, then text) race a status written in between: read with slack, then re-read until two reads agree.
  static string TxtOnce(IntPtr h) { int n = (int)Send(h, 0x000E, IntPtr.Zero, IntPtr.Zero); int cap = n + 1024; var s = new StringBuilder(cap); SendSB(h, 0x000D, (IntPtr)cap, s); return s.ToString(); }
  public static string Txt(IntPtr h) { string p = TxtOnce(h); for (int i = 0; i < 5; i++) { string c = TxtOnce(h); if (c == p) return c; p = c; } return p; }
  public static int Top(IntPtr h) { RECT r; GetWindowRect(h, out r); return r.T; }
  public static int Left(IntPtr h) { RECT r; GetWindowRect(h, out r); return r.L; }
  [DllImport("kernel32.dll")] static extern bool WriteProcessMemory(IntPtr p, IntPtr a, byte[] b, UIntPtr s, out UIntPtr put);
  /* Click the page-control tab captioned NAME: TCM_GETITEMW for each tab's text
     and TCM_GETITEMRECT for its rectangle, both through the editor's memory. */
  public static bool ClickTab(IntPtr main, string name) {
    uint pid; GetWindowThreadProcessId(main, out pid);
    IntPtr hp = OpenProcess(0x0438, false, pid);
    IntPtr mem = VirtualAllocEx(hp, IntPtr.Zero, (UIntPtr)1024, 0x3000, 0x04);
    try {
      foreach (var tc in Kids(main)) {
        if (Cls(tc) != "TPageControl") continue;
        int n = (int)Send(tc, 0x1304, IntPtr.Zero, IntPtr.Zero);
        for (int i = 0; i < n; i++) {
          var item = new byte[40];
          BitConverter.GetBytes(1).CopyTo(item, 0);
          BitConverter.GetBytes((long)mem + 512).CopyTo(item, 16);
          BitConverter.GetBytes(120).CopyTo(item, 24);
          UIntPtr io; WriteProcessMemory(hp, mem, item, (UIntPtr)40, out io);
          Send(tc, 0x133C, (IntPtr)i, mem);
          var txt = new byte[240]; ReadProcessMemory(hp, mem + 512, txt, (UIntPtr)240, out io);
          string cap = Encoding.Unicode.GetString(txt); int z = cap.IndexOf('\0'); if (z >= 0) cap = cap.Substring(0, z);
          if (cap != name) continue;
          Send(tc, 0x130A, (IntPtr)i, mem);
          var rc = new byte[16]; ReadProcessMemory(hp, mem, rc, (UIntPtr)16, out io);
          int x = (BitConverter.ToInt32(rc, 0) + BitConverter.ToInt32(rc, 8)) / 2, y = (BitConverter.ToInt32(rc, 4) + BitConverter.ToInt32(rc, 12)) / 2;
          IntPtr lp = (IntPtr)((y << 16) | (x & 0xFFFF));
          PostMessage(tc, 0x0201, (IntPtr)1, lp); PostMessage(tc, 0x0202, IntPtr.Zero, lp);
          return true;
        }
      }
      return false;
    } finally { VirtualFreeEx(hp, mem, UIntPtr.Zero, 0x8000); CloseHandle(hp); }
  }
  /* Unit-list rows (2026-09-29, the row-is-the-Old-unit fix). A report-view list
     view keeps its text in the editor's memory: LVITEMW (x64 layout: iSubItem @8,
     state @12, stateMask @16, pszText @24, cchTextMax @32) is written there, the
     message is sent, and the answer is read back. */
  [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref PT p);
  public struct PT { public int X, Y; }
  [DllImport("user32.dll")] public static extern int GetMenuItemCount(IntPtr m);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern int GetMenuStringW(IntPtr m, uint id, StringBuilder s, int n, uint flags);
  [DllImport("user32.dll")] static extern uint GetMenuState(IntPtr m, uint id, uint flags);
  public static string[] Column(IntPtr lv, int sub) {
    uint pid; GetWindowThreadProcessId(lv, out pid);
    IntPtr hp = OpenProcess(0x0438, false, pid);
    IntPtr mem = VirtualAllocEx(hp, IntPtr.Zero, (UIntPtr)2048, 0x3000, 0x04);
    try {
      int n = (int)Send(lv, 0x1004, IntPtr.Zero, IntPtr.Zero);
      var r = new string[n];
      for (int i = 0; i < n; i++) {
        var item = new byte[88];
        BitConverter.GetBytes(sub).CopyTo(item, 8);
        BitConverter.GetBytes((long)mem + 512).CopyTo(item, 24);
        BitConverter.GetBytes(500).CopyTo(item, 32);
        UIntPtr io; WriteProcessMemory(hp, mem, item, (UIntPtr)88, out io);
        int len = (int)Send(lv, 0x1073, (IntPtr)i, mem);
        var t = new byte[Math.Max(0, len) * 2]; ReadProcessMemory(hp, mem + 512, t, (UIntPtr)t.Length, out io);
        r[i] = Encoding.Unicode.GetString(t);
      }
      return r;
    } finally { VirtualFreeEx(hp, mem, UIntPtr.Zero, 0x8000); CloseHandle(hp); }
  }
  static void SetState(IntPtr hp, IntPtr mem, IntPtr lv, int idx, int state) {
    var item = new byte[88];
    BitConverter.GetBytes(state).CopyTo(item, 12);
    BitConverter.GetBytes(3).CopyTo(item, 16);
    UIntPtr io; WriteProcessMemory(hp, mem, item, (UIntPtr)88, out io);
    Send(lv, 0x102B, (IntPtr)idx, mem);
  }
  /* Exactly row IDX selected and focused, as a left click leaves it (-1 = none). */
  public static void SelectRow(IntPtr lv, int idx) {
    uint pid; GetWindowThreadProcessId(lv, out pid);
    IntPtr hp = OpenProcess(0x0438, false, pid);
    IntPtr mem = VirtualAllocEx(hp, IntPtr.Zero, (UIntPtr)256, 0x3000, 0x04);
    try { SetState(hp, mem, lv, -1, 0); if (idx >= 0) SetState(hp, mem, lv, idx, 3); }
    finally { VirtualFreeEx(hp, mem, UIntPtr.Zero, 0x8000); CloseHandle(hp); }
  }
  /* WM_CONTEXTMENU lParam for the middle of row IDX, in SCREEN coordinates. */
  public static IntPtr RowScreenPoint(IntPtr lv, int idx) {
    uint pid; GetWindowThreadProcessId(lv, out pid);
    IntPtr hp = OpenProcess(0x0438, false, pid);
    IntPtr mem = VirtualAllocEx(hp, IntPtr.Zero, (UIntPtr)256, 0x3000, 0x04);
    try {
      var rc = new byte[16]; UIntPtr io; WriteProcessMemory(hp, mem, rc, (UIntPtr)16, out io);
      Send(lv, 0x100E, (IntPtr)idx, mem);
      ReadProcessMemory(hp, mem, rc, (UIntPtr)16, out io);
      var p = new PT { X = (BitConverter.ToInt32(rc, 0) + BitConverter.ToInt32(rc, 8)) / 2, Y = (BitConverter.ToInt32(rc, 4) + BitConverter.ToInt32(rc, 12)) / 2 };
      ClientToScreen(lv, ref p);
      return (IntPtr)((p.Y << 16) | (p.X & 0xFFFF));
    } finally { VirtualFreeEx(hp, mem, UIntPtr.Zero, 0x8000); CloseHandle(hp); }
  }
  /* The open popup menu's items ('#32768' window, MN_GETHMENU), '&' removed; a
     grayed / disabled item is prefixed '[off] '. */
  public static string[] MenuItems(IntPtr menuWnd) {
    IntPtr hm = Send(menuWnd, 0x01E1, IntPtr.Zero, IntPtr.Zero);
    int n = GetMenuItemCount(hm);
    var r = new string[Math.Max(0, n)];
    for (int i = 0; i < n; i++) {
      var s = new StringBuilder(256); GetMenuStringW(hm, (uint)i, s, 256, 0x400);
      uint st = GetMenuState(hm, (uint)i, 0x400);
      r[i] = ((st & 0x3) != 0 ? "[off] " : "") + s.ToString().Replace("&", "");
    }
    return r;
  }
  [DllImport("user32.dll")] static extern IntPtr GetMenu(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetSubMenu(IntPtr m, int pos);
  [DllImport("user32.dll")] static extern uint GetMenuItemID(IntPtr m, int pos);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint RegisterWindowMessage(string name);
  /* The main menu's HMENU. A VCL style detaches the native menu from the window
     (GetMenu -> 0) and paints its own bar, so the editor answers the registered
     message 'ConvRulesEditor.MainMenuHandle' (MAIN_MENU_QUERY_MSG) with it. */
  static IntPtr MenuOf(IntPtr main) {
    IntPtr m = GetMenu(main);
    return m != IntPtr.Zero ? m : Send(main, RegisterWindowMessage("ConvRulesEditor.MainMenuHandle"), IntPtr.Zero, IntPtr.Zero);
  }
  /* A main-menu caption without its '&' hot-key markers and without the
     TAB-separated shortcut text VCL appends ("Save\tCtrl+S" -> "Save"). */
  static string Clean(IntPtr m, int i) {
    var s = new StringBuilder(256); GetMenuStringW(m, (uint)i, s, 256, 0x400);
    string t = s.ToString().Replace("&", ""); int tab = t.IndexOf('\t');
    return tab >= 0 ? t.Substring(0, tab) : t;
  }
  /* "Top|Item" -> post the item's WM_COMMAND to the main form, exactly what a
     click sends. VCL's TMenuItem.Click ignores a disabled item. */
  public static bool InvokeMenu(IntPtr main, string path) {
    var parts = path.Split('|'); IntPtr m = MenuOf(main);
    for (int p = 0; p < parts.Length; p++) {
      int n = GetMenuItemCount(m), hit = -1;
      for (int i = 0; i < n; i++) if (Clean(m, i) == parts[p]) { hit = i; break; }
      if (hit < 0) return false;
      if (p == parts.Length - 1) { uint id = GetMenuItemID(m, hit); PostMessage(main, 0x0111, (IntPtr)id, IntPtr.Zero); return true; }
      m = GetSubMenu(m, hit);
    }
    return false;
  }
  public static string MenuCaptions(IntPtr main) {
    var sb = new StringBuilder(); IntPtr bar = MenuOf(main);
    for (int t = 0; t < GetMenuItemCount(bar); t++) {
      IntPtr sub = GetSubMenu(bar, t);
      for (int i = 0; sub != IntPtr.Zero && i < GetMenuItemCount(sub); i++) sb.Append(Clean(bar, t)).Append('|').Append(Clean(sub, i)).Append(" ; ");
    }
    return sb.ToString();
  }
}
'@
$script:pass = 0; $script:fail = 0
trap { $script:fail++; "FAIL  driver.crash  $($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]"; "driver crashed: $script:pass pass / $script:fail fail"; exit 1 }
. "$PSScriptRoot\vcl-atoms.ps1"; 'NOTE  ' + (VclAtomsReclaim)   # ATOMLOCK: start from a reclaimed atom table (idempotent)
$script:skip = 0
function Skip($name, $why) { $script:skip++; "SKIP  $name  ($why)" }
function Check($name, $cond, $detail = '') { if ($cond -and $env:DRIVE_FORCE_FAIL -ne $name) { $script:pass++; "PASS  $name  $detail" } else { $script:fail++; "FAIL  $name  $detail" } }
function Forms($procId) { @([W]::Tops($procId) | Where-Object { [W]::Cls($_) -notin 'TApplication', 'THintWindow' }) }
function WaitFor($procId, $caption, $sec) { $t0 = Get-Date; while (((Get-Date) - $t0).TotalSeconds -lt $sec) { foreach ($h in [W]::Tops($procId)) { if ([W]::Txt($h) -eq $caption) { return $h } }; Start-Sleep -Milliseconds 250 }; return [IntPtr]::Zero }
function WaitCls($procId, $cls, $sec) { $t0 = Get-Date; do { foreach ($h in [W]::Tops($procId)) { if ([W]::Cls($h) -eq $cls) { return $h } }; if (((Get-Date) - $t0).TotalSeconds -ge $sec) { break }; Start-Sleep -Milliseconds 250 } while ($true); return [IntPtr]::Zero }
function TopsNow($procId) { (Forms $procId | ForEach-Object { $h = $_; $s = '{0}/{1}' -f [W]::Cls($h), [W]::Txt($h); if ([W]::Cls($h) -eq '#32770') { $s += ' [' + ((Find $h 'Static' $null | ForEach-Object { [W]::Txt($_) } | Where-Object { $_ }) -join ' ') + ']' }; $s }) -join ' | ' }
function Find($parent, $cls, $text) { [W]::Kids($parent) | Where-Object { [W]::Cls($_) -eq $cls -and ($text -eq $null -or [W]::Txt($_) -eq $text) } }
function SetText($h, $s) { [void][W]::SendS($h, 0x000C, [IntPtr]::Zero, $s) }
function Click($h) { [void][W]::PostMessage($h, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero) }
# ListTexts / DblClickRow: copied verbatim from drive-owning-open.ps1.
function ListTexts($lb) { $n = [int][W]::Send($lb, 0x018B, [IntPtr]::Zero, [IntPtr]::Zero); @(for ($i = 0; $i -lt $n; $i++) { $sb = New-Object System.Text.StringBuilder 512; [void][W]::SendSB($lb, 0x0189, [IntPtr]$i, $sb); $sb.ToString() }) }
# A real double-click on row IDX of a list box: LB_GETITEMRECT for the row, then the
# mouse messages a user's double-click sends, at the row's right-hand text area
# (clear of the check box, which a click would toggle).
function DblClickRow($lb, $idx) {
  $r = New-Object W+RECT
  [void][W]::GetWindowRect($lb, [ref]$r)
  $x = [int](($r.R - $r.L) - 40); $y = 9 + 18 * $idx   # ItemHeight = 18
  $lp = [IntPtr](($y -shl 16) -bor ($x -band 0xFFFF))
  [void][W]::PostMessage($lb, 0x0201, [IntPtr]1, $lp); [void][W]::PostMessage($lb, 0x0202, [IntPtr]::Zero, $lp)
  [void][W]::PostMessage($lb, 0x0203, [IntPtr]1, $lp); [void][W]::PostMessage($lb, 0x0202, [IntPtr]::Zero, $lp)
}

# Engine children started by the editor, counted by a background thread that
# polls every millisecond or so: a proptree on an unknown class lives ~60 ms, which
# a PowerShell polling loop missed in 1 of 3 runs. Only processes whose image is
# the drag-lint.exe beside the editor count, so other sessions' engines do not.
Add-Type -TypeDefinition @"
using System; using System.Text; using System.Threading; using System.Diagnostics;
using System.Collections.Generic; using System.Runtime.InteropServices;
public static class ChildWatch {
  [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool i, int pid);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr h, int f, StringBuilder s, ref int n);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr h, out long c, out long e, out long k, out long u);
  static volatile bool run; static Thread th; static HashSet<int> seen; static List<IntPtr> hits;
  static string Image(IntPtr h) { var s = new StringBuilder(1024); int n = 1024; return QueryFullProcessImageNameW(h, 0, s, ref n) ? s.ToString() : ""; }
  static int[] Ids() { var ps = Process.GetProcessesByName("drag-lint"); var r = new int[ps.Length]; for (int i = 0; i < ps.Length; i++) { r[i] = ps[i].Id; ps[i].Dispose(); } return r; }
  // A hit's handle stays open until Lifetimes(): it keeps the exit time readable after the child is gone.
  public static void Start(string exe) {
    seen = new HashSet<int>(Ids()); hits = new List<IntPtr>(); run = true;
    th = new Thread(() => { while (run) { foreach (int id in Ids()) if (seen.Add(id)) { IntPtr h = OpenProcess(0x1000, false, id); if (h == IntPtr.Zero) continue; if (string.Equals(Image(h), exe, StringComparison.OrdinalIgnoreCase)) hits.Add(h); else CloseHandle(h); } Thread.Sleep(1); } });
    th.IsBackground = true; th.Start();
  }
  public static int Stop() { run = false; th.Join(); return hits.Count; }
  // Wall-clock life of each hit in ms (creation to exit; to now when still running); closes the handles.
  public static long[] Lifetimes() {
    var r = new long[hits.Count];
    for (int i = 0; i < hits.Count; i++) { long c, e, k, u; r[i] = -1; if (GetProcessTimes(hits[i], out c, out e, out k, out u)) { if (e == 0) e = DateTime.UtcNow.ToFileTimeUtc(); r[i] = (e - c) / 10000; } CloseHandle(hits[i]); }
    hits.Clear(); return r;
  }
}
"@
$tmp = Join-Path $env:TEMP ('enginewait-' + [guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($tmp) | Out-Null
$slow = Join-Path $tmp 'Slow.rules'
# TcxButton -> TcxButton: measured ~7 s per tree on the 1.20.3 pin (well over the 400 ms show delay).
[IO.File]::WriteAllText($slow, "#convert TcxButton -> TcxButton`r`n#link Caption <- Caption`r`n", [Text.Encoding]::ASCII)
$fast = Join-Path $tmp 'Fast.rules'
# A From-only rule whose class resolves nowhere: ONE proptree call, measured 58-93 ms
# in the editor on the 1.20.3 pin (5 of 5 runs, 2026-09-30). Written with a unit
# suffix because the plain From-only form (`#convert X -> `) lost its From type on
# reload until 2026-10-05 (ParseLine trimmed away the arrow's space; fixed, guarded
# by model.convert.from.only.roundtrip); the measured form is kept. A two-class rule
# (X -> Y) makes TWO calls, and the second one measured 533-748 ms in 3 of 5 runs.
# Since job C6 the bare From name is first resolved by a `query` (0.5-1.2 s) inside
# the progress window's runner, so the FIRST load of a bare name may show the window.
# The editor caches that answer for the session; a second rule (TOtherXyz) lets the
# driver move off the block and back, so the RE-load is the one that must be fast.
[IO.File]::WriteAllText($fast, "#convert TNoSuchClassXyz -> , NoSuchUnitXyz`r`n#link Caption <- Caption`r`n#convert TOtherXyz -> , NoSuchUnitXyz`r`n#link Caption <- Caption`r`n", [Text.Encoding]::ASCII)
# Opening a book selects no rule, so nothing loads on its own. A form holding the
# class puts it in the Classes list; a double-click on that row is the user's
# "open this class's rule", which loads the grid (FormTypeDblClick).
$dfm = Join-Path $tmp 'Fx.dfm'
[IO.File]::WriteAllText($dfm, "object Fx: TFx`r`n  object B1: TcxButton`r`n  end`r`n  object N1: TNoSuchClassXyz`r`n  end`r`n  object N2: TOtherXyz`r`n  end`r`nend`r`n", [Text.Encoding]::ASCII)

function StatusText($main) { (@(Find $main 'TStatusBar' $null) | ForEach-Object { [W]::Txt($_) }) -join ' | ' }

# Double-click the Classes row for CLS; '' when done, else why not.
function OpenClass($main, $cls) {
  [void][W]::ClickTab($main, 'Classes'); Start-Sleep -Milliseconds 500
  # the Work list tab's filter is a TCheckListBox too (its items include 'unmapped'): skip it
  $lb = @(Find $main 'TCheckListBox' $null | Where-Object { (ListTexts $_) -notcontains 'unmapped' })[0]
  if ($null -eq $lb) { return 'no Classes list' }
  $rows = ListTexts $lb
  $row = -1; for ($i = 0; $i -lt $rows.Count; $i++) { if ($rows[$i] -match "\b$cls\b") { $row = $i; break } }
  if ($row -lt 0) { return "no $cls row (rows: $($rows -join ' | '))" }
  DblClickRow $lb $row
  return ''
}

# STARTUP2: a --form start-up loads the TControl / TComponent / TPersistent class sets behind the progress window
# (~6 s), and the editor REFUSES a click or menu command made meanwhile (N7/N11 InputGate). Wait until it is idle:
# no progress window, the main window enabled, and 'ConvRulesEditor.Busy' answering idle, on 2 s of polls.
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class SU {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint RegisterWindowMessage(string s);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr h);
  /* 2 = busy, 1 = idle, 0 = an editor without the query. No answer within 500 ms = blocked = busy. */
  public static bool Busy(IntPtr main) {
    uint msg = RegisterWindowMessage("ConvRulesEditor.Busy"); IntPtr r;
    if (SendMessageTimeout(main, msg, IntPtr.Zero, IntPtr.Zero, 2, 500, out r) == IntPtr.Zero) return true;
    return (long)r == 2;
  }
}
"@
function WaitStartIdle($procId, $main, $sec) {
  $t0 = Get-Date; $idleSince = $null
  while (((Get-Date) - $t0).TotalSeconds -lt $sec) {
    $busy = (@([W]::Tops($procId) | Where-Object { [W]::Cls($_) -eq 'TEngineWaitForm' }).Count -gt 0) -or -not [SU]::IsWindowEnabled($main) -or [SU]::Busy($main)
    if ($busy) { $idleSince = $null } elseif ($null -eq $idleSince) { $idleSince = Get-Date } elseif (((Get-Date) - $idleSince).TotalSeconds -ge 2) { return $true }
    Start-Sleep -Milliseconds 250
  }
  return $false
}
# --- 1. slow load: the window appears, Cancel stops the WHOLE load ---
$p = Start-Process $Exe -ArgumentList "`"$slow`" --form `"$dfm`" --project-db `"$ProjectDb`"" -PassThru
try {
  $main = WaitCls $p.Id 'TConvRulesForm' 30
  Check 'wait.main' ($main -ne [IntPtr]::Zero)
  # The start-up's own class-set window is not the one under test: the window must be the TcxButton load's.
  if (-not (WaitStartIdle $p.Id $main 90)) { "INFO  start-up: the editor was still busy after 90 s" }
  Start-Sleep -Seconds 2
  $e = OpenClass $main 'TcxButton'
  $dlg = WaitCls $p.Id 'TEngineWaitForm' 20
  # Positive control for section 2: the FIRST (uncached) load of the slow class shows
  # the window -- the cache must not have hidden it.
  Check 'wait.window.appears' ($dlg -ne [IntPtr]::Zero) $e
  $btn = @(Find $dlg 'TButton' 'Cancel')[0]
  Check 'wait.cancel.button' ($btn -ne $null)
  $t0 = Get-Date
  if ($btn -ne $null) { Click $btn }
  $gone = $false
  while (((Get-Date) - $t0).TotalSeconds -lt 10) { if (-not (@([W]::Tops($p.Id)) -contains $dlg)) { $gone = $true; break }; Start-Sleep -Milliseconds 100 }
  Check 'wait.cancel.closes' (($dlg -ne [IntPtr]::Zero) -and $gone) ("{0:n1} s" -f ((Get-Date) - $t0).TotalSeconds)
  $again = WaitCls $p.Id 'TEngineWaitForm' 3
  Check 'wait.cancel.stops.to.tree' (($dlg -ne [IntPtr]::Zero) -and ($again -eq [IntPtr]::Zero)) 'a second progress window appeared after Cancel (or none appeared at all)'
  $st = StatusText $main
  Check 'wait.cancel.status' ($st -match 'load cancelled') $st
  # The retry the status names must really load: a cancelled block is left NOT
  # loaded, so the same double-click starts the engine (and the window) again.
  $e = OpenClass $main 'TcxButton'
  $dlg2 = WaitCls $p.Id 'TEngineWaitForm' 20
  Check 'wait.retry.after.cancel' ($dlg2 -ne [IntPtr]::Zero) $e
  $btn2 = @(Find $dlg2 'TButton' 'Cancel')[0]
  if ($btn2 -ne $null) { Click $btn2 }
  $t0 = Get-Date
  while ((((Get-Date) - $t0).TotalSeconds -lt 3) -and (@([W]::Tops($p.Id)) -contains $dlg2)) { Start-Sleep -Milliseconds 100 }
} finally { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }

# --- 2. a RE-load of a cheap block shows no window ---
# The property that matters: the user clicks back to a rule already resolved in this
# session. Load the fast block once (it may show the window: its bare class name is
# resolved by a query -- not asserted), move to the other rule, come back, and the
# re-load must be under SHOW_DELAY_MS. Its engine children are counted by PID from
# the drag-lint.exe beside the editor: exactly ONE (proptree) proves the class-name
# query was answered from the cache, and >= 1 proves the engine really ran.
$engineExe = Join-Path (Split-Path $Exe) 'drag-lint.exe'
$p = Start-Process $Exe -ArgumentList "`"$fast`" --form `"$dfm`" --project-db `"$ProjectDb`"" -PassThru
try {
  $main = WaitCls $p.Id 'TConvRulesForm' 30
  Start-Sleep -Seconds 2
  # The editor's own start-up engine calls (the class lists: three `query
  # descendants` runs, ~1 s each on the shared box, started AFTER the window shows)
  # must be finished first: overlapping them made the fast load take >400 ms and
  # counted an extra child (measured 2026-09-30, Task 5 fix round 1).
  # Children are matched by parent PID AND a creation time after the editor started:
  # a process whose dead parent once had the editor's PID would otherwise hold
  # WaitIdle for its whole 60 s (the reused-PID trap, editor CLAUDE.md; D2).
  $edStart = $p.StartTime
  function Kids { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($p.Id)" | Where-Object { $_.CreationDate -ge $edStart }) }
  # WaitIdle notes a timeout and what was still running, so a FAIL names its cause.
  $script:idleNote = ''
  function WaitIdle($what) { $t1 = Get-Date; while (((Get-Date) - $t1).TotalSeconds -lt 60 -and ((Kids).Count -gt 0 -or ([W]::Tops($p.Id) | Where-Object { [W]::Cls($_) -eq 'TEngineWaitForm' }))) { Start-Sleep -Milliseconds 200 }; if (((Get-Date) - $t1).TotalSeconds -ge 60) { $script:idleNote += "; idle TIMEOUT after $what (still: " + ((Kids | ForEach-Object { '{0}#{1}' -f $_.Name, $_.ProcessId }) -join ',') + ')' }; Start-Sleep -Milliseconds 500 }
  WaitIdle 'start-up'
  # Wait on the CONDITION, not a sleep: WaitIdle alone can pass before a just-posted
  # double-click has started its engine call, so the next step overlapped it (D2: a
  # window "seen at 9 ms" belonged to the previous load). 'Loaded <cls>' in the status
  # bar is the editor's own end-of-load mark.
  function WaitLoaded($cls) { $t1 = Get-Date; while (((Get-Date) - $t1).TotalSeconds -lt 30) { if ((StatusText $main) -match "Loaded $cls") { break }; Start-Sleep -Milliseconds 200 }; WaitIdle "loaded $cls" }
  $e1 = OpenClass $main 'TNoSuchClassXyz'; WaitLoaded 'TNoSuchClassXyz'   # first load: uncached, not asserted
  # The re-load is timed against a 400 ms wall clock (SHOW_DELAY_MS), and the shared box
  # is often at 100 % CPU, where one proptree call alone takes >400 ms and the window is
  # CORRECT. So the re-load is tried up to 3 times: a cache that works shows no window
  # in at least one attempt; a real regression (window every time) fails all three.
  # The cache check (engine children == 1) must hold on EVERY attempt.
  # D2 (2026-10-27): the excuse is the re-load's OWN proptree child, timed creation->exit.
  # The old excuse timed `--version` (opens no index) as a machine-load floor; the cached
  # proptree also opens the library and project DBs and showed the window at 532-588 ms
  # (1 child = cache working) in 3 of 6 attempts; three such attempts on a box whose
  # --version floor stays under 150 ms failed the check with the cache working. A window is legitimate only when that one child itself ran for most of
  # SHOW_DELAY_MS; a window over a short child (or a second child) is a product defect.
  $SHOW_DELAY_MS = 400    # ConvRules.EngineWait.SHOW_DELAY_MS
  $EXCUSE_CHILD_MS = 300  # child life that leaves < 100 ms for spawn + pipe + UI before the window
  $SEEN_SLACK_MS = 50     # post -> Get-Date gap allowed before $t0
  $attempts = 0; $okNoWindow = $false; $kidsAll = @(); $trail = ''; $excused = $false; $early = $false
  while ($attempts -lt 3 -and -not $okNoWindow) {
    $attempts++
    $e2 = OpenClass $main 'TOtherXyz'; WaitLoaded 'TOtherXyz'        # move off the block
    [ChildWatch]::Start($engineExe)
    $e = OpenClass $main 'TNoSuchClassXyz'              # the re-load under test
    # No StatusText inside the loop: WM_GETTEXT blocks while the editor's UI thread
    # waits on the engine, which would stall the window poll for the whole call.
    $t0 = Get-Date; $seen = $false; $seenAt = -1
    while (((Get-Date) - $t0).TotalSeconds -lt 5) {
      if ([W]::Tops($p.Id) | Where-Object { [W]::Cls($_) -eq 'TEngineWaitForm' }) { if (-not $seen) { $seenAt = [int]((Get-Date) - $t0).TotalMilliseconds }; $seen = $true }
      Start-Sleep -Milliseconds 10
    }
    $kids = [ChildWatch]::Stop(); $kidsAll += $kids; $life = @([ChildWatch]::Lifetimes())
    $st = StatusText $main; $loaded = ($st -match 'Loaded TNoSuchClassXyz')
    $trail += "[try $attempts load ran: $loaded; engine children: $kids (life ms: $($life -join ',')); window seen: $seen (at $seenAt ms)] "
    if ($loaded -and ($kids -ge 1) -and -not $seen) { $okNoWindow = $true }
    # Excused attempt: the window showed, the cache held (ONE child) and that child alone
    # ran >= EXCUSE_CHILD_MS -- the window reports a slow engine call, not a cache miss.
    # $t0 is taken AFTER the double-click was posted, so $seenAt bounds the load's age when
    # the window appeared from ABOVE: a window seen before SHOW_DELAY_MS (less the post ->
    # Get-Date slack) came up early -- a product defect whatever the engine cost.
    if ($seen -and ($seenAt -lt ($SHOW_DELAY_MS - $SEEN_SLACK_MS))) { $early = $true; $trail += "[EARLY WINDOW at $seenAt ms < $SHOW_DELAY_MS ms show delay] " }
    if ($loaded -and $seen -and ($seenAt -ge ($SHOW_DELAY_MS - $SEEN_SLACK_MS)) -and ($kids -eq 1) -and ($life[0] -ge $EXCUSE_CHILD_MS)) { $excused = $true }
    WaitIdle 're-load'
  }
  $excused = (-not $okNoWindow) -and $excused -and (@($kidsAll | Where-Object { $_ -ne 1 }).Count -eq 0)
  if ($excused) { $trail += "[LOAD-EXCUSED: the cached proptree child itself ran >= $EXCUSE_CHILD_MS ms of the $SHOW_DELAY_MS ms show delay; window is legitimate; cache proven by 1 child per re-load] " }
  Check 'wait.reload.no.window' ((-not $early) -and ($okNoWindow -or $excused))("$trail$script:idleNote; $e1 $e2 $e $st")
  Check 'wait.reload.query.cached' (@($kidsAll | Where-Object { $_ -ne 1 }).Count -eq 0) ("engine children per re-load attempt: $($kidsAll -join ',') (1 = proptree only)")} finally { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
# --- 3. a Save under the progress window is refused and reported, never run or queued (N7/N11) ---
# Why THIS driver: it owns the progress window (the slow TcxButton load holds it for ~7 s) and the
# Cancel that ends it; drive-file-menu.ps1 has no engine wait. Two rounds, each on its own editor and
# its own copy of the slow book (mtime pinned to 2020, so a Save that ran is visible as a newer
# mtime even when the bytes it writes equal the old ones):
#   menu: 'File|Save' invoked by PATH (the registered MAIN_MENU_QUERY_MSG helper) while the window is up;
#   key : a real Ctrl+S keystroke while the window is up.
# Expected: file bytes + mtime + sibling files unchanged after the wait ends, no dialog opened, and (menu)
# the status line names 'Save was NOT run ...'. Then a normal Save of the same kind must work.
# A real Ctrl+S goes to the foreground window, which is the progress window: the editor's gate drops a key
# aimed at the main form WITHOUT a notice (GateVerdict gvDrop), so the key round asserts "not run" only.
# Honest limit (RED proof 2026-10-23, pre-N1 exe): the menu round goes RED there (Save ran: mtime moved, .bak written,
# no notice), the key round does NOT -- the keystroke lands on the progress window and never reaches the main form's
# Save in ANY build. save.key.not.run is a regression guard; save.key.idle.runs is its positive control.
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class K {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint RegisterWindowMessage(string s);
  [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint ms, out IntPtr r);
  [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  /* 'ConvRulesEditor.Busy' (N7/N11): 2 = busy, 1 = idle, 0 = an editor without the query. No answer = blocked = busy. */
  public static bool Busy(IntPtr main) {
    uint msg = RegisterWindowMessage("ConvRulesEditor.Busy"); IntPtr r;
    if (SendMessageTimeout(main, msg, IntPtr.Zero, IntPtr.Zero, 2, 500, out r) == IntPtr.Zero) return true;
    return (long)r == 2;
  }
  /* A tap on Alt lets this process take the foreground (the classic SetForegroundWindow lock workaround). */
  public static void Nudge() { keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, 2, UIntPtr.Zero); }
  public static void CtrlS() {
    keybd_event(0x11, 0, 0, UIntPtr.Zero); keybd_event(0x53, 0, 0, UIntPtr.Zero);
    keybd_event(0x53, 0, 2, UIntPtr.Zero); keybd_event(0x11, 0, 2, UIntPtr.Zero);
  }
}
'@
# Idle = no progress window / message box / common dialog, the editor enabled and not Busy, on 2 polls 1 s apart.
function SaveIdle($procId, $main, $sec) {
  $t0 = Get-Date; $good = 0
  while (((Get-Date) - $t0).TotalSeconds -lt $sec) {
    $win = @([W]::Tops($procId) | Where-Object { [W]::Cls($_) -in 'TEngineWaitForm', 'TMessageForm', '#32770' }).Count -gt 0
    if (-not $win -and [K]::IsWindowEnabled($main) -and -not [K]::Busy($main)) { $good++ } else { $good = 0 }
    if ($good -ge 2) { return $true }
    Start-Sleep -Seconds 1
  }
  return $false
}
function SaveRound($how) {
  # Its own folder: the editor lists every sibling .rules file holding the class (a rule chooser would open).
  $dir = Join-Path $tmp "save-$how"; [void][IO.Directory]::CreateDirectory($dir)
  $book = Join-Path $dir "Save.rules"
  [IO.File]::Copy($slow, $book)
  $old = New-Object DateTime 2020, 1, 1, 0, 0, 0, ([DateTimeKind]::Utc)
  [IO.File]::SetLastWriteTimeUtc($book, $old)
  $bytes0 = [IO.File]::ReadAllBytes($book)
  $pp = Start-Process $Exe -ArgumentList "`"$book`" --form `"$dfm`" --project-db `"$ProjectDb`"" -PassThru
  try {
    $main = WaitCls $pp.Id 'TConvRulesForm' 30
    Start-Sleep -Seconds 2
    [void](SaveIdle $pp.Id $main 60)
    $names0 = (@(Get-ChildItem -LiteralPath $dir -File | ForEach-Object { $_.Name } | Sort-Object)) -join ','
    $e = OpenClass $main 'TcxButton'
    $dlg = WaitCls $pp.Id 'TEngineWaitForm' 20
    $up = ($dlg -ne [IntPtr]::Zero) -and -not [K]::IsWindowEnabled($main)
    if (-not $up) {
      Check "save.$how.under.progress" $false "precondition: progress window never appeared or the editor is enabled (open=$e window=$($dlg -ne [IntPtr]::Zero) enabled=$([K]::IsWindowEnabled($main)) main=$main forms: $(TopsNow $pp.Id)); nothing issued"
      return
    }
    if ($how -eq 'key') { [K]::Nudge(); [void][K]::SetForegroundWindow($dlg); Start-Sleep -Milliseconds 300 }
    $fgw = [K]::GetForegroundWindow(); $fg = ($fgw -eq $dlg)
    # A locked desktop / idle RDP has NO foreground window (0): a real key cannot be delivered, so the key checks SKIP. Any other foreground (a different window) stays a FAIL below.
    if ($how -eq 'key' -and $fgw -eq [IntPtr]::Zero) {
      foreach ($n in 'under.progress', 'not.run', 'idle.runs') { Skip "save.key.$n" 'no foreground window: desktop locked' }
      return
    }
    $issued = $true
    if ($how -eq 'menu') { $issued = [W]::InvokeMenu($main, 'File|Save') } else { [K]::CtrlS() }
    Check "save.$how.under.progress" ($issued -and ($how -eq 'menu' -or $fg)) "(precondition: issued while the progress window disabled the editor) issued=$issued foreground=$fg (fg window: $([W]::Cls($fgw))/$([W]::Txt($fgw)))"
    # Anything the Save opened is recorded and closed, so a RED run still ends.
    $opened = @(); $t0 = Get-Date
    while (((Get-Date) - $t0).TotalSeconds -lt 2) {
      foreach ($h in @(Forms $pp.Id | Where-Object { [W]::Cls($_) -in '#32770', 'TMessageForm' })) {
        $opened += ('{0}/{1}' -f [W]::Cls($h), [W]::Txt($h))
        if ([W]::Cls($h) -eq '#32770') { Click (@(Find $h 'Button' 'Cancel')[0]) } else { [void][W]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) }
      }
      Start-Sleep -Milliseconds 200
    }
    $btn = if (@([W]::Tops($pp.Id)) -contains $dlg) { @(Find $dlg 'TButton' 'Cancel')[0] } else { $null }
    if ($btn -ne $null) { Click $btn }
    $idle = SaveIdle $pp.Id $main 90
    $st = StatusText $main
    $same = [IO.File]::Exists($book) -and ([Convert]::ToBase64String([IO.File]::ReadAllBytes($book)) -eq [Convert]::ToBase64String($bytes0))
    $mt = [IO.File]::GetLastWriteTimeUtc($book)
    $names1 = (@(Get-ChildItem -LiteralPath $dir -File | ForEach-Object { $_.Name } | Sort-Object)) -join ','
    Check "save.$how.not.run" ($idle -and $same -and ($mt -eq $old) -and ($names1 -eq $names0) -and ($opened.Count -eq 0)) ("idle=$idle bytes-same=$same mtime=$($mt.ToString('o')) files=$names1 dialogs: " + ($opened -join ' | '))
    if ($how -eq 'menu') {
      Check 'save.menu.refusal.reported' ($st -match 'Save was NOT run: it was clicked while the editor was busy \(.+\)\. Click it again\.$') $st
    } else {
      "INFO  save.key.status (a key drop is silent by design)  $st"
    }
    # Idle now: the same kind of Save must run (it also proves the Ctrl+S keystroke reaches the editor).
    if ($how -eq 'key') { [void][K]::SetForegroundWindow($main); Start-Sleep -Milliseconds 300 }
    if ($how -eq 'key' -and [K]::GetForegroundWindow() -eq [IntPtr]::Zero) { Skip 'save.key.idle.runs' 'no foreground window: desktop locked'; return }
    if ($how -eq 'menu') { [void][W]::InvokeMenu($main, 'File|Save') } else { [K]::CtrlS() }
    $t1 = Get-Date; while (((Get-Date) - $t1).TotalSeconds -lt 20 -and [IO.File]::GetLastWriteTimeUtc($book) -eq $old) { Start-Sleep -Milliseconds 250 }
    $ran = [IO.File]::GetLastWriteTimeUtc($book) -gt $old
    Check "save.$how.idle.runs" $ran ("mtime=" + [IO.File]::GetLastWriteTimeUtc($book).ToString('o') + '; status: ' + (StatusText $main))
  } finally { Stop-Process -Id $pp.Id -Force -ErrorAction SilentlyContinue }
}
SaveRound 'menu'
SaveRound 'key'

[IO.Directory]::Delete($tmp, $true)
"RESULT pass=$script:pass fail=$script:fail skip=$script:skip"
if ($script:fail -gt 0) { exit 1 }
