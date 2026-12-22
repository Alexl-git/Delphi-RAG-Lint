unit DLT.T220psfhelp.EncodingGuardBareCr;

/// <summary>Twin of run_encoding_guard_barecr_control.ps1: the positive control for the "no bare CR" clause of
/// tests\autotest\run_encoding_guard.ps1 (v164 TESTINFRA5 item 2).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. The twin builds a scratch repo, runs the REAL guard against it with -Repo
/// (spawned through DLT.T220psfhelp.Common: owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt) and asserts the clause exists and
/// passes on a clean CRLF tree and fails on a mid-line bare CR, a trailing bare CR and a tracked offender with and without a
/// trailing backslash on -Repo. A guard without the clause fails check A (the control cannot pass against it). Category
/// t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_encoding_guard_barecr_control.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEncodingGuardBareCrTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole control once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure BareCrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_A1 = 'A: clean CRLF tree has a bare-CR check';
  ID_A2 = 'A: ... and it PASSES';
  ID_A3 = 'A: guard exit 0 on the clean tree';
  ID_B1 = 'B: bare CR mid-line -> the check FAILS';
  ID_B2 = 'B: guard exit 1';
  ID_B3 = 'B: the offender is named';
  ID_C1 = 'C: trailing bare CR (last byte) -> the check FAILS';
  ID_D1 = 'D: tracked offender, -Repo without a trailing backslash -> FAILS';
  ID_E1 = 'E: the same tree given WITH a trailing backslash -> FAILS too';
  NEEDLE = '\[(PASS|FAIL)\] no bare CR';

function Bytes(const pText: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(pText);
end;

function NeedleLines(const pOut: string): TArray<string>;
begin
  Result:= [];
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= pOut;
    for var L: string in Lines do
      if TRegEx.IsMatch(L, NEEDLE) then Result:= Result + [L];  // dl:ok regex-created-in-loop@6439 -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
  finally
    Lines.Free;
  end;
end;

procedure ReleaseGit(const pGitDir: string);
begin
  if not TDirectory.Exists(pGitDir) then Exit;
  for var F: string in TDirectory.GetFiles(pGitDir, '*', TSearchOption.soAllDirectories) do
    TFile.SetAttributes(F, []);
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Pw: string:= PsfPwshExe;
  if Pw = '' then
  begin
    for var Id: string in [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2, ID_B3, ID_C1, ID_D1, ID_E1] do
      FRec.Add(Id, False, 'PowerShell 7 is not on PATH (a missing tool is a failure, not a skip)');
    Exit;
  end;
  var Guard: string:= TDLPaths.Repo('tests\autotest\run_encoding_guard.ps1');
  var Fx: TC4Fx:= TC4Fx.Create('psfbarecr');
  try
    var Tmp: string:= Fx.Work;
    TDirectory.CreateDirectory(TPath.Combine(Tmp, 'tests'));
    TFile.Copy(TDLPaths.Repo('.gitattributes'), TPath.Combine(Tmp, '.gitattributes'), True);
    { the guard asserts its deliberate-violation fixtures exist: mirror them into the scratch repo }
    var GSrc: string:= TFile.ReadAllText(Guard, TEncoding.ASCII);
    for var M: TMatch in TRegEx.Matches(GSrc, '(?m)^\s+''(tests/[^'']+)''\s*=\s*\r?$') do
    begin
      var Rel: string:= M.Groups[1].Value.Replace('/', '\');
      var Dst: string:= TPath.Combine(Tmp, Rel);
      TDirectory.CreateDirectory(ExtractFilePath(Dst));
      TFile.Copy(TDLPaths.Repo(Rel), Dst, True);
    end;
    TFile.WriteAllBytes(TPath.Combine(Tmp, 'tests\Good.pas'), Bytes('unit Good;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));

    var Run: TFunc<string, TDLProcResult>:=
      function(pRoot: string): TDLProcResult
      begin
        Result:= PsfRunScript(Pw, Guard, ['-Repo', pRoot]);
      end;

    var A: TDLProcResult:= Run(Tmp);
    var La: TArray<string>:= NeedleLines(A.Both);
    FRec.Add(ID_A1, Length(La) = 1, string.Join(' | ', La));
    FRec.Add(ID_A2, (Length(La) = 1) and La[0].Contains('[PASS]'), string.Join(' | ', La));
    FRec.Add(ID_A3, A.ExitCode = 0, Format('(rc=%d)', [A.ExitCode]));

    var Bad: string:= TPath.Combine(Tmp, 'tests\Bad.pas');
    TFile.WriteAllBytes(Bad, Bytes('unit Bad;'#13#10'var a: Integer;'#13'var b: Integer;'#13#10'end.'#13#10));
    var B: TDLProcResult:= Run(Tmp);
    var Lb: TArray<string>:= NeedleLines(B.Both);
    FRec.Add(ID_B1, (Length(Lb) = 1) and Lb[0].Contains('[FAIL]'), string.Join(' | ', Lb));
    FRec.Add(ID_B2, B.ExitCode = 1, Format('(rc=%d)', [B.ExitCode]));
    FRec.Add(ID_B3, B.Both.Contains('Bad.pas'), 'Bad.pas not named');

    TFile.WriteAllBytes(Bad, Bytes('unit Bad;'#13#10'end.'#13#10#13));
    var C: TDLProcResult:= Run(Tmp);
    var Lc: TArray<string>:= NeedleLines(C.Both);
    FRec.Add(ID_C1, (Length(Lc) = 1) and Lc[0].Contains('[FAIL]'), string.Join(' | ', Lc));

    { 1.69 RULES-TAIL: a -Repo with a trailing backslash cut one character too many off every relative path, so no file matched
      git's list, every violation became an "untracked" WARN and the guard passed on a bad tree. }
    var Git: string:= FileSearch('git.exe', GetEnvironmentVariable('PATH'));
    TDLProcess.Run(Git, ['-C', Tmp, 'init', '-q']);
    TDLProcess.Run(Git, ['-C', Tmp, '-c', 'core.autocrlf=false', '-c', 'core.safecrlf=false', 'add', '-A']);
    var D: TDLProcResult:= Run(Tmp);
    var Ld: TArray<string>:= NeedleLines(D.Both);
    FRec.Add(ID_D1, (Length(Ld) = 1) and Ld[0].Contains('[FAIL]'), string.Join(' | ', Ld));
    var E: TDLProcResult:= Run(Tmp + '\');
    var Le: TArray<string>:= NeedleLines(E.Both);
    FRec.Add(ID_E1, (Length(Le) = 1) and Le[0].Contains('[FAIL]'), string.Join(' | ', Le));
    ReleaseGit(TPath.Combine(Tmp, '.git'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.BareCrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BareCrCheck', [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2, ID_B3, ID_C1, ID_D1, ID_E1]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEncodingGuardBareCrTest);

end.
