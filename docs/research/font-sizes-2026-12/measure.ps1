# Measures the letters of installed fonts, and of font files named with -Files, and writes sizes.tsv. Nothing is installed: a file is
# loaded for this process only (AddFontResourceEx, FR_PRIVATE). Only numbers are kept, never a font.
# Drawn without smoothing into a memory bitmap, so the screen and its scaling have no influence.
param([string]$Out = (Join-Path $PSScriptRoot 'sizes.tsv'), [string[]]$Files = @())
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @"
using System; using System.Text; using System.Runtime.InteropServices;
public static class FontInk {
 [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct LF { public int h, w, e, o, wt; public byte i, u, s, cs, op, cp, q, pf; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string face; }
 [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct TM { public int h, a, d, il, el, ave, max, wt, ov, dx, dy; public char f, l, def, br; public byte i, u, s, pf, cs; }
 [StructLayout(LayoutKind.Sequential)] public struct SZ { public int cx, cy; }
 [StructLayout(LayoutKind.Sequential)] public struct BI { public uint size; public int w, h; public ushort p, bc; public uint comp, si; public int x, y; public uint u, im; }
 const string G = "gdi32";
 [DllImport(G, CharSet = CharSet.Unicode)] static extern IntPtr CreateFontIndirect(ref LF f);
 [DllImport(G)] static extern IntPtr CreateCompatibleDC(IntPtr d);
 [DllImport(G)] static extern IntPtr SelectObject(IntPtr d, IntPtr o);
 [DllImport(G)] static extern bool DeleteObject(IntPtr o);
 [DllImport(G)] static extern bool DeleteDC(IntPtr o);
 [DllImport(G, CharSet = CharSet.Unicode)] static extern bool GetTextMetrics(IntPtr d, out TM t);
 [DllImport(G, CharSet = CharSet.Unicode)] static extern int GetTextFace(IntPtr d, int n, StringBuilder s);
 [DllImport(G, CharSet = CharSet.Unicode)] static extern bool GetTextExtentPoint32(IntPtr d, string s, int n, out SZ z);
 [DllImport(G, CharSet = CharSet.Unicode)] static extern bool TextOut(IntPtr d, int x, int y, string s, int n);
 [DllImport(G)] static extern uint SetTextColor(IntPtr d, uint c);
 [DllImport(G)] static extern int SetBkMode(IntPtr d, int c);
 [DllImport(G)] static extern IntPtr CreateDIBSection(IntPtr d, ref BI b, uint u, out IntPtr bits, IntPtr s, uint o);
 [DllImport(G)] static extern bool GdiFlush();
 [DllImport(G)] static extern uint GetFontData(IntPtr d, uint t, uint o, byte[] b, uint n);
 [DllImport(G, CharSet = CharSet.Unicode)] public static extern int AddFontResourceEx(string f, uint fl, IntPtr r);
 public const string Sample = "The quick brown fox 0123";
 static int[] Ink(IntPtr dc, string s, int em) {
  int n = em * 3 + 20; BI b = new BI(); b.size = 40; b.w = n; b.h = -n; b.p = 1; b.bc = 32; IntPtr bits;
  IntPtr bm = CreateDIBSection(dc, ref b, 0, out bits, IntPtr.Zero, 0), old = SelectObject(dc, bm);
  SetTextColor(dc, 0xFFFFFF); SetBkMode(dc, 1); TextOut(dc, em, em / 2, s, s.Length); GdiFlush();
  int[] px = new int[n * n]; Marshal.Copy(bits, px, 0, px.Length); SelectObject(dc, old); DeleteObject(bm);
  int top = -1, bot = -1; for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) if ((px[y * n + x] & 0xFFFFFF) != 0) { if (top < 0) top = y; bot = y; break; }
  if (top < 0) return new int[] { 0, 0 };
  int mid = (top + bot) / 2, run = 0; for (int x = 0; x < n; x++) if ((px[mid * n + x] & 0xFFFFFF) != 0) run++;
  return new int[] { bot - top + 1, run };
 }
 static IntPtr Open(string face, int h, out IntPtr font) { LF f = new LF(); f.h = h; f.cs = 1; f.q = 3; f.wt = 400; f.face = face; IntPtr dc = CreateCompatibleDC(IntPtr.Zero); font = CreateFontIndirect(ref f); SelectObject(dc, font); return dc; }
 static char Digit(int v) { return v < 10 ? (char)('0' + v) : v < 36 ? (char)('a' + v - 10) : '~'; }
 public static string Row(string face) {
  IntPtr font; IntPtr dc = Open(face, -500, out font); StringBuilder sb = new StringBuilder(40); GetTextFace(dc, 40, sb);
  if (!string.Equals(sb.ToString(), face, StringComparison.OrdinalIgnoreCase)) { DeleteDC(dc); DeleteObject(font); dc = Open(face, -11, out font); GetTextFace(dc, 40, sb); } // a bitmap font is not given for a large size
  if (!string.Equals(sb.ToString(), face, StringComparison.OrdinalIgnoreCase)) { DeleteDC(dc); DeleteObject(font); return null; }
  TM t; GetTextMetrics(dc, out t); bool bitmap = (t.pf & 4) == 0; int stem = bitmap ? 0 : Ink(dc, "l", 500)[1] * 2; SZ z; GetTextExtentPoint32(dc, Sample, Sample.Length, out z);
  byte[] o = new byte[100]; uint got = GetFontData(dc, 0x322F534F, 0, o, 100); int w = 0, lo = 0, hi = 0; if (got != 0xFFFFFFFF) { w = o[4] * 256 + o[5]; if (o[1] >= 5) { lo = o[96] * 256 + o[97]; hi = o[98] * 256 + o[99]; } }
  DeleteDC(dc); DeleteObject(font); StringBuilder xs = new StringBuilder(), hs = new StringBuilder();
  for (int em = 6; em <= 32; em++) { dc = Open(face, -em, out font); xs.Append(Digit(Ink(dc, "x", em)[0])); hs.Append(Digit(Ink(dc, "H", em)[0])); DeleteDC(dc); DeleteObject(font); }
  return string.Join("\t", face, bitmap ? "B" : "T", xs, hs, stem, w, lo, hi, bitmap ? 0 : z.cx * 2);
 }
}
"@
foreach ($f in $Files) { if ([FontInk]::AddFontResourceEx($f, 0x10, [IntPtr]::Zero) -eq 0) { throw "cannot load $f" } }
$names = Get-Content (Join-Path $PSScriptRoot 'names.txt') | Where-Object { $_ -and -not $_.StartsWith('#') }
$rows = foreach ($n in $names) { $r = [FontInk]::Row($n); if ($r) { $r } else { Write-Warning "not here: $n" } }
$rows = @("font`tkind`tx_6_to_32`tH_6_to_32`tstem_per_mille`tweight`toptical_low_twips`toptical_high_twips`tsample_width_per_mille") + $rows
[IO.File]::WriteAllText($Out, ($rows -join "`r`n") + "`r`n", [Text.Encoding]::ASCII)
"$($rows.Count - 1) fonts -> $Out"