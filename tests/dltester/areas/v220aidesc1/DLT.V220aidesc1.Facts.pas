unit DLT.V220aidesc1.Facts;

/// <summary>facts.json, the dl-chart-facts/2 packet (zones, per-node certainty, call-site lines): every `ask` bundle holds one, built from the chart's own graph.dot, with
/// nodes and edges and file:line, deterministic, no absolute path, and `compare` ignores it.</summary>
/// <remarks>The project holds A.Leaf (line 6), A.Mid (11, calls Leaf) and B.Top (8, calls Mid and Leaf); the chart
/// `who-calls A.Leaf` is checked against a hand-written packet. Pure packet tests (caps, hash) call the unit in process.
/// ask needs Graphviz dot (DLT.DotExe); without it the bundle tests report SKIP. Category v220aidesc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>The facts packet of a chart bundle.</summary>
  [TestFixture]
  [Category('v220aidesc1')]
  TDLV220FactsTest = class
  strict private
    FFx: TT4e7Fx;
    FDot: string;
    FOldDot: string;
    function Ask(const pQuestion, pTarget, pOut: string): string;
    function Facts(const pQuestion, pTarget, pOut: string): string;
  public
    /// <summary>Writes the small project, indexes it and points the engine at Graphviz.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>who-calls A.Leaf: the packet is the hand-written one (nodes, edges, lines, grades, counts).</summary>
    [Test] procedure WhoCallsPacketIsTheHandWrittenOne;
    /// <summary>Four questions, four bundles, each with a parseable facts.json that names its question.</summary>
    [Test] procedure EveryQuestionWritesFacts;
    /// <summary>Two runs of the same question write the same bytes.</summary>
    [Test] procedure TwoRunsSameBytes;
    /// <summary>No absolute path, drive, user or scratch folder in the packet; the guard fails on a planted path.</summary>
    [Test] procedure NoAbsolutePath;
    /// <summary>compare of a bundle with a new run ignores facts.json, and still sees a changed chart.</summary>
    [Test] procedure CompareIgnoresFacts;
    /// <summary>A chart over 300 nodes keeps the target and the nearest rows and says what it dropped.</summary>
    [Test] procedure BigChartIsCappedAndSaysSo;
    /// <summary>The hash of a packet is SHA-256 of its text: the empty string gives the known digest, and one changed byte changes it.</summary>
    [Test] procedure HashIsSha256;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Winapi.Windows,
  DLT.DotExe,
  DLT.T2c4.Common,
  DRagLint.Charts.Facts;

const
  UNIT_A = 'unit A;'#10'interface'#10'procedure Leaf;'#10'procedure Mid;'#10'implementation'#10'procedure Leaf;'#10'begin'#10'end;'#10 +
    'procedure Mid;'#10'begin'#10'  Leaf;'#10'end;'#10'end.'#10;
  UNIT_B = 'unit B;'#10'interface'#10'procedure Top;'#10'implementation'#10'uses A;'#10'procedure Top;'#10'begin'#10'  Mid;'#10 +
    '  Leaf;'#10'end;'#10'end.'#10;
  PROJECT = 'program P;'#10'uses A in ''A.pas'', B in ''B.pas'';'#10'begin'#10'  Top;'#10'end.'#10;
  EMPTY_SHA256 = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
  DOT_ENV = 'DRAGLINT_DOT';
  BUNDLE_PREFIX = 'BUNDLE ';
  BIG_NODES = 350;
  OLD_CAP_BYTES = 65536;
  SHA256_HEX_CHARS = 64;
  SKIP = 'SKIP: Graphviz dot.exe not found (DLT.DotExe)';

procedure TDLV220FactsTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220aidesc1');
  FFx.Put('src\A.pas', UNIT_A);
  FFx.Put('src\B.pas', UNIT_B);
  FFx.Put('src\P.dpr', PROJECT);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\P.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
  FDot:= DotExe;
  FOldDot:= GetEnvironmentVariable(DOT_ENV);
  if FDot <> '' then
    SetEnvironmentVariable(PChar(DOT_ENV), PChar(FDot));
end;

procedure TDLV220FactsTest.TearDown;
begin
  if FOldDot = '' then
    SetEnvironmentVariable(PChar(DOT_ENV), nil)
  else
    SetEnvironmentVariable(PChar(DOT_ENV), PChar(FOldDot));
  FFx.Free;
end;

{ runs ask into pOut; the bundle folder it names }
function TDLV220FactsTest.Ask(const pQuestion, pTarget, pOut: string): string;
begin
  var R: TC4Res:= FFx.Run(['ask', pQuestion, '--target', pTarget, '--db', FFx.Db, '--plain', '--out-root', FFx.P(pOut)]);
  Assert.AreEqual(0, R.Code, 'ask ' + pQuestion + ': ' + R.Out);
  Result:= '';
  for var Line in R.Out.Split([#10]) do
    if Line.StartsWith(BUNDLE_PREFIX) then
      Result:= Line.Substring(Length(BUNDLE_PREFIX)).Trim;
  Assert.IsTrue(Result <> '', 'the answer names no BUNDLE: ' + R.Out);
end;

function TDLV220FactsTest.Facts(const pQuestion, pTarget, pOut: string): string;
begin
  var Bundle:= Ask(pQuestion, pTarget, pOut);
  var Path:= TPath.Combine(Bundle, 'facts.json');
  Assert.IsTrue(TFile.Exists(Path), 'no facts.json in ' + Bundle);
  Result:= TFile.ReadAllText(Path, TEncoding.ASCII).Replace(#13#10, #10);
end;

procedure TDLV220FactsTest.WhoCallsPacketIsTheHandWrittenOne;
begin
  if FDot = '' then
    Assert.Pass(SKIP);
  var F:= Facts('who-calls', 'A.Leaf', 'o1');
  Assert.Contains(F, '"schema": "dl-chart-facts/2"');
  Assert.Contains(F, '"question": "who-calls"');
  Assert.Contains(F, '"target": {"id": "n0", "qname": "A.Leaf"}');
  Assert.Contains(F, '"counts": {"nodes": 3, "edges": 3, "shown": 3, "hidden": 0, "zones": 1}');
  Assert.Contains(F, '{"id": "z1", "label": ".", "kind": "directory"}');
  Assert.Contains(F, '{"id": "n0", "qname": "A.Leaf", "kind": "procedure", "unit": "A", "zone": "z1", "file": "A.pas", "line": 6, "hop": 0, "certainty": "resolved"}');
  Assert.Contains(F, '{"id": "n1", "qname": "B.Top", "kind": "procedure", "unit": "B", "zone": "z1", "file": "B.pas", "line": 8, "hop": 1, "certainty": "resolved"}');
  Assert.Contains(F, '{"id": "n2", "qname": "A.Mid", "kind": "procedure", "unit": "A", "zone": "z1", "file": "A.pas", "line": 11, "hop": 1, "certainty": "resolved"}');
  Assert.Contains(F, '{"from": "n2", "to": "n0", "kind": "calls", "site": {"file": "A.pas", "line": 11}, "grade": "resolved"}');
  Assert.Contains(F, '{"from": "n1", "to": "n2", "kind": "calls", "site": {"file": "B.pas", "line": 8}, "grade": "resolved"}');
  Assert.Contains(F, '{"from": "n1", "to": "n0", "kind": "calls", "site": {"file": "B.pas", "line": 9}, "grade": "by-name"}');
  Assert.Contains(F, '"notes": []');
  Assert.Contains(F, '"refusal": null');
end;

procedure TDLV220FactsTest.EveryQuestionWritesFacts;
begin
  if FDot = '' then
    Assert.Pass(SKIP);
  var Cases: TArray<TArray<string>>:= [['who-calls', 'A.Leaf'], ['what-it-calls', 'B.Top'], ['butterfly', 'A.Mid'], ['change-impact', 'A.Leaf']];
  for var C in Cases do
  begin
    var F:= Facts(C[0], C[1], 'o2-' + C[0]);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(F);
    try
      Assert.IsNotNull(J, C[0] + ': facts.json is not JSON');
      Assert.AreEqual(C[0], J.GetValue<string>('question'), C[0] + ': question');
      Assert.AreEqual('dl-chart-facts/2', J.GetValue<string>('schema'));
      Assert.IsTrue(J.GetValue<TJSONArray>('nodes').Count >= 1, C[0] + ': no nodes');
    finally
      J.Free;
    end;
  end;
end;

procedure TDLV220FactsTest.TwoRunsSameBytes;
begin
  if FDot = '' then
    Assert.Pass(SKIP);
  var First:= Facts('who-calls', 'A.Leaf', 'oa');
  var Second:= Facts('who-calls', 'A.Leaf', 'ob');
  Assert.AreEqual(First, Second, 'two runs differ');
  Assert.AreEqual(FactsSha256(First), FactsSha256(Second));
  var Other:= Facts('who-calls', 'A.Mid', 'oc');
  Assert.AreNotEqual(First, Other, 'control: another target must change the packet');
end;

{ true when the text names a drive path, a UNC path, a user folder or the scratch folder }
function Leaks(const pText, pWork: string): Boolean;
begin
  Result:= pText.Contains(':\') or pText.Contains('\\') or ContainsText(pText, '\Users\') or ContainsText(pText, pWork);
end;

procedure TDLV220FactsTest.NoAbsolutePath;
begin
  Assert.IsTrue(Leaks('"file": "C:\\Users\\x\\A.pas"', FFx.Work.Replace('\', '\\')), 'control: the guard misses a planted path');
  if FDot = '' then
    Assert.Pass(SKIP);
  var F:= Facts('who-calls', 'A.Leaf', 'od');
  Assert.IsFalse(Leaks(F, FFx.Work.Replace('\', '\\')), 'an absolute path leaked: ' + F);
  Assert.IsFalse(ContainsText(F, FFx.Work), 'the scratch folder leaked');
  Assert.IsFalse(ContainsText(F, GetEnvironmentVariable('USERNAME')) and (GetEnvironmentVariable('USERNAME') <> ''), 'the user name leaked');
end;

procedure TDLV220FactsTest.CompareIgnoresFacts;
begin
  if FDot = '' then
    Assert.Pass(SKIP);
  var Bundle:= Ask('who-calls', 'A.Leaf', 'oe');
  var Old:= FFx.P('old.txt');
  var Asked: TC4Res:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.Db, '--plain', '--out-root', FFx.P('oe')]);
  TFile.WriteAllText(Old, Asked.Out, TEncoding.UTF8);
  var Same: TC4Res:= FFx.Run(['compare', '--old', Old, '--db', FFx.Db, '--out-root', FFx.P('oe-cmp')]);
  Assert.AreEqual(0, Same.Code, 'a bundle against its own index: ' + Same.Out);
  TFile.WriteAllText(TPath.Combine(Bundle, 'facts.json'), '{"changed": true}', TEncoding.ASCII);
  Same:= FFx.Run(['compare', '--old', Old, '--db', FFx.Db, '--out-root', FFx.P('oe-cmp')]);
  Assert.AreEqual(0, Same.Code, 'compare must ignore facts.json: ' + Same.Out);
  // control: a changed answer IS seen (the old report names another routine)
  TFile.WriteAllText(Old, Asked.Out.Replace('A.Mid @A.pas:11', 'A.Mid2 @A.pas:11'), TEncoding.UTF8);
  var Diff: TC4Res:= FFx.Run(['compare', '--old', Old, '--db', FFx.Db, '--out-root', FFx.P('oe-cmp')]);
  Assert.AreEqual(1, Diff.Code, 'control: a changed old report must differ: ' + Diff.Out);
end;

procedure TDLV220FactsTest.BigChartIsCappedAndSaysSo;
begin
  var Dot:= TStringBuilder.Create;
  try
    Dot.Append('digraph g {').Append(#10);
    for var I:= 1 to BIG_NODES do
      Dot.Append(Format('  n%d [label=<<TABLE><TR><TD PORT="p1" HREF="draglint://open?file=C%%3A%%5Cp%%5CU%d.pas&amp;line=%d" TITLE="U%d.R  --  U%d.pas:%d"><FONT>R</FONT></TD></TR></TABLE>>];'#10,
        [I, I, I, I, I, I]));
    for var I:= 2 to BIG_NODES do
      Dot.Append(Format('  n%d:p1 -> n1:p1;'#10, [I]));
    Dot.Append('}').Append(#10);
    var Inp:= Default(TFactsInput);
    Inp.Question:= 'who-calls';
    Inp.Target:= 'U1.R';
    Inp.DotText:= Dot.ToString;
    var F:= BuildFactsJson(Inp);
    Assert.Contains(F, '"counts": {"nodes": 350, "edges": 349, "shown": 300, "hidden": 50, "zones": 1}');
    Assert.Contains(F, '"target": {"id": "n0", "qname": "U1.R"}');
    // /2 rows are longer (zone, certainty): 300 rows did not fit the old 64 KiB cap (it halved the list to 150). Owner 2026-12-21 raised the cap to 128 KiB, so the 300-node cap binds again: 300 shown, 50 hidden
    Assert.Contains(F, '50 more node(s) not listed');
    Assert.IsTrue(Length(F) <= FACTS_MAX_BYTES, 'packet over the default cap');
    // control: the old 64 KiB cap still halves the list (the cap is a parameter, not a decoration)
    Inp.MaxBytes:= OLD_CAP_BYTES;
    var Small:= BuildFactsJson(Inp);
    Assert.Contains(Small, '"shown": 150, "hidden": 200');
    Assert.Contains(Small, '65536 bytes');
    Assert.IsTrue(Length(Small) <= OLD_CAP_BYTES, 'packet over the overridden cap');
    Inp.MaxBytes:= 0;
    // control: a small chart is not capped
    Inp.DotText:= '';
    Assert.Contains(BuildFactsJson(Inp), '"hidden": 0');
  finally
    Dot.Free;
  end;
end;

procedure TDLV220FactsTest.HashIsSha256;
begin
  Assert.AreEqual(EMPTY_SHA256, FactsSha256(''));
  Assert.AreNotEqual(FactsSha256('a'), FactsSha256('b'), 'control: the hash must depend on the text');
  Assert.AreEqual(SHA256_HEX_CHARS, Length(FactsSha256('x')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220FactsTest);

end.
