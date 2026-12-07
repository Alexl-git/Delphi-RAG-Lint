unit DLT.T4ds7.Tails166iFixSeam;

/// <summary>Twin of run_v166_TAILS166I_fix_seam_user_temp.ps1: lint --fix --apply under the rename/fix TEST SEAM (DRAGLINT_RENAME_TEST_UNGATED=1) treats the user's own temp folder (%LOCALAPPDATA%\Temp) as a temp root even when TEMP/TMP point elsewhere, and compares the 8.3 short and long spellings of one folder as equal; controls: seam OFF and a folder under LOCALAPPDATA that is not Temp are REFUSED (no-project) and leave the file untouched.</summary>
/// <remarks>All 4 checks (1:1; case B passes as SKIP when the volume makes no 8.3 names, as the runner skips it). The fixture folders live under the user's %LOCALAPPDATA%\Temp because that location IS the subject of the runner (dl-hyg:ok on those lines); they are removed in a finally. Environment variables are saved and restored around every case. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS166I_fix_seam_user_temp.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Tails166iFixSeamTest = class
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
    procedure T1Tails166iFixSeamCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  System.RegularExpressions,
  Winapi.Windows;

type
  /// <summary>One fix case: the exit code, the merged output and what became of the file.</summary>
  TFixCase = record
    Code: Integer;
    Text: string;
    Fixed: Boolean;
    Untouched: Boolean;
  end;

function ShortPathOf(const pDir: string): string;
begin
  var Buf: array[0..MAX_PATH] of Char;
  var N: DWORD:= GetShortPathName(PChar(pDir), @Buf, Length(Buf));
  Result:= (if (N > 0) and (N <= MAX_PATH) then string(PChar(@Buf)) else pDir);
end;

/// <summary>Invoke-FixCase: copy the fixture into pWork, index it, run `lint --fix --apply` with the given environment (name, value pairs; an empty value removes the variable), restore the environment.</summary>
function InvokeFixCase(pFx: TC4Fx; const pWork: string; const pEnv: array of string): TFixCase;
begin
  TDirectory.CreateDirectory(pWork);
  var File_: string:= pWork + '\uempty.pas';
  var Fix: string:= TDLPaths.Repo('tests\autofix\fixtures\empty-procedure-body');
  TFile.Copy(Fix + '\uempty.pas', File_, True);
  var Db: string:= pWork + '\_case.sqlite';
  var Saved: TArray<string>:= nil;
  var I: Integer:= 0;
  while I < High(pEnv) do
  begin
    Saved:= Saved + [GetEnvironmentVariable(pEnv[I])];
    Inc(I, 2);
  end;
  pFx.Cwd:= pWork;
  try
    I:= 0;
    while I < High(pEnv) do
    begin
      SetEnvironmentVariable(PChar(pEnv[I]), (if pEnv[I + 1] = '' then nil else PChar(pEnv[I + 1])));
      Inc(I, 2);
    end;
    TT3.Go(pFx, ['index', pWork, '--db', Db]);
    var R: TDLProcResult:= TT3.Go(pFx, ['lint', '--file', File_, '--fix', '--fix-rule', 'empty-procedure-body', '--apply', '--no-backup', '--db', Db]);
    Result.Code:= R.ExitCode;
    Result.Text:= R.Both;
  finally
    I:= 0;
    while I < High(pEnv) do
    begin
      SetEnvironmentVariable(PChar(pEnv[I]), (if Saved[I div 2] = '' then nil else PChar(Saved[I div 2])));
      Inc(I, 2);
    end;
    pFx.Cwd:= '';
  end;
  var Now_: string:= TFile.ReadAllText(File_, TEncoding.ANSI);
  Result.Fixed:= Now_ = TFile.ReadAllText(Fix + '\uempty.fixed.pas', TEncoding.ANSI);
  Result.Untouched:= Now_ = TFile.ReadAllText(Fix + '\uempty.pas', TEncoding.ANSI);
end;

procedure TDLT4ds7Tails166iFixSeamTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7t166i');
  var Lad: string:= GetEnvironmentVariable('LOCALAPPDATA');
  var Tag: string:= IntToStr(GetCurrentProcessId);
  var Base: string:= Lad + '\Temp\dl-t166i-' + Tag;  // dl-hyg:ok the subject of the runner is the user's own %LOCALAPPDATA%\Temp as a temp root; the folder is removed in the finally below
  var BaseLong: string:= Lad + '\Temp\dl-t166i-' + Tag + '-longfoldername';  // dl-hyg:ok same: removed in the finally below
  var BaseOff: string:= Lad + '\dl-t166i-' + Tag;  // dl-hyg:ok control D: a folder under LOCALAPPDATA but NOT Temp; removed in the finally below
  try
    // A
    var R: TFixCase:= InvokeFixCase(Fx, Base + '\a\work', ['TEMP', Base + '\a\tmp', 'TMP', Base + '\a\tmp', 'DRAGLINT_TEMP', Base + '\a\tmp', 'DRAGLINT_RENAME_TEST_UNGATED', '1']);
    FRec.Add('A user temp, TEMP redirected to a sibling: fix applied', (R.Code = 0) and R.Fixed, Format('exit=%d %s', [R.Code, R.Text.Trim]));
    // B
    TDirectory.CreateDirectory(BaseLong);
    var Short: string:= ShortPathOf(BaseLong);
    if (Short = BaseLong) or not Short.Contains('~') then
      FRec.Add('B TEMP spelled 8.3, fixture spelled long: fix applied', True, 'SKIP: no 8.3 name for ' + BaseLong)
    else
    begin
      R:= InvokeFixCase(Fx, BaseLong + '\work', ['TEMP', Short, 'TMP', Base + '\b\tmp', 'DRAGLINT_TEMP', Short, 'LOCALAPPDATA', 'C:\dl-t166i-no-such-dir', 'DRAGLINT_RENAME_TEST_UNGATED', '1']);  // dl:ok hardcoded-absolute-path@33ea -- REVIEWED 2026-12-06 DTEST4D: path copied from the runner: a control input or a tool location, never created or written
      FRec.Add('B TEMP spelled 8.3, fixture spelled long: fix applied', (R.Code = 0) and R.Fixed, Format('exit=%d %s', [R.Code, R.Text.Trim]));
    end;
    // C
    R:= InvokeFixCase(Fx, Base + '\c\work', ['TEMP', Base + '\c\tmp', 'TMP', Base + '\c\tmp', 'DRAGLINT_TEMP', Base + '\c\tmp', 'DRAGLINT_RENAME_TEST_UNGATED', '']);
    FRec.Add('C control: seam OFF -> REFUSED (no-project), file untouched', (R.Code <> 0) and R.Untouched and TRegEx.IsMatch(R.Text, 'REFUSED \(no-project\)'), Format('exit=%d %s', [R.Code, R.Text.Trim]));
    // D
    R:= InvokeFixCase(Fx, BaseOff + '\work', ['TEMP', Base + '\d\tmp', 'TMP', Base + '\d\tmp', 'DRAGLINT_TEMP', Base + '\d\tmp', 'DRAGLINT_RENAME_TEST_UNGATED', '1']);
    FRec.Add('D control: LOCALAPPDATA but not Temp -> REFUSED, file untouched', (R.Code <> 0) and R.Untouched and TRegEx.IsMatch(R.Text, 'REFUSED \(no-project\)'), Format('exit=%d %s', [R.Code, R.Text.Trim]));
  finally
    for var D: string in [Base, BaseLong, BaseOff] do
      if TDirectory.Exists(D) then
        TDirectory.Delete(D, True);
    Fx.Free;
  end;
end;


procedure TDLT4ds7Tails166iFixSeamTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Tails166iFixSeamTest.T1Tails166iFixSeamCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Tails166iFixSeamCheck', [
    'A user temp, TEMP redirected to a sibling: fix applied',
    'B TEMP spelled 8.3, fixture spelled long: fix applied',
    'C control: seam OFF -> REFUSED (no-project), file untouched',
    'D control: LOCALAPPDATA but not Temp -> REFUSED, file untouched']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Tails166iFixSeamTest);

end.