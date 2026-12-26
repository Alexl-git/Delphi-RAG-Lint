unit DLT.T4fs12.LintallCorruptLibrary;

/// <summary>Twin of run_lintall_corrupt_library.ps1 (lane CLIFIX C1, #16): a library DB that is not a SQLite file (first 4 KB zeroed) must DEGRADE lint-all exactly as lint-project does: same findings as a run without the library, exit code unchanged, and one line "warning: library DB &lt;path&gt; unreadable (&lt;sqlite message&gt;) -- continuing without it"; no FATAL. Positive control: the intact library prints no warning. Control: lint-project, library resolved from an engine-copy manifest, prints the same text.</summary>
/// <remarks>Twin of run_lintall_corrupt_library.ps1, check for check: 12 labels; 2.8 adds two (a second --db of lint-project, lint of one unit). Everything runs on scratch copies (fixture tests\lint-project\dup-unit indexed twice, one copy corrupted); no real DB or manifest is touched. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_corrupt_library.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LintallCorruptLibraryTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintallCorruptCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LabIdxProj = 'index project';
  LabIdxLib = 'index library';
  LabCount = 'no-library run produced a count';
  LabControl = 'positive control: intact library, no warning';
  LabNoFatal = 'corrupt 2nd --db: no FATAL';
  LabExit = 'corrupt 2nd --db: exit code as without library';
  LabWarn = 'corrupt 2nd --db: warning line';
  LabCountEq = 'corrupt 2nd --db: finding count equals no-library run';
  LabLibDb = '--library-db corrupt: no FATAL, count equal';
  LabManifest = 'manifest-resolved corrupt library, lint-all: no FATAL + warning';
  LabLpNoFatal = 'control lint-project (manifest-resolved): no FATAL';
  LabLpWarn = 'control lint-project: same warning text';
  LabLpTwo = 'lint-project, corrupt 2nd --db: no FATAL';
  LabLint = 'lint of one unit, corrupt library: no FATAL + warning';
  WarnRx = 'warning: library DB .+ unreadable \(.+\) -- continuing without it';
  Manifest = '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"sections":[{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win64"]}]}}';
  ZeroBytes = 4096;

/// <summary>The N of "lint-all: N finding", or -1 when the line is absent.</summary>
function CountFindings(const pOut: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'lint-all: (\d+) finding');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure TDLT4fs12LintallCorruptLibraryTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs12-corruptlib');
  try
    var Exe: string:= TT3.HermeticExe;
    var Fx: string:= TPath.Combine(Root, 'fx');
    TDirectory.CreateDirectory(Fx);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint-project\dup-unit')) do
      TFile.Copy(F, TPath.Combine(Fx, ExtractFileName(F)), True);
    var Proj: string:= TPath.Combine(Root, 'proj.sqlite');
    var Good: string:= TPath.Combine(Root, 'library-Win64.sqlite');
    var Bad: string:= TPath.Combine(Root, 'library-Win64-bad.sqlite');
    var Code: Integer;
    TH12.Both(Exe, ['index', Fx, '--db', Proj], Root, Code);
    FRec.Add(LabIdxProj, Code = 0);
    TH12.Both(Exe, ['index', Fx, '--db', Good], Root, Code);
    FRec.Add(LabIdxLib, Code = 0);
    TFile.Copy(Good, Bad, True);
    var Fs: TFileStream:= TFileStream.Create(Bad, fmOpenReadWrite);
    try
      var Zeros: TBytes;
      SetLength(Zeros, ZeroBytes);
      Fs.WriteBuffer(Zeros, ZeroBytes);
    finally
      Fs.Free;
    end;

    var Eng: string:= TPath.Combine(Root, 'eng');
    var EngExe: string:= TH12.NewEngine(Exe, Eng, Manifest);
    TFile.Copy(Bad, TPath.Combine(Eng, 'library-Win64.sqlite'), True);

    var CNone, COk, CRb, CRbx, CRm, CLp: Integer;
    var None: string:= TH12.Both(Exe, ['lint-all', '--db', Proj], Root, CNone);
    var Ok: string:= TH12.Both(Exe, ['lint-all', '--db', Proj, '--db', Good], Root, COk);
    var Rb: string:= TH12.Both(Exe, ['lint-all', '--db', Proj, '--db', Bad], Root, CRb);
    var Rbx: string:= TH12.Both(Exe, ['lint-all', '--db', Proj, '--library-db', Bad], Root, CRbx);
    var Rm: string:= TH12.Both(EngExe, ['lint-all', '--db', Proj], Root, CRm);
    var Lp: string:= TH12.Both(EngExe, ['lint-project', '--db', Proj], Root, CLp);
    var CLp2, CLint: Integer;
    var Lp2: string:= TH12.Both(Exe, ['lint-project', '--db', Proj, '--db', Bad], Root, CLp2);
    var OneUnit: string:= TDirectory.GetFiles(Fx, '*.pas')[0];
    var Lint: string:= TH12.Both(EngExe, ['lint', OneUnit, '--db', Proj], Root, CLint);

    FRec.Add(LabCount, CountFindings(None) >= 0, 'n=' + IntToStr(CountFindings(None)));
    FRec.Add(LabControl, not TH12.Match(Ok, 'warning: library DB'));
    FRec.Add(LabNoFatal, not TH12.Match(Rb, 'FATAL'));
    FRec.Add(LabExit, CRb = CNone, '(' + IntToStr(CRb) + ' vs ' + IntToStr(CNone) + ')');
    FRec.Add(LabWarn, TH12.Match(Rb, WarnRx));
    FRec.Add(LabCountEq, CountFindings(Rb) = CountFindings(None));
    FRec.Add(LabLibDb, (not TH12.Match(Rbx, 'FATAL')) and (CountFindings(Rbx) = CountFindings(None)));
    FRec.Add(LabManifest, (not TH12.Match(Rm, 'FATAL')) and TH12.Match(Rm, WarnRx));
    FRec.Add(LabLpNoFatal, not TH12.Match(Lp, 'FATAL'));
    FRec.Add(LabLpWarn, TH12.Match(Lp, WarnRx));
    FRec.Add(LabLpTwo, not TH12.Match(Lp2, 'FATAL'), Lp2);
    FRec.Add(LabLint, not TH12.Match(Lint, 'FATAL') and TH12.Match(Lint, WarnRx), Lint);
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs12LintallCorruptLibraryTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LintallCorruptLibraryTest.T1LintallCorruptCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintallCorruptCheck', [LabIdxProj, LabIdxLib, LabCount, LabControl, LabNoFatal, LabExit, LabWarn, LabCountEq, LabLibDb, LabManifest, LabLpNoFatal, LabLpWarn, LabLpTwo, LabLint]);
  TDUnitX.RegisterTestFixture(TDLT4fs12LintallCorruptLibraryTest);

end.
