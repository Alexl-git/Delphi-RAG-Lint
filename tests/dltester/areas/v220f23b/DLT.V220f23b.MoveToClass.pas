unit DLT.V220f23b.MoveToClass;

/// <summary>Move Member dialog, mode 'to class' (2.2 row F23B): the five fields, the preview command line of both modes,
/// which fields count per mode, the class-list query and its parser, and the headless form switching its controls.</summary>
/// <remarks>Category v220f23b. The form is created headless with a stub runner and freed; no window is shown.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Mode switch, --to-class / --via mapping, class query and form behaviour.</summary>
  [TestFixture]
  [Category('v220f23b')]
  TDLV220F23BMoveToClassTest = class
  public
    /// <summary>Mode 'to unit' builds the 2.1 line: the class and via values are ignored (positive control for the to-class test).</summary>
    [Test] procedure ToUnitModeLineIgnoresClassFields;
    /// <summary>Mode 'to class' adds --to-class and --via, drops --to-unit; an empty Via adds nothing.</summary>
    [Test] procedure ToClassModeLineHasClassAndVia;
    /// <summary>The required Target class counts only in mode 'to class'; Target unit only in 'to unit'; Via never.</summary>
    [Test] procedure RequiredFieldFollowsMode;
    /// <summary>The class query selects ancestors and field types of the member's class, and refuses odd names.</summary>
    [Test] procedure ClassQueryAndParser;
    /// <summary>The headless form switches the target controls with the mode, and a mode change makes a preview stale.</summary>
    [Test] procedure FormSwitchesControlsAndRunsToClassPreview;
    /// <summary>The Widen visibility box maps to --widen-visibility, only checked and only in mode 'to class'; its field is on in that mode alone.</summary>
    [Test] procedure WidenVisibilityBoxMapsToFlag;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.MoveMemberSpec;

const
  PLAN =
    '{"schema": "refactor-preview/1", "verb": "move-member", "target": "uA.TFoo.M", "files": [' +
    '{"path": "C:\\w\\uA.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 8, "old_lines": 1, "new_start": 8, "new_lines": 0, "text": "-procedure M;"}]}],' +
    ' "apply_cmd": "x --apply"}';

function SpecFor: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.What:= MOVE_MEMBER_WHAT;
  Result.Verb:= MOVE_MEMBER_VERB;
  Result.ExePath:= 'C:\e\drag-lint.exe';
  Result.FixedArgs:= ['--db', 'C:\d\p.sqlite'];
  Result.Fields:= MoveMemberFields('uA.TFoo.M', ['uB', 'uC'], ['TBar', 'TBase']);
end;

procedure TDLV220F23BMoveToClassTest.ToUnitModeLineIgnoresClassFields;
begin
  Assert.AreEqual(
    '"C:\e\drag-lint.exe" move-member --db C:\d\p.sqlite --name uA.TFoo.M --to-unit uB --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_UNIT, 'uB', 'TBar', 'FBar']));
end;

procedure TDLV220F23BMoveToClassTest.ToClassModeLineHasClassAndVia;
begin
  Assert.AreEqual(
    '"C:\e\drag-lint.exe" move-member --db C:\d\p.sqlite --name uA.TFoo.M --to-class TBar --via FBar --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_CLASS, 'uB', 'TBar', 'FBar']));
  Assert.AreEqual(
    '"C:\e\drag-lint.exe" move-member --db C:\d\p.sqlite --name uA.TFoo.M --to-class TBase --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_CLASS, '', 'TBase', '']));
end;

procedure TDLV220F23BMoveToClassTest.RequiredFieldFollowsMode;
begin
  var S: TRefactorDialogSpec:= SpecFor;
  Assert.AreEqual('Target class', MissingRequiredField(S.Fields, ['uA.TFoo.M', MOVE_MODE_CLASS, 'uB', '', '']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['uA.TFoo.M', MOVE_MODE_CLASS, '', 'TBar', '']), 'unit not needed');
  Assert.AreEqual('Target unit', MissingRequiredField(S.Fields, ['uA.TFoo.M', MOVE_MODE_UNIT, '', 'TBar', '']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['uA.TFoo.M', MOVE_MODE_UNIT, 'uB', '', '']), 'class not needed');
end;

procedure TDLV220F23BMoveToClassTest.ClassQueryAndParser;
var
  Classes: TArray<string>;
begin
  var Sql: string:= MoveMemberClassesSql('uA.TFoo.M');
  Assert.Contains(Sql, 'type_ancestors');
  Assert.Contains(Sql, 'qualified_name = ''uA.TFoo''');
  Assert.IsFalse(Sql.Contains('"'), 'survives a quoted argument');
  Assert.AreEqual('', MoveMemberClassesSql('Foo'), 'no class part');
  Assert.AreEqual('', MoveMemberClassesSql('uA.T''x.M'), 'a quote never reaches the SQL');
  Assert.IsTrue(ParseMoveMemberClasses('{"columns":[{"name":"name"}],"rows":[["TBase"],["TBar"],[""],["TBase"]]}', Classes));
  Assert.AreEqual(2, Integer(Length(Classes)));
  Assert.AreEqual('TBase', Classes[0]);
  Assert.IsFalse(ParseMoveMemberClasses('nope', Classes));
  Assert.AreEqual(0, Integer(Length(Classes)));
end;

procedure TDLV220F23BMoveToClassTest.WidenVisibilityBoxMapsToFlag;
const
  PREFIX = '"C:\e\drag-lint.exe" move-member --db C:\d\p.sqlite --name uA.TFoo.M ';
begin
  Assert.AreEqual(PREFIX + '--to-class TBar --widen-visibility --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_CLASS, '', 'TBar', '', '1']));
  Assert.AreEqual(PREFIX + '--to-class TBar --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_CLASS, '', 'TBar', '', '']), 'unchecked: no flag');
  Assert.AreEqual(PREFIX + '--to-unit uB --preview-json',
    BuildPreviewCmdLine(SpecFor, ['uA.TFoo.M', MOVE_MODE_UNIT, 'uB', '', '', '1']), 'mode to unit: the box is off, no flag');
  var Fields: TArray<TRefactorField>:= SpecFor.Fields;
  Assert.AreEqual('Widen visibility', Fields[5].Caption);
  Assert.AreEqual('--widen-visibility', Fields[5].Flag);
  Assert.IsFalse(Fields[5].Required);
end;

procedure TDLV220F23BMoveToClassTest.FormSwitchesControlsAndRunsToClassPreview;
var
  Calls: TArray<string>;
begin
  var Runner: TRefactorRunner:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      Calls:= Calls + [pCmdLine];
      pDone(0, PLAN);
    end;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, SpecFor, Runner, nil);
  try
    Assert.IsTrue(F.FieldEnabled(2), 'to unit: Target unit on');
    Assert.IsFalse(F.FieldEnabled(3), 'to unit: Target class off');
    Assert.IsFalse(F.FieldEnabled(4), 'to unit: Via off');
    F.SetFieldValue(2, 'uB');
    F.BtnPreview.Click;
    Assert.Contains(Calls[0], '--to-unit uB');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: the to-unit preview enables Apply');
    F.SetFieldValue(1, MOVE_MODE_CLASS);
    Assert.IsFalse(F.FieldEnabled(2));
    Assert.IsTrue(F.FieldEnabled(3));
    Assert.IsTrue(F.FieldEnabled(4));
    Assert.IsFalse(F.BtnApply.Enabled, 'a mode change makes the preview stale');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(Calls)), 'Target class is required: nothing ran');
    F.SetFieldValue(3, 'TBar');
    F.SetFieldValue(4, 'FBar');
    F.BtnPreview.Click;
    Assert.AreEqual(2, Integer(Length(Calls)));
    Assert.Contains(Calls[1], '--name uA.TFoo.M --to-class TBar --via FBar --preview-json');
    Assert.IsFalse(Calls[1].Contains('--to-unit'));
    Assert.IsTrue(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220F23BMoveToClassTest);

end.
