unit DLT.T5cs1.ClosurePreprocess;

/// <summary>Twin of run_closure_preprocess.ps1: the preprocess stage is wired into the CLOSURE / uses scanner: `selftest closure --project main.dpr --platform win64` on the closure_cond fixture (conditional uses clause under {$IFDEF POSIX} / {$IFDEF WIN64}) discovers Win64Only.pas and NOT PosixOnly.pas by default (per-config), and with --no-preprocess discovers BOTH (old all-branch behaviour). Presence is counted by exact file-name leaf of the printed closure lines.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. Every engine call is a SPAWNED engine; the fixture is copied to a scratch folder as the runner does. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_closure_preprocess.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1ClosurePreprocessTest = class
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
    procedure T1ClosurePreprocessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.TwinKit,
  DLT.T5cs1.Common;

const
  ID_01 = 'DEFAULT: selftest closure exited 0 (preprocess wired into the closure)';
  ID_02 = 'DEFAULT (per-config): Win64Only.pas IS discovered (active WIN64 branch survives)';
  ID_03 = 'DEFAULT (per-config): PosixOnly.pas is NOT discovered (inactive POSIX branch blanked)';
  ID_04 = 'NO-PREPROC: selftest closure exited 0';
  ID_05 = 'NO-PREPROC (all-branch): Win64Only.pas IS discovered';
  ID_06 = 'NO-PREPROC (all-branch): PosixOnly.pas IS discovered (raw all-branch scan - old behaviour)';

procedure TDLT5cs1ClosurePreprocessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1closure');
  try
    for var F: string in ['main.dpr', 'PosixOnly.pas', 'Win64Only.pas'] do
      TTwinKit.CopyOne(Fx, 'tests\preprocess\fixtures\closure_cond\' + F, 'cc');
    var Proj: string:= Fx.P('cc\main.dpr');
    var Pp: TDLProcResult:= TT3.Go(Fx, ['selftest', 'closure', '--project', Proj, '--platform', 'win64']);
    FRec.Add(ID_01, Pp.ExitCode = 0, 'exit=' + IntToStr(Pp.ExitCode));
    var PpLines: TArray<string>:= TT5.Lines(Pp.StdOut);
    FRec.Add(ID_02, TT5.LeafCount(PpLines, 'Win64Only.pas') >= 1);
    FRec.Add(ID_03, TT5.LeafCount(PpLines, 'PosixOnly.pas') = 0);
    var Raw: TDLProcResult:= TT3.Go(Fx, ['selftest', 'closure', '--project', Proj, '--platform', 'win64', '--no-preprocess']);
    FRec.Add(ID_04, Raw.ExitCode = 0, 'exit=' + IntToStr(Raw.ExitCode));
    var RawLines: TArray<string>:= TT5.Lines(Raw.StdOut);
    FRec.Add(ID_05, TT5.LeafCount(RawLines, 'Win64Only.pas') >= 1);
    FRec.Add(ID_06, TT5.LeafCount(RawLines, 'PosixOnly.pas') >= 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1ClosurePreprocessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1ClosurePreprocessTest.T1ClosurePreprocessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ClosurePreprocessCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06]);
  TDUnitX.RegisterTestFixture(TDLT5cs1ClosurePreprocessTest);

end.
