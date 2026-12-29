unit DLT.V311guiconv.UnitHarvest;

/// <summary>Paste on the tab Unit Rules: used units from copied text and from copied files, each with its state in the destination project.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-unit-harvest.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>Paste on the tab Unit Rules: used units from copied text and from copied files, each with its state in the destination project.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiUnitHarvestTest = class(TGuiFixture)
  strict private
    procedure HeldClipboard(pEd: TGuiEditor; pButton: HWND);
    procedure LateUnit(pEd: TGuiEditor; pButton, pList: HWND);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    /// <summary>It copies and pastes.</summary>
    /// <returns>True.</returns>
    function NeedsClipboard: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311UnitHarvestCheck(const pId: string);
  end;

implementation

uses
  Winapi.Messages,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Clip,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..20] of string = (
    'main.window', 'unitrules.has.paste.button', 'dest.edit.found', 'dest.enter.commits', 'paste.adds.rows', 'paste.row.nosuch',
    'paste.row.nosuch.status', 'paste.row.forms.status', 'paste.row.local.not.listed', 'paste.status.clean', 'paste.text.no.filelist.row',
    'filelist.row.fileonly', 'filelist.status.one.file', 'busy.clipboard.held', 'busy.no.dialog', 'busy.status.error', 'late.before.missing',
    'late.after.not.listed', 'findmissing.found', 'late.after.project', 'local.project.when.all.listed');

function TV311GuiUnitHarvestTest.NeedsClipboard: Boolean;
begin
  Result:= True;
end;

const
  COL_KIND = 0;
  COL_OLD = 1;
  COL_STATE = 4;
  SOURCE_ONLY = 'FileOnlyXyz'; // named only in the copied file
  EMPTY_UNIT = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  DEST_PROJECT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10'    <FrameworkType>VCL</FrameworkType>'#13#10'    <Base>True</Base>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10'    <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#13#10'    <AppType>Application</AppType>'#13#10 +
    '    <MainSource>Dest.dpr</MainSource>'#13#10'  </PropertyGroup>'#13#10'  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_Namespace>System;Xml;Data;Datasnap;Web;Soap;Vcl;Winapi;$(DCC_Namespace)</DCC_Namespace>'#13#10'  </PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10'    <DCCReference Include="Local.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;

{ Kind and state of the row of a unit; '' = not listed. }
function RowOf(pList: HWND; const pUnit: string): string;
begin
  Result:= '';
  var Old: TArray<string>:= TGuiWin.Column(pList, COL_OLD);
  for var I: Integer:= 0 to High(Old) do
    if Old[I] = pUnit then Exit(TGuiWin.Column(pList, COL_KIND)[I] + ' ' + TGuiWin.Column(pList, COL_STATE)[I]);
end;

{ Presses Paste and waits for the status line it writes. }
function Paste(pEd: TGuiEditor; pButton: HWND): string;
begin
  var Before: string:= pEd.Status;
  TGuiWin.Click(pButton);
  pEd.Wait(SLOW_SEC,
    function: Boolean
    begin
      Result:= ((pEd.Status <> Before) and not pEd.Status.StartsWith('Loading unit lists')) or (pEd.WaitCls(CLS_DIALOG, 0) <> 0);
    end);
  Result:= pEd.Status;
end;

{ The edit beside the button "..." in the row of the destination: the only such pair in a plain panel. }
function DestEdit(pMain: HWND): HWND;
begin
  for var B: HWND in TGuiWin.Find(pMain, 'TButton', '...') do
    if TGuiWin.Cls(GetParent(B)) = 'TPanel' then
      for var E: HWND in TGuiWin.Find(GetParent(B), 'TEdit') do Exit(E);
  Result:= 0;
end;

procedure TV311GuiUnitHarvestTest.HeldClipboard(pEd: TGuiEditor; pButton: HWND);
begin
  if not Check('busy.clipboard.held', not Planted('notheld') and OpenClipboard(0)) then Exit;
  var Line: string;
  try
    if Planted('free') then CloseClipboard;
    Line:= Paste(pEd, pButton);
  finally
    CloseClipboard;
  end;
  if Planted('dialog') then
  begin
    pEd.Menu('File|Open...');
    pEd.WaitCls(CLS_DIALOG, STEP_SEC);
  end;
  Check('busy.no.dialog', pEd.WaitCls(CLS_DIALOG, 0) = 0, pEd.Forms);
  Check('busy.status.error', Match(Line, '^\[!\] Paste:.*clipboard open'), Line);
end;

procedure TV311GuiUnitHarvestTest.LateUnit(pEd: TGuiEditor; pButton, pList: HWND);
begin
  TGuiClip.SetText('uses LateUnit;');
  var Line: string:= Paste(pEd, pButton);
  Check('late.before.missing', RowOf(pList, 'LateUnit') = '(used) MISSING', RowOf(pList, 'LateUnit') + ' status: ' + Line);
  if not Planted('nolate') then Put('dest\LateUnit.pas', Format(EMPTY_UNIT, ['LateUnit']));
  Line:= Paste(pEd, pButton);
  pEd.Idle;
  Check('late.after.not.listed', RowOf(pList, 'LateUnit') = '', RowOf(pList, 'LateUnit') + ' status: ' + Line);
  { without the filter every row shows }
  var Boxes: TWnds:= TGuiWin.Find(pEd.Main, 'TCheckBox', 'Find missing');
  if not Check('findmissing.found', Length(Boxes) = 1, Format('found=%d', [Length(Boxes)])) then Exit;
  TGuiWin.Click(Boxes[0]);
  pEd.Wait(STEP_SEC,
    function: Boolean
    begin
      Result:= RowOf(pList, 'Local') <> '';
    end);
  Check('late.after.project', RowOf(pList, 'LateUnit') = '(used) project', RowOf(pList, 'LateUnit'));
  Check('local.project.when.all.listed', RowOf(pList, 'Local') = '(used) project', RowOf(pList, 'Local'));
end;

procedure TV311GuiUnitHarvestTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Dest: string:= Put('dest\Dest.dproj', DEST_PROJECT);
  Put('dest\Dest.dpr', 'program Dest;'#13#10#13#10'uses'#13#10'  Local in ''Local.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  Put('dest\Local.pas', Format(EMPTY_UNIT, ['Local']));
  var Source: string:= Put('src\Src.pas', 'unit Src;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Local, Forms, NoSuchUnitXyz, ' + SOURCE_ONLY + ';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var Ed: TGuiEditor:= TGuiEditor.Create(['--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    Ed.ShowTab('Unit Rules');
    var Button: TWnds:= TGuiWin.FindShown(Ed.Main, 'TButton', 'Paste');
    if not Check('unitrules.has.paste.button', Length(Button) = 1, Format('found=%d', [Length(Button)])) then Exit;
    var Edit: HWND:= DestEdit(Ed.Main);
    if not Check('dest.edit.found', Edit <> 0) then Exit;
    TGuiWin.SetText(Edit, if Planted('nodest') then '' else Dest);
    var Before: string:= Ed.Status;
    PostMessage(Edit, WM_CHAR, VK_RETURN, 0);
    Ed.WaitNewStatus(Before, if Planted('nodest') then ABSENT_SEC else STEP_SEC);
    Ed.Idle;
    Check('dest.enter.commits', Ed.Status.StartsWith('Destination: Dest.dproj (win64).'), Ed.Status);

    if Planted('unuse') then
    begin
      Ed.Menu('Uses Units|Remove unit');
      Ed.PickTyped('Remove unit (#unuse)', 'NoSuchUnitXyz');
      Ed.Idle;
    end;
    TGuiClip.SetText(if Planted('plainlist') then 'Local, Forms, NoSuchUnitXyz' else if Planted('sourceintext') then 'uses Local, Forms, NoSuchUnitXyz, FileOnlyXyz;' else 'uses Local, Forms, NoSuchUnitXyz;');
    var Line: string:= Paste(Ed, Button[0]);
    Ed.Idle;
    var List: HWND:= 0;
    for var H: HWND in TGuiWin.Find(Ed.Main, 'TListView') do
      if RowOf(H, 'NoSuchUnitXyz') <> '' then List:= H;
    if not Check('paste.adds.rows', (List <> 0) and (TGuiWin.RowCount(List) >= 2), Line + ' ' + Ed.Forms) then Exit;
    var Listed: string:= string.Join(', ', TGuiWin.Column(List, COL_OLD));
    Check('paste.row.nosuch', RowOf(List, 'NoSuchUnitXyz').StartsWith('(used) '), Listed);
    Check('paste.row.nosuch.status', RowOf(List, 'NoSuchUnitXyz').EndsWith(' MISSING'), RowOf(List, 'NoSuchUnitXyz'));
    Check('paste.row.forms.status', RowOf(List, 'Forms').EndsWith(' via scope -> Vcl.Forms'), RowOf(List, 'Forms'));
    Check('paste.row.local.not.listed', RowOf(List, 'Local') = '', Listed);
    Check('paste.status.clean', Line = 'Pasted text: 3 used unit(s), 3 new; 3 in the list.', Line);
    Check('paste.text.no.filelist.row', RowOf(List, SOURCE_ONLY) = '', Listed);

    TGuiClip.SetFile(if Planted('nofile') then Dest else Source);
    Line:= Paste(Ed, Button[0]);
    Ed.Idle;
    Check('filelist.row.fileonly', RowOf(List, SOURCE_ONLY) = '(used) MISSING', RowOf(List, SOURCE_ONLY) + ' status: ' + Line);
    Check('filelist.status.one.file', Line = '1 source file(s): 4 used unit(s), 1 new; 4 in the list.', Line);
    HeldClipboard(Ed, Button[0]);
    LateUnit(Ed, Button[0], List);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiUnitHarvestTest.V311UnitHarvestCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311UnitHarvestCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiUnitHarvestTest);

end.