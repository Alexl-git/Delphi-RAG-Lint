unit DLT.T210psf14.LintConfigTests;

/// <summary>Twin of run_lintconfig_tests.ps1: the drag-lint-lint.json config unit tests (LintConfigTests.dpr): every PASS line the harness prints is one test, and it exits 0.</summary>
/// <remarks>Build-and-run runner: the harness .dpr is compiled with dcc64 through the machine-wide gate (TT4eDcc.Dcc64) in a scratch folder (the units' relative paths rewritten to absolute), run, and each PASS line of its output is one test (a missing PASS line is a failed test). One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintconfig_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14LintConfigTestsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintConfigTestsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DLT.T210psf14.Common;

function CheckIds: TArray<string>;
begin
  Result:= [
    'the harness compiles (dcc64)',
    'IR1 config A keeps its own list (trimmed, lower-cased)',
    'IR2 config B (no key) loaded AFTER A gets the default, not A''s list',
    'IR3 config A is unchanged by loading B',
    'IR4 no config at all: default cx,dx',
    'severity remap object-leak->error',
    'severity passthrough for unmapped',
    'disabled magic-number dropped',
    'non-disabled kept',
    'off-by-default + in enabled -> kept',
    'off-by-default + NOT enabled -> dropped',
    'threshold override too-many-parameters=3',
    'threshold default when unset',
    'profile ci adds deep-nesting to disabled',
    'profile REPLACES top-level disabled list wholesale',
    'profile INHERITS top-level severity (map field, per-key)',
    'profile INHERITS top-level thresholds (map field, per-key)',
    'AddEnabled re-includes off-by-default',
    'empty config keeps everything',
    'empty config default threshold',
    'empty config severity passthrough',
    'naming default class prefix T',
    'naming default field prefix F',
    'naming default param prefix p (preferred)',
    'naming default param prefixes p,A',
    'naming default param_hungarian allowed',
    'naming default method PascalCase',
    'naming param prefix disabled (empty)',
    'naming legacy empty param_prefix empties the accepted list',
    'naming field prefix overridden',
    'naming class prefix still default',
    'naming default keyword_case lowercase',
    'naming default min_identifier_len 3',
    'naming default short_identifier_check off',
    'naming default hungarian_prefixes nonempty',
    'naming keyword_case overridden empty',
    'naming min_identifier_len overridden 5',
    'naming short_identifier_check overridden true',
    'naming hungarian_prefixes overridden len 2',
    'naming hungarian_prefixes first foo',
    'autofix redundant-cast is IsAutoFix=True',
    'autofix self-assignment is IsAutoFix=False',
    'autofix rule not in EnabledIds',
    'enabling autofix rule keeps IsAutoFix true',
    'enabling a rule does not add it to autofix',
    'disabling an autofix rule keeps IsAutoFix true (independent)',
    'AddAutoFix adds without removing prior',
    'AddAutoFix adds new id',
    'AutoFixIds length 2',
    'serialized json drops the retired autofix key',
    'serialized json contains autofix_off key',
    'serialized json contains the brake rule id',
    'serialized json does not leak the autofix-only id',
    'reload after round-trip: autofix_off redundant-cast kept',
    'reload after round-trip: unrelated rule not autofix_off',
    'reload after round-trip: retired autofix list is gone',
    'I1 ifdef_allow loaded',
    'I1 ifdef_allow survives an unrelated save',
    'I1b a key the writer does not own survives too',
    'I2 edited ifdef_allow is written',
    'I3 cleared ifdef_allow stays cleared',
    'L5a written file is strict 7-bit ASCII',
    'L5b non-ASCII written as \u escape',
    'L5c three values round-trip',
    'L5d Latin-1 value round-trips exactly',
    'L5e CJK value round-trips exactly',
    'L5f surrogate pair round-trips exactly',
    'TC1 top-level target_compiler loaded',
    'TC2 a profile overrides it',
    'TC3 a profile that does not name it inherits the top level',
    'TC4 absent key = empty',
    'TC5 target_compiler survives an unrelated writer save',
    'TC6 ... and so does the profile override',
    'O1 override still disables the rule',
    'O1b top-level disabled still disables',
    'O1c an unrelated rule is kept',
    'O2 save writes the override id once (in rule_overrides), not again in "disabled"',
    'O2b reload: "disabled" holds only the top-level id',
    'O2c reload: the override block survives, entry intact',
    'O2d reload: the rule is still disabled by the override',
    'O3 revert reports it removed the entry',
    'O3b after revert the rule runs again',
    'O3c the other override stays',
    'O3d top-level disabled untouched by the revert',
    'O4 reverting an id with no override reports False',
    'O5 reverting the last entry drops the block',
    'the harness exits 0'];
end;

procedure TDLT210psf14LintConfigTestsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14lcfg');
  try
    var Dir: string:= Fx.P('build');
    TDirectory.CreateDirectory(Dir);
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo('tests\lintconfig\LintConfigTests.dpr'), TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Dir, 'LintConfigTests.dpr'), Text.Replace('''..\..\src\', '''' + TDLPaths.Repo('src') + '\'), TEncoding.ASCII);
    var B: TDLProcResult:= TT4eDcc.Dcc64(Dir, 'LintConfigTests.dpr', '');
    var Built: Boolean:= B.StdOut.Contains('BUILD_EXITCODE=0');
    FRec.Add('the harness compiles (dcc64)', Built, TrimRight(Copy(B.StdOut, 1, 400)));
    var Out: string:= '';
    var Code: Integer:= -1;
    if Built then
    begin
      var R: TDLProcResult:= TDLProcess.Run(TPath.Combine(Dir, 'bin\LintConfigTests.exe'), [], Dir, 120000);
      Out:= R.StdOut;
      Code:= R.ExitCode;
    end;
    for var Id: string in CheckIds do
      if (Id <> 'the harness compiles (dcc64)') and (Id <> 'the harness exits 0') then
        FRec.Add(Id, TRegEx.IsMatch(Out, '(?m)^PASS\s+' + TRegEx.Escape(Id) + '\s*$'));
    FRec.Add('the harness exits 0', Code = 0, 'exit=' + IntToStr(Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14LintConfigTestsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14LintConfigTestsTest.T1LintConfigTestsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintConfigTestsCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT210psf14LintConfigTestsTest);

end.