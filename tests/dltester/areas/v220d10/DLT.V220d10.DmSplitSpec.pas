unit DLT.V220d10.DmSplitSpec;

{ 2.2 D10: the pure part of the Split Data Module IDE command -- plan JSON to picker rows, refusal banner, arguments. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v220d10')]
  TDLV220D10DmSplitSpecTest = class
  public
    [Test] procedure PlanJsonFillsThePickerRows;
    [Test] procedure RefusedPlanGivesTheFirstRefusalAsBanner;
    [Test] procedure NonPlanTextIsNotRead;
    [Test] procedure PartNumberComesFromTheRowPrefix;
    [Test] procedure FieldsAreModuleThresholdPartAndRequired;
    [Test] procedure ComposeBuildsThePreviewArguments;
    [Test] procedure ComposeRefusesEmptyPartAndEmptyProject;
    [Test] procedure PreviewLineIsTheSplitPartPreviewJsonCall;
    [Test] procedure FormPicksAPartAndPreviewsIt;
    [Test] procedure FormShowsARefusedPreviewAsBanner;
    [Test] procedure ChangingTheModuleRerunsThePlanAndRefillsThePicker;
    [Test] procedure ChangingTheModuleToOneWithoutAPlanEmptiesThePickerAndShowsTheRefusal;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.DmSplitSpec;

const
  PLAN_OK = '{"module":"DmFat","ok":true,"plan_hash":"abcd","parts":[{"index":1,"name":"DmFatA","components":["a","b"]},' +
    '{"index":2,"name":"DmFatB","components":["c"]}],"refusals":[]}';
  PLAN_REFUSED = '{"module":"DmFat","ok":false,"parts":[{"index":1,"name":"DmFatA","components":["a"]}],' +
    '"refusals":[{"code":"single-part","subject":"DmFat","line":0,"detail":"fewer than two parts"},' +
    '{"code":"shared-handler","subject":"H","line":0,"detail":"x"}]}';

procedure TDLV220D10DmSplitSpecTest.PlanJsonFillsThePickerRows;
begin
  var I:= ReadSplitPlan(PLAN_OK);
  Assert.IsTrue(I.Read and I.Ok);
  Assert.AreEqual<Integer>(2, Length(I.Parts));
  Assert.AreEqual('1: DmFatA (2 components)', I.Parts[0]);
  Assert.AreEqual('2: DmFatB (1 components)', I.Parts[1]);
  Assert.AreEqual('', I.Refusal);
end;

procedure TDLV220D10DmSplitSpecTest.RefusedPlanGivesTheFirstRefusalAsBanner;
begin
  var I:= ReadSplitPlan(PLAN_REFUSED);
  Assert.IsTrue(I.Read);
  Assert.IsFalse(I.Ok);
  Assert.AreEqual('single-part: fewer than two parts', I.Refusal);
  Assert.AreEqual<Integer>(1, Length(I.Parts));
end;

procedure TDLV220D10DmSplitSpecTest.NonPlanTextIsNotRead;
begin
  Assert.IsFalse(ReadSplitPlan('').Read);
  Assert.IsFalse(ReadSplitPlan('datamodule split: no form').Read);
  Assert.IsFalse(ReadSplitPlan('{"x":1}').Read);
end;

procedure TDLV220D10DmSplitSpecTest.PartNumberComesFromTheRowPrefix;
begin
  Assert.AreEqual<Integer>(2, PartNumberOfRow('2: DmFatB (1 components)'));
  Assert.AreEqual<Integer>(12, PartNumberOfRow('12'));
  Assert.AreEqual<Integer>(0, PartNumberOfRow(''));
  Assert.AreEqual<Integer>(0, PartNumberOfRow('DmFatB'));
end;

procedure TDLV220D10DmSplitSpecTest.FieldsAreModuleThresholdPartAndRequired;
begin
  var F:= DmSplitFields('DmFat', '0.5', ['1: A (1 components)']);
  Assert.AreEqual<Integer>(3, Length(F));
  Assert.AreEqual('', F[0].Flag, 'module is positional');
  Assert.AreEqual('DmFat', F[0].Value);
  Assert.AreEqual('--threshold', F[1].Flag);
  Assert.AreEqual('--part', F[2].Flag);
  Assert.IsTrue(F[2].Kind = rfkCombo);
  Assert.AreEqual<Integer>(1, Length(F[2].Items));
  Assert.IsTrue(F[0].Required and F[2].Required);
  Assert.IsFalse(F[1].Required);
end;

procedure TDLV220D10DmSplitSpecTest.ComposeBuildsThePreviewArguments;
var
  Args: TArray<string>;
begin
  var C:= DmSplitCompose('C:\p\App.dproj', 'C:\p\App.sqlite');  // dl:ok hardcoded-absolute-path@651f -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual('', C(['DmFat', '0.4', '2: DmFatB (1 components)'], Args));
  Assert.AreEqual('DmFat --part 2 --project C:\p\App.dproj --db C:\p\App.sqlite --threshold 0.4', string.Join(' ', Args));
  Assert.AreEqual('', C(['DmFat', '', '1: A (1 components)'], Args));
  Assert.AreEqual('DmFat --part 1 --project C:\p\App.dproj --db C:\p\App.sqlite', string.Join(' ', Args), 'empty threshold: none');
end;

procedure TDLV220D10DmSplitSpecTest.ComposeRefusesEmptyPartAndEmptyProject;
var
  Args: TArray<string>;
begin
  var C:= DmSplitCompose('C:\p\App.dproj', 'db');  // dl:ok hardcoded-absolute-path@4050 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreNotEqual('', C(['DmFat', '0.5', ''], Args), 'no part');
  Assert.AreEqual<Integer>(0, Length(Args));
  Assert.AreNotEqual('', C(['', '0.5', '1: A (1 components)'], Args), 'no module');
  Assert.AreNotEqual('', DmSplitCompose('', 'db')(['DmFat', '0.5', '1: A (1 components)'], Args), 'no project');
  Assert.AreEqual<Integer>(0, Length(Args));
end;

procedure TDLV220D10DmSplitSpecTest.PreviewLineIsTheSplitPartPreviewJsonCall;
begin
  var Spec: TRefactorDialogSpec:= Default(TRefactorDialogSpec);
  Spec.ExePath:= 'C:\x\drag-lint.exe';  // dl:ok hardcoded-absolute-path@0032 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Spec.Verb:= DM_SPLIT_VERB;
  Spec.FixedArgs:= ['split'];
  Spec.Compose:= DmSplitCompose('C:\p\App.dproj', 'C:\p\App.sqlite');  // dl:ok hardcoded-absolute-path@c9e0 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  var Line:= BuildPreviewCmdLine(Spec, ['DmFat', '0.5', '2: B (1 components)']);
  Assert.IsTrue(Line.Contains(' datamodule split DmFat --part 2 '), Line);
  Assert.IsTrue(Line.EndsWith('--preview-json'), Line);
end;

{ A plain-host dialog (no IDE): the runner answers the preview line with a canned document and records the line. }
function SplitSpec: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Split Data Module';
  Result.What:= DM_SPLIT_WHAT;
  Result.ExePath:= 'C:\e\drag-lint.exe';  // dl:ok hardcoded-absolute-path@978b -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Result.Verb:= DM_SPLIT_VERB;
  Result.FixedArgs:= ['split'];
  Result.Fields:= DmSplitFields('DmFat', '0.5', ReadSplitPlan(PLAN_OK).Parts);
  Result.Compose:= DmSplitCompose('C:\p\App.dproj', 'C:\p\App.sqlite');  // dl:ok hardcoded-absolute-path@e2c4 -- REVIEWED 2026-12-21 LZ22-7: fixture value
end;

procedure TDLV220D10DmSplitSpecTest.FormPicksAPartAndPreviewsIt;
const
  DOC = '{"schema": "refactor-preview/1", "verb": "datamodule", "target": "DmFat", "files": [{"path": "C:\\p\\DmFatPart2.pas", ' +
    '"created": true, "encoding": "ansi", "line_break": "crlf", "hunks": [{"old_start": 0, "old_lines": 0, "new_start": 1, ' +
    '"new_lines": 1, "text": "+unit DmFatPart2;"}]}], "apply_cmd": "x --apply"}';
begin
  var Calls: TArray<string>:= nil;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, SplitSpec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      Calls:= Calls + [pCmdLine];
      pDone(0, DOC);
    end, nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual<Integer>(0, Length(Calls), 'no part picked: nothing runs');
    F.SetFieldValue(2, '2: DmFatB (1 components)');
    F.BtnPreview.Click;
    Assert.AreEqual<Integer>(1, Length(Calls));
    Assert.AreEqual('"C:\e\drag-lint.exe" datamodule split DmFat --part 2 --project C:\p\App.dproj --db C:\p\App.sqlite ' +
      '--threshold 0.5 --preview-json', Calls[0]);
    Assert.AreEqual(1, F.FileList.Items.Count);
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a valid preview enables Apply');
  finally
    F.Free;
  end;
end;

procedure TDLV220D10DmSplitSpecTest.FormShowsARefusedPreviewAsBanner;
const
  DOC = '{"schema": "refactor-preview/1", "verb": "datamodule", "target": "DmFat", ' +
    '"refused": {"code": "shared-handler", "reason": "one handler serves two parts."}, "files": [], "apply_cmd": "x --apply"}';
begin
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, SplitSpec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      pDone(2, DOC);
    end, nil);
  try
    F.SetFieldValue(2, '1: DmFatA (2 components)');
    F.BtnPreview.Click;
    Assert.AreEqual('Refused (shared-handler): one handler serves two parts.', F.BannerText);
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;
const
  PLAN_OTHER = '{"module":"DmOther","ok":true,"parts":[{"index":1,"name":"OtherX","components":["x","y","z"]},' +
    '{"index":2,"name":"OtherY","components":["w"]},{"index":3,"name":"OtherZ","components":["v"]}],"refusals":[]}';

{ The plan stub: records the modules asked for and answers by name. }
function PlanStub(var pAsked: TArray<string>): TDmSplitPlanRunner;
begin
  var Asked: ^TArray<string>:= @pAsked;
  Result:=
    procedure(const pModule: string; const pDone: TProc<TDmSplitPlanInfo>)
    begin
      Asked^:= Asked^ + [pModule];
      if pModule = 'DmOther' then pDone(ReadSplitPlan(PLAN_OTHER))
      else if pModule = 'DmFat' then pDone(ReadSplitPlan(PLAN_OK))
      else pDone(ReadSplitPlan(''));
    end;
end;

function IdleRunner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      pDone(0, '');
    end;
end;

procedure TDLV220D10DmSplitSpecTest.ChangingTheModuleRerunsThePlanAndRefillsThePicker;
var
  Asked: TArray<string>;
begin
  var Spec: TRefactorDialogSpec:= SplitSpec;
  Spec.OnRefresh:= DmSplitRefresh(PlanStub(Asked));
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, IdleRunner(), nil);
  try
    F.SetFieldValue(2, '2: DmFatB (1 components)');
    Assert.AreEqual<Integer>(0, Length(Asked), 'the picker alone does not re-run the plan');
    F.SetFieldValue(0, 'DmOther');
    Assert.AreEqual<Integer>(1, Length(Asked), 'a changed module runs the plan again');
    Assert.AreEqual('DmOther', Asked[0]);
    Assert.AreEqual<Integer>(3, Length(F.FieldItems(2)), 'the rows are the new plan''s');
    Assert.AreEqual('1: OtherX (3 components)', F.FieldItems(2)[0]);
    Assert.AreEqual('', F.FieldValues[2], 'the old pick is cleared');
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV220D10DmSplitSpecTest.ChangingTheModuleToOneWithoutAPlanEmptiesThePickerAndShowsTheRefusal;
var
  Asked: TArray<string>;
begin
  var Spec: TRefactorDialogSpec:= SplitSpec;
  Spec.OnRefresh:= DmSplitRefresh(PlanStub(Asked));
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, IdleRunner(), nil);
  try
    F.SetFieldValue(0, 'Nope');
    Assert.AreEqual<Integer>(0, Length(F.FieldItems(2)));
    Assert.AreEqual('No plan for "Nope" in the project index.', F.BannerText);
  finally
    F.Free;
  end;
end;

initialization  TDUnitX.RegisterTestFixture(TDLV220D10DmSplitSpecTest);

end.
