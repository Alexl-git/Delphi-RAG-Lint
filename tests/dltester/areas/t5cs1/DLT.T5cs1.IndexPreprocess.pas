unit DLT.T5cs1.IndexPreprocess;

/// <summary>Twin of run_index_preprocess.ps1: PP-Task-9: the preprocess stage is WIRED into the real index pipeline (behind --no-preprocess). The platform_heavy fixture is indexed twice: DEFAULT (preprocess on, Win64 profile) indexes WinOnlyProc and NOT PosixOnlyProc; --no-preprocess indexes BOTH. Presence is the exact-name count of `query --name X --json` (fuzzy-proof).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. Every engine call is a SPAWNED engine; presence is the count of JSON entries whose name field equals the target. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_preprocess.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1IndexPreprocessTest = class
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
    procedure T1IndexPreprocessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  ID_01 = 'DEFAULT: index run exited 0 (preprocess wired into the pipeline)';
  ID_02 = 'DEFAULT (per-config): WinOnlyProc IS present (active MSWINDOWS/WIN64 branch survives)';
  ID_03 = 'DEFAULT (per-config): PosixOnlyProc is ABSENT (inactive POSIX branch blanked, not indexed)';
  ID_04 = 'NO-PREPROC: index run exited 0';
  ID_05 = 'NO-PREPROC (all-branch): WinOnlyProc IS present';
  ID_06 = 'NO-PREPROC (all-branch): PosixOnlyProc IS present (raw parse indexes both branches - old behaviour)';

/// <summary>The runner's Get-ExactCount: entries of `query --name pName --json` whose "name" equals pName exactly.</summary>
function ExactCount(pFx: TC4Fx; const pDb, pName: string): Integer;
begin
  Result:= 0;
  var Txt: string:= TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']).StdOut.Trim;
  if (Txt = '') or (Txt = '[]') then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt);
  try
    if J is TJSONArray then
      for var Item: TJSONValue in TJSONArray(J) do
      begin
        var N: string;
        if Item.TryGetValue<string>('name', N) and SameText(N, pName) then
          Inc(Result);
      end;
  finally
    J.Free;
  end;
end;

procedure TDLT5cs1IndexPreprocessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1indexpp');
  try
    TTwinKit.CopyOne(Fx, 'tests\preprocess\fixtures\platform_heavy.pas', 'pp');
    TTwinKit.CopyOne(Fx, 'tests\preprocess\fixtures\platform_heavy.pas', 'raw');
    var PpDb: string:= Fx.P('pp.sqlite');
    var RawDb: string:= Fx.P('raw.sqlite');
    var R1: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('pp'), '--db', PpDb]);
    FRec.Add(ID_01, R1.ExitCode = 0, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add(ID_02, ExactCount(Fx, PpDb, 'WinOnlyProc') >= 1);
    FRec.Add(ID_03, ExactCount(Fx, PpDb, 'PosixOnlyProc') = 0);
    var R2: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('raw'), '--db', RawDb, '--no-preprocess']);
    FRec.Add(ID_04, R2.ExitCode = 0, 'exit=' + IntToStr(R2.ExitCode));
    FRec.Add(ID_05, ExactCount(Fx, RawDb, 'WinOnlyProc') >= 1);
    FRec.Add(ID_06, ExactCount(Fx, RawDb, 'PosixOnlyProc') >= 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1IndexPreprocessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1IndexPreprocessTest.T1IndexPreprocessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexPreprocessCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06]);
  TDUnitX.RegisterTestFixture(TDLT5cs1IndexPreprocessTest);

end.
