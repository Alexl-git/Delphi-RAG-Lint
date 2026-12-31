unit DLT.V316cli.Whole;

/// <summary>A change of several files is written whole or not at all, and the text and the exit code say what is on the disk.</summary>
/// <remarks>Category v316cli. A failing write is made with the test hooks DRAGLINT_TEST_FAIL_WRITE_AT and DRAGLINT_TEST_FAIL_ROLLBACK,
/// because no test may fill a disk.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Failed writes, the line about the backup, and refused comments.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316WholeTest = class
  strict private
    FWork: string;
    FOld1: string;
    FOld2: string;
    procedure CheckBothOld(const pWhy: string);
    procedure WriteRefusedUnit;
  public
    /// <summary>Writes and indexes the program.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The second write fails: the first file has its old text again, no backup stays, exit code 2.</summary>
    /// <param name="pCommand">The command, words parted by a bar.</param>
    [Test]
    [TestCase('lint-all', 'lint-all|--fix|--fix-rule|superfluous-semicolon|--apply|--no-compile-gate')]
    [TestCase('lint-all json', 'lint-all|--fix|--fix-rule|superfluous-semicolon|--apply|--no-compile-gate|--json')]
    [TestCase('document-all', 'document-all|--stubs|--apply')]
    procedure SecondWriteFails_NothingIsChanged(const pCommand: string);
    /// <summary>The first file cannot be put back either: exit code 3, and the message names it and its backup.</summary>
    [Test] procedure PuttingBackFails_IsSaid;
    /// <summary>Another program holds one of the files: exit code 2, neither file is changed.</summary>
    [Test] procedure HeldFile_NothingIsChanged;
    /// <summary>The line `backup: ...` comes only when the file is written, and has the name the backup really got.</summary>
    [Test] procedure BackupLine_OnlyAfterTheWrite;
    /// <summary>`document --apply` that refuses a comment ends with 1, the preview with 0; it was 0 for both.</summary>
    /// <param name="pCommand">The command, words parted by a bar.</param>
    [Test]
    [TestCase('unit', 'document|--unit|uCall.pas')]
    [TestCase('unit json', 'document|--unit|uCall.pas|--json')]
    [TestCase('qname', 'document|--qname|uCall.Orphan')]
    [TestCase('qname json', 'document|--qname|uCall.Orphan|--json')]
    [TestCase('all', 'document-all')]
    [TestCase('all json', 'document-all|--json')]
    procedure RefusedComment_EndsWithOne(const pCommand: string);
    /// <summary>What RAD Studio says about it: not a failure, but not `done` either.</summary>
    [Test] procedure Plugin_ReadsTheExitCodeOfDocument;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.V316cli.Sample,
  DLT.WorkDir,
  DragLint.Plugin.DiagList;

const
  EOL = #13#10;
  EXIT_NOT_WRITTEN = 1;
  EXIT_REFUSED = 2;
  EXIT_BROKEN = 3;
  FAIL_AT = 'DRAGLINT_TEST_FAIL_WRITE_AT';
  FAIL_BACK = 'DRAGLINT_TEST_FAIL_ROLLBACK';
  FIX_ALL: array[0..5] of string = ('lint-all', '--fix', '--fix-rule', 'superfluous-semicolon', '--apply', '--no-compile-gate');
  REFUSED_UNIT = 'unit uCall;' + EOL + 'interface' + EOL + '/// <summary>Orphan hand summary.</summary>' + EOL + '/// <remarks>' + EOL +
    '/// <!-- drag-lint:auto BEGIN -->' + EOL + '/// <para>Calls: uCall.Helper, uMissing.Thing</para>' + EOL + '/// <!-- drag-lint:auto END -->' + EOL +
    '/// </remarks>' + EOL + 'procedure Orphan;' + EOL + 'procedure Helper;' + EOL + 'implementation' + EOL + 'procedure Helper;' + EOL + 'begin' + EOL +
    'end;' + EOL + 'procedure Orphan;' + EOL + 'begin' + EOL + '  Helper;' + EOL + 'end;' + EOL + 'end.' + EOL;

function RunWith(const pArgs: TArray<string>; const pWork: string; pFailBack: Boolean = False): TDLRunResult;
begin
  SetEnvironmentVariable(FAIL_AT, '2');
  if pFailBack then SetEnvironmentVariable(FAIL_BACK, '1');
  try
    Result:= TDLEngine.Run(pArgs + ['--db', TSmallProgram.INDEX, '--library-db', 'none'], pWork);
  finally
    SetEnvironmentVariable(FAIL_AT, nil);
    SetEnvironmentVariable(FAIL_BACK, nil);
  end;
end;

function FixAll: TArray<string>;
begin
  Result:= nil;
  for var Word: string in FIX_ALL do Result:= Result + [Word];
end;

procedure TDLTV316WholeTest.Setup;
begin
  FWork:= TSmallProgram.Make('v316cliwhole');
  FOld1:= TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE);
  FOld2:= TSmallProgram.Text(FWork, TSmallProgram.OTHER_FILE);
end;

procedure TDLTV316WholeTest.TearDown;
begin
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, False);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316WholeTest.CheckBothOld(const pWhy: string);
begin
  Assert.AreEqual(FOld1, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), pWhy);
  Assert.AreEqual(FOld2, TSmallProgram.Text(FWork, TSmallProgram.OTHER_FILE), pWhy);
  Assert.AreEqual('', TSmallProgram.Leftovers(FWork), 'a backup of a change that was not made: ' + pWhy);
end;

procedure TDLTV316WholeTest.SecondWriteFails_NothingIsChanged(const pCommand: string);
begin
  var Run:= RunWith(pCommand.Split(['|']), FWork);
  Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'write-failed');
  Assert.Contains(Run.StdErr, 'Every file of this change has its old text again');
  Assert.DoesNotContain(Run.Both, 'FATAL');
  Assert.DoesNotContain(Run.StdErr, 'undo-change --in', 'nothing to take back');
  CheckBothOld(Run.Both);
end;

procedure TDLTV316WholeTest.PuttingBackFails_IsSaid;
begin
  var Run:= RunWith(FixAll, FWork, True);
  Assert.AreEqual(EXIT_BROKEN, Run.ExitCode, Run.Both);
  Assert.Contains(Run.StdErr, 'could not be put back');
  var First: string:= if TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE) <> FOld1 then TSmallProgram.UNIT_FILE else TSmallProgram.OTHER_FILE;
  Assert.Contains(Run.StdErr.Substring(Run.StdErr.IndexOf('could not be put back')), First, 'the file that is changed');
  Assert.IsTrue(TFile.Exists(TPath.Combine(FWork, First + '.bak')), 'its backup stays: ' + Run.Both);
end;

procedure TDLTV316WholeTest.HeldFile_NothingIsChanged;
begin
  for var Held: string in [TSmallProgram.UNIT_FILE, TSmallProgram.OTHER_FILE] do
  begin
    var Run: TDLRunResult;
    var Holder: TFileStream:= TFileStream.Create(TPath.Combine(FWork, Held), fmOpenRead or fmShareDenyWrite);
    try
      Run:= TDLEngine.Run(FixAll + ['--db', TSmallProgram.INDEX, '--library-db', 'none'], FWork);
    finally
      Holder.Free;
    end;
    Assert.AreEqual(EXIT_REFUSED, Run.ExitCode, Run.Both);
    Assert.Contains(Run.StdErr, Held);
    CheckBothOld(Held + ': ' + Run.Both);
  end;
end;

procedure TDLTV316WholeTest.BackupLine_OnlyAfterTheWrite;
const
  LINE = '; backup: ';
  OLDER = 'an older backup';
begin
  var Fix: TArray<string>:= ['lint', TSmallProgram.UNIT_FILE, '--fix', '--fix-rule', 'superfluous-semicolon', '--apply', '--no-compile-gate', '--db', TSmallProgram.INDEX,
    '--library-db', 'none'];
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, True);
  var Run:= TDLEngine.Run(Fix, FWork);
  Assert.DoesNotContain(Run.Both, LINE, 'refused');
  TSmallProgram.Protect(FWork, TSmallProgram.UNIT_FILE, False);
  TFile.WriteAllText(TPath.Combine(FWork, TSmallProgram.UNIT_FILE + '.bak'), OLDER, TEncoding.ASCII);
  Run:= TDLEngine.Run(Fix, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual(OLDER, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE + '.bak'), 'the older backup stays');
  var Name: string:= Run.StdErr.Substring(Run.StdErr.IndexOf(LINE) + LINE.Length).Split([#13, #10])[0];
  Assert.Contains(Run.StdErr, LINE);
  Assert.AreEqual(FOld1, TSmallProgram.Text(FWork, ExtractFileName(Name)), 'the named backup has the old text: ' + Name);
end;

procedure TDLTV316WholeTest.WriteRefusedUnit;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'uCall.pas'), REFUSED_UNIT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FWork, 'Tiny.dpr'), 'program Tiny;' + EOL + 'uses uCall in ''uCall.pas'';' + EOL + 'begin' + EOL + '  Orphan;' + EOL + 'end.' + EOL,
    TEncoding.ASCII);
  TFile.Delete(TPath.Combine(FWork, TSmallProgram.PROJECT));
  TFile.Delete(TPath.Combine(FWork, TSmallProgram.INDEX));
  var Run:= TDLEngine.Run(['index', '--project', 'Tiny.dpr', '--db', TSmallProgram.INDEX, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
end;

procedure TDLTV316WholeTest.RefusedComment_EndsWithOne(const pCommand: string);
const
  KEPT = 'uMissing.Thing';
begin
  WriteRefusedUnit;
  var Args: TArray<string>:= pCommand.Split(['|']) + ['--db', TSmallProgram.INDEX];
  var Run:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(0, Run.ExitCode, 'preview: ' + Run.Both);
  Run:= TDLEngine.Run(Args + ['--apply'], FWork);
  Assert.Contains(Run.Both, 'REFUSED uCall.Orphan');
  Assert.AreEqual(EXIT_NOT_WRITTEN, Run.ExitCode, Run.Both);
  Assert.Contains(TSmallProgram.Text(FWork, 'uCall.pas'), KEPT, 'the comment stays');
end;

procedure TDLTV316WholeTest.Plugin_ReadsTheExitCodeOfDocument;
const
  REASON = 'doc: REFUSED uCall.Orphan (uCall.pas:9): the stored block names uMissing.Thing';
  STALE = 'doc: REFUSED 2 edit(s) -- the declaration is not at the line the index reports';
begin
  var Failed: Boolean;
  Assert.AreEqual('done', VerbRunSummary(0, 'doc: 2/2 decl(s) documented', Failed));
  Assert.IsFalse(Failed);
  Assert.AreEqual('not everything was written: ' + REASON, VerbRunSummary(EXIT_NOT_WRITTEN, 'drag-lint: note: x' + EOL + REASON + EOL, Failed));
  Assert.IsFalse(Failed);
  Assert.AreEqual('not everything was written: ' + STALE, VerbRunSummary(EXIT_NOT_WRITTEN, STALE, Failed));
  Assert.IsFalse(Failed);
  Assert.AreEqual('FAILED (exit 2): error[write-protected]: x', VerbRunSummary(EXIT_REFUSED, 'note' + EOL + 'error[write-protected]: x', Failed));
  Assert.IsTrue(Failed);
  Assert.AreEqual('FAILED (exit 1): no such symbol', VerbRunSummary(EXIT_NOT_WRITTEN, 'no such symbol', Failed));
  Assert.IsTrue(Failed);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316WholeTest);

end.
