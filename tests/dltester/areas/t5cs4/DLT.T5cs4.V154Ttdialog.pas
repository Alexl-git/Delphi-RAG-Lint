unit DLT.T5cs4.V154Ttdialog;

/// <summary>Twin of tests\plugin\run_v154_TTDIALOG.ps1 (TT-DIALOG, 1.54): the field dialogs of the IDE plugin -- the VCL-free model (FieldSelectTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.FieldSelectModel.pas), the model on what the lane engine prints for tests\fixtures\fieldrepo\dialog (read-dfm / write-dfm), the registry entry and wiki page, and the source anchors of Cmd.FieldRepo.</summary>
/// <remarks>144 tests: the 117 FieldSelectTests.dpr unit cases (they replace M0 build and M1 pinned summary), E1a-E6 (12; the model modes --rows / --names / --plan are called as functions), R1-R2, S1 x3, S2-S8 (11). F0-F1 build FieldSelectForms.dpr with dcc64 and run it as a child (real VCL windows off screen at 100 / 200 %, 74 checks pinned like the runner). E5-E6 always run (the runner SKIPs them on an engine without repo write-dfm unless -RequireWrite). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_v154_TTDIALOG.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4V154TtdialogTest = class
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
    procedure T5cs4V154TtdialogCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T5cs4.Common,
  DRagLint.FieldRepo.Kinds,
  DRagLint.FieldRepo.DfmReadSelection,
  DragLint.Plugin.FieldSelectModel;

const
  CHECKS = 144;
  FORMS_PASS_LINE = 'Summary: pass=74 fail=0';  { the runner's pin of FieldSelectForms.exe's last line }
  DCC64 = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\dcc64.exe';  // dl:ok hardcoded-absolute-path@2bb0 -- REVIEWED 2026-12-23 PS25-10: the installed Delphi compiler, as DLT.CR.BindNearestDcc and the runner's rsvars call; the F0/F1 checks fail (not skip) without it
  FORMS_TIMEOUT_MS = 300000;
  TAIL_CHARS = 300;  { how much of the compiler output a failed build reports }
  BODY_INDEX = 4;        { the runner's @(...tableFields)[4].body }
  MIN_DIALOG_SITES = 3;  { read confirm, select fields, pick dataset }
  GUARDED_STEPS = 6;     { the runner's pinned count of Form.Guarded( steps }

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- FieldSelectTests.dpr declarations, verbatim ---- }
const
  READ_JSON = '{"datasets":[{"dfm":"u.dfm","dataset":"qryA","class":"TFDQuery","table":"ORDERS","unresolved":"",' +
    '"fields":{},"noColumn":[],"persistent":[' +
    '{"field":"ID","component":"qryAID","class":"TIntegerField","kind":"data","table":"ORDERS","column":"ID"},' +
    '{"field":"Amount","component":"qryAAmount","class":"TFloatField","kind":"data","table":"ORDERS","column":"QTY"},' +
    '{"field":"CNT","component":"qryACNT","class":"TIntegerField","kind":"data","table":"","column":""},' +
    '{"field":"TNAME","component":"qryATNAME","class":"TStringField","kind":"data","table":"TOOLS","column":"NAME"},' +
    '{"field":"LEGACY","component":"qryALEGACY","class":"TStringField","kind":"data","table":"ORDERS","column":"LEGACY"}],' +
    '"tableFields":[' +
    '{"field":"ID","kind":"data","sourceKey":"","body":""},' +
    '{"field":"QTY","kind":"data","sourceKey":"","body":""},' +
    '{"field":"PRICE","kind":"data","sourceKey":"","body":""},' +
    '{"field":"TOTAL","kind":"calc","sourceKey":"","body":"{{TOTAL}}.Value := {{QTY}}.Value * {{PRICE}}.Value;"},' +
    '{"field":"VAT","kind":"internal-calc","sourceKey":"","body":"{{VAT}}.Value := {{TOTAL}}.Value / 5;"},' +
    '{"field":"TOOLID","kind":"data","sourceKey":"","body":""},' +
    '{"field":"TOOL","kind":"lookup","sourceKey":"TOOLID","body":""},' +
    '{"field":"BAR","kind":"graphical","sourceKey":"","body":""},' +
    '{"field":"BAD","kind":"calc","sourceKey":"","body":"{{BAD}}.Value := {{NOPE}}.Value;"}]}],' +
    '"totals":{},"changeSet":{"direction":"dfm-to-repo","count":0,"blocked":0,"changes":[]},"warnings":[],"applied":0}';
  PLAN_JSON = '{"datasets":[],"changeSet":{"direction":"repo-to-dfm","count":4,"blocked":1,"changes":[' +
    '{"id":1,"op":"update","target":"u.dfm qryAID","prop":"DisplayLabel","old":"","new":"No","checked":true,"blocked":""},' +
    '{"id":2,"op":"insert","target":"u.dfm qryAPRICE","prop":"","old":"","new":"TFloatField","checked":true,"blocked":""},' +
    '{"id":3,"op":"delete","target":"u.dfm qryALEGACY","prop":"","old":"TStringField","new":"","checked":false,"blocked":""},' +
    '{"id":4,"op":"delete","target":"u.dfm qryAAmount","prop":"","old":"TFloatField","new":"","checked":false,"blocked":"used"}]},' +
    '"plan":"3f0c9a51b7e2d684","warnings":["w \u00e4"],"applied":0,"log":[]}';
  MAX_LOG = 3;

procedure CheckText(const pName, pGot, pWant: string);
begin
  Check(pName, pGot = pWant, 'got <' + pGot.Replace(#13#10, '|') + '> want <' + pWant.Replace(#13#10, '|') + '>');
end;

function FirstDataset(const pOutput: string): TFsDataset;
var
  VAll: TArray<TFsDataset>;
  VError: string;
begin
  Result := Default(TFsDataset);
  if ParseDatasets(pOutput, VAll, VError) and (Length(VAll) > 0) then
    Result := VAll[0];
end;

function RowOf(pSel: TFieldSelection; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to pSel.Count - 1 do
    if SameText(pSel[VI].Name, pName) then
      Exit(VI);
end;

{ NAME+ checked, NAME- not checked, ! locked }
function RowsText(pSel: TFieldSelection): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 0 to pSel.Count - 1 do
    Result := Result + (if VI = 0 then '' else ' ') + pSel[VI].Name + (if pSel[VI].Checked then '+' else '-') +
      (if pSel[VI].Locked = '' then '' else '!');
end;

function Click(pSel: TFieldSelection; const pName: string; pValue: Boolean; out pMessage: string): Boolean;
begin
  pMessage := '';
  Result := (RowOf(pSel, pName) >= 0) and pSel.SetChecked(RowOf(pSel, pName), pValue, pMessage);
end;

procedure TestParse;
var
  VAll: TArray<TFsDataset>;
  VError: string;
begin
  Check('P1 noise around the object', ParseDatasets('note: x'#13#10 + READ_JSON + #13#10'warning: y', VAll, VError) and
    (Length(VAll) = 1) and (VError = ''), VError);
  if Length(VAll) <> 1 then
    Exit;
  CheckText('P2 caption', VAll[0].Caption, 'qryA (TFDQuery)');
  CheckText('P3 table', VAll[0].TableName, 'ORDERS');
  Check('P4 persistent fields', (Length(VAll[0].Persistent) = 5) and (VAll[0].Persistent[1].Component = 'qryAAmount') and  // dl:ok magic-literal@7c9c -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    (VAll[0].Persistent[1].Column = 'QTY') and (VAll[0].Persistent[3].TableName = 'TOOLS'));
  Check('P5 table fields and kinds', (Length(VAll[0].TableFields) = 9) and (VAll[0].TableFields[4].Kind = frkInternalCalc) and  // dl:ok magic-literal@0f26 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    (VAll[0].TableFields[7].Kind = frkGraphical) and (VAll[0].TableFields[6].SourceKey = 'TOOLID'));
  Check('P6 no object: an error that shows the output', not ParseDatasets('repo read-dfm: no dataset X in the DFM', VAll, VError) and
    ContainsText(VError, 'no dataset X') and (Length(VAll) = 0), VError);
  Check('P7 an object of something else', not ParseDatasets('{"a":1}', VAll, VError) and (VError <> ''), VError);
  Check('P8 a broken object', not ParseDatasets('{"datasets":[', VAll, VError) and (VError <> ''), VError);
  Check('P9 an object without datasets is no error', ParseDatasets('{"datasets":[]}', VAll, VError) and (Length(VAll) = 0), VError);
end;

procedure TestSelection;
var
  VSel: TFieldSelection;
  VMsg: string;
begin
  VSel := TFieldSelection.Create(FirstDataset(READ_JSON));
  try
    CheckText('S1 pre-checked = the persistent fields; aliases, graphical, foreign and unknown fields',
      RowsText(VSel), 'ID+ QTY+ PRICE- TOTAL- VAT- TOOLID- TOOL- BAR-! BAD- CNT+! TNAME+! LEGACY+!');
    if VSel.Count = 0 then
      Exit;
    CheckText('S2 the component of an aliased field', VSel[RowOf(VSel, 'QTY')].Component, 'qryAAmount');
    CheckText('S3 unchanged selection', VSel.Names, 'ID,QTY');
    CheckText('S4 nothing missing', VSel.MissingNote, '');
    Check('S5 check adds what it needs, transitively', Click(VSel, 'VAT', True, VMsg) and
      (RowsText(VSel) = 'ID+ QTY+ PRICE+ TOTAL+ VAT+ TOOLID- TOOL- BAR-! BAD- CNT+! TNAME+! LEGACY+!'), RowsText(VSel));
    CheckText('S6 and says so', VMsg, 'VAT needs PRICE, TOTAL: added');
    CheckText('S7 names', VSel.Names, 'ID,QTY,PRICE,TOTAL,VAT');
    Check('S8 a needed field stays', not Click(VSel, 'QTY', False, VMsg) and VSel[RowOf(VSel, 'QTY')].Checked);
    CheckText('S9 and says who needs it', VMsg, 'QTY stays: TOTAL needs it');
    Check('S10 uncheck removes nothing else', Click(VSel, 'VAT', False, VMsg) and (VMsg = '') and VSel[RowOf(VSel, 'TOTAL')].Checked);
    Check('S11 a lookup adds its key', Click(VSel, 'TOOL', True, VMsg) and (VMsg = 'TOOL needs TOOLID: added'), VMsg);
    Check('S12 a locked row stays', not Click(VSel, 'BAR', True, VMsg) and (VMsg <> '') and not VSel[RowOf(VSel, 'BAR')].Checked, VMsg);
    CheckText('S12b and says why', VMsg, 'BAR: a grid column, no field');
    Check('S12c a field the repository does not know cannot be removed', not Click(VSel, 'LEGACY', False, VMsg) and VSel[RowOf(VSel, 'LEGACY')].Checked);
    Check('S13 a field without its dependency is refused', not Click(VSel, 'BAD', True, VMsg) and ContainsText(VMsg, 'NOPE') and
      not VSel[RowOf(VSel, 'BAD')].Checked, VMsg);
    Check('S14 clicking a state it has changes nothing', Click(VSel, 'TOOL', True, VMsg) and (VMsg = ''), VMsg);
    CheckText('S15 summary', VSel.Summary, '6 of 8 fields selected: 4 to add, 0 to remove');
    Check('S16 a removed field', Click(VSel, 'ID', False, VMsg) and (string.Join(',', VSel.RemovedComponents) = 'qryAID'));
    CheckText('S17 refusal: none', VSel.Refusal, '');
    Check('S17b it has a table', VSel.HasTable);
    VSel.SetAll(False);
    CheckText('S18 unselect all', RowsText(VSel), 'ID- QTY- PRICE- TOTAL- VAT- TOOLID- TOOL- BAR-! BAD- CNT+! TNAME+! LEGACY+!');
    CheckText('S19 no name', VSel.Names, '');
    Check('S20 an empty selection is refused', VSel.Refusal <> '');
    VSel.SetAll(True);
    CheckText('S21 select all leaves out what cannot be selected', RowsText(VSel),
      'ID+ QTY+ PRICE+ TOTAL+ VAT+ TOOLID+ TOOL+ BAR-! BAD- CNT+! TNAME+! LEGACY+!');
    CheckText('S22 refusal after select all', VSel.Refusal, '');
  finally
    VSel.Free;
  end;
end;

procedure TestSelectionEdges;
var
  VDataset: TFsDataset;
  VSel: TFieldSelection;
  VPersistent: TFsPersistent;
begin
  VDataset := FirstDataset(READ_JSON);
  VPersistent.FieldName := 'Total';
  VPersistent.Component := 'qryATotal';
  VPersistent.Kind := frkCalc;
  VPersistent.TableName := 'orders';
  VPersistent.Column := 'TOTAL';
  VDataset.Persistent := VDataset.Persistent + [VPersistent];
  VSel := TFieldSelection.Create(VDataset);
  try
    CheckText('E1 a form field whose dependency is missing: only said', VSel.MissingNote, 'the selected fields also need PRICE: added on OK');
    Check('E2 pre-check stays the DFM''s', (RowOf(VSel, 'PRICE') >= 0) and not VSel[RowOf(VSel, 'PRICE')].Checked);
    CheckText('E3 names hold it', VSel.Names, 'ID,QTY,PRICE,TOTAL');
  finally
    VSel.Free;
  end;
  VPersistent.FieldName := 'BAD';
  VPersistent.Component := 'qryABAD';
  VPersistent.Column := 'BAD';
  VDataset.Persistent := [VPersistent];
  VSel := TFieldSelection.Create(VDataset);
  try
    Check('E4 a form field with an unknown dependency: the selection cannot be written', ContainsText(VSel.Refusal, 'NOPE'), VSel.Refusal);
    Check('E5 and the dialog still opens', VSel.Count = 9, IntToStr(VSel.Count));  // dl:ok magic-literal@5649 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    VSel.Free;
  end;
  VDataset.TableFields := nil;
  VDataset.Persistent := nil;
  VSel := TFieldSelection.Create(VDataset);
  try
    Check('E6 a table the repository does not have', not VSel.HasTable and (VSel.Count = 0) and ContainsText(VSel.Refusal, 'ORDERS'), VSel.Refusal);
  finally
    VSel.Free;
  end;
  VDataset.TableName := '';
  VDataset.Unresolved := 'the SQL reads 2 tables: A B';
  VSel := TFieldSelection.Create(VDataset);
  try
    Check('E7 a dataset without a table', not VSel.HasTable and ContainsText(VSel.Refusal, 'the SQL reads 2 tables'), VSel.Refusal);
  finally
    VSel.Free;
  end;
end;

procedure TestDatasetToUse;
var
  VAll: TArray<TFsDataset>;
begin
  SetLength(VAll, 2);
  VAll[0].Name := 'qryA';
  VAll[1].Name := 'qryB';
  Check('U1 the selected dataset', DatasetToUse(VAll, ['Button1', 'QRYB']) = 1);
  Check('U2 no dataset selected: ask', DatasetToUse(VAll, ['Button1']) = -1);
  Check('U3 two selected: ask', DatasetToUse(VAll, ['qryA', 'qryB']) = -1);
  Check('U4 the only one', DatasetToUse([VAll[1]], nil) = 0);
  Check('U5 none', DatasetToUse(nil, ['qryA']) = -1);
end;

procedure TestPlan;
var
  VPlan, VOther: TFsPlan;
  VError: string;
begin
  Check('C1 plan', ParsePlan('x'#10 + PLAN_JSON, VPlan, VError) and (Length(VPlan.Changes) = 4) and (VError = ''), VError);  // dl:ok magic-literal@b870 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  if Length(VPlan.Changes) <> 4 then  // dl:ok magic-literal@5bf3 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Exit;
  CheckText('C2 plan id', VPlan.PlanId, '3f0c9a51b7e2d684');
  Check('C3 the engine''s defaults', VPlan.Changes[0].Checked and VPlan.Changes[1].Checked and not VPlan.Changes[2].Checked and
    (VPlan.Changes[3].Blocked = 'used'));
  Check('C4 warnings', (Length(VPlan.Warnings) = 1) and (VPlan.Warnings[0] = 'w '#$E4));
  CheckText('C5 select file', VPlan.SelectFileText, '# plan 3f0c9a51b7e2d684'#13#10'1'#13#10'2'#13#10);
  VPlan.SetAll(True);
  Check('C6 check all leaves a blocked change out', (VPlan.CheckedCount = 3) and not VPlan.Changes[3].Checked, IntToStr(VPlan.CheckedCount));  // dl:ok magic-literal@5013 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  VPlan.KeepAllBut(['qryAAmount']);
  Check('C7 a field the user did not uncheck is kept', (VPlan.Changes[2].Blocked <> '') and not VPlan.Changes[2].Checked);
  CheckText('C8 the engine''s reason stays', VPlan.Changes[3].Blocked, 'used');
  CheckText('C9 the kept field is not in the file', VPlan.SelectFileText, '# plan 3f0c9a51b7e2d684'#13#10'1'#13#10'2'#13#10);
  VPlan.SetAll(False);
  Check('C10 uncheck all', VPlan.CheckedCount = 0);
  ParsePlan(PLAN_JSON, VPlan, VError);
  VPlan.KeepAllBut(['QRYALEGACY']);
  CheckText('C11 a removed field stays possible', VPlan.Changes[2].Blocked, '');
  ParsePlan(PLAN_JSON, VOther, VError);
  Check('C12 one plan, one fingerprint', (VOther.Fingerprint <> '') and (VPlan.Fingerprint = VOther.Fingerprint));
  ParsePlan(PLAN_JSON.Replace('"new":"No"', '"new":"Nr"'), VOther, VError);
  Check('C13 another change set, another fingerprint', VPlan.Fingerprint <> VOther.Fingerprint);
  Check('C14 a plan without an id', ParsePlan(READ_JSON, VPlan, VError) and (VPlan.PlanId = '') and (Length(VPlan.Changes) = 0), VError);
  CheckText('C15 no plan line without an id', VPlan.SelectFileText, '');
  Check('C16 no plan', not ParsePlan('repo write-dfm: binary', VPlan, VError) and ContainsText(VError, 'binary'), VError);
  Check('C17 an object without a change set', not ParsePlan('{"datasets":[]}', VPlan, VError) and (VError <> ''), VError);
end;

procedure TestText;
begin
  CheckText('A1 read all', ReadDfmArgs('C:\a b\u.dfm', '', '--json'), '--dfm "C:\a b\u.dfm" --direction dfm-to-repo --json');  // dl:ok hardcoded-absolute-path@6632 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  CheckText('A2 read one', ReadDfmArgs('u.dfm', 'qryA', SelectArg('C:\t x\s.txt')),  // dl:ok hardcoded-absolute-path@7da3 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    '--dfm "u.dfm" --dataset qryA --direction dfm-to-repo --select "C:\t x\s.txt"');
  CheckText('A3 write', WriteDfmArgs('u.dfm', 'qryA', 'ID,QTY', '--json'),
    '--dfm "u.dfm" --dataset qryA --names "ID,QTY" --direction repo-to-dfm --json');
  CheckText('A4 log', ApplyLog('direction x'#13#10'[1] update a: b -> c'#13#10'replacing b with c'#13#10'backup f'#13#10'applied: 1 changes', MAX_LOG),
    'replacing b with c'#13#10'backup f'#13#10'applied: 1 changes');
  CheckText('A5 log, cut', ApplyLog('replacing 1'#10'replacing 2'#10'replacing 3'#10'replacing 4'#10'applied: 4 changes', MAX_LOG),
    'replacing 1'#13#10'replacing 2'#13#10'... 2 more lines'#13#10'applied: 4 changes');
  CheckText('A6 a refusal is shown', ApplyLog('[1] update a: b -> c'#10'repo write-dfm: the plan is now x', MAX_LOG), 'repo write-dfm: the plan is now x');
  CheckText('A7 nothing known: the text itself', ApplyLog('Access violation'#10, MAX_LOG), 'Access violation');
end;

{ What happens to the open form after a write run. }
procedure TestAfterWrite;
begin
  Check('R1 nothing changed on disk', ReloadStep(0, True, False, False) = frNone);
  Check('R2 not open', ReloadStep(0, False, False, True) = frNone);
  Check('R3 written, clean: reload', ReloadStep(0, True, False, True) = frReload);
  Check('R4 written, edited meanwhile: not reloaded', ReloadStep(0, True, True, True) = frDirty);
  Check('R5 a failed run that changed a file: ask', ReloadStep(1, True, False, True) = frAsk);
  Check('R6 a failed run, edited meanwhile: not reloaded', ReloadStep(1, True, True, True) = frDirty);
  Check('R7 a failed run that changed nothing', ReloadStep(1, True, True, False) = frNone);
  CheckText('N1 reloaded: nothing to say', ApplyNotice(frReload, 'u.dfm', ''), '');
  CheckText('N2 edited meanwhile', ApplyNotice(frDirty, 'u.dfm', ''), 'u.dfm was written to disk, NOT reloaded: your editor buffer is older. ' +
    'Saving it overwrites what was written; close the form without saving to get the written one.');
  CheckText('N3 the reload failed', ApplyNotice(frFailed, 'u.dfm', 'EX: no'),
    'u.dfm was written to disk, NOT reloaded (EX: no): your editor buffer is older.');
  CheckText('N4 the user kept the buffer', ApplyNotice(frAsk, 'u.dfm', ''),
    'u.dfm was changed on disk by a run that failed, NOT reloaded: your editor buffer is older.');
end;

{ ---- with the output of a real engine ---- }

procedure TestUsageIcons;
const
  KINDS: array[TFsUseKind] of string = ('dfm', 'grid', 'lookup', 'code');
var
  VSel: TFieldSelection;
  VKind: TFsUseKind;
  VI: Integer;
begin
  CheckText('icon of no use = 0 (blank)', IntToStr(UsageIcon([])), '0');
  for VKind := Low(TFsUseKind) to High(TFsUseKind) do
    CheckText('icon of kind ' + KINDS[VKind] + ' = 1 shl ord', IntToStr(UsageIcon([VKind])), IntToStr(1 shl Ord(VKind)));
  CheckText('icon of all kinds = last of the strip', IntToStr(UsageIcon([fuDfmControl, fuGridColumn, fuLookup, fuCode])),
    IntToStr(USAGE_ICON_COUNT - 1));
  VSel := TFieldSelection.Create(FirstDataset(READ_JSON));
  try
    CheckText('a fresh row has no use', IntToStr(UsageIcon(VSel[0].Used)), '0');
    for VKind := Low(TFsUseKind) to High(TFsUseKind) do
    begin
      VSel.SetUsage('qty', [VKind]);
      VI := RowOf(VSel, 'QTY');
      CheckText('QTY with kind ' + KINDS[VKind] + ' gets its icon', IntToStr(UsageIcon(VSel[VI].Used)),
        IntToStr(1 shl Ord(VKind)));
    end;
    VSel.SetUsage('QTY', [fuDfmControl, fuCode]);
    CheckText('two kinds add up', IntToStr(UsageIcon(VSel[RowOf(VSel, 'QTY')].Used)), '9');
    CheckText('other rows are not touched', IntToStr(UsageIcon(VSel[RowOf(VSel, 'ID')].Used)), '0');
    VSel.SetUsage('NOSUCH', [fuCode]);
    CheckText('an unknown field is ignored', IntToStr(UsageIcon(VSel[RowOf(VSel, 'ID')].Used)), '0');
    CheckText('usage text of two kinds', UsageText([fuDfmControl, fuCode]), 'edit control, code');
    CheckText('usage text of none', UsageText([]), '');
  finally
    VSel.Free;
  end;
end;

procedure TestUsageFromEngine;
const
  USAGE_JSON = '{"usage":[{"field":"ID","kinds":["dfm","grid"]},{"field":"QTY","kinds":["lookup","code","bogus"]},' +
    '{"field":"NOSUCH","kinds":["code"]},{"field":"PRICE","kinds":[]}]}';
var
  VSel: TFieldSelection;
begin
  VSel := TFieldSelection.Create(FirstDataset(READ_JSON));
  try
    CheckText('field list for the engine = every row name', VSel.FieldList, 'ID,QTY,PRICE,TOTAL,VAT,TOOLID,TOOL,BAR,BAD,CNT,TNAME,LEGACY');
    Check('engine JSON accepted (noise before it is skipped)', VSel.ApplyUsage('note' + sLineBreak + USAGE_JSON));
    CheckText('ID: dfm + grid -> icon 3', IntToStr(UsageIcon(VSel[RowOf(VSel, 'ID')].Used)), '3');
    CheckText('QTY: lookup + code (bogus word ignored) -> icon 12', IntToStr(UsageIcon(VSel[RowOf(VSel, 'QTY')].Used)), '12');
    CheckText('PRICE: empty kinds -> icon 0', IntToStr(UsageIcon(VSel[RowOf(VSel, 'PRICE')].Used)), '0');
    CheckText('a field the engine did not name -> icon 0', IntToStr(UsageIcon(VSel[RowOf(VSel, 'TOTAL')].Used)), '0');
    Check('no JSON -> False, icons kept', (not VSel.ApplyUsage('error: unknown verb')) and (UsageIcon(VSel[RowOf(VSel, 'ID')].Used) = 3));  // dl:ok magic-literal@4902 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    VSel.Free;
  end;
end;

procedure TestLookupSource;
const
  LOOK_JSON = '{"schema":"lookup-source/1","tier":2,"lookups":[' +
    '{"dataset":"qryA","field":"TOOL","resolution":{"status":"proved","chosen":"dmMain.qryUnits","fallback":{"tier":2,"ref":"qryLookupUNITS"}}},' +
    '{"dataset":"qryA","field":"BAR","resolution":{"status":"blocked","chosen":null,"fallback":{"tier":2,"ref":"qryLookupBAR"}}},' +
    '{"dataset":"OTHER","field":"QTY","resolution":{"status":"proved","chosen":"x.y"}}]}';
var
  VSel: TFieldSelection;
begin
  VSel := TFieldSelection.Create(FirstDataset(READ_JSON));
  try
    CheckText('tier before any answer is unknown (-1)', IntToStr(VSel.LookupTier), '-1');
    Check('lookup-source JSON accepted', VSel.ApplyLookupSource('note' + sLineBreak + LOOK_JSON, 'qryA'));
    CheckText('tier read from the engine', IntToStr(VSel.LookupTier), '2');
    CheckText('chosen holder with status', VSel[RowOf(VSel, 'TOOL')].Source, 'PROVED dmMain.qryUnits');
    CheckText('no holder: status and fallback ref', VSel[RowOf(VSel, 'BAR')].Source, 'BLOCKED qryLookupBAR');
    CheckText('a lookup of another dataset is ignored', VSel[RowOf(VSel, 'QTY')].Source, '');
    CheckText('a row the engine did not name stays blank', VSel[RowOf(VSel, 'ID')].Source, '');
    Check('no JSON -> False, tier and sources kept', (not VSel.ApplyLookupSource('error: unknown verb', 'qryA')) and
      (VSel.LookupTier = 2) and (VSel[RowOf(VSel, 'TOOL')].Source <> ''));
    CheckText('tier row text 0', LookupTierText(0), 'Lookup tier: not set (fieldrepo.lookup.tier in drag-lint-project.json)');
    CheckText('tier row text 1', LookupTierText(1), 'Lookup tier: 1 (a generated TFDTable)');
    CheckText('tier row text 2', LookupTierText(2), 'Lookup tier: 2 (a generated TFDQuery)');
    CheckText('tier row text 3', LookupTierText(3), 'Lookup tier: 3 (the generated lookup layer)');  // dl:ok magic-literal@ab72 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    CheckText('tier row text unknown', LookupTierText(-1), 'Lookup tier: unknown (no answer from repo lookup-source)');
  finally
    VSel.Free;
  end;
end;

{ ---- the program's --rows / --names / --plan modes as functions: their console lines joined with LF, as the runner's Model reads them ---- }

function Clicks(pSel: TFieldSelection; const pClicks: array of string): string;
var
  VMsg: string;
begin
  Result:= '';
  for var VC: string in pClicks do
  begin
    Click(pSel, Copy(VC, 2), VC[1] = '+', VMsg);
    if VMsg <> '' then
      Result:= Result + 'message: ' + VMsg + #10;
  end;
end;

function ModelOnRead(const pFile: string; pNames: Boolean; const pClicks: array of string): string;  // dl:ok boolean-flag-parameter@51ac -- REVIEWED 2026-12-07 DTEST5C: mode switch mirroring the program's command-line mode / the runner's branch; one routine keeps the twin diffable against it
begin
  var VSel: TFieldSelection:= TFieldSelection.Create(FirstDataset(TFile.ReadAllText(pFile)));
  try
    if pNames then
    begin
      Result:= Clicks(VSel, pClicks);
      Result:= Result + 'names: ' + VSel.Names + #10 + 'removed: ' + string.Join(',', VSel.RemovedComponents) + #10;
    end
    else
      Result:= 'rows: ' + RowsText(VSel) + #10;
    Result:= Result + 'refusal: ' + VSel.Refusal;
  finally
    VSel.Free;
  end;
end;

function ModelOnPlan(const pFile, pOut: string): string;
var
  VPlan: TFsPlan;
  VError: string;
begin
  if not ParsePlan(TFile.ReadAllText(pFile), VPlan, VError) then
    Exit('EXCEPTION EArgumentException: ' + VError);
  TFile.WriteAllText(pOut, VPlan.SelectFileText);
  Result:= 'plan: ' + VPlan.PlanId + ' ' + IntToStr(Length(VPlan.Changes)) + ' changes, ' + IntToStr(VPlan.CheckedCount) + ' checked';
end;
/// <summary>FieldSelectTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
begin
  try
    TestParse;
    TestSelection;
    TestSelectionEdges;
    TestDatasetToUse;
    TestPlan;
    TestText;
    TestAfterWrite;
    TestUsageIcons;
    TestUsageFromEngine;
    TestLookupSource;
  except
    on E: Exception do
      S3Check('unhandled ' + E.ClassName + ': ' + E.Message, False);
  end;
end;

type
  /// <summary>The runner's Run result: exit code and stdout + stderr.</summary>
  TS4Out = record
    Code: Integer;
    Text: string;
  end;

function Run(pFx: TC4Fx; const pArgs: array of string): TS4Out;
begin
  var R:= TT3.Go(pFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Text:= R.Both.Replace(#13#10, #10).TrimRight([#10]);
end;

function Save(pFx: TC4Fx; const pName: string; const pR: TS4Out): string;
begin
  Result:= pFx.P(pName);
  TFile.WriteAllText(Result, pR.Text);
end;

/// <summary>The persistent / tableFields words of datasets[0] of a read-dfm --json answer ('' when it does not parse).</summary>
function DatasetWords(const pJson, pList: string; pPersistent: Boolean; out pBody4: string): string;
begin
  Result:= '';
  pBody4:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    var Ds: TJSONArray;
    if not ((V is TJSONObject) and TJSONObject(V).TryGetValue<TJSONArray>('datasets', Ds)) or (Ds.Count <> 1) then
      Exit('<no single dataset>');
    var Items: TJSONArray;
    if not Ds[0].TryGetValue<TJSONArray>(pList, Items) then
      Exit;
    var Words: TArray<string>:= [];
    for var I: Integer:= 0 to Items.Count - 1 do
    begin
      var It: TJSONValue:= Items[I];
      Words:= Words + [if pPersistent then
        It.GetValue<string>('component', '') + ':' + It.GetValue<string>('kind', '') + ':' + It.GetValue<string>('table', '') + '.' +
          It.GetValue<string>('column', '')
      else
        It.GetValue<string>('field', '') + ':' + It.GetValue<string>('kind', '')];
      if I = BODY_INDEX then
        pBody4:= It.GetValue<string>('body', '');
    end;
    Result:= string.Join(' ', Words);
  finally
    V.Free;
  end;
end;

/// <summary>The runner's E section: the model on what the lane engine prints for tests\fixtures\fieldrepo\dialog.</summary>
procedure RunEngine(pFx: TC4Fx);
begin
  var Fix: string:= pFx.P('forms');
  TDirectory.CreateDirectory(Fix);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\fieldrepo\dialog')) do
    TFile.Copy(F, TPath.Combine(Fix, TPath.GetFileName(F)));
  var Dfm: string:= TPath.Combine(Fix, 'uDlg.dfm');
  var Calc: string:= TPath.Combine(Fix, 'uCalc.dfm');
  var X: string:= pFx.P('x.dlrepo');
  Run(pFx, ['repo', 'init', '--repo', X]);
  Run(pFx, ['repo', 'seed-fb', '--ddl', TPath.Combine(Fix, 'schema.sql'), '--repo', X, '--apply']);
  var Rs: TS4Out:= Run(pFx, ['repo', 'read-dfm', '--repo', X, '--dfm', Calc, '--direction', 'dfm-to-repo', '--json']);
  Check('E1a without --dataset: the datasets, no field lists', (Rs.Code = 0) and Rs.Text.Contains('"dataset":"qryOrders"') and
    not Rs.Text.Contains('"persistent"') and not Rs.Text.Contains('"tableFields"'), Rs.Text);
  var F: string:= Save(pFx, 'plan-read.json', Rs);
  var Sel: string:= pFx.P('sel.txt');
  var M: string:= ModelOnPlan(F, Sel);
  Check('E4a the change set of a read: one change, checked, no plan id', M = 'plan:  1 changes, 1 checked', M);
  Check('E4b its --select file has no plan line', TFile.ReadAllText(Sel) = '1'#13#10, TFile.ReadAllText(Sel));
  var R: TS4Out:= Run(pFx, ['repo', 'read-dfm', '--repo', X, '--dfm', Calc, '--direction', 'dfm-to-repo', '--select', Sel]);
  Check('E4c the engine takes it and writes exactly that change', (R.Code = 0) and R.Text.Contains('applied: 1 changes'), R.Text);
  R:= Run(pFx, ['repo', 'read-dfm', '--repo', X, '--dfm', Dfm, '--dataset', 'qryOrders', '--direction', 'dfm-to-repo', '--json']);
  var Body4: string;
  var Pers: string:= DatasetWords(R.Text, 'persistent', True, Body4);
  Check('E1b with --dataset: persistent fields with component, table, column', (R.Code = 0) and
    (Pers = 'qryOrdersID:data:ORDERS.ID qryOrdersQTY:data:ORDERS.QTY qryOrdersOLD:data:ORDERS.OLD'), Pers);
  var Tf: string:= DatasetWords(R.Text, 'tableFields', False, Body4);
  Check('E1c with --dataset: the repository''s fields with kind and body', (Tf = 'ID:data NOTE:data PRICE:data QTY:data TOTAL:calc') and
    (Body4 = '{{TOTAL}}.Value := {{QTY}}.Value * {{PRICE}}.Value;'), Tf);
  F:= Save(pFx, 'read.json', R);
  M:= ModelOnRead(F, False, []);
  Check('E2 the rows of the dialog', M = 'rows: ID+ NOTE- PRICE- QTY+ TOTAL- OLD+!'#10'refusal: ', M);
  M:= ModelOnRead(F, True, ['+TOTAL', '-ID', '-QTY']);
  Check('E3 clicks -> --names', M = 'message: TOTAL needs PRICE: added'#10'message: QTY stays: TOTAL needs it'#10'names: PRICE,QTY,TOTAL'#10 +
    'removed: qryOrdersID'#10'refusal: ', M);
  // write-dfm (always run: the runner SKIPs E5-E6 only on an engine without it)
  R:= Run(pFx, ['repo', 'write-dfm', '--repo', X, '--dfm', Dfm, '--dataset', 'qryOrders', '--names', 'PRICE,QTY,TOTAL', '--direction',
    'repo-to-dfm', '--json']);
  F:= Save(pFx, 'plan-write.json', R);
  M:= ModelOnPlan(F, Sel);
  Check('E5a plan: two added fields checked, two removals not', C4Rx(M, '^plan: [0-9a-f]{16} 4 changes, 2 checked$'), M);
  var Before: string:= TFile.ReadAllText(Dfm);
  var S: TS4Out:= Run(pFx, ['repo', 'write-dfm', '--repo', X, '--dfm', Dfm, '--dataset', 'qryOrders', '--names', 'PRICE,QTY,TOTAL',
    '--direction', 'repo-to-dfm', '--select', Sel]);
  var After: string:= TFile.ReadAllText(Dfm);
  Check('E5b the engine takes plan line and ids', (S.Code = 0) and S.Text.Contains('applied: 2 changes'), S.Text);
  Check('E5c exactly the checked changes', After.Contains('object qryOrdersPRICE: TFloatField') and After.Contains('object qryOrdersTOTAL: TFloatField') and
    After.Contains('object qryOrdersID:') and After.Contains('object qryOrdersOLD:') and not SameText(Before, After));
  S:= Run(pFx, ['repo', 'write-dfm', '--repo', X, '--dfm', Dfm, '--dataset', 'qryOrders', '--names', 'PRICE,QTY,TOTAL',
    '--direction', 'repo-to-dfm', '--select', Sel]);
  Check('E6 the same file again: refused, nothing written', (S.Code <> 0) and (TFile.ReadAllText(Dfm) = After), S.Text);
end;

/// <summary>The runner's F section: builds FieldSelectForms.dpr with dcc64 (F0) and runs the form smoke test, real VCL windows off screen at 100 / 200 % (F1).</summary>
/// <param name="pFx">The workspace the build output goes into.</param>
procedure RunForms(pFx: TC4Fx);
begin
  var Dir: string:= pFx.P('forms');
  TDirectory.CreateDirectory(TPath.Combine(Dir, 'dcu'));
  var B: TDLProcResult:= TDLProcess.Run(DCC64, ['-B', '-Q', '-NU' + TPath.Combine(Dir, 'dcu'), '-E' + Dir, '-NSSystem;Winapi;System.Win;Vcl',
    'FieldSelectForms.dpr'], TDLPaths.Repo('tests\plugin\fieldselect'), FORMS_TIMEOUT_MS);
  var Exe: string:= TPath.Combine(Dir, 'FieldSelectForms.exe');
  Check('F0 the forms build without ToolsAPI', (B.ExitCode = 0) and TFile.Exists(Exe), B.Both.Substring(System.Math.Max(0, B.Both.Length - TAIL_CHARS)));
  var Last: string:= '';
  var Code: Integer:= -1;
  if TFile.Exists(Exe) then
  begin
    var R: TDLProcResult:= TDLProcess.Run(Exe, [], Dir, FORMS_TIMEOUT_MS);
    Code:= R.ExitCode;
    var Lines: TArray<string>:= R.Both.Replace(#13#10, #10).TrimRight([#10]).Split([#10]);
    Last:= Lines[High(Lines)];
  end;
  Check('F1 form tests (' + Last + '), none skipped', (Code = 0) and SameText(Last, FORMS_PASS_LINE), 'exit ' + IntToStr(Code));
end;

/// <summary>The runner's R section: the registry entry and its wiki page.</summary>
procedure RunEntry;
const
  ITEMS: array[0..9] of string = ('Read Field Info from Dataset', 'Read Field Info from All Datasets on Form',
    'Write Field Info into Dataset...', 'Copy Grid Columns to Grid...', 'Read from Grid or Layout', 'Read from All Grids on This Form',
    'Write to Grid or Layout...', 'Generate Calculated-Field Handlers...', 'Generate Grid Column Events...', 'Lookup Sources of This Form...');
  ENTRY = 'features\entries\field-repository-forms.json';
begin
  var Paths: TArray<string>:= S4EntrySurfaces(ENTRY, 'ide-menu', 'path', '');
  var Want: TArray<string>:= [];
  for var I: string in ITEMS do
    Want:= Want + ['drag-lint > Field Repository > ' + I];
  Check('R1 the entry registers exactly the ten ide-menu paths', SameText(string.Join('|', Paths), string.Join('|', Want)), string.Join('|', Paths));
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo(ENTRY), TEncoding.UTF8));
  try
    var Wiki: string:= TFile.ReadAllText(TDLPaths.Repo('docs\wiki\' + Doc.GetValue<string>('wikiPage', '') + '.md'));
    var Missing: string:= '';
    for var I: string in ITEMS do
      if not Wiki.Contains(I.TrimRight(['.'])) then
        Missing:= Missing + ' ' + I;
    Check('R2 the wiki page names the seven items', Missing = '', Missing);
  finally
    Doc.Free;
  end;
end;

/// <summary>The runner's S section: source anchors of Cmd.FieldRepo (not buildable without ToolsAPI).</summary>
procedure RunAnchors;
begin
  var Cmd: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Cmd.FieldRepo.pas'));
  for var C: string in ['Read Field Info from Dataset', 'Read Field Info from All Datasets on Form', 'Write Field Info into Dataset...'] do
    Check('S1 a visible row: ' + C, C4Rx(Cmd, 'RegisterRow\(''field-repository-0[789]-[a-z-]+'', ''' + TRegEx.Escape(C) + ''', True, Invoke\w+\);'));
  var DlgAll: Integer:= TRegEx.Matches(Cmd, '\b(PickDataset|SelectFields|ConfirmChanges)\(').Count;
  var DlgTheme: Integer:= TRegEx.Matches(Cmd, '\b(PickDataset|SelectFields|ConfirmChanges)\([^\r\n]*ApplyIdeTheme').Count;
  Check('S2 every dialog call passes the theme', (DlgAll >= MIN_DIALOG_SITES) and (DlgAll = DlgTheme), Format('calls=%d with theme=%d', [DlgAll, DlgTheme]));
  Check('S3 a form edited after the dry run is not written',
    C4Rx(Cmd, '(?s)if ModuleIsDirty\(OpenModuleOf\(Form\.Dfm\)\) then Form\.Show\([^\r\n]*\r\n\s+else ApplySelection\(Form, SUB_WRITE_DFM'));
  Check('S4 a read is applied only when a second dry run is the same',
    C4Rx(Cmd, 'if Newer\.Fingerprint = Plan\.Fingerprint then ApplySelection\(Form, SUB_READ_DFM'));
  Check('S6 the form is looked at again after the write',
    C4Rx(Cmd, '(?s)System\.SysUtils\.DeleteFile\(SelectFile\);.{0,400}?AfterWrite\(Form, pExitCode, Before\)'));
  Check('S6b AfterWrite asks for dirty, then reloads or says why not',
    C4Rx(Cmd, '(?s)function AfterWrite\(.*?ReloadStep\(pExitCode, Module <> nil, ModuleIsDirty\(Module\),.*?ApplyNotice\('));
  Check('S7 a read looks for unsaved changes before it writes',
    C4Rx(Cmd, '(?s)if ModuleIsDirty\(OpenModuleOf\(Form\.Dfm\)\) then Form\.Show\([^\r\n]*\r\n\s+else if Newer\.Fingerprint = Plan\.Fingerprint then ApplySelection\(Form, SUB_READ_DFM'));
  Check('S8 an exception of a step is shown, not only logged',
    C4Rx(Cmd, '(?s)procedure TFormContext\.Guarded\(.*?on E: Exception do\s+begin.*?DLT\(.*?Show\(') and
    (TRegEx.Matches(Cmd, '\bForm\.Guarded\(').Count = GUARDED_STEPS));
  var TtStart: Integer:= Cmd.IndexOf('1.54 TT-DIALOG: the form');
  var TtEnd: Integer:= Cmd.IndexOf('1.61 FR2-MENU: repo gen-calc');
  if TtEnd < 0 then
    TtEnd:= Cmd.Length;
  Check('S5 --apply is never used: only --select writes', (TtStart >= 0) and (Pos('--apply', Cmd.Substring(TtStart, TtEnd - TtStart)) = 0));  // dl:ok pos-for-contains@17e4 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TDLT5cs4V154TtdialogTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4ttdialog');
  try
    RunProgram;
    RunForms(Fx);
    RunEngine(Fx);
    RunEntry;
    RunAnchors;
  finally
    Fx.Free;
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4V154TtdialogTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4V154TtdialogTest.T5cs4V154TtdialogCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4V154TtdialogCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4V154TtdialogTest);

end.
