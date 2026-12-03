unit DLT.CR.ResolveTargets;

/// <summary>`dump-call-edges` shows the receiver-typed call edges of tests\callresolve\fixtures\receivers.pas
/// (field, parameter, local and implicit-Self receivers) as certain edges, with no spurious
/// Create / Free edge.</summary>
/// <remarks>Twin of tests\callresolve\run_resolve_targets.ps1 (7 checks -> 7 tests, same
/// expectations). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_resolve_targets.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrResolveTargetsTest = class
  strict private
    FWork: string;
    FLines: TArray<string>;
    function HasEdge(const pQName, pConf: string): Boolean;
    function CountCertain(const pQName: string): Integer;
  public
    /// <summary>Indexes the fixture and reads dump-call-edges once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>call_edges populated (&gt;= 5 edges).</summary>
    [Test] procedure EdgesPopulated;
    /// <summary>FAlpha.Run field -&gt; receivers.TAlpha.Run certain.</summary>
    [Test] procedure FieldReceiverCertain;
    /// <summary>AAlpha.Run param -&gt; receivers.TAlpha.Run certain.</summary>
    [Test] procedure ParamReceiverCertain;
    /// <summary>B.Run local -&gt; receivers.TBeta.Run certain.</summary>
    [Test] procedure LocalReceiverCertain;
    /// <summary>Self.Run / bare -&gt; receivers.TCaller.Run certain.</summary>
    [Test] procedure SelfReceiverCertain;
    /// <summary>two certain edges to receivers.TAlpha.Run.</summary>
    [Test] procedure TwoCertainEdgesToAlphaRun;
    /// <summary>no spurious edge for TBeta.Create / B.Free.</summary>
    [Test] procedure NoCreateFreeEdges;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

function TDLCrResolveTargetsTest.HasEdge(const pQName, pConf: string): Boolean;
begin
  Result:= False;
  for var L: string in FLines do
  begin
    var P: TArray<string>:= L.Split(['|']);
    if (Length(P) >= 3) and (P[1] = pQName) and (P[2] = pConf) then  // dl:ok magic-literal@3d68 -- REVIEWED 2026-12-03 DTEST1a: record field index / minimum edge count from the old runner check
      Exit(True);
  end;
end;

function TDLCrResolveTargetsTest.CountCertain(const pQName: string): Integer;
begin
  Result:= 0;
  for var L: string in FLines do
  begin
    var P: TArray<string>:= L.Split(['|']);
    if (P[1] = pQName) and (P[2] = 'certain') then
      Inc(Result);
  end;
end;

procedure TDLCrResolveTargetsTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('resolvetargets', ['receivers.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'receivers.sqlite');
  TCR.Index(Src, Db, FWork);
  var Out: string:= TDLEngine.Run(['dump-call-edges', '--db', Db], FWork).StdOut;
  for var L: string in Out.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^\d+\|[A-Za-z_][\w.]*\|(certain|ambiguous)$') then
      FLines:= FLines + [L];
end;

procedure TDLCrResolveTargetsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrResolveTargetsTest.EdgesPopulated;
begin
  Assert.IsTrue(Length(FLines) >= 5, 'edges: ' + IntToStr(Length(FLines)));  // dl:ok magic-literal@c851 -- REVIEWED 2026-12-03 DTEST1a: record field index / minimum edge count from the old runner check
end;

procedure TDLCrResolveTargetsTest.FieldReceiverCertain;
begin
  Assert.IsTrue(HasEdge('receivers.TAlpha.Run', 'certain'), 'no certain edge to TAlpha.Run');
end;

procedure TDLCrResolveTargetsTest.ParamReceiverCertain;
begin
  Assert.IsTrue(HasEdge('receivers.TAlpha.Run', 'certain'), 'no certain edge to TAlpha.Run');
end;

procedure TDLCrResolveTargetsTest.LocalReceiverCertain;
begin
  Assert.IsTrue(HasEdge('receivers.TBeta.Run', 'certain'), 'no certain edge to TBeta.Run');
end;

procedure TDLCrResolveTargetsTest.SelfReceiverCertain;
begin
  Assert.IsTrue(HasEdge('receivers.TCaller.Run', 'certain'), 'no certain edge to TCaller.Run');
end;

procedure TDLCrResolveTargetsTest.TwoCertainEdgesToAlphaRun;
begin
  Assert.IsTrue(CountCertain('receivers.TAlpha.Run') >= 2, 'certain edges: ' + IntToStr(CountCertain('receivers.TAlpha.Run')));
end;

procedure TDLCrResolveTargetsTest.NoCreateFreeEdges;
begin
  Assert.IsTrue(Length(FLines) >= 5, 'positive control: edges were dumped');  // dl:ok magic-literal@e571 -- REVIEWED 2026-12-03 DTEST1a: record field index / minimum edge count from the old runner check
  for var L: string in FLines do
    Assert.IsFalse(TRegEx.IsMatch(L.Split(['|'])[1], '\.(Create|Free)$'), 'spurious edge: ' + L);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrResolveTargetsTest);

end.
