unit DLT.V312d5path.OldOptions;

/// <summary>A program without a .dproj is indexed with the search folders, include folders, defines and aliases of its .cfg and .dof.</summary>
/// <remarks>Before 2.12 only the defines were read, for the program file alone: a unit found over the search path was missing from the
/// index and nothing said so. What dcc32 does with each form of an option was measured with dcc32 37.0 (see the head of
/// DRagLint.Project.LegacyOptions). Every test writes its own program folder "p" and runs the engine. Category v312d5path.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V312d5path.Common;

type
  /// <summary>The .cfg and the .dof of an old program.</summary>
  [TestFixture]
  [Category('v312d5path')]
  TDLTV312OldOptionsTest = class(TOldProgramTest)
  public
    /// <summary>Control: without an options file the unit is not found, and a line says what was searched.</summary>
    [Test] procedure NoOptionsFile_SaysSo;
    /// <summary>One way to write the folder ..\b, with and without quotes, several folders, several options in a line, dcc32.cfg.</summary>
    /// <param name="pFile">The options file.</param>
    /// <param name="pText">Its text; | stands for a new line.</param>
    [Test]
    [TestCase('Dof', 'Old.dof;[Directories]|SearchPath=..\b', ';')]
    [TestCase('DofSeveral', 'Old.dof#[Directories]|SearchPath=..\d e;..\b', '#')]
    [TestCase('Cfg', 'Old.cfg#-$A+|-U"..\b"', '#')]
    [TestCase('CfgPlain', 'Old.cfg#-U..\b', '#')]
    [TestCase('CfgSlash', 'Old.cfg#/u..\b', '#')]
    [TestCase('CfgSeveral', 'Old.cfg#-U"..\d e;..\b"', '#')]
    [TestCase('CfgQuotedParts', 'Old.cfg#-U"..\d e";"..\b"', '#')]
    [TestCase('CfgSecondLine', 'Old.cfg#-U"..\d e"|-U"..\b"', '#')]
    [TestCase('CfgOneLine', 'Old.cfg#-DZZ -U"..\b" -W', '#')]
    [TestCase('CompilerCfg', 'dcc32.cfg#-U"..\b"', '#')]
    procedure SearchFolder_IsRead(const pFile, pText: string);
    /// <summary>Control: a comment line of a .cfg is no option.</summary>
    [Test] procedure Cfg_CommentIsNoOption;
    /// <summary>Both files name a folder with a unit of the same name: the one of the .cfg is taken, and the output says it.</summary>
    [Test] procedure Both_CfgFirst;
    /// <summary>A folder that only the .dof names is searched too, and a line says so.</summary>
    [Test] procedure Both_FolderOnlyInDof;
    /// <summary>The defines of the .cfg are in use, not a mixture, and a line names both lists.</summary>
    [Test] procedure Both_DefinesDiffer;
    /// <summary>Control: the same options in both files give no such line.</summary>
    [Test] procedure Both_Alike_Quiet;
    /// <summary>A folder that is not there is named; $(DELPHI) is not, another unknown $(NAME) is.</summary>
    [Test] procedure MissingFolder_IsNamed;
    /// <summary>-I is searched for include files.</summary>
    [Test] procedure IncludeFolder_IsRead;
    /// <summary>Control: -I is not searched for units, as dcc32 does.</summary>
    [Test] procedure IncludeFolder_IsNotForUnits;
    /// <summary>The unit an alias stands for is indexed.</summary>
    /// <param name="pFile">The options file.</param>
    /// <param name="pText">Its text.</param>
    [Test]
    [TestCase('Cfg', 'Old.cfg#-AWinTypes=Windows;Other=U1|-U..\b', '#')]
    [TestCase('Dof', 'Old.dof#[Compiler]|UnitAliases=WinTypes=Windows;Other=U1|[Directories]|SearchPath=..\b', '#')]
    procedure Alias_IsFollowed(const pFile, pText: string);
    /// <summary>The defines reach the units, divided by a semicolon or a comma.</summary>
    /// <param name="pText">The .cfg.</param>
    [Test]
    [TestCase('Semicolon', '-U..\b|-DONE;TWO', '#')]
    [TestCase('Comma', '-U..\b|-DONE,TWO', '#')]
    [TestCase('TwoLines', '-U..\b|-DONE|-DTWO', '#')]
    procedure Defines_ReachUnits(const pText: string);
    /// <summary>Control: a .dproj beside the program owns the build; the old files are not read.</summary>
    [Test] procedure Dproj_IgnoresOldFiles;
    /// <summary>The next run sees a changed .dof and takes the new unit in.</summary>
    [Test] procedure ChangedDof_NextRun;
    /// <summary>index --all with a section of this program does the same as index --project.</summary>
    [Test] procedure IndexAll_ReadsIt;
    /// <summary>font-report lists the font of a form that is found over the search path.</summary>
    [Test] procedure FontReport_ReadsIt;
    /// <summary>lint-all and form-check with the .dpr report a unit and a form that are found over the search path.</summary>
    /// <param name="pVerb">The verb.</param>
    [Test]
    [TestCase('LintAll', 'lint-all')]
    [TestCase('FormCheck', 'form-check')]
    procedure Checks_ReadIt(const pVerb: string);
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  DOF_B = '[Directories]|SearchPath=..\b';
  FORM_UNIT: array[0..6] of string = ('unit U1;', 'interface', 'uses Forms, StdCtrls;', 'type TForm1 = class(TForm) Label1: TLabel; end;',
    'var Form1: TForm1;', 'implementation', '{$R *.dfm} end.');
  FORM_DFM: array[0..13] of string = ('object Form1: TForm1', '  Left = 0', '  Top = 0', '  ClientHeight = 100', '  ClientWidth = 200',
    '  Font.Name = ''Verdana''', '  object Label1: TLabel', '    Left = 190', '    Top = 8', '    Width = 60', '    Height = 13',
    '    Caption = ''Beyond the edge''', '  end', 'end');

procedure TDLTV312OldOptionsTest.NoOptionsFile_SaysSo;
begin
  var Said: string:= Index;
  Assert.IsFalse(Holds('SayB'), Said);
  Assert.Contains(Said, 'Old.dpr has no .dproj, .cfg or .dof');
end;

procedure TDLTV312OldOptionsTest.SearchFolder_IsRead(const pFile, pText: string);
begin
  Write('p\' + pFile, pText);
  Write('d e\Other.txt', 'no unit here');
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
  Assert.Contains(Said, 'Project options: ' + pFile);
  Assert.IsFalse(Said.Contains('does not exist'), Said);
end;

procedure TDLTV312OldOptionsTest.Cfg_CommentIsNoOption;
begin
  Write('p\Old.cfg', '; -U"..\b"');
  var Said: string:= Index;
  Assert.IsFalse(Holds('SayB'), Said);
end;

procedure TDLTV312OldOptionsTest.Both_CfgFirst;
begin
  Write('p\Old.cfg', '-U"..\c"');
  Write('p\Old.dof', DOF_B);
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayC'), Said);
  Assert.IsFalse(Holds('SayB'), Said);
  Assert.Contains(Said, 'Project options: Old.cfg, then Old.dof');
end;

procedure TDLTV312OldOptionsTest.Both_FolderOnlyInDof;
begin
  Write('p\Old.cfg', '-U"..\d"');
  Write('d\Other.txt', 'no unit here');
  Write('p\Old.dof', DOF_B);
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
  Assert.Contains(Said, 'only Old.dof names ..\b');
end;

procedure TDLTV312OldOptionsTest.Both_DefinesDiffer;
begin
  Write('p\Old.cfg', '-U"..\b"|-DONE');
  Write('p\Old.dof', DOF_B + '|Conditionals=TWO');
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayOne'), Said);
  Assert.IsFalse(Holds('SayTwo'), Said);
  Assert.Contains(Said, 'the defines differ: one in use, Old.dof says two');
end;

procedure TDLTV312OldOptionsTest.Both_Alike_Quiet;
begin
  Write('p\Old.cfg', '-U"..\b"|-DONE');
  Write('p\Old.dof', DOF_B + '|Conditionals=ONE');
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
  Assert.IsFalse(Said.Contains('differ') or Said.Contains('only Old.dof'), Said);
end;

procedure TDLTV312OldOptionsTest.MissingFolder_IsNamed;
begin
  Write('p\Old.dof', '[Directories]|SearchPath=..\gone;$(DELPHI)\Lib\Debug;$(NOSUCHNAME312)\x;..\b');
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
  Assert.Contains(Said, 'search folder does not exist: ..\gone (Old.dof), that is ' + Path('gone'));
  Assert.Contains(Said, 'search folder left out: $(NOSUCHNAME312)\x (Old.dof)');
  Assert.IsFalse(Said.Contains('Lib\Debug'), Said);
end;

procedure TDLTV312OldOptionsTest.IncludeFolder_IsRead;
begin
  Write('p\Old.cfg', '-U"..\b"|-I"..\inc\deep\er"');
  Write('inc\deep\er\Opts.inc', '{$DEFINE ONE}');
  Write('b\U1.pas', 'unit U1;|{$I Opts.inc}|interface|{$IFDEF ONE}|procedure SayOne;|{$ENDIF}|implementation|{$IFDEF ONE}|procedure SayOne; begin end;|{$ENDIF}|end.');
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayOne'), Said);
end;

procedure TDLTV312OldOptionsTest.IncludeFolder_IsNotForUnits;
begin
  Write('p\Old.cfg', '-I"..\b"');
  var Said: string:= Index;
  Assert.IsFalse(Holds('SayB'), Said);
end;

procedure TDLTV312OldOptionsTest.Alias_IsFollowed(const pFile, pText: string);
begin
  Write('p\Old.dpr', 'program Old;|uses Other;|begin|end.');
  Write('p\' + pFile, pText);
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
end;

procedure TDLTV312OldOptionsTest.Defines_ReachUnits(const pText: string);
begin
  Write('p\Old.cfg', pText);
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayOne'), Said);
  Assert.IsTrue(Holds('SayTwo'), Said);
end;

procedure TDLTV312OldOptionsTest.Dproj_IgnoresOldFiles;
begin
  Write('p\Old.dof', DOF_B);
  Write('p\Old.cfg', '-U"..\b"');
  Write('p\Old.dproj', '<Project><PropertyGroup><MainSource>Old.dpr</MainSource></PropertyGroup></Project>');
  for var ProjectFile: string in TArray<string>.Create('Old.dproj', 'Old.dpr') do
  begin
    var Said: string:= Index(ProjectFile);
    Assert.IsFalse(Holds('SayB'), ProjectFile + ': ' + Said);
    Assert.IsFalse(Said.Contains('Project options:'), ProjectFile + ': ' + Said);
  end;
end;

procedure TDLTV312OldOptionsTest.ChangedDof_NextRun;
begin
  Write('p\Old.dof', '[Directories]|SearchPath=');
  Index;
  Assert.IsFalse(Holds('SayB'), 'before the change');
  Write('p\Old.dof', DOF_B);
  var Said: string:= Index;
  Assert.IsTrue(Holds('SayB'), Said);
end;

procedure TDLTV312OldOptionsTest.IndexAll_ReadsIt;
begin
  Write('p\Old.dof', '[Directories]|SearchPath=..\b;..\gone');
  Write('all.json', '{"settings": {"defaultPlatform": "Win32", "maxJobs": 1}, "indexes": {"outDir": "' + Path('').Replace('\', '\\') +
    '", "sections": [{"name": "Old", "db": "old.sqlite", "include": ["' + Path('p\Old.dpr').Replace('\', '\\') + '"]}]}}');
  var Said: string:= Run(['index', '--all', '--config', Path('all.json'), '--jobs', '1']);
  Assert.IsTrue(Holds('SayB'), Said);
  Assert.Contains(Said, 'search folder does not exist: ..\gone');
end;

procedure TDLTV312OldOptionsTest.FontReport_ReadsIt;
begin
  Write('b\U1.pas', string.Join('|', FORM_UNIT));
  Write('b\U1.dfm', string.Join('|', FORM_DFM));
  Assert.IsFalse(Run(['font-report', '--project', Path('p\Old.dpr')]).Contains('Verdana'), 'control: without the .dof the form is not found');
  Write('p\Old.dof', DOF_B);
  Assert.Contains(Run(['font-report', '--project', Path('p\Old.dpr')]), 'Verdana');
end;

procedure TDLTV312OldOptionsTest.Checks_ReadIt(const pVerb: string);
begin
  Write('b\U1.pas', string.Join('|', FORM_UNIT));
  Write('b\U1.dfm', string.Join('|', FORM_DFM));
  Write('p\Old.dof', DOF_B);
  Index;
  var Args: TArray<string>:= [pVerb, '--db', Path('old.sqlite'), '--library-db', 'none'];
  if pVerb = 'lint-all' then
    Args:= [pVerb, '--project', Path('p\Old.dpr'), '--db', Path('old.sqlite'), '--library-db', 'none', '--own-root', Path('b'), '--enable', 'control-outside-parent'];
  var Said: string:= Run(Args);
  Assert.IsTrue(ContainsText(Said, 'U1.') or ContainsText(Said, 'Form1'), Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312OldOptionsTest);

end.