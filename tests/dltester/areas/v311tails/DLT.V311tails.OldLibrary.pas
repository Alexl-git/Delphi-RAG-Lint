unit DLT.V311tails.OldLibrary;

/// <summary>The library of an old Delphi is found for a project that has no .dproj, and is not given to other projects.</summary>
/// <remarks>Before 2.11 a project with only a .dpr or .dpk took the default platform of the configuration. A library section for Win32
/// alone was then left out by every verb, and nothing said so. A .bdsproj gave an index with no file in it.
/// Fixture written by the test: a "Delphi 5" source folder with one unit, its index, and a program that uses it. Category v311tails.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Which library index a run takes.</summary>
  [TestFixture]
  [Category('v311tails')]
  TDLTV311tailsOldLibraryTest = class
  strict private
    FTemp: string;
    FOldHome: string;
    FOldManifest: string;
    function Path(const pName: string): string;
    procedure Write(const pName: string; const pLines: TArray<string>);
    /// <summary>One library section over the index of the old Delphi.</summary>
    function OldSection(const pExtra: string): string;
    /// <summary>Writes drag-lint.json with these sections and makes it the configuration of the runs.</summary>
    procedure Configure(const pSections: string);
    /// <summary>Indexes the project by this project file, with the compiler Delphi 5 when pOld.</summary>
    procedure IndexProject(const pProject: string; pOld: Boolean = True);
    function Run(const pArgs: TArray<string>): string;
    /// <summary>One library, of a Delphi with unit scopes, for both platforms.</summary>
    procedure ConfigureNewLibraryOnly;
    /// <summary>'lint-all,lint,...': the verbs that answered from the library.</summary>
    function VerbsWithLibrary(const pProject: string): string;
  public
    /// <summary>Writes the sources and builds the library index.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the temp folder and restores the configuration.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A section for Win32 under a configuration whose default is Win64: every verb finds it.</summary>
    /// <param name="pProject">The project file named.</param>
    [Test]
    [TestCase('Dpr', 'Desk.dpr')]
    [TestCase('Dpk', 'DeskPack.dpk')]
    [TestCase('Bdsproj', 'Desk.bdsproj')]
    procedure EveryVerb_FindsTheLibrary(const pProject: string);
    /// <summary>lint-all with --db and no --project finds it too.</summary>
    [Test] procedure LintAll_DbOnly;
    /// <summary>Control: a .dproj that says Win64 does not get the Win32 library.</summary>
    [Test] procedure Dproj_OfAnotherPlatformGetsNone;
    /// <summary>Control: --platform Win64 is what the user asked for, so the Win32 library is not taken.</summary>
    [Test] procedure NamedPlatform_GetsNone;
    /// <summary>Two libraries: the section with "targetCompiler" goes to the Delphi 5 project, and to no other one.</summary>
    /// <param name="pOld">The project was indexed with --target-compiler 5.</param>
    [Test]
    [TestCase('OldProject', 'True')]
    [TestCase('NewProject', 'False')]
    procedure TargetCompiler_ChoosesTheSection(pOld: Boolean);
    /// <summary>The only library is of a new Delphi: a project of Delphi 5 does not get it, and one line says so.</summary>
    /// <param name="pHow">How the run knows the old Delphi: typed when the index was built, or by the options file beside the .dpr.</param>
    [Test]
    [TestCase('Typed', 'typed')]
    [TestCase('DofFile', 'dof')]
    procedure NewLibrary_IsNotForAnOldProject(const pHow: string);
    /// <summary>Control: with a .dproj the same library is used, and nothing is said.</summary>
    [Test] procedure NewLibrary_IsForANewProject;
    /// <summary>A hit in a library is printed as one, although its file has another name than library-...</summary>
    [Test] procedure FindUnit_SaysLibrary;
    /// <summary>index --all does not build a section with "targetCompiler" from the library path of the installed Studio.</summary>
    [Test] procedure IndexAll_LeavesTheOldLibrary;
    /// <summary>No section at all: the message gives the line to add, with the Delphi 5 and Win32 of this project.</summary>
    [Test] procedure Message_NamesTheLine;
    /// <summary>A section without "platforms" is never used: the message says what is missing.</summary>
    [Test] procedure Message_NamesTheMissingPlatforms;
    /// <summary>A section whose index is not there: the message names the file.</summary>
    [Test] procedure Message_NamesTheMissingFile;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Temp;

const
  ENV_MANIFEST = 'DRAGLINT_MANIFEST';
  LIB_DB = 'lib-D5.sqlite';
  NEW_DB = 'lib-new.sqlite';
  NO_LIBRARY = 'no platform library for this run';
  NEW_LIBRARY = 'is of Delphi XE2 or later';
  ALL_VERBS = 'lint-all,lint,find-unit,hover,form-check';
  ON_WIN32 = '"platforms": ["Win32"]';
  TARGET_FLAG = '--target-compiler';
  OLD_TARGET = '5';
  DPROJ_64 = '<Project><PropertyGroup><ProjectVersion>20.4</ProjectVersion><MainSource>Desk.dpr</MainSource>' +
    '<Platform Condition="''$(Platform)''==''''">Win64</Platform></PropertyGroup></Project>';

function TDLTV311tailsOldLibraryTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FTemp, pName);
end;

procedure TDLTV311tailsOldLibraryTest.Write(const pName: string; const pLines: TArray<string>);
begin
  TDirectory.CreateDirectory(ExtractFilePath(Path(pName)));
  TFile.WriteAllText(Path(pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

function TDLTV311tailsOldLibraryTest.OldSection(const pExtra: string): string;
begin
  Result:= Format('{"name": "library-D5", "source": "registry-libraries", %s "db": "%s"}',
    [if pExtra = '' then '' else pExtra + ',', Path(LIB_DB).Replace('\', '\\')]);
end;

procedure TDLTV311tailsOldLibraryTest.Configure(const pSections: string);
begin
  Write('drag-lint.json', ['{"settings": {"defaultPlatform": "Win64"}, "indexes": {"sections": [' + pSections + ']}}']);
  Winapi.Windows.SetEnvironmentVariable(ENV_MANIFEST, PChar(Path('drag-lint.json')));
end;

function TDLTV311tailsOldLibraryTest.Run(const pArgs: TArray<string>): string;
begin
  var Answer:= TDLEngine.Run(pArgs, FTemp);
  Result:= Answer.StdOut + Answer.StdErr;
end;

procedure TDLTV311tailsOldLibraryTest.IndexProject(const pProject: string; pOld: Boolean);
begin
  var Args: TArray<string>:= ['index', '--project', Path(pProject), '--library-db', 'none'];
  Args:= Args + ['--db', Path('_D-RAG\' + TPath.GetFileNameWithoutExtension(pProject) + '.sqlite')];
  if pOld then
    Args:= Args + [TARGET_FLAG, OLD_TARGET];
  var Answer:= TDLEngine.Run(Args, FTemp);
  Assert.AreEqual(0, Answer.ExitCode, Answer.StdOut + Answer.StdErr);
  Assert.IsFalse((Answer.StdOut + Answer.StdErr).Contains('Files: 0,'), 'the project was indexed without a file');
end;

procedure TDLTV311tailsOldLibraryTest.Setup;
begin
  FTemp:= TDLTemp.NewTestDir('v311tails', 'OldLibrary');
  FOldManifest:= GetEnvironmentVariable(ENV_MANIFEST);
  FOldHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(TDLPaths.EngineExe);
  Write('Source\Vcl\Classes.pas', ['unit Classes;', 'interface', 'type', '  TComponent = class', '  public', '    procedure OldStreamIt;', '  end;',
    'implementation', 'procedure TComponent.OldStreamIt;', 'begin', 'end;', 'end.']);
  Write('uDesk.pas', ['unit uDesk;', 'interface', 'uses Classes;', 'type', '  TDesk = class(TComponent)', '  end;', 'procedure Hide(pDesk: TDesk);',
    'implementation', 'procedure Hide(pDesk: TDesk);', 'var', '  OldStreamIt: Integer;', 'begin', '  OldStreamIt:= 1;', '  with pDesk do',
    '    OldStreamIt;', 'end;', 'end.']);
  Write('uPlain.pas', ['unit uPlain;', 'interface', 'implementation', 'end.']);
  Write('uForm.pas', ['unit uForm;', 'interface', 'uses Classes;', 'type', '  TDeskForm = class(TComponent)', '  end;', 'var', '  DeskForm: TDeskForm;',
    'implementation', '{$R *.DFM}', 'end.']);
  Write('uForm.dfm', ['object DeskForm: TDeskForm', '  Left = 0', '  Top = 0', '  Width = 300', '  Height = 200', 'end']);
  const UNITS = '  uDesk in ''uDesk.pas'', uPlain in ''uPlain.pas'', uForm in ''uForm.pas'' {DeskForm};';
  Write('Desk.dpr', ['program Desk;', 'uses', UNITS, 'begin', 'end.']);
  Write('DeskPack.dpk', ['package DeskPack;', 'contains', UNITS, 'end.']);
  Write('Desk.bdsproj', ['<?xml version="1.0" encoding="utf-8"?>', '<BorlandProject><Delphi.Personality><Source>',
    '<Source Name="MainSource">Desk.dpr</Source></Source></Delphi.Personality></BorlandProject>']);
  Run(['index', Path('Source'), '--db', Path(LIB_DB), TARGET_FLAG, OLD_TARGET]);
end;

procedure TDLTV311tailsOldLibraryTest.TearDown;
begin
  Winapi.Windows.SetEnvironmentVariable(ENV_MANIFEST, if FOldManifest = '' then nil else PChar(FOldManifest));
  TDLEngine.SetEngineHome(FOldHome);
  if TDirectory.Exists(FTemp) then
    TDirectory.Delete(FTemp, True);
end;

function TDLTV311tailsOldLibraryTest.VerbsWithLibrary(const pProject: string): string;
begin
  var Project: TArray<string>:= ['--project', Path(pProject)];
  var Found: TArray<string>:= nil;
  if not Run(['lint-all', '--no-reindex'] + Project).Contains(NO_LIBRARY) then
    Found:= Found + ['lint-all'];
  if Run(['lint', Path('uDesk.pas'), '--no-reindex', '--rule', 'with-hides-outer-symbol'] + Project).Contains('TDesk.OldStreamIt') then
    Found:= Found + ['lint'];
  if Run(['find-unit', '--name', 'TComponent', '--in', Path('uPlain.pas')] + Project).Contains('uses Classes') then
    Found:= Found + ['find-unit'];
  if not Run(['hover', '--qname', 'Classes.TComponent'] + Project).Contains('No symbol matched') then
    Found:= Found + ['hover'];
  if not Run(['form-check'] + Project).Contains('no library index was found') then
    Found:= Found + ['form-check'];
  Result:= string.Join(',', Found);
end;

procedure TDLTV311tailsOldLibraryTest.EveryVerb_FindsTheLibrary(const pProject: string);
begin
  Configure(OldSection(ON_WIN32));
  IndexProject(pProject);
  Assert.AreEqual(ALL_VERBS, VerbsWithLibrary(pProject));
end;

procedure TDLTV311tailsOldLibraryTest.LintAll_DbOnly;
begin
  Configure(OldSection(ON_WIN32));
  IndexProject('Desk.dpr');
  Assert.DoesNotContain(Run(['lint-all', '--no-reindex', '--db', Path('_D-RAG\Desk.sqlite')]), NO_LIBRARY);
end;

procedure TDLTV311tailsOldLibraryTest.Dproj_OfAnotherPlatformGetsNone;
begin
  Configure(OldSection(ON_WIN32));
  Write('Desk.dproj', [DPROJ_64]);
  IndexProject('Desk.dproj', False);
  Assert.AreEqual('', VerbsWithLibrary('Desk.dproj'));
end;

procedure TDLTV311tailsOldLibraryTest.NamedPlatform_GetsNone;
begin
  Configure(OldSection(ON_WIN32));
  IndexProject('Desk.dpr');
  Assert.Contains(Run(['lint-all', '--no-reindex', '--project', Path('Desk.dpr'), '--platform', 'Win64']), NO_LIBRARY);
end;

procedure TDLTV311tailsOldLibraryTest.TargetCompiler_ChoosesTheSection(pOld: Boolean);
begin
  { the library of the new Delphi knows no TComponent, so find-unit tells which of the two was read }
  Write('New\NewOnly.pas', ['unit NewOnly;', 'interface', 'type', '  TNewOnly = class', '  end;', 'implementation', 'end.']);
  Run(['index', Path('New'), '--db', Path(NEW_DB)]);
  Configure(Format('{"name": "library-new", "source": "registry-libraries", "platforms": ["Win32", "Win64"], "db": "%s"},',
    [Path(NEW_DB).Replace('\', '\\')]) + OldSection(ON_WIN32 + ', "targetCompiler": "5"'));
  IndexProject('Desk.dpr', pOld);
  var OldAnswer:= Run(['hover', '--qname', 'Classes.TComponent', '--project', Path('Desk.dpr')]);
  var NewAnswer:= Run(['hover', '--qname', 'NewOnly.TNewOnly', '--project', Path('Desk.dpr')]);
  Assert.AreEqual(pOld, not OldAnswer.Contains('No symbol matched'), 'library of Delphi 5: ' + OldAnswer);
  Assert.AreEqual(pOld, NewAnswer.Contains('No symbol matched'), 'library of the new Delphi: ' + NewAnswer);
end;

procedure TDLTV311tailsOldLibraryTest.ConfigureNewLibraryOnly;
begin
  Write('New\System.SysUtils.pas', ['unit System.SysUtils;', 'interface', 'type', '  TNewOnly = class', '  end;', 'implementation', 'end.']);
  Run(['index', Path('New'), '--db', Path(NEW_DB)]);
  Configure(Format('{"name": "library-new", "source": "registry-libraries", "platforms": ["Win32", "Win64"], "db": "%s"}', [Path(NEW_DB).Replace('\', '\\')]));
end;

procedure TDLTV311tailsOldLibraryTest.NewLibrary_IsNotForAnOldProject(const pHow: string);
begin
  ConfigureNewLibraryOnly;
  if pHow = 'dof' then
    Write('Desk.dof', ['[Compiler]', 'A=1']);
  IndexProject('Desk.dpr', pHow = 'typed');
  var Hover:= Run(['hover', '--qname', 'System.SysUtils.TNewOnly', '--project', Path('Desk.dpr')]);
  Assert.Contains(Hover, 'No symbol matched');
  Assert.AreEqual(2, Integer(Length(Hover.Split([NEW_LIBRARY]))), 'said once: ' + Hover);
  Assert.Contains(Hover, Path(NEW_DB), 'the library is named');
  var Lint:= Run(['lint-all', '--no-reindex', '--project', Path('Desk.dpr')]);
  Assert.Contains(Lint, NO_LIBRARY);
  Assert.AreEqual(2, Integer(Length(Lint.Split([NEW_LIBRARY]))), 'said once: ' + Lint);
  var Colours:= Run(['form-colours', '--project', Path('Desk.dpr')]);
  Assert.Contains(Colours, NEW_LIBRARY);
  Assert.Contains(Colours, 'the controls that come with Delphi are known');
end;

procedure TDLTV311tailsOldLibraryTest.NewLibrary_IsForANewProject;
begin
  ConfigureNewLibraryOnly;
  Write('Desk.dproj', [DPROJ_64]);
  Write('Desk.dof', ['[Compiler]', 'A=1']);
  IndexProject('Desk.dproj', False);
  var Hover:= Run(['hover', '--qname', 'System.SysUtils.TNewOnly', '--project', Path('Desk.dproj')]);
  Assert.DoesNotContain(Hover, 'No symbol matched');
  Assert.DoesNotContain(Hover, NEW_LIBRARY);
end;

procedure TDLTV311tailsOldLibraryTest.FindUnit_SaysLibrary;
begin
  Configure(OldSection(ON_WIN32));
  IndexProject('Desk.dpr');
  var Project: TArray<string>:= ['--project', Path('Desk.dpr')];
  Assert.Contains(Run(['find-unit', '--name', 'TComponent', '--in', Path('uPlain.pas')] + Project), 'place=library');
  Assert.Contains(Run(['find-unit', '--name', 'TDesk', '--in', Path('uPlain.pas')] + Project), 'place=project', 'control: a class of the project');
  Assert.Contains(Run(['query', '--name', 'TComponent', '--exact'] + Project), 'place=library');
  Assert.Contains(Run(['query', '--name', 'TComponent', '--exact', '--place', 'library'] + Project), 'place=library', '--place library reads it');
end;

procedure TDLTV311tailsOldLibraryTest.IndexAll_LeavesTheOldLibrary;
begin
  Configure(OldSection(ON_WIN32 + ', "targetCompiler": "5"'));
  var Answer:= Run(['index', '--all', '--dry-run']);
  Assert.Contains(Answer, 'Sections to build: 0', Answer);
end;

procedure TDLTV311tailsOldLibraryTest.Message_NamesTheLine;
begin
  Configure('');
  IndexProject('Desk.dpr');
  var Answer:= Run(['lint-all', '--no-reindex', '--project', Path('Desk.dpr')]);
  Assert.Contains(Answer, NO_LIBRARY);
  Assert.Contains(Answer, Path('drag-lint.json'), 'the file to edit');
  Assert.Contains(Answer, '"source": "registry-libraries", "targetCompiler": "5", "platforms": ["Win32"], "db": "', 'the line to add');
  Assert.Contains(Run(['form-check', '--project', Path('Desk.dpr')]), '"source": "registry-libraries", "targetCompiler": "5"', 'form-check gives it too');
end;

procedure TDLTV311tailsOldLibraryTest.Message_NamesTheMissingPlatforms;
begin
  Configure(OldSection(''));
  IndexProject('Desk.dpr');
  Assert.Contains(Run(['lint-all', '--no-reindex', '--project', Path('Desk.dpr')]), 'section "library-D5" names no platform: add "platforms": ["Win32"]');
end;

procedure TDLTV311tailsOldLibraryTest.Message_NamesTheMissingFile;
begin
  Configure(OldSection(ON_WIN32).Replace(LIB_DB, 'gone.sqlite'));
  IndexProject('Desk.dpr');
  Assert.Contains(Run(['lint-all', '--no-reindex', '--project', Path('Desk.dpr')]), 'section "library-D5" names ' + Path('gone.sqlite') + ', which does not exist');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311tailsOldLibraryTest);

end.