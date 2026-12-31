unit DLT.V316cli.Refused;

/// <summary>A change that is refused ends with an exit code other than 0, says why and leaves every file as it was.</summary>
/// <remarks>Category v316cli.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Refused renames, write-protected files, and how RAD Studio reads the exit code.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316RefusedTest = class
  strict private
    FWork: string;
    FBefore: string;
    procedure CheckUntouched(const pWhy: string);
  public
    /// <summary>Writes and indexes the program.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>`lint --fix --apply` whose rename is refused ends with 1, as text and with --json; it ended with 0.</summary>
    [Test] procedure RefusedRename_EndsWithOne;
    /// <summary>Control: the preview of the same rename and a repair that is written end with 0.</summary>
    [Test] procedure PreviewAndWrittenRepair_EndWithZero;
    /// <summary>A write-protected file: exit code 2, the file is named, no FATAL, no backup.</summary>
    /// <param name="pCommand">The command, words parted by a bar.</param>
    [Test]
    [TestCase('lint', 'lint|U1.pas|--fix|--apply|--no-compile-gate')]
    [TestCase('lint json', 'lint|U1.pas|--fix|--apply|--no-compile-gate|--json')]
    [TestCase('document', 'document|--qname|U1.TBox.Grow|--apply')]
    [TestCase('allow', 'allow|U1.pas|--fix-line|18|--fix-rule|superfluous-semicolon|--apply')]
    procedure WriteProtected_IsRefused(const pCommand: string);
    /// <summary>With a build check the refusal comes before the build: exit code 1, and no backup that cannot be deleted.</summary>
    [Test] procedure WriteProtected_WithBuildCheck;
    /// <summary>A repair of two files, one of them write-protected: the other one is not changed either.</summary>
    [Test] procedure WriteProtected_NothingIsHalfWritten;
    /// <summary>The text RAD Studio shows: the summary for exit code 1 with a summary, else FAILED with the line that says why.</summary>
    [Test] procedure Plugin_ReadsTheExitCode;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.V316cli.Sample,
  DLT.WorkDir,
  DragLint.Plugin.DiagList;

const
  EXIT_NOT_WRITTEN = 1;
  EXIT_REFUSED = 2;
  RENAME_FIX: array[0..6] of string = ('lint', TSmallProgram.UNIT_FILE, '--fix', '--fix-line', TSmallProgram.FIELD_LINE, '--fix-rule', 'field-name-prefix');

procedure TDLTV316RefusedTest.Setup;
begin
  FWork  := TSmallProgram.Make('v316clirefused');
  FBefore:= TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE);
end;

procedure TDLTV316RefusedTest.TearDown;
begin
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, False);
  TSmallProgram.Protect(FWork, TSmallProgram.OTHER_FILE, False);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316RefusedTest.CheckUntouched(const pWhy: string);
begin
  Assert.AreEqual(FBefore, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), pWhy);
  Assert.AreEqual('', TSmallProgram.Leftovers(FWork), 'a backup of a change that was not made: ' + pWhy);
end;

procedure TDLTV316RefusedTest.RefusedRename_EndsWithOne;
begin
  var Tail: TArray<string>:= ['--apply', '--db', TSmallProgram.INDEX, '--library-db', 'none'];
  var Words: TArray<string>:= nil;
  for var Word: string in RENAME_FIX do Words:= Words + [Word];
  var Run:= TDLEngine.Run(Words + Tail, FWork);
  Assert.Contains(Run.StdOut, 'autofix: rename refused -- ', Run.Both);
  Assert.AreEqual(EXIT_NOT_WRITTEN, Run.ExitCode, Run.Both);
  CheckUntouched(Run.Both);
  Run:= TDLEngine.Run(Words + Tail + ['--json'], FWork);
  Assert.AreEqual(EXIT_NOT_WRITTEN, Run.ExitCode, Run.Both);
  CheckUntouched(Run.Both);
end;

procedure TDLTV316RefusedTest.PreviewAndWrittenRepair_EndWithZero;
begin
  var Words: TArray<string>:= nil;
  for var Word: string in RENAME_FIX do Words:= Words + [Word];
  var Run:= TDLEngine.Run(Words + ['--db', TSmallProgram.INDEX, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, 'preview: ' + Run.Both);
  Run:= TDLEngine.Run(['lint', TSmallProgram.UNIT_FILE, '--fix', '--fix-rule', 'superfluous-semicolon', '--apply', '--no-compile-gate', '--db', TSmallProgram.INDEX,
    '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual(FBefore.Replace(';;', ';'), TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), Run.Both);
end;

procedure TDLTV316RefusedTest.WriteProtected_IsRefused(const pCommand: string);
begin
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, True);
  var Run:= TDLEngine.Run(pCommand.Split(['|']) + ['--db', TSmallProgram.INDEX, '--library-db', 'none'], FWork);
  Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'write-protected');
  Assert.Contains(Run.StdErr, TSmallProgram.UNIT_FILE);
  Assert.Contains(Run.StdErr, 'Nothing was written');
  Assert.DoesNotContain(Run.Both, 'FATAL');
  CheckUntouched(Run.Both);
end;

procedure TDLTV316RefusedTest.WriteProtected_WithBuildCheck;
begin
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, True);
  var Run:= TDLEngine.Run(['rename', '--kind', 'param', '--file', TSmallProgram.UNIT_FILE, '--line', TSmallProgram.GROW_LINE, '--col', TSmallProgram.GROW_COLUMN,
    '--to', 'pCount', '--apply', '--project', TSmallProgram.PROJECT, '--db', TSmallProgram.INDEX, '--library-db', 'none'], FWork);
  Assert.AreEqual(EXIT_NOT_WRITTEN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdOut, 'refused [write-protected]', Run.Both);
  Assert.DoesNotContain(Run.Both, 'rollback FAILED');
  Assert.DoesNotContain(Run.Both, 'build 1');
  CheckUntouched(Run.Both);
end;

procedure TDLTV316RefusedTest.WriteProtected_NothingIsHalfWritten;
begin
  var Other: string:= TSmallProgram.Text(FWork, TSmallProgram.OTHER_FILE);
  var Fix: TArray<string>:= ['lint-all', '--fix', '--fix-rule', 'superfluous-semicolon', '--apply', '--no-compile-gate', '--db', TSmallProgram.INDEX, '--library-db', 'none'];
  { each file in turn: whichever is written first, the other one stops the change before it }
  for var Locked: string in [TSmallProgram.UNIT_FILE, TSmallProgram.OTHER_FILE] do
  begin
    TSmallProgram.Protect(FWork, Locked, True);
    var Run:= TDLEngine.Run(Fix, FWork);
    TSmallProgram.Protect(FWork, Locked, False);
    Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
    Assert.Contains(Run.StdErr, Locked);
    Assert.AreEqual(Other, TSmallProgram.Text(FWork, TSmallProgram.OTHER_FILE), Locked);
    CheckUntouched(Run.Both);
  end;
  var Free:= TDLEngine.Run(Fix, FWork);
  Assert.AreEqual(0, Free.ExitCode, 'control, no file protected: ' + Free.Both);
  Assert.AreNotEqual(Other, TSmallProgram.Text(FWork, TSmallProgram.OTHER_FILE), 'control');
  Assert.AreNotEqual(FBefore, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), 'control');
end;

procedure TDLTV316RefusedTest.Plugin_ReadsTheExitCode;
const
  NOTE = 'drag-lint: note: project rules ran for this file.'#13#10;
  REFUSED = 'rename refused -- U1.pas: refused [no-library]';
  PARTLY = 'applied 2 edit(s) across 1 file(s), 1 rename(s) not written (.bak written)';
  PROTECTED_LINE = 'error[write-protected]: cannot write U1.pas';
begin
  var Failed: Boolean;
  var Text: string:= NOTE + 'autofix: ' + REFUSED + #13#10;
  Assert.AreEqual(REFUSED, FixRunSummary(EXIT_NOT_WRITTEN, AutofixSummary(Text), Text, Failed));
  Assert.IsFalse(Failed);
  Assert.AreEqual(REFUSED, FixRunSummary(0, AutofixSummary(Text), Text, Failed), 'an older engine');
  Assert.IsFalse(Failed);
  Text:= NOTE + 'autofix: ' + PARTLY + #13#10;
  Assert.AreEqual(PARTLY, FixRunSummary(EXIT_NOT_WRITTEN, AutofixSummary(Text), Text, Failed));
  Assert.IsTrue(AutofixAppliedInOutput(Text), 'the index must follow the part that was written');
  Text:= NOTE + PROTECTED_LINE + #13#10;
  Assert.AreEqual('FAILED (exit 2): ' + PROTECTED_LINE, FixRunSummary(EXIT_REFUSED, AutofixSummary(Text), Text, Failed));
  Assert.IsTrue(Failed);
  Assert.AreEqual('FAILED (exit 1): plain text', FixRunSummary(EXIT_NOT_WRITTEN, '', #13#10'plain text'#13#10, Failed));
  Assert.IsTrue(Failed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316RefusedTest);

end.
