unit DLT.V210f05.Dialogs;

/// <summary>Rename Symbol and Extract Method on the shared refactor dialog (2.1 row F05): the specs
/// DragLint.Plugin.RefactorForm builds (BuildRenameSpec, BuildExtractMethodSpec), the check box field kind and the
/// headless DragLint.Plugin.RefactorDialog form driven through a stub runner.</summary>
/// <remarks>The stub runner records every command line and answers at once with a canned refactor-preview/1
/// document. Category v210f05.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel;

type
  /// <summary>Specs, command lines, check box fields and the form.</summary>
  [TestFixture]
  [Category('v210f05')]
  TDLV210F05Test = class
  strict private
    FCalls: TArray<string>;
    FAnswer: string;
    FExitCode: Integer;
    function Runner: TRefactorRunner;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>A check box field adds its flag when checked, nothing when not; Negate flips it.</summary>
    [Test] procedure CheckFieldEmitsFlag;
    /// <summary>Rename: exe, verb, db, in, library, qname, to, then --preview-json; backup checked adds nothing.</summary>
    [Test] procedure RenameCommandLine;
    /// <summary>Rename: an unchecked backup box becomes --no-backup; empty db / file / library are omitted.</summary>
    [Test] procedure RenameNoBackupAndOptionalParts;
    /// <summary>Rename keeps the old caption and both required fields.</summary>
    [Test] procedure RenameCaptionAndRequiredFields;
    /// <summary>Extract Method: file, range and name; no --db; backup unchecked adds --no-backup.</summary>
    [Test] procedure ExtractMethodCommandLine;
    /// <summary>The old rename command line builder still answers what the CLI tests pin.</summary>
    [Test] procedure OldRenameCmdLineUnchanged;
    /// <summary>A rename preview over two files shows one hunk per file (positive control: Apply enabled).</summary>
    [Test] procedure RenamePreviewOneHunkPerFile;
    /// <summary>A rename the engine could not prove is refused: banner, no files, Apply disabled.</summary>
    [Test] procedure RenameRefusedKeepsApplyDisabled;
    /// <summary>Un-ticking the backup box after a preview makes it stale; the next preview carries --no-backup.</summary>
    [Test] procedure BackupBoxIsPartOfThePreview;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorForm,
  DragLint.Plugin.RefactorDialog;

const
  EXE = 'C:\e x\drag-lint.exe';
  TWO_FILES =
    '{"schema": "refactor-preview/1", "verb": "rename", "target": "U.Old", "files": ['#10 +
    '{"path": "C:\\w\\A.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 3, "old_lines": 1, "new_start": 3, "new_lines": 1, "text": "-Old\n+New"}]},'#10 +
    '{"path": "C:\\w\\B.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 9, "old_lines": 1, "new_start": 9, "new_lines": 1, "text": "-Old\n+New"}]}'#10 +
    '], "apply_cmd": "\"C:\\e\\drag-lint.exe\" rename --qname U.Old --to New --apply"}';
  UNPROVED =
    '{"schema": "refactor-preview/1", "verb": "rename", "target": "U.Old",' +
    ' "refused": {"code": "rename-not-proved", "reason": "1 occurrence(s) not proved"},' +
    ' "files": [], "apply_cmd": "x --apply"}';

procedure TDLV210F05Test.Setup;
begin
  FCalls:= nil;
  FAnswer:= '';
  FExitCode:= 0;
end;

function TDLV210F05Test.Runner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      pDone(FExitCode, FAnswer);
    end;
end;

procedure TDLV210F05Test.CheckFieldEmitsFlag;
begin
  var F: TRefactorField:= TRefactorField.Check('Dry', '--dry', True, False);
  Assert.AreEqual('--dry', string.Join('|', RefactorArgs([F], ['1'])), 'checked adds the flag');
  Assert.AreEqual('', string.Join('|', RefactorArgs([F], [''])), 'unchecked adds nothing');
  var N: TRefactorField:= TRefactorField.Check('Backup', '--no-backup', True, True);
  Assert.AreEqual('', string.Join('|', RefactorArgs([N], ['1'])), 'negated: checked adds nothing');
  Assert.AreEqual('--no-backup', string.Join('|', RefactorArgs([N], [''])), 'negated: unchecked adds the flag');
  Assert.AreEqual('1', N.Value, 'initial state is the checked value');
  Assert.AreEqual('', TRefactorField.Check('x', '--x', False, False).Value);
end;

procedure TDLV210F05Test.RenameCommandLine;
begin
  var S: TRefactorDialogSpec:= BuildRenameSpec(EXE, 'U.Old', 'New', 'C:\d b\p.sqlite', 'C:\s\U.pas', 'C:\l\lib.sqlite');
  Assert.AreEqual('"C:\e x\drag-lint.exe" rename --db "C:\d b\p.sqlite" --in C:\s\U.pas --library-db C:\l\lib.sqlite'
    + ' --qname U.Old --to New --preview-json',
    BuildPreviewCmdLine(S, ['U.Old', 'New', '1']));
end;

procedure TDLV210F05Test.RenameNoBackupAndOptionalParts;
begin
  var S: TRefactorDialogSpec:= BuildRenameSpec(EXE, 'U.Old', 'New', '', '', '');
  Assert.AreEqual('"C:\e x\drag-lint.exe" rename --qname U.Old --to New --no-backup --preview-json',
    BuildPreviewCmdLine(S, ['U.Old', 'New', '']));
end;

procedure TDLV210F05Test.RenameCaptionAndRequiredFields;
begin
  var S: TRefactorDialogSpec:= BuildRenameSpec(EXE, '', '', '', '', '');
  Assert.AreEqual('drag-lint Rename Symbol', S.Title);
  Assert.AreEqual('Rename', S.What);
  Assert.AreEqual('Symbol qname', MissingRequiredField(S.Fields, ['', 'New', '1']));
  Assert.AreEqual('New name', MissingRequiredField(S.Fields, ['U.Old', '', '1']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['U.Old', 'New', '']), 'the backup box is never required');
end;

procedure TDLV210F05Test.ExtractMethodCommandLine;
begin
  var S: TRefactorDialogSpec:= BuildExtractMethodSpec(EXE, 'C:\s rc\U.pas', 12, 15);
  Assert.AreEqual('drag-lint Extract Method', S.Title);
  Assert.Contains(S.Notice, 'U.pas, lines 12-15');
  Assert.AreEqual('"C:\e x\drag-lint.exe" extract-method --in "C:\s rc\U.pas" --from-line 12 --to-line 15'
    + ' --name Calc --preview-json', BuildPreviewCmdLine(S, ['Calc', '1']));
  Assert.AreEqual('"C:\e x\drag-lint.exe" extract-method --in "C:\s rc\U.pas" --from-line 12 --to-line 15'
    + ' --name Calc --no-backup --preview-json', BuildPreviewCmdLine(S, ['Calc', '']));
  Assert.AreEqual('Method name', MissingRequiredField(S.Fields, ['', '1']));
end;

procedure TDLV210F05Test.OldRenameCmdLineUnchanged;
begin
  Assert.AreEqual('"e.exe" rename --qname "U.Old" --to "New" --db "d" --in "f" --library-db "l" --dry-run --no-backup',
    DLRenameCmdLine('e.exe', 'U.Old', 'New', 'd', 'f', True, False, 'l'));
end;

procedure TDLV210F05Test.RenamePreviewOneHunkPerFile;
begin
  FAnswer:= TWO_FILES;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, BuildRenameSpec(EXE, 'U.Old', 'New', '', '', ''), Runner(), nil);
  try
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.AreEqual(2, F.FileList.Items.Count);
    Assert.AreEqual('A.pas  (1 hunk(s), +1 -1)', F.FileList.Items[0].Caption);
    Assert.AreEqual('B.pas  (1 hunk(s), +1 -1)', F.FileList.Items[1].Caption);
    Assert.AreEqual(1, Integer(Length(F.HunkMemo.Lines.Text.Split(['@@']))) div 2, 'one hunk header in the first file');
    F.FileList.Items[1].Selected:= True;
    Assert.Contains(F.HunkMemo.Lines.Text, '@@ -9,1 +9,1 @@');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control');
  finally
    F.Free;
  end;
end;

procedure TDLV210F05Test.RenameRefusedKeepsApplyDisabled;
begin
  FAnswer:= UNPROVED;
  FExitCode:= 2;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, BuildRenameSpec(EXE, 'U.Old', 'New', '', '', ''), Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual('Refused (rename-not-proved): 1 occurrence(s) not proved', F.BannerText);
    Assert.AreEqual(0, F.FileList.Items.Count);
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F05Test.BackupBoxIsPartOfThePreview;
begin
  FAnswer:= TWO_FILES;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, BuildRenameSpec(EXE, 'U.Old', 'New', '', '', ''), Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.IsFalse(FCalls[0].Contains('--no-backup'), 'backup is on by default');
    Assert.IsTrue(F.BtnApply.Enabled);
    F.SetFieldValue(2, '');
    Assert.IsFalse(F.BtnApply.Enabled, 'stale preview');
    F.BtnPreview.Click;
    Assert.IsTrue(FCalls[1].Contains('--no-backup'), 'unticked backup');
    Assert.IsTrue(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F05Test);

end.
