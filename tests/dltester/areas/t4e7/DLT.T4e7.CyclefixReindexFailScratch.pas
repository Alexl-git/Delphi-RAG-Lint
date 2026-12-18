unit DLT.T4e7.CyclefixReindexFailScratch;

/// <summary>Twin of run_cyclefix_reindex_fail_scratch.ps1 (1.67 FIXWAVE F7): a `cycles --fix --apply` whose re-index FAILS must
/// not leave its scratch (&lt;TEMP&gt;\draglint_cyclefix_&lt;pid&gt; and &lt;pid&gt;_build) behind. A: the re-index fails
/// (DRAGLINT_MANIFEST names an unparsable file): exit 1, the reason says the re-index failed and quotes the log, and neither
/// scratch folder exists afterwards; B CONTROL: the same run with DRAGLINT_CYCLEFIX_KEEP_SCRATCH=1 leaves both folders, so the
/// detector looks where the engine writes; C CONTROL: a run whose re-index succeeds also leaves nothing and exits 0.</summary>
/// <remarks>4 checks as the runner -> 4 tests with the runner's labels. The scratch folders are named after a per-case token through
/// DRAGLINT_TEST_SCRATCH_PID, so a parallel run is never counted; the variables are set in this process around each spawn and
/// cleared after it. TEMP of the tester and its children is the run's temp root (DLT.Temp), where the engine writes. Every run
/// holds a dcc slot of the machine-wide gate (the engine's compile gate). Leftover scratch folders are deleted at the end.
/// Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_reindex_fail_scratch.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixReindexFailScratchTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7CyclefixReindexFailScratchCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common,
  DLT.T4e7.CycDcc,
  DLT.T4fs11.Common;

type
  /// <summary>One case: its folder, DB and scratch token.</summary>
  TCase = record
    Dir, Db, Token: string;
  end;

const
  LOG_SHOWN = 600;
  CHK: array[0..3] of string = ('A the failed re-index exits 1 and says so, quoting the log',
    'A the failed re-index leaves no draglint_cyclefix_* scratch',
    'B CONTROL: KEEP_SCRATCH=1 keeps the scratch (the detector sees what the engine writes)',
    'C CONTROL: a successful re-index exits 0 and leaves no scratch');

function Ids: TArray<string>;
begin
  SetLength(Result, Length(CHK));
  for var I: Integer:= 0 to High(CHK) do
    Result[I]:= CHK[I];
end;

function NewCase(pFx: TT4e7Fx; const pTag: string): TCase;
begin
  Result.Dir:= pFx.P(pTag);
  TCycDcc.CopyTree(TDLPaths.Repo('circular-demo'), Result.Dir);
  Result.Db:= pFx.P(pTag + '.sqlite');
  Result.Token:= 'fx' + GetCurrentProcessId.ToString + pTag;
  TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(Result.Dir, 'CircularDemo.dproj'), '--db', Result.Db,
    '--quiet'], pFx.Work);
end;

/// <summary>Run-Apply: `cycles --fix --apply` of cycle 1 with the given environment variables set around the spawn.</summary>
function RunApply(pFx: TT4e7Fx; const pCase: TCase; const pEnv: array of string): TDLProcResult;
begin
  SetEnvironmentVariable('DRAGLINT_TEST_SCRATCH_PID', PChar(pCase.Token));
  var I: Integer:= 0;
  while I < Length(pEnv) do
  begin
    SetEnvironmentVariable(PChar(pEnv[I]), PChar(pEnv[I + 1]));
    Inc(I, 2);
  end;
  var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-18 TESTCONVAJ: the reference IS the held gate slot; dropping it releases the slot
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, ['cycles', '--fix', '--build-timeout', '1800', '--project',
      TPath.Combine(pCase.Dir, 'CircularDemo.dproj'), '--db', pCase.Db, '--cycle', '1', '--library-db', 'none', '--format', 'json',
      '--apply'], pFx.Work);
  finally
    Held:= nil;
    SetEnvironmentVariable('DRAGLINT_TEST_SCRATCH_PID', nil);
    I:= 0;
    while I < Length(pEnv) do
    begin
      SetEnvironmentVariable(PChar(pEnv[I]), nil);
      Inc(I, 2);
    end;
  end;
end;

function Scratch(const pCase: TCase): TArray<string>;
begin
  Result:= TDirectory.GetDirectories(GetEnvironmentVariable('TEMP'), 'draglint_cyclefix_' + pCase.Token + '*');  // dl-hyg:ok read only: lists the product shadow dirs under the run private TEMP, writes nothing
end;

procedure RunAll(pRec: TC4Rec; pFx: TT4e7Fx; pLeft: TStringList);
begin
  var Bad: string:= pFx.P('bad-manifest.json');
  TFile.WriteAllText(Bad, '{bad', TEncoding.ASCII);
  var A: TCase:= NewCase(pFx, 'a');
  var R: TDLProcResult:= RunApply(pFx, A, ['DRAGLINT_MANIFEST', Bad]);
  var Left: TArray<string>:= Scratch(A);
  pLeft.AddStrings(Left);
  var Out: string:= R.Both;
  pRec.Add(CHK[0], (R.ExitCode = 1) and PsMatch(Out, 're-index failed|index exited') and PsMatch(Out, '\(log: '),
    'exit ' + R.ExitCode.ToString + ' ' + Out.Substring(0, Min(LOG_SHOWN, Out.Length)));
  pRec.Add(CHK[1], Length(Left) = 0, string.Join(', ', Left));
  var B: TCase:= NewCase(pFx, 'b');
  R:= RunApply(pFx, B, ['DRAGLINT_MANIFEST', Bad, 'DRAGLINT_CYCLEFIX_KEEP_SCRATCH', '1']);
  Left:= Scratch(B);
  pLeft.AddStrings(Left);
  pRec.Add(CHK[2], Length(Left) >= 1, 'exit ' + R.ExitCode.ToString);
  var C: TCase:= NewCase(pFx, 'c');
  R:= RunApply(pFx, C, []);
  Left:= Scratch(C);
  pLeft.AddStrings(Left);
  pRec.Add(CHK[3], (R.ExitCode = 0) and (Length(Left) = 0), 'exit ' + R.ExitCode.ToString + ' left=' + string.Join(', ', Left));
end;

procedure TDLT4e7CyclefixReindexFailScratchTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7reidxfail');
  var Leftovers: TStringList:= TStringList.Create;
  try
    try
      RunAll(FRec, Fx, Leftovers);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    for var D: string in Leftovers do
      try
        TDirectory.Delete(D, True);
      except
        on E: EInOutError do
          System.Writeln(ErrOutput, 'DLT.T4e7: scratch not deleted: ' + E.Message);
      end;
    Leftovers.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixReindexFailScratchTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixReindexFailScratchTest.TT4e7CyclefixReindexFailScratchCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixReindexFailScratchCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixReindexFailScratchTest);

end.
