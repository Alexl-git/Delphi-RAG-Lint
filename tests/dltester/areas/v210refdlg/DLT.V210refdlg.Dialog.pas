unit DLT.V210refdlg.Dialog;

/// <summary>The shared refactor dialog (2.1 row F02): DragLint.Plugin.RefactorDialogModel (white-box) and the
/// DragLint.Plugin.RefactorDialog form created headless with a stub runner.</summary>
/// <remarks>The stub runner records every command line and answers at once with a canned refactor-preview/1
/// document, so Preview and Apply run synchronously. Category v210refdlg.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel, DragLint.Plugin.CmdQuote;

type
  /// <summary>Command line, preview parser, Apply enablement and the headless form.</summary>
  [TestFixture]
  [Category('v210refdlg')]
  TDLV210RefDlgTest = class
  strict private
    FCalls: TArray<string>;
    FAnswers: TArray<string>;
    FExitCodes: TArray<Integer>;
    FModified: string;
    function Spec: TRefactorDialogSpec;
    function Runner: TRefactorRunner;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>Arguments are quoted the way CommandLineToArgvW reads them back.</summary>
    [Test] procedure QuotesArguments;
    /// <summary>The exact preview command line: exe, verb, fixed args, fields in field order, empty optional omitted.</summary>
    [Test] procedure CommandLineInFieldOrder;
    /// <summary>A grid field adds one flag per non-empty row, cells joined by the separator.</summary>
    [Test] procedure GridRowsBecomeOneFlagEach;
    /// <summary>The first empty required field is named; none when all are filled.</summary>
    [Test] procedure MissingRequiredIsNamed;
    /// <summary>A refused preview behind an engine note: banner names code + reason, no files, Apply disabled.</summary>
    [Test] procedure RefusedPreviewKeepsApplyDisabled;
    /// <summary>Not JSON, broken JSON, another schema: not a preview, Apply disabled.</summary>
    [Test] procedure OtherOutputIsNoPreview;
    /// <summary>A non-refused preview enables Apply (positive control); another value or no files disables it.</summary>
    [Test] procedure StalePreviewDisablesApply;
    /// <summary>File row caption and hunk text.</summary>
    [Test] procedure FileCaptionAndHunkText;
    /// <summary>Headless form: 2 files / 3 hunks in -> 2 rows, the first file's hunks in the memo, Apply enabled.</summary>
    [Test] procedure FormPreviewFillsListAndMemo;
    /// <summary>Headless form: a refused preview shows the banner, an empty list and keeps Apply disabled.</summary>
    [Test] procedure FormRefusedShowsBanner;
    /// <summary>Headless form: editing a field after Preview disables Apply; a new Preview enables it again.</summary>
    [Test] procedure FormEditAfterPreviewDisablesApply;
    /// <summary>Headless form: Apply runs apply_cmd exactly, stamps the files first and reports after.</summary>
    [Test] procedure FormApplyRunsApplyCmd;
    /// <summary>Headless form: an unsaved target refuses Apply without a run.</summary>
    [Test] procedure FormUnsavedTargetRefusesApply;
    /// <summary>Headless form: Preview with an empty required field runs nothing and names the field.</summary>
    [Test] procedure FormRequiredFieldEmptyRunsNothing;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DragLint.Plugin.RefactorDialog;

const
  EXE = 'C:\e x\drag-lint.exe';
  APPLY_CMD = '"C:\e\drag-lint.exe" safe-delete --name U.Foo --apply';
  TWO_FILES =
    'drag-lint: note: loaded defaults'#10 +
    '{'#10 +
    '  "schema": "refactor-preview/1",'#10 +
    '  "verb": "safe-delete",'#10 +
    '  "target": "U.Foo",'#10 +
    '  "files": ['#10 +
    '    {"path": "C:\\w\\A.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 1, "old_lines": 2, "new_start": 1, "new_lines": 2, "text": " keep\n-old\n+new"},' +
    '{"old_start": 10, "old_lines": 1, "new_start": 10, "new_lines": 0, "text": "-gone"}]},'#10 +
    '    {"path": "C:\\w\\B.pas", "encoding": "utf8", "line_break": "lf", "hunks": [' +
    '{"old_start": 0, "old_lines": 0, "new_start": 1, "new_lines": 1, "text": "+top"}]}'#10 +
    '  ],'#10 +
    '  "apply_cmd": "\"C:\\e\\drag-lint.exe\" safe-delete --name U.Foo --apply"'#10 +
    '}'#10;
  REFUSED =
    'drag-lint: note: loaded defaults'#10 +
    '{"schema": "refactor-preview/1", "verb": "safe-delete", "target": "U.Foo",' +
    ' "refused": {"code": "references-remain", "reason": "3 references remain."},' +
    ' "files": [], "apply_cmd": "x --apply"}'#10;
  NOTHING =
    '{"schema": "refactor-preview/1", "verb": "safe-delete", "target": "U.Foo", "files": [], "apply_cmd": "x --apply"}';
  APPLIED = 'safe-delete: 1 symbol removed';

procedure TDLV210RefDlgTest.Setup;
begin
  FCalls:= nil;
  FAnswers:= nil;
  FExitCodes:= nil;
  FModified:= '';
end;

function TDLV210RefDlgTest.Spec: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Safe Delete';
  Result.What:= 'Safe Delete';
  Result.ExePath:= EXE;
  Result.Verb:= 'safe-delete';
  Result.FixedArgs:= ['--db', 'C:\d b\p.sqlite'];
  Result.Fields:= [TRefactorField.Edit('Symbol', '--name', 'U.Foo', True)];
end;

{ Answers call N with FAnswers[N] / FExitCodes[N] (the last one repeats); records every line. }
function TDLV210RefDlgTest.Runner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      var I: Integer:= Length(FCalls) - 1;
      if I > High(FAnswers) then I:= High(FAnswers);
      pDone(FExitCodes[I], FAnswers[I]);
    end;
end;

procedure TDLV210RefDlgTest.QuotesArguments;
begin
  Assert.AreEqual('a', QuoteCmdArg('a'));
  Assert.AreEqual('"a b"', QuoteCmdArg('a b'));
  Assert.AreEqual('"a\"b"', QuoteCmdArg('a"b'));
  Assert.AreEqual('"C:\p q\\"', QuoteCmdArg('C:\p q\'));
  Assert.AreEqual('""', QuoteCmdArg(''));
  Assert.AreEqual('C:\p\q', QuoteCmdArg('C:\p\q'));
end;

procedure TDLV210RefDlgTest.CommandLineInFieldOrder;
var
  S: TRefactorDialogSpec;
  Combo: TRefactorField;
  Check: TRefactorField;
begin
  S:= Spec;
  Combo:= Default(TRefactorField);
  Combo.Caption:= 'ToString';
  Combo.Flag:= '--tostring';
  Combo.Kind:= rfkCombo;
  Combo.Items:= ['rtti', 'case'];
  Check:= Default(TRefactorField);
  Check.Caption:= 'Methods';
  Check.Flag:= '--methods';
  Check.Kind:= rfkChecklist;
  Check.Items:= ['ToString', 'FromString', 'Count'];
  S.Fields:= S.Fields + [Combo, Check, TRefactorField.Edit('Note', '--note', '', False),
    TRefactorField.Edit('File', '', 'C:\s rc\U.pas', True)];
  Assert.AreEqual('"C:\e x\drag-lint.exe" safe-delete --db "C:\d b\p.sqlite" --name U.Foo --tostring case'
    + ' --methods ToString,Count "C:\s rc\U.pas" --preview-json',
    BuildPreviewCmdLine(S, ['U.Foo', 'case', 'ToString'#13#10'Count', '', 'C:\s rc\U.pas']));
end;

procedure TDLV210RefDlgTest.GridRowsBecomeOneFlagEach;
var
  G: TRefactorField;
begin
  G:= Default(TRefactorField);
  G.Caption:= 'Parameters';
  G.Flag:= '--param';
  G.Kind:= rfkGrid;
  G.Columns:= ['Name', 'Type'];
  var A: TArray<string>:= RefactorArgs([G], ['A'#9'Integer'#13#10#9#13#10'B'#9'string']);
  Assert.AreEqual('--param|A:Integer|--param|B:string', string.Join('|', A));
end;

procedure TDLV210RefDlgTest.MissingRequiredIsNamed;
var
  F: TArray<TRefactorField>;
begin
  F:= [TRefactorField.Edit('Symbol', '--name', '', True), TRefactorField.Edit('Note', '--note', '', False)];
  Assert.AreEqual('Symbol', MissingRequiredField(F, ['  ', '']));
  Assert.AreEqual('', MissingRequiredField(F, ['U.Foo', '']));
end;

procedure TDLV210RefDlgTest.RefusedPreviewKeepsApplyDisabled;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(REFUSED);
  Assert.IsTrue(D.Valid, D.ParseError);
  Assert.IsTrue(D.Refused);
  Assert.AreEqual('references-remain', D.RefusalCode);
  Assert.AreEqual(0, Integer(Length(D.Files)));
  Assert.AreEqual('Refused (references-remain): 3 references remain.', PreviewBanner(D, 2));
  Assert.IsFalse(CanApplyPreview(D, ['U.Foo'], ['U.Foo']));
end;

procedure TDLV210RefDlgTest.OtherOutputIsNoPreview;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview('drag-lint: unknown flag --preview-json');
  Assert.IsFalse(D.Valid);
  Assert.StartsWith('No preview: the engine printed no preview', PreviewBanner(D, 3));
  Assert.IsFalse(ParseRefactorPreview('{"schema": "refactor-preview/1", "files": [').Valid, 'broken JSON');
  D:= ParseRefactorPreview('{"schema": "lint/1"}');
  Assert.IsFalse(D.Valid, 'other schema');
  Assert.Contains(D.ParseError, 'lint/1');
  Assert.IsFalse(CanApplyPreview(D, [], []));
end;

procedure TDLV210RefDlgTest.StalePreviewDisablesApply;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(TWO_FILES);
  Assert.IsTrue(D.Valid, D.ParseError);
  Assert.AreEqual(APPLY_CMD, D.ApplyCmd);
  Assert.IsTrue(CanApplyPreview(D, ['U.Foo'], ['U.Foo']), 'positive control');
  Assert.IsFalse(CanApplyPreview(D, ['U.Foo'], ['U.Bar']), 'edited after preview');
  var N: TRefactorPreviewDoc:= ParseRefactorPreview(NOTHING);
  Assert.IsTrue(N.Valid, N.ParseError);
  Assert.AreEqual('Nothing to change.', PreviewBanner(N, 0));
  Assert.IsFalse(CanApplyPreview(N, ['U.Foo'], ['U.Foo']), 'nothing to apply');
end;

procedure TDLV210RefDlgTest.FileCaptionAndHunkText;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(TWO_FILES);
  Assert.AreEqual(2, Integer(Length(D.Files)));
  Assert.AreEqual('C:\w\A.pas', D.Files[0].Path);
  Assert.AreEqual('crlf', D.Files[0].LineBreak);
  Assert.AreEqual(2, Integer(Length(D.Files[0].Hunks)));
  Assert.AreEqual(10, D.Files[0].Hunks[1].OldStart);
  Assert.AreEqual('A.pas  (2 hunk(s), +1 -2)', PreviewFileCaption(D.Files[0]));
  Assert.AreEqual('C:\w\B.pas'#13#10'@@ -0,0 +1,1 @@'#13#10'+top', PreviewHunkText(D.Files[1]));
  Assert.AreEqual('2 file(s), 3 change(s). Check them, then Apply.', PreviewBanner(D, 0));
end;

procedure TDLV210RefDlgTest.FormPreviewFillsListAndMemo;
begin
  FAnswers:= [TWO_FILES];
  FExitCodes:= [0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.AreEqual('"C:\e x\drag-lint.exe" safe-delete --db "C:\d b\p.sqlite" --name U.Foo --preview-json', FCalls[0]);
    Assert.AreEqual(2, F.FileList.Items.Count);
    Assert.AreEqual('A.pas  (2 hunk(s), +1 -2)', F.FileList.Items[0].Caption);
    Assert.Contains(F.HunkMemo.Lines.Text, '@@ -1,2 +1,2 @@');
    Assert.Contains(F.HunkMemo.Lines.Text, '+new');
    Assert.Contains(F.HunkMemo.Lines.Text, '@@ -10,1 +10,0 @@');
    F.FileList.Items[1].Selected:= True;
    Assert.Contains(F.HunkMemo.Lines.Text, '+top');
    Assert.AreEqual('2 file(s), 3 change(s). Check them, then Apply.', F.BannerText);
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a non-refused preview enables Apply');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefDlgTest.FormRefusedShowsBanner;
begin
  FAnswers:= [REFUSED];
  FExitCodes:= [2];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual('Refused (references-remain): 3 references remain.', F.BannerText);
    Assert.AreEqual(0, F.FileList.Items.Count);
    Assert.IsFalse(F.BtnApply.Enabled);
    Assert.IsTrue(F.BtnPreview.Enabled, 'Preview can run again');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefDlgTest.FormEditAfterPreviewDisablesApply;
begin
  FAnswers:= [TWO_FILES];
  FExitCodes:= [0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.IsTrue(F.BtnApply.Enabled);
    F.SetFieldValue(0, 'U.Bar');
    Assert.IsFalse(F.BtnApply.Enabled, 'stale preview');
    Assert.AreEqual('U.Bar', F.FieldValues[0]);
    F.BtnPreview.Click;
    Assert.Contains(FCalls[1], '--name U.Bar');
    Assert.IsTrue(F.BtnApply.Enabled, 'fresh preview');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefDlgTest.FormApplyRunsApplyCmd;
var
  Stamped: TArray<string>;
  AppliedCode: Integer;
begin
  FAnswers:= [TWO_FILES, APPLIED];
  FExitCodes:= [0, 0];
  AppliedCode:= -9;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.OnBeforeApply:=
      procedure(const pFiles: TArray<string>)
      begin
        Stamped:= pFiles;
      end;
    F.OnApplied:=
      function(pExitCode: Integer; const pOutput: string; const pFiles: TArray<string>): string
      begin
        AppliedCode:= pExitCode;
        Result:= 'reloaded ' + IntToStr(Length(pFiles));
      end;
    F.BtnPreview.Click;
    F.BtnApply.Click;
    Assert.AreEqual(2, Integer(Length(FCalls)));
    Assert.AreEqual(APPLY_CMD, FCalls[1]);
    Assert.AreEqual('C:\w\A.pas|C:\w\B.pas', string.Join('|', Stamped));
    Assert.AreEqual(0, AppliedCode);
    Assert.Contains(F.HunkMemo.Lines.Text, APPLIED);
    Assert.Contains(F.BannerText, 'Applied');
    Assert.Contains(F.BannerText, 'reloaded 2');
    Assert.IsFalse(F.BtnApply.Enabled, 'an applied preview is spent');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefDlgTest.FormUnsavedTargetRefusesApply;
begin
  FAnswers:= [TWO_FILES];
  FExitCodes:= [0];
  FModified:= 'C:\w\B.pas';
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(),
    function(const pPath: string): Boolean
    begin
      Result:= SameText(pPath, FModified);
    end);
  try
    F.BtnPreview.Click;
    F.BtnApply.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)), 'no apply run');
    Assert.Contains(F.BannerText, 'has unsaved changes');
    Assert.Contains(F.BannerText, 'B.pas');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefDlgTest.FormRequiredFieldEmptyRunsNothing;
begin
  FAnswers:= [TWO_FILES];
  FExitCodes:= [0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.SetFieldValue(0, '');
    F.BtnPreview.Click;
    Assert.AreEqual(0, Integer(Length(FCalls)));
    Assert.Contains(F.BannerText, 'Symbol');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefDlgTest);

end.
