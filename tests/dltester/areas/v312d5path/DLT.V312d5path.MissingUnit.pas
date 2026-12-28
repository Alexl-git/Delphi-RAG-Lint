unit DLT.V312d5path.MissingUnit;

/// <summary>A unit that the program lists and whose file is missing is named by index, by reconcile-project and by the rule
/// used-unit-not-resolvable.</summary>
/// <remarks>Before 2.12 nothing said so. Category v312d5path.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V312d5path.Common;

type
  /// <summary>Units of a uses clause that are not on the disk.</summary>
  [TestFixture]
  [Category('v312d5path')]
  TDLTV312MissingUnitTest = class(TOldProgramTest)
  strict private
    function Lint: string;
  public
    /// <summary>A program that names two missing units, one with a path, and three that are there or belong to Delphi.</summary>
    [Setup] procedure Setup; override;
    /// <summary>index names both, and not the others.</summary>
    /// <param name="pProject">The project file.</param>
    [Test]
    [TestCase('Dpr', 'Old.dpr')]
    [TestCase('Dproj', 'Old.dproj')]
    procedure Index_NamesThem(const pProject: string);
    /// <summary>Control: a program whose units are all there gives no such line.</summary>
    [Test] procedure Index_QuietWhenAllThere;
    /// <summary>A unit without source, only as .dcu in a search folder, is not missing.</summary>
    [Test] procedure Index_DcuIsEnough;
    /// <summary>reconcile-project names both, in the text and as unitsNotFound in the JSON.</summary>
    [Test] procedure Reconcile_NamesThem;
    /// <summary>The rule reports the unit with a path on its line, also without a library.</summary>
    [Test] procedure Lint_ReportsTheMissingFile;
    /// <summary>Control: the rule is silent for a unit whose file is there, for one of Delphi and for an alias.</summary>
    [Test] procedure Lint_QuietForTheOthers;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils;

procedure TDLTV312MissingUnitTest.Setup;
begin
  inherited Setup;
  Write('p\Old.dof', '[Compiler]|UnitAliases=Other=U1|[Directories]|SearchPath=..\b');
  Write('p\uHere.pas', 'unit uHere;|interface|implementation|end.');
  Write('p\Old.dpr', 'program Old;|uses|  Forms,|  U1,|  Other,|  uHere in ''uHere.pas'',|  uGone in ''sub\uGone.pas'',|  uLost;|begin|end.');
end;

procedure TDLTV312MissingUnitTest.Index_NamesThem(const pProject: string);
begin
  if pProject = 'Old.dproj' then
    Write('p\Old.dproj', '<Project><PropertyGroup><MainSource>Old.dpr</MainSource><DCC_UnitSearchPath>..\b</DCC_UnitSearchPath></PropertyGroup></Project>');
  var Said: string:= Index(pProject);
  Assert.Contains(Said, 'unit uGone: file not found: sub\uGone.pas');
  Assert.Contains(Said, 'unit uLost: not found');
  for var Name: string in TArray<string>.Create('Forms', 'U1', 'uHere') do
    Assert.IsFalse(Said.Contains('unit ' + Name + ':'), Name + ': ' + Said);
  Assert.Contains(Run(['index', '--project', Path('p\' + pProject), '--db', Path('dry.sqlite'), '--library-db', 'none', '--dry-run']), 'unit uLost: not found', 'a dry run');
end;

procedure TDLTV312MissingUnitTest.Index_QuietWhenAllThere;
begin
  Write('p\Old.dpr', 'program Old;|uses|  Forms, WinTypes, U1, Other,|  uHere in ''uHere.pas'';|begin|end.');
  var Said: string:= Index;
  Assert.IsFalse(Said.Contains('that the program lists'), Said);
end;

procedure TDLTV312MissingUnitTest.Index_DcuIsEnough;
begin
  Write('p\Old.dpr', 'program Old;|uses|  U1, uLost;|begin|end.');
  Assert.Contains(Index, 'unit uLost: not found');
  Write('b\uLost.dcu', 'x');
  var Said: string:= Index;
  Assert.IsFalse(Said.Contains('uLost: not found'), Said);
end;

procedure TDLTV312MissingUnitTest.Reconcile_NamesThem;
begin
  var Said: string:= Run(['reconcile-project', Path('p\Old.dpr')]);
  Assert.Contains(Said, 'uGone');
  Assert.Contains(Said, 'uLost');
  Said:= Run(['reconcile-project', Path('p\Old.dpr'), '--json']).Replace(' ', '').Replace(#13#10, '');
  Assert.Contains(Said, '"unitsNotFound":[{"unit":"uGone","file":"sub\\uGone.pas"');
  Assert.Contains(Said, '"unit":"uLost","file":""');
end;

function TDLTV312MissingUnitTest.Lint: string;
begin
  Index;
  Result:= Run(['lint-all', '--project', Path('p\Old.dpr'), '--db', Path('old.sqlite'), '--library-db', 'none', '--rule', 'used-unit-not-resolvable']);
end;

procedure TDLTV312MissingUnitTest.Lint_ReportsTheMissingFile;
begin
  var Said: string:= Lint;
  Assert.Contains(Said, 'Old.dpr:7:');
  Assert.Contains(Said, 'sub\uGone.pas');
end;

procedure TDLTV312MissingUnitTest.Lint_QuietForTheOthers;
begin
  Write('lib\uStandIn.pas', 'unit uStandIn;|interface|implementation|end.');
  Assert.Contains(Run(['index', Path('lib'), '--db', Path('lib.sqlite')]), 'uStandIn');
  Index;
  var Said: string:= Run(['lint-all', '--project', Path('p\Old.dpr'), '--db', Path('old.sqlite'), '--library-db', Path('lib.sqlite'), '--rule', 'used-unit-not-resolvable']);
  Assert.Contains(Said, 'uLost', 'control: with a library a unit without a path is judged');
  for var Name: string in TArray<string>.Create('Other', 'uHere', 'Forms', 'U1') do
    Assert.IsFalse(Said.Contains('''' + Name + ''''), Name + ': ' + Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312MissingUnitTest);

end.