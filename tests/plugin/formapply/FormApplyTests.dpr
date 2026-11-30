program FormApplyTests;

{ Console test runner (no DUnitX) of DragLint.Plugin.FormApply (drag-lint 1.61, lane TTOTA): the in-process apply of a
  write-dfm change set, on a real TDataModule with FireDAC memtables standing in for the designer's root. One PASS/FAIL
  line per case, a summary line, exit code 1 on any failure. The IDE binding (FormApplyOta) needs ToolsAPI: owner live
  check. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Kinds in '..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DragLint.Plugin.FieldSelectModel in '..\..\..\src\delphi-plugin\DragLint.Plugin.FieldSelectModel.pas',
  DragLint.Plugin.FormApply in '..\..\..\src\delphi-plugin\DragLint.Plugin.FormApply.pas';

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

var
  GPass, GFail: Integer;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pOk then 'PASS ' else 'FAIL ', pName, if pOk or (pDetail = '') then '' else ' -- ' + pDetail);
end;

function PlanOfChanges(const pChanges: string): TFsPlan;
var
  VError: string;
begin
  if not ParsePlan(PLAN_HEAD + pChanges + PLAN_TAIL, Result, VError) then
    raise Exception.Create('test plan does not parse: ' + VError);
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
    VF := pClass.Create(Result);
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
  VC := TFDMemTable.Create(Result);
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
    SplitSummary('TStringField; FieldName = ''A;B''; Size = 20', VClass, VProps, VReason) and (VClass = 'TStringField') and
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
  Check('P1 checked unblocked changes become steps', Length(VSteps) = 3, VReason);
  if Length(VSteps) = 3 then
  begin
    Check('P2 update step', (VSteps[0].Kind = fskUpdate) and (VSteps[0].Component = 'qryAID') and (VSteps[0].Props[0].Name = 'DisplayLabel') and
      (VSteps[0].Props[0].Value = 'No; 1'));
    Check('P3 insert step', (VSteps[1].Kind = fskInsert) and (VSteps[1].FieldClass = 'TStringField') and (Length(VSteps[1].Props) = 5));
    Check('P4 delete step', (VSteps[2].Kind = fskDelete) and (VSteps[2].Component = 'qryAOLD') and (VSteps[2].ChangeId = 3));
  end;
  VSteps := Steps(CH_LABEL + ',' + CH_EVENT, VReason);
  Check('P5 an event takes the disk path', (VSteps = nil) and (Pos('OnGetText', VReason) > 0) and (Pos('[6]', VReason) > 0), VReason);
  VSteps := Steps(CH_MULTI, VReason);
  Check('P6 a multi-line insert takes the disk path', (VSteps = nil) and (Pos('[7]', VReason) > 0), VReason);
  VSteps := Steps(CH_INSERT + ',' + CH_ON_NEW, VReason);
  Check('P7 an update of a component the plan inserts takes the disk path', (VSteps = nil) and (Pos('[8]', VReason) > 0), VReason);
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
    Check('A0 steps', Length(VSteps) = 3, VReason);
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
      Check('A6 integer, boolean and set literals', (VName.Size = 30) and VName.Required and (VName.ProviderFlags = [pfInUpdate, pfInWhere]));
    end;
    Check('A7 delete removes the field', (VForm.FindComponent('qryAOLD') = nil) and (TDataSet(VForm.FindComponent('qryA')).Fields.Count = 3));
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
    Check('V0 steps', Length(VSteps) = 5, VReason);
    Check('V1 applied', ApplySteps(VForm, 'qryA', VSteps, VMessage) = faoApplied, VMessage);
    Check('V2 float', TFloatField(VForm.FindComponent('qryAPRICE')).MaxValue = 100.5);
    Check('V3 boolean, enum, integer', (not TField(VForm.FindComponent('qryAID')).Visible) and
      (TField(VForm.FindComponent('qryAID')).Alignment = taCenter) and (TField(VForm.FindComponent('qryAID')).DisplayWidth = 12));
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
    Result := (Length(VSteps) > 0) and (ApplySteps(VForm, pDataset, VSteps, VMessage) = faoFallback) and (Pos(pWant, VMessage) > 0);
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
    Check('B1 failed, named', (VOutcome = faoFailed) and (Pos('[9]', VMessage) > 0), VMessage);
    Check('B2 the update is undone', TField(VForm.FindComponent('qryAID')).DisplayLabel = 'ID', TField(VForm.FindComponent('qryAID')).DisplayLabel);
    Check('B3 the insert is undone', (VForm.FindComponent('qryANAME') = nil) and (TDataSet(VForm.FindComponent('qryA')).Fields.Count = 3));
    Check('B4 the delete never ran', VForm.FindComponent('qryAOLD') <> nil);
  finally
    VForm.Free;
  end;
end;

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
    begin
      Inc(GFail);
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln(Format('Summary: pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
