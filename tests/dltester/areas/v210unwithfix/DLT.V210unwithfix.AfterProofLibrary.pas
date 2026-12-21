unit DLT.V210unwithfix.AfterProofLibrary;

/// <summary>`unwith --apply` and `lint --fix` on with-statement keep a rewrite whose body calls a LIBRARY member
/// (TStringList.Add): the after-proof re-index binds against the same --library-db the plan was made with.</summary>
/// <remarks>Fixture tests\fixtures\refactor\unwithlib (Report.pas: `with C do Lines.Add(...)`, Lines a TStringList), copied per
/// test and indexed WITH the platform library. The library is opened read-only through --library-db and never copied;
/// a machine without it, or without RAD Studio, skips. Before the fix the child re-index of the after-proof ran without
/// --library-db, so TStringList.Add came back (unbound) and a valid rewrite was refused as rebind-after. Every compiling
/// call holds one TT4eDcc slot. Category v210unwithfix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>The after-proof of the with fixer, with a library-bound call in the body.</summary>
  [TestFixture]
  [Category('v210unwithfix')]
  TDLV210UnwithfixAfterProofLibraryTest = class
  strict private
    FFx: TT4e7Fx;
    function UnitPath: string;
    function ProjectPath: string;
    function DbPath: string;
    function Verb(const pVerb: string; const pExtra: array of string): TDLProcResult;
  public
    /// <summary>Copies the fixture and indexes it with the platform library; skips without RAD Studio or the library.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>unwith --apply --library-db: exit 0, the block is rewritten, no rebind-after. Control: the plan lists the
    /// library call as kept bare and the fixture holds the block.</summary>
    [Test] procedure UnwithApplyKeepsLibraryBoundRewrite;
    /// <summary>lint --fix --fix-rule with-statement --apply --library-db: same rewrite, same proof.</summary>
    [Test] procedure LintFixKeepsLibraryBoundRewrite;
    /// <summary>lint --rule with-statement --fix without --apply (the in-process fixer's own after-proof): the fix is offered,
    /// not declined.</summary>
    [Test] procedure LintFixDryRunIsNotDeclined;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T4e.Dcc;

const
  FIXTURE = 'tests\fixtures\refactor\unwithlib';
  SUB = 'ul';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@3270 -- REVIEWED 2026-12-21 UNWITHFIX: the machine's platform library, opened read-only; the test skips when it is absent
  WITH_TEXT = 'with C do';
  REBIND = 'rebind-after';
  PLATFORM_NAME = 'win32';

function TDLV210UnwithfixAfterProofLibraryTest.UnitPath: string;
begin
  Result:= FFx.P(SUB + '\Report.pas');
end;

function TDLV210UnwithfixAfterProofLibraryTest.ProjectPath: string;
begin
  Result:= FFx.P(SUB + '\ShapeKit.dproj');
end;

function TDLV210UnwithfixAfterProofLibraryTest.DbPath: string;
begin
  Result:= FFx.P('ul.sqlite');
end;

procedure TDLV210UnwithfixAfterProofLibraryTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210unwithfix');
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
  if not TFile.Exists(LIBRARY_DB) then
    Assert.Pass('SKIP: no platform library (' + LIBRARY_DB + ')');
  FFx.CopyFixture(FIXTURE, SUB);
  var Ix: TC4Res:= FFx.IndexProj(ProjectPath, DbPath, ['--library-db', LIBRARY_DB]);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project');
end;

procedure TDLV210UnwithfixAfterProofLibraryTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV210UnwithfixAfterProofLibraryTest.Verb(const pVerb: string; const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= [pVerb, '--in', UnitPath, '--db', DbPath, '--library-db', LIBRARY_DB, '--project', ProjectPath,
    '--platform', PLATFORM_NAME, '--rsvars', T4E_RSVARS];
  for var Arg: string in pExtra do
    Args:= Args + [Arg];
  Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, Args, FFx.Work);
end;

procedure TDLV210UnwithfixAfterProofLibraryTest.UnwithApplyKeepsLibraryBoundRewrite;
begin
  Assert.Contains(TFile.ReadAllText(UnitPath), WITH_TEXT, 'control: the fixture holds the block');
  var Plan: TDLProcResult:= Verb('unwith', ['--plan']);
  Assert.AreEqual(0, Plan.ExitCode, Plan.Both);
  Assert.Contains(Plan.Both, '1 candidate(s), 0 refused', 'control: the plan makes the block a candidate');
  var Run: TDLProcResult:= Verb('unwith', ['--apply']);
  Assert.DoesNotContain(Run.Both, REBIND, 'the after-proof binds TStringList.Add as before');
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.DoesNotContain(TFile.ReadAllText(UnitPath), WITH_TEXT);
end;

procedure TDLV210UnwithfixAfterProofLibraryTest.LintFixKeepsLibraryBoundRewrite;
begin
  Assert.Contains(TFile.ReadAllText(UnitPath), WITH_TEXT, 'control: the fixture holds the block');
  var Run: TDLProcResult:= Verb('lint', ['--fix', '--fix-rule', 'with-statement', '--apply']);
  Assert.DoesNotContain(Run.Both, REBIND, 'the after-proof binds TStringList.Add as before');
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.DoesNotContain(TFile.ReadAllText(UnitPath), WITH_TEXT);
end;

procedure TDLV210UnwithfixAfterProofLibraryTest.LintFixDryRunIsNotDeclined;
begin
  var Run: TDLProcResult:= Verb('lint', ['--rule', 'with-statement', '--fix']);
  Assert.DoesNotContain(Run.Both, 'declined', 'the fixer after-proof binds TStringList.Add as before');
  Assert.Contains(Run.Both, 'pass --apply to write', 'control: the dry run offers the fix');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210UnwithfixAfterProofLibraryTest);

end.
