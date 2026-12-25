program CalcGenTests;

(* Self-contained console test runner (no DUnitX) for lane FR2-CALC (drag-lint 1.61, `repo gen-calc`): the volatile
   region of HandlersRegions (marker, find, replace, conversion of a hashed region, replaced-line count) and the volatile
   job of Handlers.ApplyHandlerJob (insert, rewrite of a hand edit, conversion, refusal of a hand-edited hashed region,
   gen-handlers skipping a volatile region, hand code around the region). One PASS/FAIL line per case, a summary line,
   exit code 1 on any failure. The CLI and the form compile are the DLTester twin DLT.T4e3.Calcgen (tests\dltester\areas\t4e3). *)

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.HandlersRegions in '..\..\src\sql\DRagLint.FieldRepo.HandlersRegions.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.Handlers in '..\..\src\sql\DRagLint.FieldRepo.Handlers.pas';

const
  NL = #13#10;
  REGION_ID = 'tblA.OnCalcFields';
  CALC_A = 'begin // A' + NL + '  tA.AsFloat := 1;' + NL + 'end;' + NL;
  CALC_B = 'begin // A' + NL + '  tA.AsFloat := 2;' + NL + 'end;' + NL;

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

procedure CheckText(const pName, pGot, pWant: string);
begin
  Check(pName, pGot = pWant, 'got <' + pGot.Replace(NL, '|') + '> want <' + pWant.Replace(NL, '|') + '>');
end;

function L(const pLines: array of string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pLines do
    Result := Result + VLine + NL;
end;

function Indented(const pContent: string): string;
begin
  Result := '  ' + pContent.TrimRight.Replace(NL, NL + '  ') + NL;
end;

function FormUnit(const pBody: string): string;
begin
  Result := L(['unit u1;', '', 'interface', '', 'type', '  TfrmA = class(TForm)', '    procedure tblACalcFields(DataSet: TDataSet);',
    '  end;', '', 'implementation', '']) + 'procedure TfrmA.tblACalcFields(DataSet: TDataSet);' + NL + pBody + NL + 'end.' + NL;
end;

function Job(const pContent: string; pVolatile: Boolean): TFrhJob;
begin
  Result := Default(TFrhJob);
  Result.RegionId := REGION_ID;
  Result.Method := 'TfrmA.tblACalcFields';
  Result.StdParams := ['DataSet'];
  Result.Content := pContent;
  Result.Volatile := pVolatile;
  Result.Components := ['tA'];
end;

var
  GNotes: string; // of the last Apply

function Apply(const pText: string; const pJob: TFrhJob; out pState: TFrhState; out pReason: string): string;
var
  VItem: TFrhItem;
begin
  Result := ApplyHandlerJob(pText, 'u1.pas', pJob, VItem);
  GNotes := string.Join('|', VItem.Notes);
  pState := VItem.State;
  pReason := VItem.Reason;
end;

{ ---- region text ---- }

procedure TestRegions;
var
  VRegion: TDlfrRegion;
  VReason, VText, VHashed: string;
  VState: TDlfrRegionState;
begin
  CheckText('R1 the volatile marker pair', RenderVolatileRegion(REGION_ID, '  x;' + NL, '  ', NL),
    '  {$REGION ''DLFR tblA.OnCalcFields volatile''}' + NL + '  x;' + NL + '  {$ENDREGION ''DLFR tblA.OnCalcFields''}' + NL);
  VText := L(['begin']) + RenderVolatileRegion(REGION_ID, '  x;' + NL, '  ', NL) + L(['end.']);
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R2 a volatile region is found as volatile, never as intact',
    (VState = drsEdited) and VRegion.Volatile and VReason.StartsWith('volatile:') and (VRegion.Hash = ''), VReason);
  Check('R3 the volatile writer may use it, the hashed writer may not',
    DlfrRegionUsable(VState, VRegion, True) and not DlfrRegionUsable(VState, VRegion, False));
  VHashed := L(['begin']) + RenderDlfrRegion(REGION_ID, '  x;' + NL, '  ', NL) + L(['end.']);
  VState := FindDlfrRegion(VHashed, REGION_ID, VRegion, VReason);
  Check('R4 control: a hashed region is intact and not volatile; only the hashed writer may use it',
    (VState = drsIntact) and not VRegion.Volatile and DlfrRegionUsable(VState, VRegion, False) and not DlfrRegionUsable(VState, VRegion, True));
  CheckText('R5 converting a hashed region makes its marker volatile and keeps the end marker',
    ReplaceVolatileContent(VHashed, VRegion, '  y;' + NL), L(['begin']) + RenderVolatileRegion(REGION_ID, '  y;' + NL, '  ', NL) + L(['end.']));
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R6 a volatile region that holds the content already: the text is the same object of text',
    ReplaceVolatileContent(VText, VRegion, '  x;' + NL) = VText);
  VText := L(['begin', '  {$REGION ''DLFR tblA.OnCalcFields volatile''}', '  x;', '  {$ENDREGION ''DLFR other''}', 'end.']);
  Check('R7 a volatile region whose end names another id is unusable for both writers',
    FindDlfrRegion(VText, REGION_ID, VRegion, VReason) = drsUnusable, VReason);
  VText := L(['begin', '  {$REGION ''DLFR tblA.OnCalcFields volatilex''}', '  x;', '  {$ENDREGION ''DLFR tblA.OnCalcFields''}', 'end.']);
  VState := FindDlfrRegion(VText, REGION_ID, VRegion, VReason);
  Check('R8 a near-miss word is not volatile (hand-edited header, no hash)', (VState = drsEdited) and not VRegion.Volatile, VReason);
  Check('R9 no line replaced when the content is the same, blanks aside', ReplacedLineCount('  a;' + NL + NL + 'b;' + NL, 'a;' + NL + '  b;  ' + NL) = 0);
  Check('R10 one edited line counts once', ReplacedLineCount('a;' + NL + 'b := 2;' + NL, 'a;' + NL + 'b := 1;' + NL) = 1);
  Check('R11 a line repeated twice and generated once counts once', ReplacedLineCount('a;' + NL + 'a;' + NL, 'a;' + NL) = 1);
end;

{ ---- the volatile job ---- }

procedure TestVolatileJob;
var
  VState: TFrhState;
  VReason, VOut, VWant, VEdited, VHashed, VWithAfter: string;
begin
  VWant := FormUnit(L(['begin', '  x := 1;']) + RenderVolatileRegion(REGION_ID, Indented(CALC_A), '  ', NL) + L(['end;']));
  VOut := Apply(FormUnit(L(['begin', '  x := 1;', 'end;'])), Job(CALC_A, True), VState, VReason);
  Check('V1 a volatile region is inserted at the END of the handler', VState = fhsInserted, VReason);
  CheckText('V1 text', VOut, VWant);
  VOut := Apply(VWant, Job(CALC_A, True), VState, VReason);
  Check('V2 a second run changes nothing', (VState = fhsUnchanged) and (VOut = VWant), VReason);
  VEdited := VWant.Replace('tA.AsFloat := 1;', 'tA.AsFloat := 99; // mine');
  VOut := Apply(VEdited, Job(CALC_A, True), VState, VReason);
  Check('V3 a hand edit inside the volatile region is overwritten', (VState = fhsUpdated) and (VOut = VWant), VReason + ' ' + VOut);
  CheckText('V3 notes: the replaced line is counted', GNotes, 'volatile: 1 hand-edited lines replaced (the backup keeps them)');
  VOut := Apply(VWant, Job(CALC_B, True), VState, VReason);
  Check('V4 a new repository body rewrites the region', (VState = fhsUpdated) and ContainsStr(VOut, 'tA.AsFloat := 2;') and not ContainsStr(VOut, 'tA.AsFloat := 1;'), VReason);
  VWithAfter := VWant.Replace(L(['  {$ENDREGION ''DLFR tblA.OnCalcFields''}', 'end;']),
    L(['  {$ENDREGION ''DLFR tblA.OnCalcFields''}', '  if tA.AsFloat > 9 then', '    tA.AsFloat := 9;', 'end;']));
  VOut := Apply(VWithAfter, Job(CALC_B, True), VState, VReason);
  Check('V5 hand code before and after the region survives a rewrite', (VState = fhsUpdated) and ContainsStr(VOut, '  x := 1;' + NL)
    and ContainsStr(VOut, '  {$ENDREGION ''DLFR tblA.OnCalcFields''}' + NL + '  if tA.AsFloat > 9 then' + NL + '    tA.AsFloat := 9;' + NL + 'end;'), VOut);
  VHashed := FormUnit(L(['begin', '  x := 1;']) + RenderDlfrRegion(REGION_ID, Indented(CALC_A), '  ', NL) + L(['end;']));
  VOut := Apply(VHashed, Job(CALC_A, False), VState, VReason);
  Check('V6 control: gen-handlers keeps its hashed region', (VState = fhsUnchanged) and (VOut = VHashed), VReason);
  VOut := Apply(VHashed, Job(CALC_A, True), VState, VReason);
  Check('V7 a hashed region of the same id is converted to volatile', (VState = fhsUpdated) and (VOut = VWant), VReason + ' ' + VOut);
  CheckText('V7 notes', GNotes, 'converted: the hashed region is volatile now');
  VEdited := VHashed.Replace('tA.AsFloat := 1;', 'tA.AsFloat := 5;');
  VOut := Apply(VEdited, Job(CALC_A, True), VState, VReason);
  Check('V8 a hand-edited hashed region is refused, not converted', (VState = fhsRefused) and (VOut = VEdited)
    and ContainsText(VReason, 'hand-edited') and ContainsText(VReason, 'not converted'), VReason);
  VOut := Apply(VWant, Job(CALC_B, False), VState, VReason);
  Check('V9 gen-handlers skips a handler that holds a volatile region (no second region)', (VState = fhsSkipped) and (VOut = VWant)
    and ContainsText(VReason, 'volatile'), VReason);
  VOut := Apply(FormUnit(L(['begin', '  x := 1;', 'end;'])), Job(CALC_A, False), VState, VReason);
  Check('V10 control: gen-handlers still inserts a hashed region where there is none', (VState = fhsInserted)
    and ContainsStr(VOut, 'DLFR tblA.OnCalcFields hash=') and not ContainsStr(VOut, 'volatile'), VReason);
  Check('V13 the content of a hashed region about to be converted is not hand code (K7b)',
    not HandlerHoldsCode(VHashed, 'u1.pas', Job(CALC_A, True), 'tA.AsFloat := 1;'));
  Check('V14 control: the same statement written by hand outside the region is',
    HandlerHoldsCode(VHashed.Replace('  x := 1;', '  tA.AsFloat := 1;'), 'u1.pas', Job(CALC_A, True), 'tA.AsFloat := 1;'));
  VOut := Apply(VWant, Job('', True), VState, VReason);
  Check('V11 nothing left in the repository: the volatile region is reported, not deleted', (VState = fhsRefused) and (VOut = VWant), VReason);
  VOut := Apply(FormUnit(L(['begin', 'end;'])).Replace('TfrmA.tblACalcFields', 'TfrmA.Other'), Job(CALC_A, True), VState, VReason);
  Check('V12 a handler that does not exist is refused, never created', (VState = fhsRefused) and not ContainsStr(VOut, 'REGION'), VReason);
end;

procedure Run(const pTests: array of TProc);
var
  VTest: TProc;
begin
  for VTest in pTests do
    try
      VTest();
    except
      on E: Exception do
        Check('no exception', False, E.ClassName + ': ' + E.Message);
    end;
end;

begin
  Run([TestRegions, TestVolatileJob]);
  Writeln(Format('Summary: pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    Halt(1);
end.
