unit DLT.V210f08.ExtractInterface;

/// <summary>The Extract Interface dialog (2.1 row F08): DragLint.Plugin.ExtractInterfaceModel (white-box) and the
/// shared DragLint.Plugin.RefactorDialog form created headless with a stub runner.</summary>
/// <remarks>The stub runner records every command line and answers at once with canned engine output, so Preview
/// runs synchronously. Category v210f08.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ExtractInterfaceModel;

type
  /// <summary>Field list, command lines, member uncheck, own-unit flag, no-project Apply block, engine refusals.</summary>
  [TestFixture]
  [Category('v210f08')]
  TDLV210F08ExtractInterfaceTest = class
  strict private
    FCalls: TArray<string>;
    FAnswers: TArray<string>;
    FExitCodes: TArray<Integer>;
    function Base: TRefactorDialogSpec;
    function Plan: TEiPlan;
    function Runner: TRefactorRunner;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>TFoo -> IFoo, a unit prefix is ignored, a name without T keeps its text, no class -> ''.</summary>
    [Test] procedure DefaultNameDropsTheT;
    /// <summary>The plan parser fills the members in order and reads a refusal; non-plan output is invalid.</summary>
    [Test] procedure PlanParserReadsMembersAndRefusal;
    /// <summary>The plan command line names the classes, a default --name for several, and asks for JSON.</summary>
    [Test] procedure PlanCmdLineNamesClasses;
    /// <summary>One class: the five fields in order, every member checked, --class in the fixed args.</summary>
    [Test] procedure OneClassSpec;
    /// <summary>Several classes: --class A,B in ONE argument, no retype field, the name is required.</summary>
    [Test] procedure SeveralClassesSpec;
    /// <summary>Headless form: unchecking a member removes it from --members in the preview command line.</summary>
    [Test] procedure UncheckedMemberLeavesMembers;
    /// <summary>Headless form: the own-unit toggle is off by default (no flag); on with a name adds --own-unit Name.</summary>
    [Test] procedure OwnUnitToggleAddsFlag;
    /// <summary>Headless form: the reparent combo's value is passed as the engine flag itself, =norefcount included.</summary>
    [Test] procedure ReparentComboPassesTheFlag;
    /// <summary>Headless form: no active project -> Apply stays disabled after a good preview and the reason shows;
    /// positive control: the same preview with a project enables Apply and --project is in the line.</summary>
    [Test] procedure NoProjectDisablesApply;
    /// <summary>Headless form, several classes: an engine without the flag refuses; its text is shown, Apply stays off.</summary>
    [Test] procedure EngineRefusalTextIsShown;
    /// <summary>Headless form: an engine refusal INSIDE a refactor-preview/1 (own-unit-exists) shows code + reason.</summary>
    [Test] procedure PreviewRefusalIsShown;
    /// <summary>The outline parser keeps only classes (records, routines skipped) in file order; the class whose line range holds the caret is pre-checked; no caret class -> none checked; non-JSON -> empty.</summary>
    [Test] procedure OutlineClassesCaretClassChecked;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialog;

const
  EXE = 'C:\e x\drag-lint.exe';
  PLAN_JSON =
    'drag-lint: note: loaded defaults'#10 +
    '{"schema": "extract-interface/1", "applied": false, "class": "U.TFoo", "interface": "IFoo",' +
    ' "members": [{"name": "Open", "kind": "method", "uses": 3}, {"name": "Close", "kind": "method", "uses": 1},' +
    ' {"name": "Name", "kind": "property", "uses": 2}], "left_out": [{"name": "Secret", "left_kind": "not-public"}]}'#10;
  PLAN_REFUSED =
    '{"schema": "extract-interface/1", "class": "U.TFoo", "interface": "IFoo",' +
    ' "refusal": {"kind": "generic-class", "reason": "an interface would need the type parameters"}, "members": []}';
  PREVIEW_OK =
    '{"schema": "refactor-preview/1", "verb": "extract-interface", "target": "U.TFoo", "files": [' +
    '{"path": "C:\\w\\U.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 5, "old_lines": 1, "new_start": 5, "new_lines": 3, "text": " x\n+IFoo = interface\n+end;"}]}],' +
    ' "apply_cmd": "\"C:\\e\\drag-lint.exe\" extract-interface --class TFoo --apply"}';
  PREVIEW_REFUSED =
    '{"schema": "refactor-preview/1", "verb": "extract-interface", "target": "U.TFoo",' +
    ' "refused": {"code": "own-unit-exists", "reason": "FooIntf.pas already exists."}, "files": [], "apply_cmd": "x"}';
  UNKNOWN_FLAG = 'drag-lint: extract-interface: unknown flag --own-unit (not yet supported)';

procedure TDLV210F08ExtractInterfaceTest.Setup;
begin
  FCalls:= nil;
  FAnswers:= nil;
  FExitCodes:= nil;
end;

function TDLV210F08ExtractInterfaceTest.Base: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Extract Interface';
  Result.What:= 'Extract Interface';
  Result.ExePath:= EXE;
  Result.Verb:= 'extract-interface';
  Result.FixedArgs:= ['--db', 'C:\d b\p.sqlite'];
end;

function TDLV210F08ExtractInterfaceTest.Plan: TEiPlan;
begin
  Result:= ParseEiPlan(PLAN_JSON);
end;

{ Answers call N with FAnswers[N] / FExitCodes[N] (the last one repeats); records every line. }
function TDLV210F08ExtractInterfaceTest.Runner: TRefactorRunner;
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

procedure TDLV210F08ExtractInterfaceTest.DefaultNameDropsTheT;
begin
  Assert.AreEqual('IFoo', DefaultInterfaceName(['TFoo']));
  Assert.AreEqual('IFoo', DefaultInterfaceName(['Unit1.TFoo', 'TBar']));
  Assert.AreEqual('ITable', DefaultInterfaceName(['Table']), 'no T prefix: I is just prepended');
  Assert.AreEqual('', DefaultInterfaceName(nil));
end;

procedure TDLV210F08ExtractInterfaceTest.PlanParserReadsMembersAndRefusal;
begin
  var P: TEiPlan:= Plan;
  Assert.IsTrue(P.Valid, P.ParseError);
  Assert.IsFalse(P.Refused);
  Assert.AreEqual('IFoo', P.InterfaceName);
  Assert.AreEqual(3, Integer(Length(P.Members)), 'left_out is not a candidate');
  Assert.AreEqual('Open', P.Members[0].Name);
  Assert.AreEqual('property', P.Members[2].Kind);
  var R: TEiPlan:= ParseEiPlan(PLAN_REFUSED);
  Assert.IsTrue(R.Valid);
  Assert.IsTrue(R.Refused);
  Assert.AreEqual('generic-class', R.RefusalKind);
  Assert.AreEqual(0, Integer(Length(R.Members)));
  Assert.IsFalse(ParseEiPlan(UNKNOWN_FLAG).Valid, 'refusal text is not a plan');
  Assert.IsFalse(ParseEiPlan('{"schema": "other/1"}').Valid);
end;

procedure TDLV210F08ExtractInterfaceTest.PlanCmdLineNamesClasses;
begin
  Assert.AreEqual('"C:\e x\drag-lint.exe" extract-interface --db "C:\d b\p.sqlite" --class TFoo --plan --format json',
    EiPlanCmdLine(Base, ['TFoo']));
  Assert.AreEqual('"C:\e x\drag-lint.exe" extract-interface --db "C:\d b\p.sqlite" --class TA,TB --name IA --plan --format json',
    EiPlanCmdLine(Base, ['TA', 'TB']));
end;

procedure TDLV210F08ExtractInterfaceTest.OneClassSpec;
begin
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  Assert.AreEqual('extract-interface', S.Verb);
  Assert.AreEqual('--class|TFoo|--project|C:\p\X.dproj', string.Join('|', Copy(S.FixedArgs, 2, 4)));
  Assert.AreEqual(5, Integer(Length(S.Fields)));
  Assert.AreEqual('IFoo', S.Fields[EI_FIELD_NAME].Value);
  Assert.AreEqual('Open,Close,Name', S.Fields[EI_FIELD_MEMBERS].Value, 'every member starts checked');
  Assert.AreEqual(3, Integer(Length(S.Fields[EI_FIELD_MEMBERS].Items)));
  Assert.IsTrue(S.Fields[EI_FIELD_OWN_UNIT].Kind = rfkToggleEdit);
  Assert.AreEqual('FooIntf', S.Fields[EI_FIELD_OWN_UNIT].Items[0], 'suggested unit name');
  Assert.AreEqual('--retype-consumer', S.Fields[EI_FIELD_RETYPE].Flag);
  Assert.AreEqual('', S.ApplyBlockedReason);
end;

procedure TDLV210F08ExtractInterfaceTest.SeveralClassesSpec;
begin
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TA', 'TB'], 'C:\p\X.dproj', Plan);
  Assert.AreEqual('TA,TB', S.FixedArgs[3], '--class value is ONE argument');
  Assert.AreEqual(4, Integer(Length(S.Fields)), 'no retype-consumer for several classes');
  Assert.AreEqual('Interface name', MissingRequiredField(S.Fields, ['', 'Open', '', '']));
end;

procedure TDLV210F08ExtractInterfaceTest.UncheckedMemberLeavesMembers;
begin
  FAnswers:= [PREVIEW_OK];
  FExitCodes:= [0];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.Contains(FCalls[0], '--members Open,Close,Name', 'control: all checked');
    F.SetFieldValue(EI_FIELD_MEMBERS, 'Open,Name');
    F.BtnPreview.Click;
    Assert.Contains(FCalls[1], '--members Open,Name');
    Assert.DoesNotContain(FCalls[1], 'Close');
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.OwnUnitToggleAddsFlag;
begin
  FAnswers:= [PREVIEW_OK];
  FExitCodes:= [0];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    Assert.AreEqual('', F.FieldValues[EI_FIELD_OWN_UNIT], 'unchecked: no value');
    Assert.IsFalse(F.ToggleChecked(EI_FIELD_OWN_UNIT), 'a check box, unchecked by default');
    F.BtnPreview.Click;
    Assert.DoesNotContain(FCalls[0], '--own-unit');
    F.SetFieldValue(EI_FIELD_OWN_UNIT, 'Foo.Intf');
    Assert.AreEqual('Foo.Intf', F.FieldValues[EI_FIELD_OWN_UNIT]);
    Assert.IsTrue(F.ToggleChecked(EI_FIELD_OWN_UNIT));
    F.BtnPreview.Click;
    Assert.Contains(FCalls[1], '--own-unit Foo.Intf');
    F.SetFieldValue(EI_FIELD_OWN_UNIT, '');
    F.BtnPreview.Click;
    Assert.DoesNotContain(FCalls[2], '--own-unit', 'unchecking removes it again');
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.ReparentComboPassesTheFlag;
begin
  FAnswers:= [PREVIEW_OK];
  FExitCodes:= [0];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    F.SetFieldValue(EI_FIELD_REPARENT, EI_REPARENT_NOREFCOUNT);
    F.BtnPreview.Click;
    Assert.Contains(FCalls[0], ' --reparent-interfaced=norefcount ');
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.NoProjectDisablesApply;
begin
  { PLUGINFIX24 (AUTOPILOT24B NOPROJ F08-3): the engine refuses an extract-interface preview without --project
    ("Refused (no-project) ... --apply builds a project"), so the dialog says why the moment it opens and runs nothing. }
  FAnswers:= [PREVIEW_OK];
  FExitCodes:= [0];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], '', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    Assert.Contains(F.BannerText, EI_NO_PROJECT_REASON, 'no project: the reason is the banner before any Preview');
    Assert.DoesNotContain(F.BannerText, 'Fill in the fields');
    Assert.IsFalse(F.BtnPreview.Enabled, 'no project: Preview disabled');
    Assert.IsFalse(F.BtnApply.Enabled, 'no project: Apply disabled');
    F.BtnPreview.Click;
    Assert.AreEqual(0, Integer(Length(FCalls)), 'no project: a Preview click runs no engine');
    Assert.Contains(F.BannerText, EI_NO_PROJECT_REASON, 'the reason stays');
  finally
    F.Free;
  end;
  FCalls:= nil;
  S:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  F:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.Contains(FCalls[0], '--project C:\p\X.dproj');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: with a project Apply is enabled');
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.EngineRefusalTextIsShown;
begin
  FAnswers:= [UNKNOWN_FLAG];
  FExitCodes:= [2];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TA', 'TB'], 'C:\p\X.dproj', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    F.SetFieldValue(EI_FIELD_NAME, 'ICommon');
    F.BtnPreview.Click;
    Assert.Contains(FCalls[0], '--class TA,TB');
    Assert.Contains(F.BannerText, 'No preview');
    Assert.Contains(F.BannerText, 'exit code 2');
    Assert.Contains(F.HunkMemo.Lines.Text, 'unknown flag --own-unit (not yet supported)', 'the engine text itself');
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.PreviewRefusalIsShown;
begin
  FAnswers:= [PREVIEW_REFUSED];
  FExitCodes:= [1];
  var S: TRefactorDialogSpec:= BuildExtractInterfaceSpec(Base, ['TFoo'], 'C:\p\X.dproj', Plan);
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, S, Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual('Refused (own-unit-exists): FooIntf.pas already exists.', F.BannerText);
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F08ExtractInterfaceTest.OutlineClassesCaretClassChecked;
const
  OUTLINE = '[{"kind":"unit","name":"U","line":1,"end_line":90},' +
    '{"kind":"class","name":"TA","line":10,"end_line":20},' +
    '{"kind":"record","name":"RR","line":22,"end_line":25},' +
    '{"kind":"class","name":"TB","line":30,"end_line":40},' +
    '{"kind":"function","name":"F","line":50,"end_line":55}]';
begin
  var R: TArray<TEiClassRow>:= ParseOutlineClasses(OUTLINE, 35);
  Assert.AreEqual(2, Integer(Length(R)), 'classes only');
  Assert.AreEqual('TA', R[0].Name);
  Assert.IsFalse(R[0].Checked, 'caret is not in TA');
  Assert.AreEqual('TB', R[1].Name);
  Assert.IsTrue(R[1].Checked, 'caret line 35 is in TB');
  R:= ParseOutlineClasses(OUTLINE, 60);
  Assert.IsFalse(R[0].Checked or R[1].Checked, 'no caret class -> none checked');
  Assert.AreEqual(0, Integer(Length(ParseOutlineClasses('not json', 1))));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F08ExtractInterfaceTest);

end.
