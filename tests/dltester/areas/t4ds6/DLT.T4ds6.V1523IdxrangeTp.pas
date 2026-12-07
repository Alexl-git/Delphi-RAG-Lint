unit DLT.T4ds6.V1523IdxrangeTp;

/// <summary>Twin of run_v1523_IDXRANGE-TP.ps1: index-possibly-out-of-range takes the bounds of a constant array declared in ANOTHER unit from the index -- the foreign arrays are reported in TInsp.DisplayFire and ConvFire (the finding names the foreign array), and the silent routines (in-range loop, ambiguous name, local shadow, clamp, while-high, correlated, parallel) stay silent.</summary>
/// <remarks>All 10 checks (1:1; the runner's silent loop is eight tests). Fixture tests\lint\index-possibly-out-of-range-xunit (three units) copied to a scratch folder with an empty drag-lint.json and indexed into a scratch DB; findings are mapped to routines by the last `procedure` / `function` header above each line, as the runner does. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_IDXRANGE-TP.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V1523IdxrangeTpTest = class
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
    procedure T1V1523IdxrangeTpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

/// <summary>The messages collected for one routine; empty when none.</summary>
function MsgsOf(pDict: TDictionary<string, string>; const pKey: string): string;
begin
  if not pDict.TryGetValue(pKey, Result) then
    Result:= '';
end;

procedure TDLT4ds6V1523IdxrangeTpTest.SetupFixture;
const
  CRule = 'index-possibly-out-of-range';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6idxrange');
  try
    Fx.CopyFixture('tests\lint\index-possibly-out-of-range-xunit');
    Fx.Put('drag-lint.json', '{}');
    var Db: string:= Fx.P('idxtp.sqlite');
    TT46.Ix(Fx, Fx.Work, Db);
    var Src: string:= Fx.P('XuUse.pas');
    var Found: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Src, '--db', Db, '--rule', CRule]);  // dl:ok duplicate-code@5b0f -- REVIEWED 2026-12-06 DTEST4D: same lint-and-collect-findings step as the t2i1 twin of the sibling runner; separate areas stay independent
    var Lines: TArray<string>:= TFile.ReadAllLines(Src);
    var Owner: TArray<string>:= nil;
    SetLength(Owner, Length(Lines) + 1);
    var Cur: string:= '';
    for var I: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[I], '^(procedure|function)\s+([\w.]+)');
      if M.Success then
        Cur:= M.Groups[2].Value;
      Owner[I + 1]:= Cur;
    end;
    var ByRoutine: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var F: TTwinFind in Found do
        if F.Rule = CRule then
        begin
          var R: string:= Owner[F.Line];
          ByRoutine.AddOrSetValue(R, MsgsOf(ByRoutine, R) + F.Msg + #10);
        end;
      FRec.Add('TInsp.DisplayFire: NssDistConvert[i] reported', C4Rx(MsgsOf(ByRoutine, 'TInsp.DisplayFire'), 'NssDistConvert\[i\]'), 'not reported');
      FRec.Add('ConvFire: NssConv[i] reported', C4Rx(MsgsOf(ByRoutine, 'ConvFire'), 'NssConv\[i\]'), 'not reported');
      for var S: string in ['ConvSilent', 'ForSilent', 'AmbigSilent', 'ShadowSilent', 'ClampSilent', 'WhileHighSilent', 'CorrelatedSilent', 'ParallelSilent'] do
        FRec.Add('silent in ' + S, not ByRoutine.ContainsKey(S), 'reported');
    finally
      ByRoutine.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V1523IdxrangeTpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V1523IdxrangeTpTest.T1V1523IdxrangeTpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1523IdxrangeTpCheck', ['TInsp.DisplayFire: NssDistConvert[i] reported',
    'ConvFire: NssConv[i] reported',
    'silent in ConvSilent',
    'silent in ForSilent',
    'silent in AmbigSilent',
    'silent in ShadowSilent',
    'silent in ClampSilent',
    'silent in WhileHighSilent',
    'silent in CorrelatedSilent',
    'silent in ParallelSilent']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V1523IdxrangeTpTest);

end.
