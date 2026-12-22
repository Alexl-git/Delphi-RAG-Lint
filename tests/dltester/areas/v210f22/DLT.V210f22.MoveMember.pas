unit DLT.V210f22.MoveMember;

/// <summary>Move Member over the shared refactor dialog model (2.1 row F22): the two fields (symbol edit, target-unit
/// combo), the preview command line, the project-unit query and its parser, and the preview banners with the uses
/// changes.</summary>
/// <remarks>Category v210f22. The previews are canned refactor-preview/1 documents.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Move Member fields, unit list and banners.</summary>
  [TestFixture]
  [Category('v210f22')]
  TDLV210F22MoveMemberTest = class
  public
    /// <summary>Symbol edit -> --name, combo -> --to-unit; the preview line carries both and --preview-json.</summary>
    [Test] procedure FieldsBecomeNameAndToUnit;
    /// <summary>The combo offers the unit names it was given, and an empty target is named as missing.</summary>
    [Test] procedure TargetComboHoldsUnitsAndIsRequired;
    /// <summary>The unit query selects unit names; the parser reads the positional rows and drops blanks and duplicates.</summary>
    [Test] procedure UnitQueryAndParser;
    /// <summary>A refusal (uses-cycle) shows its reason and keeps Apply disabled.</summary>
    [Test] procedure RefusalKeepsApplyDisabled;
    /// <summary>A plan with edits in two files lists both; Apply is enabled for the current values only (positive control).</summary>
    [Test] procedure PlanListsUsesChangesAndEnablesApply;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.MoveMemberSpec;

const
  REFUSED =
    '{"schema": "refactor-preview/1", "verb": "move-member", "target": "uA.Foo",' +
    ' "refused": {"code": "uses-cycle", "reason": "uB would use uA which uses uB."},' +
    ' "files": [], "apply_cmd": "x --apply"}';
  PLAN =
    '{"schema": "refactor-preview/1", "verb": "move-member", "target": "uA.Foo", "files": [' +
    '{"path": "C:\\w\\uA.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 8, "old_lines": 1, "new_start": 8, "new_lines": 0, "text": "-procedure Foo;"}]},' +
    '{"path": "C:\\w\\uB.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 3, "old_lines": 1, "new_start": 3, "new_lines": 2, "text": " uses uA,\n+  uB;"}]}],' +
    ' "apply_cmd": "\"C:\\e\\drag-lint.exe\" move-member --name uA.Foo --to-unit uB --apply"}';

function SpecFor(const pQName: string; const pUnits: TArray<string>): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.What:= MOVE_MEMBER_WHAT;
  Result.Verb:= MOVE_MEMBER_VERB;
  Result.ExePath:= 'C:\e\drag-lint.exe';
  Result.FixedArgs:= ['--db', 'C:\d\p.sqlite'];
  Result.Fields:= MoveMemberFields(pQName, pUnits, []);
end;

procedure TDLV210F22MoveMemberTest.FieldsBecomeNameAndToUnit;
begin
  Assert.AreEqual(
    '"C:\e\drag-lint.exe" move-member --db C:\d\p.sqlite --name uA.Foo --to-unit uB --preview-json',
    BuildPreviewCmdLine(SpecFor('uA.Foo', ['uB', 'uC']), ['uA.Foo', 'to unit', 'uB', '', '']));
end;

procedure TDLV210F22MoveMemberTest.TargetComboHoldsUnitsAndIsRequired;
begin
  var S: TRefactorDialogSpec:= SpecFor('uA.Foo', ['uB', 'uC']);
  Assert.AreEqual(6, Integer(Length(S.Fields)));
  Assert.IsTrue(S.Fields[2].Kind = rfkCombo);
  Assert.AreEqual(2, Integer(Length(S.Fields[2].Items)));
  Assert.AreEqual('Target unit', MissingRequiredField(S.Fields, ['uA.Foo', 'to unit', '']));
  Assert.AreEqual('Symbol', MissingRequiredField(S.Fields, ['', 'to unit', 'uB']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['uA.Foo', 'to unit', 'uB']));
end;

procedure TDLV210F22MoveMemberTest.UnitQueryAndParser;
var
  Units: TArray<string>;
begin
  Assert.Contains(MoveMemberUnitsSql, 'unit');
  Assert.IsTrue(ParseMoveMemberUnits('{"columns":[{"name":"name"}],"rows":[["uB"],["uC"],[""],["uB"]]}', Units));
  Assert.AreEqual(2, Integer(Length(Units)));
  Assert.AreEqual('uB', Units[0]);
  Assert.AreEqual('uC', Units[1]);
  Assert.IsFalse(ParseMoveMemberUnits('not json', Units));
  Assert.AreEqual(0, Integer(Length(Units)));
end;

procedure TDLV210F22MoveMemberTest.RefusalKeepsApplyDisabled;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(REFUSED);
  Assert.IsTrue(D.Refused);
  Assert.AreEqual('uses-cycle', D.RefusalCode);
  Assert.Contains(PreviewBanner(D, 2), 'uses');
  Assert.IsFalse(CanApplyPreview(D, ['uA.Foo', 'uB'], ['uA.Foo', 'uB']));
end;

procedure TDLV210F22MoveMemberTest.PlanListsUsesChangesAndEnablesApply;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(PLAN);
  Assert.IsTrue(D.Valid, D.ParseError);
  Assert.AreEqual(2, Integer(Length(D.Files)));
  Assert.IsTrue(CanApplyPreview(D, ['uA.Foo', 'uB'], ['uA.Foo', 'uB']));
  Assert.IsFalse(CanApplyPreview(D, ['uA.Foo', 'uB'], ['uA.Foo', 'uC']), 'another target needs a new preview');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F22MoveMemberTest);

end.
