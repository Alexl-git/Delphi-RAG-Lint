unit DLT.T5cs4.V161Ttota;

/// <summary>Twin of tests\plugin\run_v161_TTOTA.ps1 (TTOTA, 1.61): a write-dfm change set applied in process to a real TDataModule (FormApplyTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.FormApply.pas) plus the source anchors of the ToolsAPI-bound FormApplyOta.</summary>
/// <remarks>44 tests: the 41 checks of FormApplyTests.dpr (they replace M0 build and M1 pinned summary) and S1-S3. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v161_TTOTA.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V161TtotaTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4V161TtotaCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DLT.Paths,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.DfmReadSelection,
  DragLint.Plugin.FieldSelectModel,
  DragLint.Plugin.FormApply;

const
  CHECKS = 44;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- FormApplyTests.dpr declarations, verbatim ---- }
const
  PLAN_HEAD = '{"datasets":[],"changeSet":{"direction":"repo-to-dfm","count":9,"blocked":0,"changes":[';
  PLAN_TAIL = ']},"plan":"3f0c9a51b7e2d684","warnings":[],"applied":0,"log":[]}';
  { the shapes of DfmWritePlan: an update shows the raw value, an insert the DFM block summary }
  CH_LABEL = '{"id":1,"op":"update","target":"my form.dfm qryAID","prop":"DisplayLabel","old":"","new":"No; 1","checked":true,"blocked":""}';
  CH_INSERT = '{"id":2,"op":"insert","target":"my form.dfm qryANAME","prop":"","old":"",' +
    '"new":"TStringField; FieldName = ''NAME''; DisplayLabel = ''a;b''''c''#13''d''; Size = 30; Required = True; ' +
    'ProviderFlags = [pfInUpdate, pfInWhere]","checked":true,"blocked":""}';
  CH_DELETE = '{"id":3,"op":"delete","target":"my form.dfm qryAOLD","prop":"","old":"TStringField; FieldName = ''OLD''",' +
    '"new":"","checked":true,"blocked":""}';
  CH_UNCHECKED = '{"id":4,"op":"update","target":"my form.dfm qryAID","prop":"OnGetText","old":"","new":"h","checked":false,"blocked":""}';
  CH_BLOCKED = '{"id":5,"op":"update","target":"my form.dfm qryAID","prop":"OnSetText","old":"","new":"h","checked":true,"blocked":"used"}';
  CH_EVENT = '{"id":6,"op":"update","target":"my form.dfm qryAID","prop":"OnGetText","old":"","new":"qryAIDGetText","checked":true,"blocked":""}';
  CH_MULTI = '{"id":7,"op":"insert","target":"my form.dfm qryALONG","prop":"","old":"",' +
    '"new":"TStringField; DisplayLabel = ''aaa'' +; ''bbb''","checked":true,"blocked":""}';
  CH_ON_NEW = '{"id":8,"op":"update","target":"my form.dfm qryANAME","prop":"Size","old":"30","new":"40","checked":true,"blocked":""}';


function PlanOfChanges(const pChanges: string): TFsPlan;
var
  VError: string;
begin
  if not ParsePlan(PLAN_HEAD + pChanges + PLAN_TAIL, Result, VError) then
    raise Exception.Create('test plan does not parse: ' + VError);  // dl:ok raise-bare-exception@1fe9 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

function Steps(const pChanges: string; out pReason: string): TArray<TFaStep>;
begin
  if not PlanSteps(PlanOfChanges(pChanges), Result, pReason) then
    Result := nil;
end;

{ The form: qryA (persistent qryAID, qryAOLD, qryAPRICE), qryB (qryBID, qryBNAME), qryC open. }
function NewForm: TDataModule;
var
  VA, VB, VC: TFDMemTable;

  procedure AddField(pClass: TFieldClass; pSet: TDataSet; const pName, pFieldName: string);
  var
    VF: TField;
  begin
    VF := pClass.Create(Result);  // dl:ok maybe-object-leak@eb28 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts (on success the object lives until the child process ends, by design)
    VF.Name := pName;
    VF.FieldName := pFieldName;
    VF.DataSet := pSet;
  end;

begin
  Result := TDataModule.CreateNew(nil);
  VA := TFDMemTable.Create(Result);
  VA.Name := 'qryA';
  VB := TFDMemTable.Create(Result);
  VB.Name := 'qryB';
  VC := TFDMemTable.Create(Result);  // dl:ok maybe-object-leak@7a19 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts (on success the object lives until the child process ends, by design)
  VC.Name := 'qryC';
  AddField(TIntegerField, VA, 'qryAID', 'ID');
  AddField(TStringField, VA, 'qryAOLD', 'OLD');
  AddField(TFloatField, VA, 'qryAPRICE', 'PRICE');
  AddField(TIntegerField, VB, 'qryBID', 'ID');
  AddField(TStringField, VB, 'qryBNAME', 'NAME');
  VC.FieldDefs.Add('X', ftInteger);
  VC.CreateDataSet;
end;

procedure TestSplit;
var
  VClass, VReason: string;
  VProps: TArray<TFaProp>;
begin
  Check('T1 target after the last space', TargetComponent('my form.dfm qryAID') = 'qryAID', TargetComponent('my form.dfm qryAID'));
  Check('T2 a target without a component', TargetComponent('u.dfm') = '', TargetComponent('u.dfm'));
  Check('S1 summary splits outside quotes',
    SplitSummary('TStringField; FieldName = ''A;B''; Size = 20', VClass, VProps, VReason) and (VClass = 'TStringField') and  // dl:ok boolean-expression-complexity@5244 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    (Length(VProps) = 2) and (VProps[0].Name = 'FieldName') and (VProps[0].Value = '''A;B''') and (VProps[1].Value = '20'), VReason);
  Check('S2 a multi-line string is refused', not SplitSummary('TStringField; DisplayLabel = ''aaa'' +; ''bbb''', VClass, VProps, VReason) and
    (VReason <> ''));
  Check('S3 a list value is refused', not SplitSummary('TStringField; CustomConstraint = (', VClass, VProps, VReason) and (VReason <> ''));
  Check('S4 a class alone has no properties', SplitSummary('TFloatField', VClass, VProps, VReason) and (VClass = 'TFloatField') and
    (Length(VProps) = 0), VReason);
end;

procedure TestPlan;
var
  VSteps: TArray<TFaStep>;
  VReason: string;
begin
  VSteps := Steps(CH_LABEL + ',' + CH_INSERT + ',' + CH_DELETE + ',' + CH_UNCHECKED + ',' + CH_BLOCKED, VReason);
  Check('P1 checked unblocked changes become steps', Length(VSteps) = 3, VReason);  // dl:ok magic-literal@6baf -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  if Length(VSteps) = 3 then  // dl:ok magic-literal@e53f -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  begin
    Check('P2 update step', (VSteps[0].Kind = fskUpdate) and (VSteps[0].Component = 'qryAID') and (VSteps[0].Props[0].Name = 'DisplayLabel') and
      (VSteps[0].Props[0].Value = 'No; 1'));
    Check('P3 insert step', (VSteps[1].Kind = fskInsert) and (VSteps[1].FieldClass = 'TStringField') and (Length(VSteps[1].Props) = 5));  // dl:ok magic-literal@958b -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('P4 delete step', (VSteps[2].Kind = fskDelete) and (VSteps[2].Component = 'qryAOLD') and (VSteps[2].ChangeId = 3));  // dl:ok magic-literal@7133 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;
  VSteps := Steps(CH_LABEL + ',' + CH_EVENT, VReason);
  Check('P5 an event takes the disk path', (VSteps = nil) and (Pos('OnGetText', VReason) > 0) and (Pos('[6]', VReason) > 0), VReason);  // dl:ok pos-for-contains@a07f -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  VSteps := Steps(CH_MULTI, VReason);
  Check('P6 a multi-line insert takes the disk path', (VSteps = nil) and (Pos('[7]', VReason) > 0), VReason);  // dl:ok pos-for-contains@dd29 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  VSteps := Steps(CH_INSERT + ',' + CH_ON_NEW, VReason);
  Check('P7 an update of a component the plan inserts takes the disk path', (VSteps = nil) and (Pos('[8]', VReason) > 0), VReason);  // dl:ok pos-for-contains@ff6b -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  VSteps := Steps(CH_UNCHECKED, VReason);
  Check('P8 nothing checked = nothing to apply', (VSteps = nil) and (VReason <> ''), VReason);
end;

procedure TestApply;
var
  VForm: TDataModule;
  VSteps: TArray<TFaStep>;
  VReason, VMessage: string;
  VOutcome: TFaOutcome;
  VName: TStringField;
begin
  VForm := NewForm;
  try
    VSteps := Steps(CH_LABEL + ',' + CH_INSERT + ',' + CH_DELETE, VReason);
    Check('A0 steps', Length(VSteps) = 3, VReason);  // dl:ok magic-literal@5e0a -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('A1 check passes', CheckSteps(VForm, 'qryA', VSteps) = '', CheckSteps(VForm, 'qryA', VSteps));
    VOutcome := ApplySteps(VForm, 'qryA', VSteps, VMessage);
    Check('A2 applied', VOutcome = faoApplied, VMessage);
    Check('A3 update sets the raw text', TField(VForm.FindComponent('qryAID')).DisplayLabel = 'No; 1');
    VName := VForm.FindComponent('qryANAME') as TStringField;
    Check('A4 insert creates a field the form owns, in the dataset', (VName <> nil) and (VName.Owner = VForm) and
      (VName.DataSet = VForm.FindComponent('qryA')));
    if VName <> nil then
    begin
      Check('A5 string literal decoded', (VName.FieldName = 'NAME') and (VName.DisplayLabel = 'a;b''c'#13'd'), VName.DisplayLabel);
      Check('A6 integer, boolean and set literals', (VName.Size = 30) and VName.Required and (VName.ProviderFlags = [pfInUpdate, pfInWhere]));  // dl:ok magic-literal@407d -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    end;
    Check('A7 delete removes the field', (VForm.FindComponent('qryAOLD') = nil) and (TDataSet(VForm.FindComponent('qryA')).Fields.Count = 3));  // dl:ok magic-literal@051e -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    VForm.Free;
  end;
end;

procedure TestValues;
var
  VForm: TDataModule;
  VSteps: TArray<TFaStep>;
  VReason, VMessage: string;
  VLook: TField;
begin
  VForm := NewForm;
  try
    VSteps := Steps('{"id":1,"op":"update","target":"u.dfm qryAPRICE","prop":"MaxValue","old":"0","new":"100.5","checked":true,"blocked":""},' +
      '{"id":2,"op":"update","target":"u.dfm qryAID","prop":"Visible","old":"True","new":"False","checked":true,"blocked":""},' +
      '{"id":3,"op":"update","target":"u.dfm qryAID","prop":"Alignment","old":"","new":"taCenter","checked":true,"blocked":""},' +
      '{"id":4,"op":"update","target":"u.dfm qryAID","prop":"DisplayWidth","old":"","new":"12","checked":true,"blocked":""},' +
      '{"id":5,"op":"insert","target":"u.dfm qryABNAME","prop":"","old":"","new":"TStringField; FieldKind = fkLookup; ' +
      'FieldName = ''BNAME''; LookupDataSet = qryB; LookupKeyFields = ''ID''; LookupResultField = ''NAME''; KeyFields = ''ID''; ' +
      'Size = 40","checked":true,"blocked":""}', VReason);
    Check('V0 steps', Length(VSteps) = 5, VReason);  // dl:ok magic-literal@cf36 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('V1 applied', ApplySteps(VForm, 'qryA', VSteps, VMessage) = faoApplied, VMessage);
    Check('V2 float', TFloatField(VForm.FindComponent('qryAPRICE')).MaxValue = 100.5);  // dl:ok float-equality-comparison@9258, magic-literal@9258 -- REVIEWED 2026-12-07 DTEST5C: exact value written and read back unchanged; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('V3 boolean, enum, integer', (not TField(VForm.FindComponent('qryAID')).Visible) and
      (TField(VForm.FindComponent('qryAID')).Alignment = taCenter) and (TField(VForm.FindComponent('qryAID')).DisplayWidth = 12));  // dl:ok magic-literal@e144 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    VLook := TField(VForm.FindComponent('qryABNAME'));
    Check('V4 component reference resolved by name', (VLook <> nil) and (VLook.FieldKind = fkLookup) and
      (VLook.LookupDataSet = VForm.FindComponent('qryB')) and (VLook.LookupResultField = 'NAME'));
  finally
    VForm.Free;
  end;
end;

procedure TestRefusals;
var
  VForm: TDataModule;
  VReason, VMessage: string;

  function Refused(const pChanges, pDataset, pWant: string): Boolean;
  var
    VSteps: TArray<TFaStep>;
  begin
    VSteps := Steps(pChanges, VReason);
    VMessage := '';
    Result := (Length(VSteps) > 0) and (ApplySteps(VForm, pDataset, VSteps, VMessage) = faoFallback) and (Pos(pWant, VMessage) > 0);  // dl:ok pos-for-contains@7dde -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;

begin
  VForm := NewForm;
  try
    Check('R1 an open dataset', Refused(CH_INSERT, 'qryC', '[2]'), VMessage);
    Check('R2 an unknown property; the update before it is not done',
      Refused(CH_LABEL + ',{"id":2,"op":"update","target":"u.dfm qryAID","prop":"NoSuchProp","old":"","new":"1","checked":true,"blocked":""}',
      'qryA', '[2]') and (TField(VForm.FindComponent('qryAID')).DisplayLabel = 'ID'), VMessage);
    Check('R3 a class that is not registered', Refused('{"id":1,"op":"insert","target":"u.dfm qryAX","prop":"","old":"",' +
      '"new":"TNoSuchField; FieldName = ''X''","checked":true,"blocked":""}', 'qryA', 'TNoSuchField'), VMessage);
    Check('R4 a name already taken', Refused('{"id":1,"op":"insert","target":"u.dfm qryAOLD","prop":"","old":"",' +
      '"new":"TStringField; FieldName = ''X''","checked":true,"blocked":""}', 'qryA', 'qryAOLD'), VMessage);
    Check('R5 a value that does not convert', Refused('{"id":1,"op":"update","target":"u.dfm qryAID","prop":"DisplayWidth","old":"",' +
      '"new":"wide","checked":true,"blocked":""}', 'qryA', '[1]'), VMessage);
    Check('R6 a reference to a missing component', Refused('{"id":1,"op":"update","target":"u.dfm qryAOLD","prop":"LookupDataSet","old":"",' +
      '"new":"qryZ","checked":true,"blocked":""}', 'qryA', 'qryZ'), VMessage);
    Check('R7 a missing component', Refused('{"id":1,"op":"delete","target":"u.dfm qryAZZ","prop":"","old":"","new":"",' +
      '"checked":true,"blocked":""}', 'qryA', 'qryAZZ'), VMessage);
    Check('R8 a missing dataset', Refused(CH_INSERT, 'qryQ', 'qryQ'), VMessage);
    Check('R9 a registered class that is no TField', Refused('{"id":1,"op":"insert","target":"u.dfm qryAX","prop":"","old":"",' +
      '"new":"TDataModule","checked":true,"blocked":""}', 'qryA', 'no TField'), VMessage);
    Check('R10 a dotted path through a property that is not there', Refused('{"id":1,"op":"update","target":"u.dfm qryAID",' +
      '"prop":"NoSuch.DisplayLabel","old":"","new":"x","checked":true,"blocked":""}', 'qryA', 'NoSuch.DisplayLabel'), VMessage);
  finally
    VForm.Free;
  end;
end;

procedure TestRollback;
var
  VForm: TDataModule;
  VSteps: TArray<TFaStep>;
  VReason, VMessage: string;
  VOutcome: TFaOutcome;
begin
  VForm := NewForm;
  try
    { the rename passes the check (a string) and raises in the setter: the name is taken }
    VSteps := Steps(CH_LABEL + ',' + CH_INSERT + ',' + CH_DELETE +
      ',{"id":9,"op":"update","target":"u.dfm qryAPRICE","prop":"Name","old":"qryAPRICE","new":"qryAID","checked":true,"blocked":""}', VReason);
    VOutcome := ApplySteps(VForm, 'qryA', VSteps, VMessage);
    Check('B1 failed, named', (VOutcome = faoFailed) and (Pos('[9]', VMessage) > 0), VMessage);  // dl:ok pos-for-contains@30a6 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('B2 the update is undone', TField(VForm.FindComponent('qryAID')).DisplayLabel = 'ID', TField(VForm.FindComponent('qryAID')).DisplayLabel);
    Check('B3 the insert is undone', (VForm.FindComponent('qryANAME') = nil) and (TDataSet(VForm.FindComponent('qryA')).Fields.Count = 3));  // dl:ok magic-literal@6877 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('B4 the delete never ran', VForm.FindComponent('qryAOLD') <> nil);
  finally
    VForm.Free;
  end;
end;


/// <summary>FormApplyTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
begin
  RegisterClasses([TStringField, TIntegerField, TFloatField, TDataModule]);
  try
      TestSplit;
      TestPlan;
      TestApply;
      TestValues;
      TestRefusals;
      TestRollback;
  except
    on E: Exception do
      S3Check('unhandled ' + E.ClassName + ': ' + E.Message, False);
  end;
end;

/// <summary>The runner's S section: source anchors of the ToolsAPI-bound FormApplyOta.</summary>
procedure RunAnchors;
begin
  var Ota: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.FormApplyOta.pas'));
  var Core: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.FormApply.pas'));
  Check('S1 the designer comes from INTAFormEditor.FormDesigner',
    TRegEx.IsMatch(Ota, 'INTAFormEditor', [roIgnoreCase]) and TRegEx.IsMatch(Ota, '\.FormDesigner', [roIgnoreCase]));
  Check('S2 IDesigner.Modified marks the module', TRegEx.IsMatch(Ota, 'VDesigner\.Modified;', [roIgnoreCase]));
  Check('S3 no Data.DB in either unit (the package does not require dbrtl)',
    not TRegEx.IsMatch(Ota + Core, '(?m)^\s*Data\.DB\b', [roIgnoreCase]));
end;

procedure TDLT5cs4V161TtotaTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunAnchors;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V161TtotaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V161TtotaTest.T5cs4V161TtotaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V161TtotaCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V161TtotaTest);

end.
