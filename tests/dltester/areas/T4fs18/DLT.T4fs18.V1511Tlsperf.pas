unit DLT.T4fs18.V1511Tlsperf;

/// <summary>Twin of run_v1511_TLSPERF.ps1: the rule tls-verification-disabled must not backtrack (the handler scan took 148-166 s on a 20k-line unit). (a) timing: `lint` of a copy of a big source with --rule tls-verification-disabled over a private copy of an index DB finishes in under 10 s; (b) behaviour: the tls-verification-disabled* fixtures of tests\lint stay green through the lint fixture harness.</summary>
/// <remarks>Twin of run_v1511_TLSPERF.ps1, check for check, SKIP arms included: the runner's -DbPath defaults to the environment variable DL_V1511_DB; when it is unset the runner SKIPs (exit 77), when the engine, the source (src\storage\DRagLint.Storage.SQLite.pas) or the DB is missing it SKIPs with the first missing path. The twin reads the same variable; the DB is only ever used through a SCRATCH COPY (TT4fDb.ScratchCopy, as the runner copies it) and guarded by TT4fDb.Guard. The timing arm spawns the private engine with the runner's limit (10 s + 20 s grace). Category T4fs18.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_TLSPERF.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18TlsperfTest = class
  strict private
    FRec: TC4Rec;
    FSkip: TList<string>;
  public
    /// <summary>Runs the runner's script once (or takes its SKIP arm).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per label of the runner.</summary>
    /// <param name="pId">The label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18TlsperfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs18.H2Common;

const
  ID_SKIP_NODB = 'SKIP: no -DbPath and DL_V1511_DB unset';
  ID_SKIP_MISSING = 'SKIP: not found: *';
  ID_TIMING = 'timing: * s < * s';
  ID_BEHAVIOUR = 'behaviour: tls-verification-disabled fixtures';
  MAX_SECONDS = 10;
  GRACE_MS = 20000;

procedure TDLT4fs18TlsperfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= TList<string>.Create;
  var Exe: string:= TDLPaths.EngineExe;
  var Source: string:= TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas');
  var DbPath: string:= GetEnvironmentVariable('DL_V1511_DB');
  if DbPath = '' then
  begin
    FRec.Add(ID_SKIP_NODB, True, 'no -DbPath and DL_V1511_DB unset');
    FSkip.AddRange([ID_SKIP_MISSING, ID_TIMING, ID_BEHAVIOUR]);
    Exit;
  end;
  FSkip.Add(ID_SKIP_NODB);
  var Missing: string:= '';
  for var P: string in [Exe, Source, DbPath] do
    if (Missing = '') and not TFile.Exists(P) then
      Missing:= P;
  if Missing <> '' then
  begin
    FRec.Add(ID_SKIP_MISSING, True, 'not found: ' + Missing);
    FSkip.AddRange([ID_TIMING, ID_BEHAVIOUR]);
    Exit;
  end;
  FSkip.Add(ID_SKIP_MISSING);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-tlsperf');
  try
    var SrcCopy: string:= Fx.P('Big.pas');
    TFile.Copy(Source, SrcCopy);
    var DbCopy: string:= TT4fDb.ScratchCopy(DbPath, Fx.Work);
    var Res: TDLProcResult:= TDLProcess.Run(Exe, ['lint', SrcCopy, '--rule', 'tls-verification-disabled', '--db', TT4fDb.Guard(DbCopy)], Fx.Work,
      MAX_SECONDS * 1000 + GRACE_MS);  // dl:ok magic-literal@54d1 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    var Sec: Double:= Round(Res.ElapsedMs / 100) / 10;  // dl:ok magic-literal@b920 -- REVIEWED 2026-12-09 DTEST4F: test data: expected counts, columns and bytes copied from the PowerShell runner assertions
    FRec.Add(ID_TIMING, (not Res.TimedOut) and (Sec < MAX_SECONDS),
      (if Res.TimedOut then 'not finished after ' + FloatToStr(Sec, TFormatSettings.Invariant) + ' s' else FloatToStr(Sec, TFormatSettings.Invariant) + ' s') +
      ' >= ' + IntToStr(MAX_SECONDS) + ' s');
    var Out_: string:= '';
    var Code: Integer:= TH2s18.LintFixtures('tls-verification-disabled*', Out_);
    FRec.Add(ID_BEHAVIOUR, (Code = 0) and not Out_.Contains('FAIL'), Out_);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18TlsperfTest.TearDownFixture;
begin
  FSkip.Free;
  FRec.Free;
end;

procedure TDLT4fs18TlsperfTest.T1S18TlsperfCheck(const pId: string);
begin
  if FSkip.Contains(pId) then
    Assert.Pass('SKIP-ARM: not taken on this run (the runner''s SKIP arms and its timing / behaviour arms are exclusive; the latter two need DL_V1511_DB naming an existing DB)');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18TlsperfCheck', [ID_SKIP_NODB, ID_SKIP_MISSING, ID_TIMING, ID_BEHAVIOUR]);
  TDUnitX.RegisterTestFixture(TDLT4fs18TlsperfTest);

end.
