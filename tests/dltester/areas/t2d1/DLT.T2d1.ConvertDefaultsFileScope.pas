unit DLT.T2d1.ConvertDefaultsFileScope;

/// <summary>convert-* verbs do not read a `.drag-lint.json` defaults file above the working directory: no
/// "(loaded defaults" banner, a "db" or "project" key with no --db is exit 3, an explicit --db only yields a
/// note, a leading flag does not slip past the verb parse, an inert file is silent; a non-convert verb still
/// loads the file (control).</summary>
/// <remarks>Twin of tests\autotest\run_convert_defaults_file_scope.ps1 (12 checks -> 12 tests). The scratch
/// folder holds the machine paths the fixtures name. Category t2d1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_convert_defaults_file_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d1')]
  TDLT2d1ConvertDefaultsFileScopeTest = class
  strict private
    FWork, FWithDb, FSubDb, FSubInert, FSubProj, FCfgDb: string;
    FCtl, FB1, FB3, FB4, FB5, FB2: string;
    FB1Exit, FB3Exit, FB4Exit: Integer;
    function Exec(const pCwd: string; const pArgs: array of string; out pCode: Integer): string;
  public
    /// <summary>Stages the three trees and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>C1: a non-convert verb still loads the defaults file and says so.</summary>
    [Test] procedure C1_ControlNonConvertLoads;
    /// <summary>B1: convert-apply prints no "(loaded defaults" banner.</summary>
    [Test] procedure B1_NoBanner;
    /// <summary>B1b: the config "db" is not used as an explicit --db.</summary>
    [Test] procedure B1b_ConfigDbNotExplicit;
    /// <summary>B1c: no --db and a "db" key is exit 3.</summary>
    [Test] procedure B1c_Exit3;
    /// <summary>B1d: the error names the file, the key and --db.</summary>
    [Test] procedure B1d_ErrorNames;
    /// <summary>B3: a "project" key is the same refusal.</summary>
    [Test] procedure B3_ProjectKey;
    /// <summary>B4: positive control, an explicit --db runs (exit 0).</summary>
    [Test] procedure B4_ExplicitDbRuns;
    /// <summary>B4b: the ignored file is named in one note.</summary>
    [Test] procedure B4b_IgnoredNote;
    /// <summary>B5: a leading flag does not run convert-apply on the config db.</summary>
    [Test] procedure B5_LeadingFlag;
    /// <summary>B5b: positive control, a real run prints the line B5 looks for.</summary>
    [Test] procedure B5b_ControlPrintsLine;
    /// <summary>B2: an inert defaults file is silent for convert-validate.</summary>
    [Test] procedure B2_InertSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2d1.Common;

const
  EXIT_BAD_CONFIG = 3;

function TDLT2d1ConvertDefaultsFileScopeTest.Exec(const pCwd: string; const pArgs: array of string; out pCode: Integer): string;
begin
  var R:= TDA.Run(pArgs, pCwd);
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d1-dfscope');
  FWithDb:= TPath.Combine(FWork, 'withdb');
  var Inert: string:= TPath.Combine(FWork, 'inert');
  FSubDb:= TPath.Combine(FWithDb, 'sub');
  FSubInert:= TPath.Combine(Inert, 'sub');
  var WithProj: string:= TPath.Combine(FWork, 'withproj');
  FSubProj:= TPath.Combine(WithProj, 'sub');
  for var D: string in [FSubDb, FSubInert, FSubProj] do
    TDirectory.CreateDirectory(D);
  FCfgDb:= TPath.Combine(FWithDb, 'from-config.sqlite');
  TDA.Write(TPath.Combine(FWithDb, '.drag-lint.json'), '{ "db": "' + FCfgDb.Replace('\', '\\') + '" }');
  TDA.Write(TPath.Combine(Inert, '.drag-lint.json'), '{ "_comment": ["nothing the defaults reader applies"], "scan": { "library": true } }');
  TDA.Write(TPath.Combine(WithProj, '.drag-lint.json'), '{ "project": "C:\\nowhere\\x.dproj" }');
  for var D: string in [FSubDb, FSubProj] do
  begin
    TDA.Write(TPath.Combine(D, 'U.pas'), 'unit U;'#10'interface'#10'implementation'#10'end.'#10);
    TDA.Write(TPath.Combine(D, 'r.rules'), '#convert TA -> TB, UB'#10);
  end;
  TDA.Write(TPath.Combine(FSubDb, 'use.rules'), '#use Classes'#10);
  var UDb: string:= TPath.Combine(FWork, 'u.sqlite');
  var Rc: Integer;
  Exec(FWork, ['index', FSubDb, '--db', UDb], Rc);
  FCtl:= Exec(FSubDb, ['--version'], Rc);
  FB1:= Exec(FSubDb, ['convert-apply', '--unit', 'U.pas', '--rules', 'r.rules'], FB1Exit);
  FB3:= Exec(FSubProj, ['convert-apply', '--unit', 'U.pas', '--rules', 'r.rules'], FB3Exit);
  FB4:= Exec(FSubDb, ['convert-apply', '--unit', 'U.pas', '--rules', 'use.rules', '--db', UDb], FB4Exit);
  FB5:= Exec(FSubDb, ['--quiet', 'convert-apply', '--unit', 'U.pas', '--rules', 'use.rules'], Rc);
  FB2:= Exec(FSubInert, ['convert-validate', '--rules', 'nosuch.rules', '--db', 'nosuch.sqlite'], Rc);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.C1_ControlNonConvertLoads;
begin
  Assert.IsTrue(FCtl.Contains('(loaded defaults from ' + FWithDb + '\.drag-lint.json)'), FCtl);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B1_NoBanner;
begin
  Assert.IsFalse(TDA.Rx(FB1, '\(loaded defaults from'), FB1);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B1b_ConfigDbNotExplicit;
begin
  Assert.IsFalse(TDA.Rx(FB1, '--db #\d+ of \d+ does not exist: ' + TDA.Esc(FCfgDb)), FB1);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B1c_Exit3;
begin
  Assert.AreEqual(EXIT_BAD_CONFIG, FB1Exit, FB1);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B1d_ErrorNames;
begin
  Assert.IsTrue(FB1.Contains(FWithDb + '\.drag-lint.json') and FB1.Contains('"db"') and FB1.Contains('--db explicitly'), FB1);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B3_ProjectKey;
begin
  Assert.IsTrue((FB3Exit = EXIT_BAD_CONFIG) and FB3.Contains('"project"'), 'exit=' + IntToStr(FB3Exit) + ' ' + FB3);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B4_ExplicitDbRuns;
begin
  Assert.AreEqual(0, FB4Exit, FB4);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B4b_IgnoredNote;
begin
  Assert.IsTrue(TDA.Rx(FB4, 'note: ignoring "db" in ' + TDA.Esc(FWithDb + '\.drag-lint.json')), FB4);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B5_LeadingFlag;
begin
  Assert.IsTrue(TDA.Rx(FB5, 'unknown-verb') and not TDA.Rx(FB5, '(?m)^convert-apply: ') and not FB5.Contains(FCfgDb), FB5);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B5b_ControlPrintsLine;
begin
  Assert.IsTrue(TDA.Rx(FB4, '(?m)^convert-apply: '), FB4);
end;

procedure TDLT2d1ConvertDefaultsFileScopeTest.B2_InertSilent;
begin
  Assert.IsFalse(TDA.Rx(FB2, '\(loaded defaults from|drag-lint\.json'), FB2);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d1ConvertDefaultsFileScopeTest);

end.
