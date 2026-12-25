unit DLT.T2a3.Butterfly;

/// <summary>`butterfly` composes a symbol's callers (upward wing) and callees (downward wing) into one chart:
/// JSON schema butterfly/1, dot and mermaid carry BOTH edge orientations, a bogus qname exits 1.</summary>
/// <remarks>Twin of tests\autotest\run_butterfly.ps1 (21 checks -> 21 tests, same expectations). Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_butterfly.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3ButterflyTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FJson: string;
    FJsonCode: Integer;
    FDot: string;
    FDotCode: Integer;
    FMm: string;
    FMmCode: Integer;
    FBogusCode: Integer;
    FShared: string;
    FSharedCode: Integer;
    FBare: string;
    FBareCode: Integer;
    function Root(const pWing, pKey: string): Integer;
  public
    /// <summary>Indexes the fixture and runs the five verb calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Json format exits 0.</summary>
    [Test] procedure JsonExitsZero;
    /// <summary>Json output parses.</summary>
    [Test] procedure JsonParses;
    /// <summary>Schema is butterfly/1.</summary>
    [Test] procedure SchemaIsButterfly1;
    /// <summary>The qname names the root.</summary>
    [Test] procedure QnameMatchesRoot;
    /// <summary>Has a callers section.</summary>
    [Test] procedure HasCallersSection;
    /// <summary>Has a callees section.</summary>
    [Test] procedure HasCalleesSection;
    /// <summary>callers.root is present.</summary>
    [Test] procedure CallersRootPresent;
    /// <summary>callers.root has at least one caller node.</summary>
    [Test] procedure CallersRootHasCaller;
    /// <summary>callees.root is present.</summary>
    [Test] procedure CalleesRootPresent;
    /// <summary>callees.root has at least one callee node.</summary>
    [Test] procedure CalleesRootHasCallee;
    /// <summary>Dot format exits 0.</summary>
    [Test] procedure DotExitsZero;
    /// <summary>Dot output holds digraph.</summary>
    [Test] procedure DotHasDigraph;
    /// <summary>Dot output names the root.</summary>
    [Test] procedure DotHasRoot;
    /// <summary>Dot has the caller to root edge.</summary>
    [Test] procedure DotCallerEdge;
    /// <summary>Dot has the root to callee edge (both orientations prove the composition).</summary>
    [Test] procedure DotCalleeEdge;
    /// <summary>Mermaid format exits 0.</summary>
    [Test] procedure MermaidExitsZero;
    /// <summary>Mermaid holds graph LR.</summary>
    [Test] procedure MermaidGraphLr;
    /// <summary>Mermaid has the caller to root edge.</summary>
    [Test] procedure MermaidCallerEdge;
    /// <summary>Mermaid has the root to callee edge.</summary>
    [Test] procedure MermaidCalleeEdge;
    /// <summary>A bogus qname exits 1.</summary>
    [Test] procedure BogusQnameExitsOne;
    /// <summary>2.7: a bare name of two routines names both and draws nothing; before, the first one was drawn.</summary>
    [Test] procedure SharedNameNamesTheCandidates;
    /// <summary>Control: a bare name of one routine is drawn, a field of the same name does not count.</summary>
    [Test] procedure BareNameOfOneRoutineIsDrawn;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2a3.Util,
  DLT.Json,
  DLT.WorkDir;

const
  QNAME = 'Butterfly.TRoot.Middle';
  ROOT_UNPARSEABLE = -2;  // Root() result for JSON that does not parse

function TDLT2a3ButterflyTest.Root(const pWing, pKey: string): Integer;
begin
  // -2 = JSON unparseable, -1 = wing or root missing, else the number of child nodes under <pKey>.
  Result:= ROOT_UNPARSEABLE;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  if V = nil then
    Exit;
  try
    Result:= -1;
    var Wing: TJSONValue:= (V as TJSONObject).GetValue(pWing);
    if Wing is not TJSONObject then
      Exit;
    var R: TJSONValue:= (Wing as TJSONObject).GetValue('root');
    if R is not TJSONObject then
      Exit;
    var Kids: TJSONValue:= (R as TJSONObject).GetValue(pKey);
    Result:= (if Kids is TJSONArray then (Kids as TJSONArray).Count else 0);
  finally
    V.Free;
  end;
end;

procedure TDLT2a3ButterflyTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-butterfly');
  var Src: string:= TPath.Combine(FWork, 'fixture');
  TT2a3.Put(TPath.Combine(Src, 'butterfly.pas'), ['unit Butterfly;', '', 'interface', '', 'type', '  TRoot = class',
    '    procedure Top;', '    procedure Middle;', '    procedure Bottom;', '    procedure Shared;', '  end;',
    '  TOther = class', '    Middle: Integer;', '    procedure Shared;', '  end;', '', 'implementation', '',
    'procedure TRoot.Shared;', 'begin', 'end;', '', 'procedure TOther.Shared;', 'begin', 'end;', '',
    'procedure TRoot.Bottom;', 'begin', 'end;', '', 'procedure TRoot.Middle;', 'begin', '  Bottom;', 'end;', '',
    'procedure TRoot.Top;', 'begin', '  Middle;', 'end;', '', 'end.']);
  var Db: string:= TPath.Combine(FWork, 'butterfly.sqlite');
  TT2a3.Verb(['index', Src, '--db', Db], FWork, FIndexCode);
  FJson:= TT2a3.Verb(['butterfly', '--qname', QNAME, '--depth', '3', '--format', 'json', '--db', Db], FWork, FJsonCode);
  FDot:= TT2a3.Verb(['butterfly', '--qname', QNAME, '--depth', '3', '--format', 'dot', '--db', Db], FWork, FDotCode);
  FMm:= TT2a3.Verb(['butterfly', '--qname', QNAME, '--depth', '3', '--format', 'mermaid', '--db', Db], FWork, FMmCode);
  TT2a3.Both(['butterfly', '--qname', 'NoSuchSym', '--db', Db], FWork, FBogusCode);
  FShared:= TT2a3.Both(['butterfly', '--qname', 'Shared', '--db', Db], FWork, FSharedCode);
  FBare:= TT2a3.Both(['butterfly', '--qname', 'Middle', '--db', Db], FWork, FBareCode);
end;

procedure TDLT2a3ButterflyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3ButterflyTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit');
end;

procedure TDLT2a3ButterflyTest.JsonExitsZero;
begin
  Assert.AreEqual(0, FJsonCode, 'butterfly --format json exit');
end;

procedure TDLT2a3ButterflyTest.JsonParses;
begin
  Assert.AreNotEqual(ROOT_UNPARSEABLE, Root('callers', 'callers'), 'parse error; raw=' + FJson);
end;

procedure TDLT2a3ButterflyTest.SchemaIsButterfly1;
begin
  var V: TJSONValue:= TDLJson.RequireObject(FJson, 'butterfly --json');
  try
    Assert.AreEqual('butterfly/1', (V as TJSONObject).GetValue<string>('schema'), 'schema');
  finally
    V.Free;
  end;
end;

procedure TDLT2a3ButterflyTest.QnameMatchesRoot;
begin
  var V: TJSONValue:= TDLJson.RequireObject(FJson, 'butterfly --json');
  try
    var Q: string:= (V as TJSONObject).GetValue<string>('qname');
    Assert.IsTrue(Q.EndsWith('.Middle') or (Q = 'Middle'), 'qname=' + Q);
  finally
    V.Free;
  end;
end;

procedure TDLT2a3ButterflyTest.HasCallersSection;
begin
  var V: TJSONValue:= TDLJson.RequireObject(FJson, 'butterfly --json');
  try
    Assert.IsNotNull((V as TJSONObject).GetValue('callers'), 'callers section');
  finally
    V.Free;
  end;
end;

procedure TDLT2a3ButterflyTest.HasCalleesSection;
begin
  var V: TJSONValue:= TDLJson.RequireObject(FJson, 'butterfly --json');
  try
    Assert.IsNotNull((V as TJSONObject).GetValue('callees'), 'callees section');
  finally
    V.Free;
  end;
end;

procedure TDLT2a3ButterflyTest.CallersRootPresent;
begin
  Assert.IsTrue(Root('callers', 'callers') >= 0, 'callers.root missing');
end;

procedure TDLT2a3ButterflyTest.CallersRootHasCaller;
begin
  Assert.IsTrue(Root('callers', 'callers') >= 1, 'callers.root caller nodes: ' + Root('callers', 'callers').ToString);
end;

procedure TDLT2a3ButterflyTest.CalleesRootPresent;
begin
  Assert.IsTrue(Root('callees', 'callers') >= 0, 'callees.root missing');
end;

procedure TDLT2a3ButterflyTest.CalleesRootHasCallee;
begin
  Assert.IsTrue(Root('callees', 'callers') >= 1, 'callees.root callee nodes: ' + Root('callees', 'callers').ToString);
end;

procedure TDLT2a3ButterflyTest.DotExitsZero;
begin
  Assert.AreEqual(0, FDotCode, 'butterfly --format dot exit');
end;

procedure TDLT2a3ButterflyTest.DotHasDigraph;
begin
  Assert.IsTrue(FDot.Contains('digraph'), 'dot=' + FDot);
end;

procedure TDLT2a3ButterflyTest.DotHasRoot;
begin
  Assert.IsTrue(FDot.Contains('Middle'), 'dot=' + FDot);
end;

procedure TDLT2a3ButterflyTest.DotCallerEdge;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDot, '"[^"]*Top"\s*->\s*"[^"]*Middle"'), 'dot=' + FDot);
end;

procedure TDLT2a3ButterflyTest.DotCalleeEdge;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDot, '"[^"]*Middle"\s*->\s*"[^"]*Bottom"'), 'dot=' + FDot);
end;

procedure TDLT2a3ButterflyTest.MermaidExitsZero;
begin
  Assert.AreEqual(0, FMmCode, 'butterfly --format mermaid exit');
end;

procedure TDLT2a3ButterflyTest.MermaidGraphLr;
begin
  Assert.IsTrue(FMm.Contains('graph LR'), 'mermaid=' + FMm);
end;

procedure TDLT2a3ButterflyTest.MermaidCallerEdge;
begin
  Assert.IsTrue(TRegEx.IsMatch(FMm, 'Top\s*-->\s*.*Middle', [roIgnoreCase]), 'caller edge; mermaid=' + FMm);
end;

procedure TDLT2a3ButterflyTest.MermaidCalleeEdge;
begin
  Assert.IsTrue(TRegEx.IsMatch(FMm, 'Middle\s*-->\s*.*Bottom', [roIgnoreCase]), 'callee edge; mermaid=' + FMm);
end;

procedure TDLT2a3ButterflyTest.BogusQnameExitsOne;
begin
  Assert.AreEqual(1, FBogusCode, 'bogus --qname exit');
end;

procedure TDLT2a3ButterflyTest.SharedNameNamesTheCandidates;
begin
  Assert.AreEqual(1, FSharedCode, FShared);
  Assert.IsTrue(FShared.Contains('Butterfly.TRoot.Shared') and FShared.Contains('Butterfly.TOther.Shared'), 'both are named: ' + FShared);
  Assert.IsFalse(FShared.Contains('digraph'), 'nothing is drawn: ' + FShared);
end;

procedure TDLT2a3ButterflyTest.BareNameOfOneRoutineIsDrawn;
begin
  Assert.AreEqual(0, FBareCode, FBare);
  Assert.IsTrue(FBare.Contains('Butterfly.TRoot.Middle'), FBare);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3ButterflyTest);

end.
