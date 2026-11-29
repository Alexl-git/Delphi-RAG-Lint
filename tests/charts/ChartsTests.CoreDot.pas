unit ChartsTests.CoreDot;

{ Cases for DRagLint.Charts.Dot (row cluster, disclosure row, note row, the dot run),
  ported from charts\src\Emit-Common.ps1. The expected DOT text was printed by the
  PowerShell functions themselves for the same rows on 2026-10-13 (spec P3/P4). The
  layout case runs the real dot.exe that ResolveGraphvizDot finds on this machine. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreDotTests = class
  public
    [Test] procedure DisclosureRowKeepsMiddot;
    [Test] procedure RowClusterMatchesPowerShell;
    [Test] procedure RowClusterRefusesEmptyRow;
    [Test] procedure DotRunRefusesLongPath;
    [Test] procedure DotLayoutWritesFourOutputs;
    [Test] procedure DotLayoutBringsAWideLayoutToTwoToOne;
    [Test] procedure DotLayoutLeavesASmallWideLayoutAlone;
    [Test] procedure DotLayoutSpreadsALayoutNoFlipCanFix;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.RegularExpressions, DRagLint.Charts.Dot, DRagLint.Charts.Tools;

const
  ROW_LINE = 12;
  INK_BLACK = '#000';
  POINT_NINE = 9;
  LONG_NAME = 280;
  WIDE_FANOUT = 60;
  LONG_LABEL = 400;
  ASPECT_MAX = 2.0;
  RE_VIEWBOX = 'viewBox="[\d.]+ [\d.]+ ([\d.]+) ([\d.]+)"';

procedure TCoreDotTests.DisclosureRowKeepsMiddot;
begin
  var T:= TStringBuilder.Create;
  try
    AddDisclosureRow(T, 'a &#183; b & <c>');
    AddDisclosureRow(T, '   ');
    AddDisclosureRow(T, 'x', INK_BLACK, POINT_NINE);
    Assert.AreEqual('<TR><TD ALIGN="LEFT"><FONT COLOR="#8A94A6" POINT-SIZE="12">a &#183; b &amp; &lt;c&gt;</FONT></TD></TR>' +
      '<TR><TD ALIGN="LEFT"><FONT COLOR="#000" POINT-SIZE="9">x</FONT></TD></TR>', T.ToString);
  finally
    T.Free;
  end;
end;

procedure TCoreDotTests.RowClusterMatchesPowerShell;
var
  Ports: TArray<string>;
begin
  var Sb:= TStringBuilder.Create;
  try
    var Bare:= TDotRow.Anchored('Baz', 0, 'h2', '');
    Bare.Line:= '';   { PS $null line prints a bare ':' }
    Ports:= AddRowCluster(Sb, 'cluster_f', 'focus', 'A & B', '<sub>', [
      TDotRow.Anchored('TFoo<T>.Bar', ROW_LINE, 'draglint://open?file=a.pas&amp;line=12', 'uA.TFoo<T>.Bar & "x"', 'calls'),
      Bare, NoteRow('+2 more & <others>')], TClusterStyle.Make('#111', '#222', '#333'));
    Assert.AreEqual(
      '  subgraph cluster_f {'#13#10 +
      '    style="rounded,filled"; color="#111"; fillcolor="#222"; penwidth=2;'#13#10 +
      '    label=""; margin=10;'#13#10 +
      '    focus [label=<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="3" CELLPADDING="5"><TR><TD ALIGN="LEFT" BGCOLOR="#333">' +
      '<FONT COLOR="#FFFFFF" FACE="Segoe UI" POINT-SIZE="14"><B> A &amp; B &#183; &lt;sub&gt; </B></FONT></TD></TR>' +
      '<TR><TD PORT="p1" ALIGN="LEFT" HREF="draglint://open?file=a.pas&amp;line=12" TITLE="uA.TFoo&lt;T&gt;.Bar &amp; &quot;x&quot;">' +
      '<FONT COLOR="#1F2933">TFoo&lt;T&gt;.Bar</FONT>  <FONT COLOR="#8A94A6" POINT-SIZE="12">:12</FONT>  ' +
      '<FONT COLOR="#8A94A6" POINT-SIZE="11">&#183; calls</FONT></TD></TR>' +
      '<TR><TD PORT="p2" ALIGN="LEFT" HREF="h2" TITLE=""><FONT COLOR="#1F2933">Baz</FONT>  <FONT COLOR="#8A94A6" POINT-SIZE="12">:</FONT></TD></TR>' +
      '<TR><TD PORT="p3" ALIGN="LEFT"><FONT COLOR="#8A94A6" POINT-SIZE="12">+2 more &amp; &lt;others&gt;</FONT></TD></TR></TABLE>>];'#13#10 +
      '  }'#13#10, Sb.ToString);
    Assert.AreEqual('focus:p1,focus:p2,focus:p3', string.Join(',', Ports), 'one port per row, in row order, notes included');
  finally
    Sb.Free;
  end;
end;

procedure TCoreDotTests.RowClusterRefusesEmptyRow;
begin
  var Sb:= TStringBuilder.Create;
  try
    Assert.WillRaiseWithMessage(
      procedure begin AddRowCluster(Sb, 'cl', 'n', 'T', '', [NoteRow('ok'), NoteRow(' ')], TClusterStyle.Make('', '', '')); end,
      EChartsDot, 'Add-RowCluster (cl): row 2 is empty -- did a , $array return get wrapped in @()?');
  finally
    Sb.Free;
  end;
end;

procedure TCoreDotTests.DotRunRefusesLongPath;
begin
  var Long:= TPath.Combine(TPath.GetTempPath, StringOfChar('x', LONG_NAME) + '.svg');
  Assert.WillRaise(procedure begin DotRun('dot.exe', 'a.dot', Long, 'a.plain', 'a.png', 'a.pdf'); end, EChartsDot);
end;

procedure TCoreDotTests.DotLayoutWritesFourOutputs;
var
  Msgs: TArray<string>;
begin
  var Dir:= TPath.Combine(TPath.GetTempPath, 'charts-dot-' + TGUID.NewGuid.ToString);
  try
    var Exe:= ResolveGraphvizDot('', DragLintSettingsPath, '', '', SHARED_DOT_DEFAULT);
    var L:= DotLayout(Exe, 'digraph G {'#10'  a [URL="draglint://open?file=a&amp;line=1"];'#10'  a -> b;'#10'}'#10, Dir, 'g', Msgs);
    Assert.IsTrue(FileExists(L.Svg) and FileExists(L.Plain) and FileExists(L.Png) and FileExists(L.Pdf), 'four outputs');
    Assert.AreEqual(1, L.Anchors, 'one URL node -> one <a>');
    var Written:= TFile.ReadAllBytes(L.Dot);
    Assert.AreEqual('digraph G {'#13#10, TEncoding.ASCII.GetString(Written, 0, Length('digraph G {'#13#10)), 'CRLF, no BOM');
  finally
    if DirectoryExists(Dir) then
      TDirectory.Delete(Dir, True);
  end;
end;

{ width / height of a written SVG, from its viewBox }
function SvgAspect(const pSvg: string): Double;
begin
  var M:= TRegEx.Match(TFile.ReadAllText(pSvg), RE_VIEWBOX);
  Assert.IsTrue(M.Success, 'the SVG has a viewBox');
  Result:= StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant) / StrToFloat(M.Groups[2].Value, TFormatSettings.Invariant);
end;

function FanOut(const pRankDir: string; pCount: Integer): string;
begin
  Result:= 'digraph G {'#10'  rankdir=' + pRankDir + '; bgcolor="transparent";'#10;
  for var I:= 1 to pCount do
    Result:= Result + '  root -> leaf' + IntToStr(I) + ' [URL="draglint://open?file=a&amp;line=' + IntToStr(I) + '"];'#10;
  Result:= Result + '}'#10;
end;

{ spec 3.4.2: a large layout is at most 2 px wide per 1 px high -- here a 60-leaf fan-out in one top-down rank }
procedure TCoreDotTests.DotLayoutBringsAWideLayoutToTwoToOne;
var
  Msgs: TArray<string>;
begin
  var Dir:= TPath.Combine(TPath.GetTempPath, 'charts-dot-' + TGUID.NewGuid.ToString);
  try
    var Exe:= ResolveGraphvizDot('', DragLintSettingsPath, '', '', SHARED_DOT_DEFAULT);
    var L:= DotLayout(Exe, FanOut('TB', WIDE_FANOUT), Dir, 'g', Msgs);
    var A:= SvgAspect(L.Svg);
    Assert.IsTrue(A <= ASPECT_MAX, Format('width/height %.2f is over 2:1', [A], TFormatSettings.Invariant));
    Assert.AreEqual(WIDE_FANOUT, L.Anchors, 'every link survives the re-layout');
    Assert.IsTrue(TFile.ReadAllText(L.Dot).Contains('leaf' + IntToStr(WIDE_FANOUT)), 'graph.dot is the graph that was drawn');
  finally
    if DirectoryExists(Dir) then
      TDirectory.Delete(Dir, True);
  end;
end;

{ a small chart that fits any panel at 100% is not re-laid out, whatever its shape: its bytes stay what they were }
procedure TCoreDotTests.DotLayoutLeavesASmallWideLayoutAlone;
var
  Msgs: TArray<string>;
begin
  var Dir:= TPath.Combine(TPath.GetTempPath, 'charts-dot-' + TGUID.NewGuid.ToString);
  try
    var Exe:= ResolveGraphvizDot('', DragLintSettingsPath, '', '', SHARED_DOT_DEFAULT);
    var Src:= 'digraph G {'#10'  rankdir=LR;'#10'  a -> b -> c -> d;'#10'}'#10;
    var L:= DotLayout(Exe, Src, Dir, 'g', Msgs);
    Assert.IsTrue(SvgAspect(L.Svg) > ASPECT_MAX, 'the case is wide');
    Assert.AreEqual(Src.Replace(#10, #13#10), TFile.ReadAllText(L.Dot), 'graph.dot unchanged');
  finally
    if DirectoryExists(Dir) then
      TDirectory.Delete(Dir, True);
  end;
end;
{ long labels are wide in both rank directions: the flip cannot reach 2:1, so the ratio fallback must (and the
  graph header must survive the inserted attribute -- dot rejected the file when it did not) }
procedure TCoreDotTests.DotLayoutSpreadsALayoutNoFlipCanFix;
var
  Msgs: TArray<string>;
begin
  var Dir:= TPath.Combine(TPath.GetTempPath, 'charts-dot-' + TGUID.NewGuid.ToString);
  try
    var Exe:= ResolveGraphvizDot('', DragLintSettingsPath, '', '', SHARED_DOT_DEFAULT);
    var Lbl:= StringOfChar('w', LONG_LABEL);
    var Src:= 'digraph wide {'#10'  rankdir=LR; bgcolor="transparent";'#10'  a [label="' + Lbl + '"];'#10 +
      '  b [label="' + Lbl + '"];'#10'  a -> b;'#10'}'#10;
    var L:= DotLayout(Exe, Src, Dir, 'g', Msgs);
    var A:= SvgAspect(L.Svg);
    Assert.IsTrue(A <= ASPECT_MAX, Format('width/height %.2f is over 2:1', [A], TFormatSettings.Invariant));
    Assert.IsTrue(TFile.ReadAllText(L.Dot).StartsWith('digraph wide {'), 'the graph header is kept');
  finally
    if DirectoryExists(Dir) then
      TDirectory.Delete(Dir, True);
  end;
end;
end.
