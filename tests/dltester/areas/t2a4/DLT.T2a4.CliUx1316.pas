unit DLT.T2a4.CliUx1316;

/// <summary>1.31.6 lane A CLI UX: B-26 banner names doc-drift only without --project-rules; B-38 a 0-caller find-callers
/// hints `usages` on stderr (a field lists its write sites instead); the `--fix --apply` note; B-25 compare --db is in
/// --help and a quoted --command round-trips without stray backslashes.</summary>
/// <remarks>Twin of tests\autotest\run_cli_ux_1316.ps1 (10 checks -> 10 tests, same expectations; fixture
/// tests\fixtures\compare-verb). The two compare calls with an embedded quote run in a SPAWNED engine process (route P: the
/// quote round trip is a command-line contract; the in-process hook refuses a quote in an argument). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cli_ux_1316.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CliUx1316Test = class
  strict private
    FWork: string;
    FB26Plain: string;
    FB26Rules: string;
    FZeroOut: string;
    FZeroErr: string;
    FFieldOut: string;
    FFieldErr: string;
    FCtrlOut: string;
    FCtrlErr: string;
    FFixNote: string;
    FFixNoteRules: string;
    FHelp: string;
    FQuoted: string;
    FPlain: string;
    procedure Spawn(const pArgs: array of string; out pBoth: string);
  public
    /// <summary>Stages and indexes the fixture and runs every command once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>B-26 control: without --project-rules the banner says pass --project-rules.</summary>
    [Test] procedure B26ControlBannerSaysPass;
    /// <summary>B-26: with --project-rules the banner has a note but no stale doc-drift claim.</summary>
    [Test] procedure B26BannerNoStaleClaim;
    /// <summary>B-38: 0 callers, stdout has 0 caller(s), stderr hints usages.</summary>
    [Test] procedure B38ZeroCallersHint;
    /// <summary>B-38 IDX-U: a field lists its 2 write sites [write], no 0-caller hint.</summary>
    [Test] procedure B38FieldListsWrites;
    /// <summary>B-38 control: a name with callers prints no hint.</summary>
    [Test] procedure B38ControlNoHint;
    /// <summary>fix-note: --fix --apply without --project-rules says doc fixes are skipped.</summary>
    [Test] procedure FixNoteWithoutRules;
    /// <summary>fix-note control: with --project-rules no such note.</summary>
    [Test] procedure FixNoteControlWithRules;
    /// <summary>B-25: --help compare lines list --db.</summary>
    [Test] procedure B25HelpListsDb;
    /// <summary>B-25 control: unquoted --command reports the plain project path.</summary>
    [Test] procedure B25ControlUnquotedPath;
    /// <summary>B-25: quoted --command reports the same plain path (no stray backslashes).</summary>
    [Test] procedure B25QuotedPathPlain;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2a4.Common;

procedure TDLT2a4CliUx1316Test.Spawn(const pArgs: array of string; out pBoth: string);
const
  TIMEOUT_MS = 120000;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE)');
  var R: TDLProcResult:= TDLProcess.Run(Exe, pArgs, FWork, TIMEOUT_MS);
  pBoth:= R.StdOut + R.StdErr;
end;

procedure TDLT2a4CliUx1316Test.SetupFixture;
var
  Src: string;
begin
  FWork:= TFX.Stage('ux1316', ['tests\fixtures\compare-verb\Cmp.dpr', 'tests\fixtures\compare-verb\Cmp.dproj',
    'tests\fixtures\compare-verb\Unit1.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 't.sqlite');
  var U: string:= TPath.Combine(Src, 'Unit1.pas');
  TDLEngine.Run(['index', '--project', TPath.Combine(Src, 'Cmp.dproj'), '--db', Db], FWork);
  FB26Rules:= TDLEngine.Run(['lint', U, '--db', Db, '--project-rules'], FWork).StdErr;
  FB26Plain:= TDLEngine.Run(['lint', U, '--db', Db], FWork).StdErr;
  var R: TDLRunResult:= TDLEngine.Run(['query', 'find-callers', '--name', 'Reset', '--db', Db], FWork);
  FZeroOut:= R.StdOut;
  FZeroErr:= R.StdErr;
  R:= TDLEngine.Run(['query', 'find-callers', '--name', 'FName', '--db', Db], FWork);
  FFieldOut:= R.StdOut;
  FFieldErr:= R.StdErr;
  R:= TDLEngine.Run(['query', 'find-callers', '--name', 'TFoo', '--db', Db], FWork);
  FCtrlOut:= R.StdOut;
  FCtrlErr:= R.StdErr;
  FFixNote:= TDLEngine.Run(['lint', U, '--db', Db, '--fix', '--apply', '--no-backup'], FWork).StdErr;
  FFixNoteRules:= TDLEngine.Run(['lint', U, '--db', Db, '--fix', '--apply', '--no-backup', '--project-rules'], FWork).StdErr;
  FHelp:= TDLEngine.Run(['--help'], FWork).StdOut;
  var Old: string:= TPath.Combine(FWork, 'x.txt');
  TDLWorkDir.WriteAsciiCrlf(Old, 'x');
  Spawn(['compare', '--old', Old, '--command', 'who-writes -Target "TFoo.FName" -Project "C:\P\A.dproj"', '--format', 'json'], FQuoted);
  Spawn(['compare', '--old', Old, '--command', 'who-writes -Target TFoo.FName -Project C:\P\A.dproj', '--format', 'json'], FPlain);
end;

procedure TDLT2a4CliUx1316Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CliUx1316Test.B26ControlBannerSaysPass;
begin
  Assert.IsTrue(TT2a.Matches(FB26Plain, 'pass\s+--project-rules'), FB26Plain);
end;

procedure TDLT2a4CliUx1316Test.B26BannerNoStaleClaim;
begin
  Assert.IsTrue(TT2a.Matches(FB26Rules, 'project rules ran') and not TT2a.Matches(FB26Rules, 'pass\s+--project-rules') and
    not TT2a.Matches(FB26Rules, 'doc-drift/missing-doc \('), FB26Rules);
end;

procedure TDLT2a4CliUx1316Test.B38ZeroCallersHint;
begin
  Assert.IsTrue(TT2a.Matches(FZeroOut, '0 caller\(s\)') and TT2a.Matches(FZeroErr, 'usages\s+(--rw\s+)?--name Reset'), FZeroOut + ' | ' + FZeroErr);
end;

procedure TDLT2a4CliUx1316Test.B38FieldListsWrites;
begin
  Assert.IsTrue(TT2a.Matches(FFieldOut, '2 caller\(s\)') and (TRegEx.Matches(FFieldOut, '\[write\]').Count = 2) and
    not TT2a.Matches(FFieldErr, 'usages\s+(--rw\s+)?--name'), FFieldOut + ' | ' + FFieldErr);
end;

procedure TDLT2a4CliUx1316Test.B38ControlNoHint;
begin
  Assert.IsTrue(not TT2a.Matches(FCtrlErr, 'usages\s+(--rw\s+)?--name') and not TT2a.Matches(FCtrlOut, '0 caller'), FCtrlOut + ' | ' + FCtrlErr);
end;

procedure TDLT2a4CliUx1316Test.FixNoteWithoutRules;
begin
  Assert.IsTrue(TT2a.Matches(FFixNote, 'fix --apply without --project-rules'), FFixNote);
end;

procedure TDLT2a4CliUx1316Test.FixNoteControlWithRules;
begin
  Assert.IsFalse(TT2a.Matches(FFixNoteRules, 'fix --apply without --project-rules'), FFixNoteRules);
end;

procedure TDLT2a4CliUx1316Test.B25HelpListsDb;
begin
  Assert.IsTrue(TT2a.Matches(FHelp, '--old-db <old\.sqlite>\] \[--db '), 'help does not list --db on the compare lines');
end;

procedure TDLT2a4CliUx1316Test.B25ControlUnquotedPath;
begin
  Assert.IsTrue(TT2a.Matches(FPlain, 'not found: C:\\\\?P\\\\?A\.dproj'), FPlain);
end;

procedure TDLT2a4CliUx1316Test.B25QuotedPathPlain;
begin
  Assert.IsTrue(TT2a.Matches(FQuoted, 'not found: C:\\\\?P\\\\?A\.dproj') and not TT2a.Matches(FQuoted, '\\\\\\C:'), FQuoted);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CliUx1316Test);

end.
