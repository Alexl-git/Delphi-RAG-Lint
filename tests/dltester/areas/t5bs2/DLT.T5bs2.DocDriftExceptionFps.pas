unit DLT.T5bs2.DocDriftExceptionFps;

/// <summary>Twin of tests\lint\run_doc_drift_exception_fps.ps1: doc-drift ddExceptionNotRaised accepts a re-raise, an interface contract and a bodied callee's contract as evidence (RED-*), still reports the controls, and marks only an engine-written stale tag as fixable.</summary>
/// <remarks>The fixture unit xfp.pas is the runner's own inline here-string, read from the runner at run time (one source of truth). One test per Check of the runner. The engine is SPAWNED (TT3.Go). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_doc_drift_exception_fps.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2DocDriftExceptionFpsTest = class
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
    procedure T1DocDriftExceptionFpsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  TDriftRow = record
    Detail: string;
    Fixable: Boolean;
  end;

/// <summary>The lines between "$body = @'" and "'@" of the runner, CRLF-joined.</summary>
function RunnerFixture: string;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo('tests\lint\run_doc_drift_exception_fps.ps1'));
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    var Inside: Boolean:= False;
    for var L: string in Ls do
      if not Inside then
        Inside:= L.Trim = '$body = @'''
      else if L = '''@' then
        Break
      else
        Sb.Append(L).Append(#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function Drift(pFx: TC4Fx; const pDb, pQName: string): TArray<TDriftRow>;
begin
  Result:= nil;
  var Txt: string:= TT3.Go(pFx, ['doc-drift', '--qname', pQName, '--db', pDb, '--json']).StdOut;
  for var Ln: string in Txt.Split([#10]) do
  begin
    var T: string:= Ln.Trim;
    if not T.StartsWith('{') then
      Continue;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(T);
    try
      if (J is TJSONObject) and (J.GetValue<string>('kind', '') = 'ddExceptionNotRaised') then
      begin
        var R: TDriftRow;
        R.Detail:= J.GetValue<string>('detail', '');
        R.Fixable:= J.GetValue<Boolean>('fixable', False);
        Result:= Result + [R];
      end;
    finally
      J.Free;
    end;
  end;
end;

procedure TDLT5bs2DocDriftExceptionFpsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2docdriftexc');
  try
    Fx.Put('fixture\xfp.pas', RunnerFixture);
    var Db: string:= Fx.P('xfp.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db, '--library-db', 'none']);
    FRec.Add('SANITY index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));

    var R: TArray<TDriftRow>:= Drift(Fx, Db, 'xfp.ExecSwallow');
    FRec.Add('SANITY/CONTROL-2 ExecSwallow (swallowing catch-all) still reports EDbErr', (Length(R) = 1) and TRegEx.IsMatch(R[0].Detail, 'EDbErr', [roIgnoreCase]), 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.ExecNarrow');
    FRec.Add('CONTROL-1 ExecNarrow (on EBar do raise; cref EBaz) still reported', (Length(R) = 1) and TRegEx.IsMatch(R[0].Detail, 'EBaz', [roIgnoreCase]), 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.TStage.RunGet');
    FRec.Add('CONTROL-3 TStage.RunGet (interface callee without contract) still reported', Length(R) = 1, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.HandStale');
    FRec.Add('CONTROL-4 HandStale reported and NOT fixable', (Length(R) = 1) and not R[0].Fixable, 'n=' + IntToStr(Length(R)));

    R:= Drift(Fx, Db, 'xfp.ExecCatchAll');
    FRec.Add('RED-1a ExecCatchAll (catch-all re-raise) no finding', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.ExecBareExcept');
    FRec.Add('RED-1b ExecBareExcept (bare except re-raise) no finding', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.ExecNarrowSame');
    FRec.Add('RED-1c ExecNarrowSame (on EBar do raise; cref EBar) no finding', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.TStage.Run');
    FRec.Add('RED-2 TStage.Run (IStore.Put contract declares EInvalidOp) no finding', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.AutoStale');
    FRec.Add('RED-3 AutoStale reported AND fixable', (Length(R) = 1) and R[0].Fixable, 'n=' + IntToStr(Length(R)));

    R:= Drift(Fx, Db, 'xfp.Deep3');
    FRec.Add('CONTROL-5 Deep3 (raise three hops down) accepted on its own body', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.TopViaContract');
    FRec.Add('RED-4 TopViaContract (bodied callee Deep3 documents EBaz; raise four hops down) no finding', Length(R) = 0, 'n=' + IntToStr(Length(R)));
    R:= Drift(Fx, Db, 'xfp.TopNoContract');
    FRec.Add('CONTROL-6 TopNoContract (callee documents nothing, raises nothing) still reported', Length(R) = 1, 'n=' + IntToStr(Length(R)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2DocDriftExceptionFpsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2DocDriftExceptionFpsTest.T1DocDriftExceptionFpsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DocDriftExceptionFpsCheck', ['SANITY index exits 0',
    'SANITY/CONTROL-2 ExecSwallow (swallowing catch-all) still reports EDbErr', 'CONTROL-1 ExecNarrow (on EBar do raise; cref EBaz) still reported',
    'CONTROL-3 TStage.RunGet (interface callee without contract) still reported', 'CONTROL-4 HandStale reported and NOT fixable',
    'RED-1a ExecCatchAll (catch-all re-raise) no finding', 'RED-1b ExecBareExcept (bare except re-raise) no finding',
    'RED-1c ExecNarrowSame (on EBar do raise; cref EBar) no finding', 'RED-2 TStage.Run (IStore.Put contract declares EInvalidOp) no finding',
    'RED-3 AutoStale reported AND fixable', 'CONTROL-5 Deep3 (raise three hops down) accepted on its own body',
    'RED-4 TopViaContract (bodied callee Deep3 documents EBaz; raise four hops down) no finding',
    'CONTROL-6 TopNoContract (callee documents nothing, raises nothing) still reported']);
  TDUnitX.RegisterTestFixture(TDLT5bs2DocDriftExceptionFpsTest);

end.
