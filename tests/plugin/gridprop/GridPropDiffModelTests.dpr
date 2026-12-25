program GridPropDiffModelTests;

{ Console test runner (no DUnitX) of the Write to Grid diff dialog (drag-lint 1.62 lane GRIDPROP):
  DragLint.Plugin.GridPropDiff.Model on plans PlanGridWrite makes of the gridwrite / gridviews fixtures, and the dialog
  DragLint.Plugin.GridPropDiff.Form built without showing it.
  P10: for every tick combination of the property rows, the DFM text the model composes from the ticked hunks equals,
  line for line, the object as ApplyGridWrite writes it (no engine run per tick, and no drift between the two).
  One PASS/FAIL line per case, a summary line, exit code 1 on any failure.
  Usage: GridPropDiffModelTests.exe [repo root] }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.IOUtils,
  Vcl.Forms,
  Vcl.ComCtrls,
  DRagLint.FieldRepo.ChangeSet in '..\..\..\src\sql\DRagLint.FieldRepo.ChangeSet.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.Core.Encoding in '..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.FieldRepo.DfmWrite in '..\..\..\src\sql\DRagLint.FieldRepo.DfmWrite.pas',
  DRagLint.FieldRepo.GridCopy in '..\..\..\src\sql\DRagLint.FieldRepo.GridCopy.pas',
  DRagLint.FieldRepo.GridModel in '..\..\..\src\sql\DRagLint.FieldRepo.GridModel.pas',
  DRagLint.FieldRepo.GridWrite.Untangle in '..\..\..\src\sql\DRagLint.FieldRepo.GridWrite.Untangle.pas',
  DRagLint.FieldRepo.GridWrite in '..\..\..\src\sql\DRagLint.FieldRepo.GridWrite.pas',
  DRagLint.FieldRepo.DfmReadSelection in '..\..\..\src\sql\DRagLint.FieldRepo.DfmReadSelection.pas',
  DragLint.Plugin.FieldSelectModel in '..\..\..\src\delphi-plugin\DragLint.Plugin.FieldSelectModel.pas',
  DragLint.Plugin.GridPropDiff.Model in '..\..\..\src\delphi-plugin\DragLint.Plugin.GridPropDiff.Model.pas',
  DragLint.Plugin.GridPropDiff.Form in '..\..\..\src\delphi-plugin\DragLint.Plugin.GridPropDiff.Form.pas';

const
  NL = #13#10;
  MAX_COMBO_ROWS = 8;
  QTY_EDITOR = '        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Width = 64' + NL;
  QTY_LINES = '        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Properties.ValueType = vtFloat' + NL
    + '        Properties.MaxValue = 10.000000000000000000' + NL + '        Width = 64' + NL;

var
  GPass, GFail: Integer;
  GRoot: string;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pOk then 'PASS ' else 'FAIL ', pName, if pOk or (pDetail = '') then '' else ' -- ' + pDetail);
end;

function Text(const pBytes: TBytes): string;
begin
  Result := TEncoding.ANSI.GetString(pBytes);
end;

function LoadForm(const pDir, pBase: string): TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := TPath.Combine(TPath.Combine(GRoot, 'tests\fixtures\fieldrepo\' + pDir), pBase + '.dfm');
  Result.DfmBytes := TFile.ReadAllBytes(Result.DfmFile);
  Result.UnitFile := ChangeFileExt(Result.DfmFile, '.pas');
  Result.UnitBytes := TFile.ReadAllBytes(Result.UnitFile);
end;

function FormWith(const pForm: TGridCopyForm; const pFrom, pTo: string): TGridCopyForm;
begin
  Result := pForm;
  Result.DfmBytes := TEncoding.ANSI.GetBytes(Text(pForm.DfmBytes).Replace(pFrom, pTo));
end;

function Row(const pField, pCaption: string; pWidth: Integer): TGridWriteRow;
begin
  Result := Default(TGridWriteRow);
  Result.FieldName := pField;
  Result.Kind := frkData;
  Result.Caption := pCaption;
  Result.Width := pWidth;
  Result.CaptionSource := if pCaption <> '' then 'DL_FIELDS_INFO.DISPLAY_LABEL' else '';
  Result.WidthSource := if pWidth > 0 then 'DL_FIELDS_INFO.DISPLAY_WIDTH' else '';
end;

function Stored(const pField, pCaption: string; pWidth: Integer; const pClass, pEditor: string): TGridWriteRow;
begin
  Result := Row(pField, pCaption, pWidth);
  Result.Stored := True;
  Result.EditorClass := pClass;
  Result.Editor := pEditor;
end;

{ PRICE with the TcxSpinEditProperties editor: written first, it makes the class one item of the form uses. }
function PriceRow: TGridWriteRow;
begin
  Result := Row('PRICE', 'Price', 72);
  Result.EditorClass := 'TcxSpinEditProperties';
  Result.Editor := 'Properties.ValueType = vtFloat';
end;

function Plan(const pForm: TGridCopyForm; const pView: string; const pRows: TArray<TGridWriteRow>;
  const pColumns: TArray<string>): TGridWritePlan;
var
  VRequest: TGridWriteRequest;
begin
  VRequest := Default(TGridWriteRequest);
  VRequest.View := pView;
  VRequest.TableName := 'ORDERS';
  VRequest.Rows := pRows;
  VRequest.Columns := pColumns;
  Result := PlanGridWrite(pForm, VRequest);
end;

{ The lines of an object block of a DFM, from the start of its first line to its `end`. }
function ObjectLines(const pBytes: TBytes; const pName: string): TArray<string>;
var
  VDoc: TDfmDocument;
  VAt, VFrom: Integer;
begin
  VDoc := TDfmDocument.Create(pBytes, 'x.dfm');
  try
    VAt := VDoc.FindObject(pName, '');
    if VAt < 0 then
      Exit(nil);
    VFrom := VDoc.Objects[VAt].Start;
    while (VFrom > 0) and not (pBytes[VFrom - 1] in [10, 13]) do
      Dec(VFrom);
    Result := TEncoding.ANSI.GetString(pBytes, VFrom, VDoc.Objects[VAt].Finish - VFrom).Replace(#13, '').Split([#10]);
  finally
    VDoc.Free;
  end;
end;

function Joined(const pLines: TArray<string>): string;
begin
  Result := string.Join('\n', pLines);
end;

{ P10: every combination of the property rows that are not blocked (single rows when there are many). }
procedure CheckComposed(const pName: string; const pPlan: TGridWritePlan);
var
  VModel: TGridPropDiffModel;
  VProps: TArray<Integer>;
  VRow: TGpdRow;
  VMask, VBit, VText, VCombos, VBad: Integer;
  VOut: TBytes;
  VWant, VGot, VDetail: string;
begin
  VModel := TGridPropDiffModel.Create(RenderGridWriteJson(pPlan));
  try
    VProps := nil;
    for VRow in VModel.Rows do
      if VRow.IsProperty and (VRow.Blocked = '') then
        VProps := VProps + [VRow.Id]
      else if not VRow.IsProperty then
        VModel.SetTicked(VRow.Id, False); // a new column is its own object (empty Before, one hunk); a TDBGrid's new items are not in the grid's text
    VBad := 0;
    VCombos := 0;
    VDetail := '';
    for VMask := 0 to (1 shl (if Length(VProps) > MAX_COMBO_ROWS then MAX_COMBO_ROWS else Length(VProps))) - 1 do
    begin
      VModel.SetAllTicked(VProps, False);
      for VBit := 0 to High(VProps) do
        if (VBit < MAX_COMBO_ROWS) and ((VMask shr VBit) and 1 = 1) then
          VModel.SetTicked(VProps[VBit], True);
      VOut := if Length(VModel.TickedIds) = 0 then pPlan.Form.DfmBytes else ApplyGridWrite(pPlan, VModel.TickedIds)[0].NewBytes;
      Inc(VCombos);
      for VText := 0 to High(VModel.Texts) do
      begin
        if Length(VModel.Texts[VText].Before) = 0 then
          Continue; // a new column: its block is the hunk itself
        VWant := Joined(ObjectLines(VOut, VModel.Texts[VText].ObjectName));
        VGot := Joined(VModel.AfterLines(VText));
        if VWant <> VGot then
        begin
          Inc(VBad);
          if VDetail = '' then
            VDetail := Format('mask %d, %s: model <%s> engine <%s>', [VMask, VModel.Texts[VText].ObjectName, VGot, VWant]);
        end;
      end;
    end;
    Check(Format('%s (%d property rows, %d combinations)', [pName, Length(VProps), VCombos]), (VBad = 0) and (VCombos > 1), VDetail);
  finally
    VModel.Free;
  end;
end;

procedure TestComposed;
var
  VForm, VViews, VAgain: TGridCopyForm;
  VBase: TGridWritePlan;
  VId: TGridWriteRow;
begin
  VForm := LoadForm('gridwrite', 'uGridWrite');
  CheckComposed('P10a caption + width + three editor lines of one column: composed = applied',
    Plan(FormWith(VForm, QTY_EDITOR, QTY_LINES), 'tvOrders', [Stored('QTY', 'Qty', 80, 'TcxSpinEditProperties',
    'Properties.ValueType = vtInteger' + NL + 'Properties.MinValue = 1.000000000000000000')], ['tvOrdersQTY']));
  VBase := Plan(VForm, 'tvOrders', [PriceRow], nil);
  VAgain := VForm;
  VAgain.DfmBytes := ApplyGridWrite(VBase, GridWriteDefaultIds(VBase))[0].NewBytes;
  VAgain := FormWith(VAgain, QTY_EDITOR, '        PropertiesClassName = ''TcxTextEditProperties''' + NL
    + '        Properties.MaxLength = 5' + NL + '        Width = 64' + NL);
  CheckComposed('P10b a class change (rows that require each other) next to a Caption row: composed = applied',
    Plan(VAgain, 'tvOrders', [Stored('QTY', 'Qty', 0, 'TcxSpinEditProperties', 'Properties.ValueType = vtFloat')], ['tvOrdersQTY']));
  CheckComposed('P10c TDBGrid: Title.Caption insert and Width update inside the Columns item: composed = applied',
    Plan(VForm, 'DBGrid1', [Row('ID', 'Id', 50), Row('QTY', 'Qty', 0)], ['ID']));
  VViews := LoadForm('gridviews', 'uGridPlace');
  VId := Stored('ID', 'Key', 44, '', '');
  VId.ContainerName := 'Band0';
  VId.ColIndex := 1;
  VId.RowIndex := 1;
  VId.Layout := 'Position.LineCount = 2';
  CheckComposed('P10d banded: Caption, Width, ColIndex, RowIndex, LineCount: composed = applied',
    Plan(VViews, 'bvOrders', [VId], ['bvOrdersID']));
end;

procedure TestModel;
var
  VForm, VAgain: TGridCopyForm;
  VBase, VPlan: TGridWritePlan;
  VModel: TGridPropDiffModel;
  VRow: TGpdRow;
  VClass, VLine, VInserts, VBlocked: Integer;
  VRaised: Boolean;
begin
  VForm := LoadForm('gridwrite', 'uGridWrite');
  VBase := Plan(VForm, 'tvOrders', [PriceRow], nil);
  VAgain := VForm;
  VAgain.DfmBytes := ApplyGridWrite(VBase, GridWriteDefaultIds(VBase))[0].NewBytes;
  VAgain := FormWith(VAgain, QTY_EDITOR, '        PropertiesClassName = ''TcxTextEditProperties''' + NL
    + '        Properties.MaxLength = 5' + NL + '        Width = 64' + NL);
  VPlan := Plan(VAgain, 'tvOrders', [Stored('QTY', 'Qty', 0, 'TcxSpinEditProperties', 'Properties.ValueType = vtFloat'),
    Row('NOTE', 'Note', 0)], ['tvOrdersQTY']);
  VModel := TGridPropDiffModel.Create('engine banner' + NL + RenderGridWriteJson(VPlan));
  try
    VClass := -1;
    VLine := -1;
    VInserts := 0;
    for VRow in VModel.Rows do
      if VRow.PropertyName = 'PropertiesClassName' then
        VClass := VRow.Id
      else if VRow.PropertyName = 'Properties.ValueType' then
        VLine := VRow.Id
      else if not VRow.IsProperty and VModel.Ticked(VRow.Id) then
        Inc(VInserts);
    Check('M1 the plan read: the new column ticked (ruling O1), the property rows unticked, the selection and the texts',
      (VInserts = 1) and (VClass > 0) and (VLine > 0) and not VModel.Ticked(VClass) and not VModel.Ticked(VLine)
      and (Length(VModel.Selection) = 1) and (Length(VModel.Texts) = 2) and (VModel.PlanId = VPlan.PlanId));
    VModel.SetTicked(VClass, True);
    Check('M2 ticking the class row ticks the line it requires', VModel.Ticked(VClass) and VModel.Ticked(VLine));
    VModel.SetTicked(VLine, False);
    Check('M3 unticking the line unticks the class row that requires it', not VModel.Ticked(VClass) and not VModel.Ticked(VLine));
    VModel.SetTicked(VLine, True);
    Check('M4 the --select text: the plan line, then the ticked ids',
      VModel.SelectFileText = '# plan ' + VPlan.PlanId + NL + '1' + NL + IntToStr(VClass) + NL + IntToStr(VLine) + NL, VModel.SelectFileText);
    Check('M5 a column page holds its property rows, the "New columns" page the inserts',
      (Length(VModel.IdsOfColumn('tvOrdersQTY')) = 3) and (Length(VModel.IdsOfColumn('')) = 1));
  finally
    VModel.Free;
  end;
  VPlan := Plan(VForm, 'tvOrders', [Stored('QTY', '', 0, 'TcxCalcEditProperties', 'Properties.Precision = 2')], ['tvOrdersQTY']);
  VModel := TGridPropDiffModel.Create(RenderGridWriteJson(VPlan));
  try
    VBlocked := 0;
    for VRow in VModel.Rows do
      if VRow.Blocked <> '' then
      begin
        VModel.SetTicked(VRow.Id, True);
        if not VModel.Ticked(VRow.Id) then
          Inc(VBlocked);
      end;
    Check('M6 a blocked row never ticks', VBlocked = 2);
  finally
    VModel.Free;
  end;
  VRaised := False;
  try
    TGridPropDiffModel.Create('no json here').Free;
  except
    on E: EGridPropDiffError do
      VRaised := True;
  end;
  Check('M7 an output without a plan is refused', VRaised);
end;

procedure TestDialog;
var
  VForm: TGridCopyForm;
  VPlan: TGridWritePlan;
  VModel: TGridPropDiffModel;
  VDialog: TGridPropDiffForm;
  VItem: TListItem;
  VI: Integer;
begin
  VForm := LoadForm('gridwrite', 'uGridWrite');
  VPlan := Plan(FormWith(VForm, QTY_EDITOR, QTY_LINES), 'tvOrders', [Stored('QTY', 'Qty', 80, 'TcxSpinEditProperties',
    'Properties.ValueType = vtInteger'), Row('NOTE', 'Note', 0)], ['tvOrdersQTY']);
  VModel := TGridPropDiffModel.Create(RenderGridWriteJson(VPlan));
  try
    VDialog := TGridPropDiffForm.CreateFor(nil, VModel);
    try
      Check('D1 the dialog loads its DFM: three tabs, every change in All changes, a page per column + New columns, Write 1',
        (VDialog.Pages.PageCount = 3) and (VDialog.ListAll.Items.Count = Length(VModel.Rows))
        and (VDialog.ColumnPages.PageCount = 2) and (VDialog.WriteButton.Caption = 'Write 1') and VDialog.WriteButton.Enabled,
        VDialog.WriteButton.Caption);
      VItem := nil;
      for VI := 0 to VDialog.ListAll.Items.Count - 1 do
        if VDialog.ListAll.Items[VI].SubItems[2] = 'Caption' then
          VItem := VDialog.ListAll.Items[VI];
      if VItem <> nil then
        VItem.Checked := True;
      Check('D2 ticking a row in All changes ticks the model, the column page and the Write count',
        (VItem <> nil) and VModel.Ticked(Integer(NativeInt(VItem.Data))) and (VDialog.WriteButton.Caption = 'Write 2')
        and VDialog.Lists[1].Items[0].Checked, VDialog.WriteButton.Caption);
      Check('D3 DFM text: Before is the column as the DFM has it, After shows the new Caption',
        VDialog.BeforeMemo.Lines.Text.Contains('Caption = ''Quantity''') and VDialog.AfterMemo.Lines.Text.Contains('Caption = ''Qty'''),
        VDialog.AfterMemo.Lines.Text);
      VDialog.UntickAllButtonClick(nil);
      Check('D4 Untick all on this page: nothing ticked, Write disabled', (Length(VModel.TickedIds) = 0)
        and not VDialog.WriteButton.Enabled and (VDialog.WriteButton.Caption = 'Write 0'));
    finally
      VDialog.Free;
    end;
  finally
    VModel.Free;
  end;
end;

procedure Run(const pName: string; pTest: TProc);
begin
  try
    pTest;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL ', pName, ' unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
end;

begin
  GRoot := if ParamCount >= 1 then ParamStr(1)
    else TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\..'));
  Run('TestComposed', TestComposed);
  Run('TestModel', TestModel);
  Run('TestDialog', TestDialog);
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
