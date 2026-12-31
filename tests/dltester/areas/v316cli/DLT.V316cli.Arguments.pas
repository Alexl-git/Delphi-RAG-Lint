unit DLT.V316cli.Arguments;

/// <summary>A word without a flag before it, and an index path with forward slashes in a folder that does not exist.</summary>
/// <remarks>Category v316cli.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What the command line does with words and paths.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316ArgumentsTest = class
  strict private
    FWork: string;
  public
    /// <summary>Writes a program of one unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The folder of the index is made, however the path is written.</summary>
    [Test] procedure IndexPath_ForwardSlashes_MakesTheFolder;
    /// <summary>A command that reads no such word names it and ends with 3; it used to drop the first one in silence.</summary>
    /// <param name="pCommand">The command with its flags, words parted by a bar; the stray word goes after the first.</param>
    [Test]
    [TestCase('lint-all', 'lint-all')]
    [TestCase('rename', 'rename|--qname|U1.TBox.Area|--to|Size|--dry-run')]
    [TestCase('document', 'document|--qname|U1.TBox.Area')]
    [TestCase('usages', 'usages|--name|TBox')]
    [TestCase('info', 'info')]
    procedure StrayWord_IsRefused(const pCommand: string);
    /// <summary>With --json the error is one JSON object on stderr that names the word.</summary>
    [Test] procedure StrayWord_Json;
    /// <summary>A file name that a blank cut in two and that is not there: the message names the file, not only the rest of it.</summary>
    [Test] procedure CutFileName_IsNamed;
    /// <summary>An empty value ("") is refused and the option is named; the option behind it used to become the value (2.17).</summary>
    /// <param name="pCommand">The command, words parted by a bar; [] is the empty value.</param>
    /// <param name="pOption">The option named.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('members', 'extract-superclass|--class|U1.TBox|--name|TBase|--members|[]|--plan,--members,3')]
    [TestCase('fix-rule', 'lint-all|--fix|--fix-rule|[]|--apply,--fix-rule,3')]
    [TestCase('at the end', 'usages|--name|[],--name,3')]
    [TestCase('repo', 'repo|gen-orm|--repo|x.dlrepo|--table|[]|--apply,--table,1')]
    [TestCase('enable before a word', 'lint|--enable|[]|U1.pas,--enable,3')]
    procedure EmptyValue_IsRefused(const pCommand, pOption: string; pExit: Integer);
    /// <summary>With --json the refusal is one JSON object on stderr that names the option.</summary>
    [Test] procedure EmptyValue_Json;
    /// <summary>Control: `--enable ""` means none, and an empty word behind an option without a value is left out as before.</summary>
    /// <param name="pCommand">The command, words parted by a bar; [] is the empty value.</param>
    [Test]
    [TestCase('enable', 'lint|U1.pas|--enable|[]|--json')]
    [TestCase('disable at the end', 'lint|U1.pas|--json|--disable|[]')]
    [TestCase('json', 'lint|U1.pas|--json|[]')]
    procedure EmptyValue_StillGood(const pCommand: string);
    /// <summary>Control: a command that takes a file or a folder without a flag still does.</summary>
    [Test] procedure CommandWithAWord_StillReadsIt;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.V316cli.Sample,
  DLT.WorkDir;

const
  STRAY = 'Unit7.pas';
  EXIT_UNKNOWN = 3;

procedure TDLTV316ArgumentsTest.SetupFixture;
begin
  FWork:= TSmallProgram.Make('v316cliargs');
end;

procedure TDLTV316ArgumentsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316ArgumentsTest.IndexPath_ForwardSlashes_MakesTheFolder;
begin
  var Run:= TDLEngine.Run(['index', '--project', 'Tiny.dproj', '--db', 'new/deep/Tiny.sqlite', '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.IsTrue(TFile.Exists(TPath.Combine(FWork, 'new\deep\Tiny.sqlite')), Run.Both);
end;

procedure TDLTV316ArgumentsTest.StrayWord_IsRefused(const pCommand: string);
begin
  var Words: TArray<string>:= pCommand.Split(['|']);
  var WithStray: TArray<string>:= Copy(Words);
  Insert(STRAY, WithStray, 1);
  var Run:= TDLEngine.Run(WithStray + ['--db', TSmallProgram.INDEX], FWork);
  Assert.AreEqual(EXIT_UNKNOWN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'error[unknown-flag]');
  Assert.Contains(Run.StdErr, STRAY);
  Run:= TDLEngine.Run(Words + ['--db', TSmallProgram.INDEX], FWork);
  Assert.AreNotEqual(EXIT_UNKNOWN, Run.ExitCode, 'control, without the word: ' + Run.Both);
end;

procedure TDLTV316ArgumentsTest.StrayWord_Json;
begin
  var Run:= TDLEngine.Run(['usages', STRAY, '--name', 'TBox', '--json', '--db', TSmallProgram.INDEX], FWork);
  Assert.AreEqual(EXIT_UNKNOWN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, '"error":"unknown-flag"');
  Assert.Contains(Run.StdErr, STRAY);
end;

procedure TDLTV316ArgumentsTest.CutFileName_IsNamed;
begin
  var Run:= TDLEngine.Run(['outline', '--in', 'no such.pas', 'more', '--db', TSmallProgram.INDEX], FWork);
  Assert.AreEqual(EXIT_UNKNOWN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'there is no file no such.pas');
end;

{ TDLEngine.Run takes no empty argument, so this starts the engine itself. PlainDefaults: the tester adds its own rules to --enable otherwise }
function RunWithEmpty(const pCommand, pWork: string): TDLProcResult;
begin
  var Words: TArray<string>:= pCommand.Split(['|']);
  for var I: Integer:= 0 to High(Words) do
    if Words[I] = '[]' then Words[I]:= '';
  TDLProcess.PlainDefaults:= True;
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, Words, pWork);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
end;

procedure TDLTV316ArgumentsTest.EmptyValue_IsRefused(const pCommand, pOption: string; pExit: Integer);
begin
  var Before: string:= TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE);
  var Run: TDLProcResult:= RunWithEmpty(pCommand, FWork);
  Assert.Contains(Run.StdErr, Format('error[unknown-flag]: option %s of %s needs a value: the one given is empty', [pOption, pCommand.Split(['|'])[0]]), Run.Both);
  Assert.AreEqual(pExit, Run.ExitCode, Run.Both);
  Assert.AreEqual(Before, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), 'nothing is written');
end;

procedure TDLTV316ArgumentsTest.EmptyValue_Json;
begin
  var Run: TDLProcResult:= RunWithEmpty('usages|--name|[]|--json', FWork);
  Assert.AreEqual(EXIT_UNKNOWN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, '"error":"unknown-flag"');
  Assert.Contains(Run.StdErr, '"flag":"--name"');
end;

procedure TDLTV316ArgumentsTest.EmptyValue_StillGood(const pCommand: string);
begin
  var Run: TDLProcResult:= RunWithEmpty(pCommand, FWork);
  Assert.Contains(Run.StdOut, 'superfluous-semicolon', Run.Both);
end;

procedure TDLTV316ArgumentsTest.CommandWithAWord_StillReadsIt;
begin
  var Run:= TDLEngine.Run(['lint', TSmallProgram.UNIT_FILE, '--db', TSmallProgram.INDEX], FWork);
  Assert.Contains(Run.StdOut, 'superfluous-semicolon', Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316ArgumentsTest);

end.
