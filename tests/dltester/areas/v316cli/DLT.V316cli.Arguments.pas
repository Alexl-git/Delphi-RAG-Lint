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
    /// <summary>Control: a command that takes a file or a folder without a flag still does.</summary>
    [Test] procedure CommandWithAWord_StillReadsIt;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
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

procedure TDLTV316ArgumentsTest.CommandWithAWord_StillReadsIt;
begin
  var Run:= TDLEngine.Run(['lint', TSmallProgram.UNIT_FILE, '--db', TSmallProgram.INDEX], FWork);
  Assert.Contains(Run.StdOut, 'superfluous-semicolon', Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316ArgumentsTest);

end.
