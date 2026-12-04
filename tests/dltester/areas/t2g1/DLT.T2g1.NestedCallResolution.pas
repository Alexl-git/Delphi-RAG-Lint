unit DLT.T2g1.NestedCallResolution;

/// <summary>A BARE call resolves through Delphi's innermost-first lexical scope walk, so a call to a nested routine binds to the nested
/// routine the call site can see: an outer routine to its own nested routine, a doubly nested routine to its uncle, two same-named nested
/// routines each to its own (no cross edges), a bare call to a nested routine that shadows a class method, a dotted `Self.Emit` still to
/// the class method, `inherited X` never to the nested X, and no call edge outside the expected set.</summary>
/// <remarks>Twin of tests\autotest\run_nested_call_resolution.ps1, complete (15 checks, one test each). The runner read the edges back
/// through python/sqlite; the twin reads the same join through `sql --json`. Category t2g1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_nested_call_resolution.ps1 twin.</summary>
  [TestFixture]
  [Category('t2g1')]
  TDLT2g1NestedCallResolutionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure G1NestedCallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2g1.Common;

const
  SRC = 'unit nestcall;'#10'interface'#10'type'#10'  TBase = class'#10'  public'#10'    procedure Ping; virtual;'#10'    procedure Pong(const S: string); virtual;'#10'  end;'#10 +
    '  TShadow = class(TBase)'#10'  public'#10'    procedure Emit(const S: string);'#10'    procedure Run;'#10'    procedure Ping; override;'#10'    procedure Pong(const S: string); override;'#10'  end;'#10 +
    'procedure OuterOwn;'#10'procedure DeepUncle;'#10'procedure TwinHost;'#10'procedure TwinGuest;'#10'implementation'#10 +
    'procedure OuterOwn;'#10'  procedure OwnHelper;'#10'  begin'#10'  end;'#10'begin'#10'  OwnHelper;'#10'end;'#10 +
    'procedure DeepUncle;'#10'  procedure UncleHelper;'#10'  begin'#10'  end;'#10'  procedure Level1;'#10'    procedure Level2;'#10'    begin'#10'      UncleHelper;'#10'    end;'#10'  begin'#10'    Level2;'#10'  end;'#10'begin'#10'  Level1;'#10'end;'#10 +
    'procedure TwinHost;'#10'  procedure Twin;'#10'  begin'#10'  end;'#10'begin'#10'  Twin;'#10'end;'#10 +
    'procedure TwinGuest;'#10'  procedure Twin;'#10'  begin'#10'  end;'#10'begin'#10'  Twin;'#10'end;'#10 +
    'procedure TShadow.Emit(const S: string);'#10'begin'#10'end;'#10 +
    'procedure TShadow.Run;'#10'  procedure Emit(const S: string);'#10'  begin'#10'  end;'#10'begin'#10'  Emit(''x'');'#10'  Self.Emit(''y'');'#10'end;'#10 +
    'procedure TBase.Ping;'#10'begin'#10'end;'#10'procedure TBase.Pong(const S: string);'#10'begin'#10'end;'#10 +
    'procedure TShadow.Ping;'#10'  procedure Ping;'#10'  begin'#10'  end;'#10'begin'#10'  inherited Ping;'#10'end;'#10 +
    'procedure TShadow.Pong(const S: string);'#10'  procedure Pong(const S: string);'#10'  begin'#10'  end;'#10'begin'#10'  inherited Pong(S);'#10'end;'#10'end.'#10;
  EDGES_SQL = 'SELECT src.qualified_name, tgt.qualified_name, ce.confidence FROM call_edges ce JOIN refs r ON r.id = ce.ref_id ' +
    'JOIN symbols src ON src.id = r.enclosing_symbol_id JOIN symbols tgt ON tgt.id = ce.target_symbol_id';
  EXPECTED: array[0..11] of string = ('nestcall.OuterOwn|nestcall.OuterOwn.OwnHelper', 'nestcall.TShadow.Ping|nestcall.TShadow.Ping', 'nestcall.TShadow.Ping|nestcall.TBase.Ping',
    'nestcall.TShadow.Pong|nestcall.TShadow.Pong', 'nestcall.TShadow.Pong|nestcall.TBase.Pong', 'nestcall.DeepUncle|nestcall.DeepUncle.Level1',
    'nestcall.DeepUncle.Level1|nestcall.DeepUncle.Level1.Level2', 'nestcall.DeepUncle.Level1.Level2|nestcall.DeepUncle.UncleHelper', 'nestcall.TwinHost|nestcall.TwinHost.Twin',
    'nestcall.TwinGuest|nestcall.TwinGuest.Twin', 'nestcall.TShadow.Run|nestcall.TShadow.Run.Emit', 'nestcall.TShadow.Run|nestcall.TShadow.Emit');

procedure TDLT2g1NestedCallResolutionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2g1nestedcalls');
  var Edges: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    Fx.Put('src\nestcall.pas', SRC);
    var Idx: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.Db, '--quiet']);
    FRec.Add('index exits 0', Idx.Code = 0, 'exit=' + IntToStr(Idx.Code) + ' ' + Idx.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Fx.Db, '--query', EDGES_SQL, '--json']);
    var Rows: TJSONValue:= (if Q.J = nil then nil else Q.J.FindValue('rows'));
    if Rows is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rows) do
        if (Row is TJSONArray) and (TJSONArray(Row).Count >= 3) then  // dl:ok magic-literal@6436 -- REVIEWED 2026-12-03 DTEST2g: test fixture value copied from the PowerShell runner (a line, column, byte or count the check pins)
          Edges.AddOrSetValue(TJSONArray(Row).Items[0].Value + '|' + TJSONArray(Row).Items[1].Value, TJSONArray(Row).Items[2].Value);
    var Listing: string:= 'edges (' + IntToStr(Edges.Count) + '): ' + string.Join('  ', Edges.Keys.ToArray);
    FRec.Add('OuterOwn -> its own nested OwnHelper', Edges.ContainsKey('nestcall.OuterOwn|nestcall.OuterOwn.OwnHelper'), Listing);
    var Conf: string;
    if not Edges.TryGetValue('nestcall.OuterOwn|nestcall.OuterOwn.OwnHelper', Conf) then
      Conf:= '<none>';
    FRec.Add('...and the edge is certain', Conf = 'certain', 'conf=' + Conf);
    FRec.Add('Level2 -> UncleHelper (nested in the GRANDparent)', Edges.ContainsKey('nestcall.DeepUncle.Level1.Level2|nestcall.DeepUncle.UncleHelper'), Listing);
    FRec.Add('DeepUncle -> its own nested Level1', Edges.ContainsKey('nestcall.DeepUncle|nestcall.DeepUncle.Level1'), Listing);
    FRec.Add('Level1 -> its own nested Level2', Edges.ContainsKey('nestcall.DeepUncle.Level1|nestcall.DeepUncle.Level1.Level2'), Listing);
    FRec.Add('TwinHost -> TwinHost.Twin', Edges.ContainsKey('nestcall.TwinHost|nestcall.TwinHost.Twin'), Listing);
    FRec.Add('TwinGuest -> TwinGuest.Twin', Edges.ContainsKey('nestcall.TwinGuest|nestcall.TwinGuest.Twin'), Listing);
    FRec.Add('no CROSS edge TwinHost -> TwinGuest.Twin', not Edges.ContainsKey('nestcall.TwinHost|nestcall.TwinGuest.Twin'), Listing);
    FRec.Add('no CROSS edge TwinGuest -> TwinHost.Twin', not Edges.ContainsKey('nestcall.TwinGuest|nestcall.TwinHost.Twin'), Listing);
    FRec.Add('bare Emit in TShadow.Run -> the NESTED Emit', Edges.ContainsKey('nestcall.TShadow.Run|nestcall.TShadow.Run.Emit'), Listing);
    FRec.Add('Self.Emit in TShadow.Run -> the CLASS method TShadow.Emit', Edges.ContainsKey('nestcall.TShadow.Run|nestcall.TShadow.Emit'), Listing);
    FRec.Add('inherited Ping does NOT bind to the nested Ping', not Edges.ContainsKey('nestcall.TShadow.Ping|nestcall.TShadow.Ping.Ping'), Listing);
    FRec.Add('inherited Pong(S) does NOT bind to the nested Pong', not Edges.ContainsKey('nestcall.TShadow.Pong|nestcall.TShadow.Pong.Pong'), Listing);
    var Unexpected: string:= '';
    for var K: string in Edges.Keys do
      if not TArray.Contains<string>(EXPECTED, K) then
        Unexpected:= Unexpected + K + ', ';
    FRec.Add('no call edge outside the expected set (no widening)', Unexpected = '', 'unexpected=' + Unexpected);
  finally
    Edges.Free;
    Fx.Free;
  end;
end;

procedure TDLT2g1NestedCallResolutionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2g1NestedCallResolutionTest.G1NestedCallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('G1NestedCallCheck', ['index exits 0', 'OuterOwn -> its own nested OwnHelper', '...and the edge is certain', 'Level2 -> UncleHelper (nested in the GRANDparent)',
    'DeepUncle -> its own nested Level1', 'Level1 -> its own nested Level2', 'TwinHost -> TwinHost.Twin', 'TwinGuest -> TwinGuest.Twin', 'no CROSS edge TwinHost -> TwinGuest.Twin',
    'no CROSS edge TwinGuest -> TwinHost.Twin', 'bare Emit in TShadow.Run -> the NESTED Emit', 'Self.Emit in TShadow.Run -> the CLASS method TShadow.Emit',
    'inherited Ping does NOT bind to the nested Ping', 'inherited Pong(S) does NOT bind to the nested Pong', 'no call edge outside the expected set (no widening)']);
  TDUnitX.RegisterTestFixture(TDLT2g1NestedCallResolutionTest);

end.
