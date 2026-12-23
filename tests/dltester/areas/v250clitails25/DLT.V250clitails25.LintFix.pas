unit DLT.V250clitails25.LintFix;

/// <summary>2.5 row LINTFIXLITTER25: a gated `lint --fix --apply` that BUILT leaves no `.BCK&lt;n&gt;` copy and no recovery.txt
/// block beside the source (a recovery.txt that existed before is byte-identical afterwards); a write that failed leaves
/// the source recoverable: a rolled-back write restores it, and a rollback that FAILED keeps the backup and the recovery.txt
/// block that names it. Before the fix every applied run left NAME.pas.BCK1 and a recovery.txt block.</summary>
/// <remarks>Category v250clitails25. Needs dcc (rsvars.bat): without it the three runs pass with a SKIP text, as the other
/// gated twins. Fixture: tests\fixtures\refactor\narrowparam plus Basic.pas with one redundant-parentheses finding. The failed
/// write is staged by an rsvars stub that fails the AFTER-build (a .BCK file exists then) and makes Basic.pas read-only, so the
/// gate's rollback cannot rewrite it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The lint --fix backup contract checks.</summary>
  [TestFixture]
  [Category('v250clitails25')]
  TDLV250clitails25LintFix = class
  strict private
    FSkipped: Boolean;
    FOkExit: Integer;
    FOkFixed: Boolean;
    FOkBackups: Integer;
    FOkRecovery: Boolean;
    FOkOut: string;
    FPriorExit: Integer;
    FPriorSame: Boolean;
    FPriorBackups: Integer;
    FFailExit: Integer;
    FFailBackups: Integer;
    FFailRecoveryNamesBackup: Boolean;
    FFailOut: string;
  public
    /// <summary>Runs the three gated lint --fix --apply scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>RED on the base (a .BCK1 stays): a write that built leaves no .BCK copy of the source.</summary>
    [Test] procedure AppliedFixLeavesNoBackupCopy;
    /// <summary>RED on the base (recovery.txt created): a write that built leaves no recovery.txt when none existed.</summary>
    [Test] procedure AppliedFixLeavesNoRecoveryFile;
    /// <summary>Control: the fix itself is written (exit 0, a redundant parenthesis level is gone).</summary>
    [Test] procedure AppliedFixIsWritten;
    /// <summary>RED on the base (a block is appended): an existing recovery.txt is byte-identical after a write that built, and no .BCK stays.</summary>
    [Test] procedure ExistingRecoveryFileIsUntouched;
    /// <summary>Positive control: a failed write whose rollback failed keeps the .BCK copy.</summary>
    [Test] procedure FailedRollbackKeepsTheBackup;
    /// <summary>Positive control: that kept recovery.txt names the backup, and the run exits non-zero.</summary>
    [Test] procedure FailedRollbackKeepsRecoveryBlockAndFails;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T4e.Dcc;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 v250 CLITAILS25: the gated twins' own rsvars default; the checks need dcc
  PRIOR_RECOVERY = 'prior recovery text'#13#10;
  BUILD_TIMEOUT = '600';

type
  TFx = record
    Dir: string;
    Db: string;
    Proj: string;
    Basic: string;
    Line: Integer;
  end;

function NewFx(const pTag: string): TFx;
begin
  Result.Dir:= TDLWorkDir.New(pTag);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\refactor\narrowparam')) do
  begin
    TFile.Copy(F, TPath.Combine(Result.Dir, TPath.GetFileName(F)));
  end;
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\refactor\extractmethod\Basic.pas'), TEncoding.ASCII);
  Text:= StringReplace(StringReplace(Text, #13#10, #10, [rfReplaceAll]), #10, #13#10, [rfReplaceAll]);
  Text:= Text.Replace('t := a + 1;', 't := ((a + 1));');
  Result.Basic:= TPath.Combine(Result.Dir, 'Basic.pas');
  TFile.WriteAllText(Result.Basic, Text, TEncoding.ASCII);
  var Dpr: string:= TPath.Combine(Result.Dir, 'NarrowParam.dpr');
  TFile.WriteAllText(Dpr, TFile.ReadAllText(Dpr).Replace('NpUse in ''NpUse.pas'';', 'NpUse in ''NpUse.pas'',' + #13#10 + '  Basic in ''Basic.pas'';'), TEncoding.ASCII);
  Result.Proj:= TPath.Combine(Result.Dir, 'NarrowParam.dproj');
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none'], Result.Dir);
  if R.ExitCode <> 0 then raise EOSError.CreateFmt('index %s exit %d', [pTag, R.ExitCode]);
  var Lines: TArray<string>:= Text.Split([#13#10]);
  Result.Line:= 0;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if Lines[I].Contains('t := ((a + 1))') then
    begin
      Result.Line:= I + 1;
      Break;
    end;
  end;
end;

function FixArgs(const pFx: TFx; const pExtra: TArray<string>): TArray<string>;
begin
  Result:= ['lint', '--file', pFx.Basic, '--db', pFx.Db, '--library-db', 'none', '--fix', '--fix-line', IntToStr(pFx.Line),
    '--fix-rule', 'redundant-parentheses', '--apply', '--build-timeout', BUILD_TIMEOUT] + pExtra;
end;

function CountBackups(const pDir: string): Integer;
begin
  Result:= Length(TDirectory.GetFiles(pDir, '*.BCK*'));
end;

{ the stub: the baseline build (no .BCK yet) runs for real; the after-build locks Basic.pas and fails }
function FailingStub(const pFx: TFx): string;
begin
  Result:= TPath.Combine(pFx.Dir, 'fail-rsvars.bat');
  TFile.WriteAllText(Result,
    '@echo off' + #13#10 +
    'call "' + RSVARS + '"' + #13#10 +
    'if not exist "' + pFx.Dir + '\*.BCK*" goto :eof' + #13#10 +
    'attrib +R "' + pFx.Basic + '"' + #13#10 +
    'exit /b 1' + #13#10, TEncoding.ASCII);
end;

procedure TDLV250clitails25LintFix.SetupFixture;
begin
  FSkipped:= not TT4eDcc.Available;
  if FSkipped then Exit;
  var Held: IT4eSlot:= TT4eDcc.Slot(False);  // dl:ok write-only-local@478f -- REVIEWED 2026-12-23 v250 CLITAILS25: the reference IS the held gate slot; dropping it releases the slot
  try
    var Ok: TFx:= NewFx('v250lf-ok');
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, FixArgs(Ok, []), Ok.Dir);
    FOkExit:= R.ExitCode;
    FOkOut:= R.Both;
    FOkFixed:= not TFile.ReadAllText(Ok.Basic).Contains('t := ((a + 1));');
    FOkBackups:= CountBackups(Ok.Dir);
    FOkRecovery:= TFile.Exists(TPath.Combine(Ok.Dir, 'recovery.txt'));

    var Prior: TFx:= NewFx('v250lf-prior');
    var RecPath: string:= TPath.Combine(Prior.Dir, 'recovery.txt');
    TFile.WriteAllText(RecPath, PRIOR_RECOVERY, TEncoding.ASCII);
    R:= TDLProcess.Run(TDLPaths.EngineExe, FixArgs(Prior, []), Prior.Dir);
    FPriorExit:= R.ExitCode;
    FPriorSame:= SameStr(TFile.ReadAllText(RecPath), PRIOR_RECOVERY);
    FPriorBackups:= CountBackups(Prior.Dir);

    var Fail: TFx:= NewFx('v250lf-fail');
    R:= TDLProcess.Run(TDLPaths.EngineExe, FixArgs(Fail, ['--rsvars', FailingStub(Fail)]), Fail.Dir);
    FFailExit:= R.ExitCode;
    FFailOut:= R.Both;
    FFailBackups:= CountBackups(Fail.Dir);
    var FailRec: string:= TPath.Combine(Fail.Dir, 'recovery.txt');
    FFailRecoveryNamesBackup:= TFile.Exists(FailRec) and TFile.ReadAllText(FailRec).Contains('.BCK');
    TFile.SetAttributes(Fail.Basic, []);  // the stub made it read-only; free it for the scratch cleanup
  finally
    Held:= nil;
  end;
end;

procedure TDLV250clitails25LintFix.AppliedFixIsWritten;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.AreEqual(0, FOkExit, 'exit code: ' + FOkOut);
  Assert.IsTrue(FOkFixed, 'the doubled parentheses lost a level: ' + FOkOut);
end;

procedure TDLV250clitails25LintFix.AppliedFixLeavesNoBackupCopy;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.AreEqual(0, FOkBackups, '.BCK files beside the source: ' + FOkOut);
end;

procedure TDLV250clitails25LintFix.AppliedFixLeavesNoRecoveryFile;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.IsFalse(FOkRecovery, 'recovery.txt beside the source: ' + FOkOut);
end;

procedure TDLV250clitails25LintFix.ExistingRecoveryFileIsUntouched;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.AreEqual(0, FPriorExit, 'exit code');
  Assert.IsTrue(FPriorSame, 'recovery.txt is byte-identical to before the run');
  Assert.AreEqual(0, FPriorBackups, '.BCK files beside the source');
end;

procedure TDLV250clitails25LintFix.FailedRollbackKeepsTheBackup;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.AreEqual(1, FFailBackups, 'the failed write keeps its .BCK copy: ' + FFailOut);
end;

procedure TDLV250clitails25LintFix.FailedRollbackKeepsRecoveryBlockAndFails;
begin
  if FSkipped then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  Assert.AreNotEqual(0, FFailExit, 'the failed write does not exit 0: ' + FFailOut);
  Assert.IsTrue(FFailRecoveryNamesBackup, 'recovery.txt names the .BCK copy: ' + FFailOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250clitails25LintFix);

end.
