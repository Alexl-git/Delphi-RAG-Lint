unit DLT.T220psfhelp.EncodingGuardPs51Parity;

/// <summary>Twin of run_encoding_guard_ps51_parity.ps1: tests\autotest\run_encoding_guard.ps1 must give the SAME verdict
/// and scan the SAME files under Windows PowerShell 5.1 and pwsh 7 (1.52.2).</summary>
/// <remarks>2 runner checks -> 2 tests, 1:1. The helper stays PowerShell (it is also the battery's encoding guard); the twin
/// spawns it twice through DLT.T220psfhelp.Common (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt). Like the runner, it
/// books both checks as skipped when either shell is absent. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_encoding_guard_ps51_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEncodingGuardPs51ParityTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the guard under both shells once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure Ps51ParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_P1 = 'P1 same verdict';
  ID_P2 = 'P2 same number of files scanned';
  SKIP_TEXT = 'SKIP: needs both powershell.exe 5.1 and pwsh 7';

type
  TGuardRun = record
    Exit: Integer;
    Verdict: string;
    Scanned: Integer;
    Fails: string;
  end;

function RunGuard(const pShell, pGuard: string): TGuardRun;
begin
  var R: TDLProcResult:= PsfRunScript(pShell, pGuard, []);
  Result.Exit:= R.ExitCode;
  Result.Verdict:= '';
  Result.Fails:= '';
  Result.Scanned:= -1;
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= R.Both;
    for var L: string in Lines do
    begin
      if L.StartsWith('ENCODING GUARD: ') then Result.Verdict:= L;
      var M: TMatch:= TRegEx.Match(L, 'files scanned \((\d+)\)');  // dl:ok regex-created-in-loop@eb8d -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
      if M.Success and (Result.Scanned < 0) then Result.Scanned:= StrToInt(M.Groups[1].Value);
      if TRegEx.IsMatch(L, '^\s*\[FAIL\]') then Result.Fails:= Result.Fails + L.Trim + ' | ';  // dl:ok regex-created-in-loop@1c15 -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
    end;
  finally
    Lines.Free;
  end;
end;

procedure TDLT220psfhelpEncodingGuardPs51ParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Ps51: string:= PsfPs51Exe;
  var Pw: string:= PsfPwshExe;
  if (Ps51 = '') or (Pw = '') then
  begin
    FRec.Add(ID_P1, True, SKIP_TEXT);
    FRec.Add(ID_P2, True, SKIP_TEXT);
    Exit;
  end;
  var Guard: string:= TDLPaths.Repo('tests\autotest\run_encoding_guard.ps1');
  var A: TGuardRun:= RunGuard(Ps51, Guard);
  var B: TGuardRun:= RunGuard(Pw, Guard);
  FRec.Add(ID_P1, (A.Verdict = B.Verdict) and (A.Exit = B.Exit),
    Format('5.1=[%s exit %d] 7=[%s exit %d] 5.1 fails: %s', [A.Verdict, A.Exit, B.Verdict, B.Exit, A.Fails]));
  FRec.Add(ID_P2, (A.Scanned = B.Scanned) and (A.Scanned > 0), Format('5.1=%d 7=%d', [A.Scanned, B.Scanned]));
end;

procedure TDLT220psfhelpEncodingGuardPs51ParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEncodingGuardPs51ParityTest.Ps51ParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('Ps51ParityCheck', [ID_P1, ID_P2]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEncodingGuardPs51ParityTest);

end.
