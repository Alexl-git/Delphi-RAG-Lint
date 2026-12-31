unit DLT.V316cli.Undo;

/// <summary>undo-change takes back a rename, a documentation change and a font replacement.</summary>
/// <remarks>Category v316cli.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Each command writes, undo-change gives the old bytes back.</summary>
  [TestFixture]
  [Category('v316cli')]
  TDLTV316UndoTest = class
  strict private
    FWork: string;
    procedure WriteAndUndo(const pArgs: TArray<string>; const pFile: string);
  public
    /// <summary>Writes and indexes the program.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A rename that a build has checked.</summary>
    [Test] procedure Rename;
    /// <summary>document --apply.</summary>
    [Test] procedure Document;
    /// <summary>font-replace --apply.</summary>
    [Test] procedure FontReplace;
    /// <summary>A file that was changed after the rename is not overwritten: exit code other than 0, the file stays.</summary>
    [Test] procedure ChangedSince_IsKept;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.V316cli.Sample,
  DLT.WorkDir;

const
  RENAME_PARAM: array[0..15] of string = ('rename', '--kind', 'param', '--file', TSmallProgram.UNIT_FILE, '--line', TSmallProgram.GROW_LINE, '--col',
    TSmallProgram.GROW_COLUMN, '--to', 'pCount', '--apply', '--project', TSmallProgram.PROJECT, '--library-db', 'none');
  FORM_FILE = 'Main.dfm';
  FORM_TEXT = 'object Main: TMain'#13#10'  Font.Name = ''Tahoma'''#13#10'end'#13#10;

function RenameArgs: TArray<string>;
begin
  Result:= nil;
  for var Word: string in RENAME_PARAM do Result:= Result + [Word];
  Result:= Result + ['--db', TSmallProgram.INDEX];
end;

procedure TDLTV316UndoTest.Setup;
begin
  FWork:= TSmallProgram.Make('v316cliundo');
end;

procedure TDLTV316UndoTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316UndoTest.WriteAndUndo(const pArgs: TArray<string>; const pFile: string);
begin
  var Before: string:= TSmallProgram.Text(FWork, pFile);
  var Run:= TDLEngine.Run(pArgs, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreNotEqual(Before, TSmallProgram.Text(FWork, pFile), 'control, the command writes: ' + Run.Both);
  Assert.Contains(Run.Both, 'undo-change --in', 'the command says how to take it back');
  Run:= TDLEngine.Run(['undo-change', '--in', TPath.Combine(FWork, pFile)], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual(Before, TSmallProgram.Text(FWork, pFile), Run.Both);
end;

procedure TDLTV316UndoTest.Rename;
begin
  WriteAndUndo(RenameArgs, TSmallProgram.UNIT_FILE);
end;

procedure TDLTV316UndoTest.Document;
begin
  WriteAndUndo(['document', '--qname', 'U1.TBox.Grow', '--stubs', '--apply', '--db', TSmallProgram.INDEX], TSmallProgram.UNIT_FILE);
end;

procedure TDLTV316UndoTest.FontReplace;
begin
  TFile.WriteAllText(TPath.Combine(FWork, FORM_FILE), FORM_TEXT, TEncoding.ASCII);
  WriteAndUndo(['font-replace', '--root', FWork, '--from', 'Tahoma', '--to', 'Arial', '--apply'], FORM_FILE);
end;

procedure TDLTV316UndoTest.ChangedSince_IsKept;
begin
  var Run:= TDLEngine.Run(RenameArgs, FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  TFile.AppendAllText(TPath.Combine(FWork, TSmallProgram.UNIT_FILE), '{ later }'#13#10, TEncoding.ASCII);
  var Later: string:= TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE);
  Run:= TDLEngine.Run(['undo-change', '--in', TPath.Combine(FWork, TSmallProgram.UNIT_FILE)], FWork);
  Assert.AreNotEqual(0, Run.ExitCode, Run.Both);
  Assert.AreEqual(Later, TSmallProgram.Text(FWork, TSmallProgram.UNIT_FILE), Run.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316UndoTest);

end.
