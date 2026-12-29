unit DLT.V311guiconv.UnitRules;

/// <summary>The rules about units: derived from a new conversion, added, swapped for the selected row, from the popup menu, and nothing written on Cancel.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-unit-rules-toolbar.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The rules about units: derived from a new conversion, added, swapped for the selected row, from the popup menu, and nothing written on Cancel.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiUnitRulesTest = class(TGuiFixture)
  strict private
    procedure AddAndSwap(pEd: TGuiEditor);
    procedure Derive(pEd: TGuiEditor);
    procedure Popups(pEd: TGuiEditor);
    procedure SwapRows(pEd: TGuiEditor);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
    function NeedsModal: Boolean; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311UnitRulesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  KEY_MS = 300;
  CHECKS: array[0..42] of string = (
    'main.window', 'menubar.items', 'toolbar.gone', 'pickers.found', 'invoke.new-conversion', 'derive.unuse.from.unit', 'derive.use.to.unit',
    'derive.convert.present.once', 'derive.units.above.convert', 'derive.grid.loaded.new.block', 'invoke.derive', 'derive.button.idempotent',
    'invoke.use', 'use.picker', 'use.rule.written', 'invoke.swap', 'swap.old.picker', 'swap.replacements.picker', 'swap.multi.list',
    'swap.no.confirmation', 'swap.rule.written', 'unitlist.found', 'row.swap.invoke', 'row.swap.no.old.picker', 'row.swap.first', 'row.swap2.invoke',
    'row.swap.second.is.second.row', 'row.swap.first.rule', 'row.swap.second.merged', 'row.swap.no.replacement.as.old', 'row.swap.one.rule.per.old',
    'popup.shown', 'popup.swap.caption', 'popup.swap.picker', 'popup.swap.merged', 'popup.use.row.shown', 'popup.use.row.no.swap', 'popup.empty.shown',
    'popup.empty.no.error', 'popup.empty.nothing.row.bound', 'invoke.unuse', 'unuse.picker', 'unuse.cancel.nothing.written');

  COL_OLD = 1;
  COL_NEW = 2;
  LINKS_AT_LEAST = 6;
  DELETE_AT = 5; // the item Delete of the popup menu
  OLD_CAPTION = 'Unit swap: the OLD unit to replace';

function Swaps(const pRaw: string): string;
begin
  Result:= '';
  for var Line: string in pRaw.Split([#13#10]) do
    if Line.Contains('useswap') then Result:= Result + Line + ' / ';
end;

{ The names chosen in the picker for replacements: its lowest list. }
function ChosenIn(pPicker: HWND): string;
begin
  var Lists: TWnds:= TGuiWin.ByTop(TGuiWin.Find(pPicker, 'TListBox'));
  Result:= if Lists = nil then '' else string.Join(',', TGuiWin.ListTexts(Lists[High(Lists)]));
end;

{ Types one name and presses Enter; the key has been handled when a sent message comes back. }
procedure AddName(pPicker: HWND; const pName: string);
begin
  var Edit: HWND:= TGuiWin.First(TGuiWin.ByTop(TGuiWin.Find(pPicker, 'TEdit')));
  TGuiWin.SetText(Edit, pName);
  TGuiWin.Key(Edit, VK_RETURN);
  TGuiWin.Pause(200);
  TGuiWin.Txt(Edit);
end;

function Replace(pEd: TGuiEditor; const pOld, pNew: string): string;
begin
  var Picker: HWND:= pEd.WaitCaption('Replacements for ' + pOld, STEP_SEC);
  if Picker = 0 then Exit('no picker for the replacements of ' + pOld + ': ' + pEd.Forms);
  AddName(Picker, pNew);
  var Got: string:= ChosenIn(Picker);
  TGuiWin.Click(TGuiWin.Button(Picker, 'OK'));
  pEd.WaitGone(Picker, STEP_SEC);
  pEd.Idle;
  Result:= if Got = pNew then '' else Format('the list of replacements was "%s"', [Got]);
end;

{ Closes an open popup menu. }
procedure Escape(pEd: TGuiEditor; pMenu: HWND);
begin
  if pMenu = 0 then Exit;
  TGuiWin.Key(pMenu, VK_ESCAPE);
  pEd.WaitGone(pMenu, STEP_SEC);
end;

procedure TV311GuiUnitRulesTest.Derive(pEd: TGuiEditor);
begin
  var Classes: TWnds:= pEd.ClassBoxes;
  if not Check('pickers.found', Length(Classes) >= 2, Format('found=%d', [Length(Classes)])) then Exit;
  TGuiWin.SetText(Classes[0], 'Vcl.CheckLst.TCheckListBox');
  TGuiWin.SetText(Classes[1], 'cxCheckListBox.TcxCheckListBox');
  Check('invoke.new-conversion', pEd.Menu('Conversion|New Conversion'));
  pEd.WaitStatus('auto-matched|cancelled|not indexed', SLOW_SEC);
  pEd.Idle;
  if Planted('second') then
  begin
    pEd.Menu('Uses Units|Add unit...');
    pEd.PickTyped('Add unit (#use)', 'cxCheckListBox');
    pEd.Menu('Conversion|New Conversion');
    pEd.Answer('Yes', SLOW_SEC);
    pEd.Idle;
  end;
  var Raw: string:= pEd.Raw;
  Check('derive.unuse.from.unit', Match(Raw, '^#unuse Vcl\.CheckLst\s*$'), Flat(Raw));
  Check('derive.use.to.unit', Match(Raw, '^#use cxCheckListBox\s*$'), Flat(Raw));
  Check('derive.convert.present.once', Matches(Raw, '^#convert .*TCheckListBox') = 1, Flat(Raw));
  Check('derive.units.above.convert', Raw.Contains('#use cxCheckListBox') and (Raw.IndexOf('#use cxCheckListBox') < Raw.IndexOf('#convert')), Flat(Raw));
  { the links below the new line show that the grid holds the new block }
  Check('derive.grid.loaded.new.block', Matches(Raw.Substring(Raw.IndexOf('#convert')), '^#link ') >= LINKS_AT_LEAST, Flat(Raw));
  if Planted('derive') then
  begin
    var List: HWND:= pEd.UnitList('#use');
    TGuiWin.SelectRow(List, IndexText('cxCheckListBox', TGuiWin.Column(List, COL_NEW)));
    pEd.Menu('Uses Units|Delete unit rule');
    pEd.Idle;
    Raw:= pEd.Raw;
  end;
  var Before: string:= pEd.Status;
  Check('invoke.derive', pEd.Menu('Uses Units|Derive units'));
  pEd.WaitNewStatus(Before, ABSENT_SEC * 2);
  pEd.Idle;
  Check('derive.button.idempotent', pEd.Raw = Raw, Flat(pEd.Raw));
end;

procedure TV311GuiUnitRulesTest.AddAndSwap(pEd: TGuiEditor);
begin
  Check('invoke.use', pEd.Menu('Uses Units|Add unit...'));
  var Why: string:= pEd.PickTyped('Add unit (#use)', 'cxEdit');
  Check('use.picker', Why = '', Why);
  pEd.Idle;
  Check('use.rule.written', Match(pEd.Raw, '^#use cxEdit\s*$'), Flat(pEd.Raw));

  { no row selected: it asks for the old unit, then for the new ones }
  Check('invoke.swap', pEd.Menu('Uses Units|Swap...'));
  Why:= pEd.PickTyped(OLD_CAPTION, 'OldUnitA');
  Check('swap.old.picker', Why = '', Why);
  var Picker: HWND:= pEd.WaitCaption('Replacements for OldUnitA', STEP_SEC);
  if not Check('swap.replacements.picker', Picker <> 0, pEd.Forms) then Exit;
  AddName(Picker, 'NewUnitB');
  AddName(Picker, 'OldUnitA'); // refused: the unit to replace
  AddName(Picker, 'newunitb'); // refused: chosen before
  AddName(Picker, 'NewUnitC');
  Check('swap.multi.list', ChosenIn(Picker) = 'NewUnitB,NewUnitC', ChosenIn(Picker));
  TGuiWin.Click(TGuiWin.Button(Picker, 'OK'));
  if Planted('confirm') then
  begin
    pEd.WaitGone(Picker, STEP_SEC);
    pEd.Menu('File|New');
  end;
  Check('swap.no.confirmation', pEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) = 0, pEd.Forms);
  if Planted('confirm') then pEd.Answer('Cancel');
  pEd.Idle;
  Check('swap.rule.written', Match(pEd.Raw, '^#useswap OldUnitA -> NewUnitB, NewUnitC\s*$'), Swaps(pEd.Raw));
end;

procedure TV311GuiUnitRulesTest.SwapRows(pEd: TGuiEditor);
begin
  { the selected row is the old unit: the second swap must not take the replacement of the first }
  var List: HWND:= pEd.UnitList('#useswap');
  if not Check('unitlist.found', List <> 0) then Exit;
  TGuiWin.SelectRow(List, if Planted('norow') then -1 else IndexText('Vcl.CheckLst', TGuiWin.Column(List, COL_OLD)));
  var Command: string:= if Planted('norowmenu') then 'Uses Units|No such item' else 'Uses Units|Swap...';
  Check('row.swap.invoke', pEd.Menu(Command));
  Check('row.swap.no.old.picker', pEd.WaitCaption(OLD_CAPTION, ABSENT_SEC) = 0, pEd.Forms);
  if Planted('norow') then pEd.PickTyped(OLD_CAPTION, 'NewUnitB');
  var Why: string:= Replace(pEd, if Planted('norow') then 'NewUnitB' else 'Vcl.CheckLst', 'NewUnitX');
  Check('row.swap.first', Why = '', Why);
  List:= pEd.UnitList('#useswap');
  TGuiWin.SelectRow(List, IndexText(if Planted('norow') then 'Vcl.CheckLst' else 'OldUnitA', TGuiWin.Column(List, COL_OLD)));
  Check('row.swap2.invoke', pEd.Menu(Command));
  Why:= Replace(pEd, 'OldUnitA', 'NewUnitD');
  Check('row.swap.second.is.second.row', Why = '', Why);
  if Planted('oldagain') then
  begin
    TGuiWin.SelectRow(pEd.UnitList('#useswap'), -1);
    pEd.Menu(Command);
    pEd.PickTyped(OLD_CAPTION, 'NewUnitB');
    Replace(pEd, 'NewUnitB', 'NewUnitZ');
  end;
  if Planted('rowgone') then
  begin
    List:= pEd.UnitList('#useswap');
    TGuiWin.SelectRow(List, IndexText('OldUnitA', TGuiWin.Column(List, COL_OLD)));
    pEd.Menu('Uses Units|Delete unit rule');
    pEd.Idle;
  end;
  var Raw: string:= pEd.Raw;
  Check('row.swap.first.rule', Match(Raw, '^#useswap Vcl\.CheckLst -> NewUnitX\s*$'), Swaps(Raw));
  Check('row.swap.second.merged', Match(Raw, '^#useswap OldUnitA -> NewUnitB, NewUnitC, NewUnitD\s*$'), Swaps(Raw));
  Check('row.swap.no.replacement.as.old', not Match(Raw, '^#useswap NewUnit'), Swaps(Raw));
  Check('row.swap.one.rule.per.old', Matches(Raw, '^#useswap OldUnitA ') = 1, Swaps(Raw));
end;

procedure TV311GuiUnitRulesTest.Popups(pEd: TGuiEditor);
begin
  var List: HWND:= pEd.UnitList('#useswap');
  TGuiWin.SelectRow(List, -1);
  if not Planted('nopopup') then TGuiWin.ContextMenu(List, IndexText(if Planted('otherpopup') then 'OldUnitA' else 'Vcl.CheckLst', TGuiWin.Column(List, COL_OLD)));
  var Menu: HWND:= pEd.WaitCls(CLS_POPUP, STEP_SEC);
  if Check('popup.shown', Menu <> 0, pEd.Forms) then
  begin
    var Items: TArray<string>:= TGuiWin.PopupItems(Menu);
    Check('popup.swap.caption', (Items <> nil) and (Items[0] = 'Swap Vcl.CheckLst with...'), string.Join(' | ', Items));
    TGuiWin.Key(Menu, VK_DOWN);
    TGuiWin.Pause(KEY_MS); // the menu takes its keys one at a time
    TGuiWin.Key(Menu, VK_RETURN);
    var Why: string:= Replace(pEd, 'Vcl.CheckLst', 'NewUnitY');
    Check('popup.swap.picker', Why = '', Why);
    Check('popup.swap.merged', Match(pEd.Raw, '^#useswap Vcl\.CheckLst -> NewUnitX, NewUnitY\s*$'), Swaps(pEd.Raw));
  end;

  { a #use row has no old unit }
  List:= pEd.UnitList('#useswap');
  if not Planted('nopopup') then TGuiWin.ContextMenu(List, if Planted('oldrow') then IndexText('OldUnitA', TGuiWin.Column(List, COL_OLD)) else IndexText('cxEdit', TGuiWin.Column(List, COL_NEW)));
  Menu:= pEd.WaitCls(CLS_POPUP, STEP_SEC);
  if Check('popup.use.row.shown', Menu <> 0, pEd.Forms) then
    Check('popup.use.row.no.swap', TGuiWin.PopupItems(Menu)[0].StartsWith('[off] Swap'), string.Join(' | ', TGuiWin.PopupItems(Menu)));
  Escape(pEd, Menu);

  { below the rows: nothing about a row is enabled, and nothing fails }
  List:= pEd.UnitList('#useswap');
  TGuiWin.SelectRow(List, -1);
  TGuiWin.ContextMenu(List, if Planted('oldrow') then IndexText('OldUnitA', TGuiWin.Column(List, COL_OLD)) else -1);
  Menu:= pEd.WaitCls(CLS_POPUP, STEP_SEC);
  if Planted('opendialog') then
  begin
    Escape(pEd, Menu);
    pEd.Menu('File|Open...');
    pEd.Answer('No', STEP_SEC); // the book is not saved
    pEd.WaitCls(CLS_DIALOG, STEP_SEC);
  end;
  Check('popup.empty.no.error', pEd.WaitCls(CLS_DIALOG, 1) = 0, pEd.Forms);
  if Check('popup.empty.shown', TGuiWin.Shown(Menu), pEd.Forms) then
  begin
    var Items: TArray<string>:= TGuiWin.PopupItems(Menu);
    Check('popup.empty.nothing.row.bound', (Length(Items) > DELETE_AT) and Items[0].StartsWith('[off] Swap') and Items[DELETE_AT].StartsWith('[off] Delete'), string.Join(' | ', Items));
  end;
  Escape(pEd, Menu);
end;

function TV311GuiUnitRulesTest.NeedsModal: Boolean;
begin
  Result:= True; // a popup menu takes its keys only while it is visible
end;

procedure TV311GuiUnitRulesTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Ed: TGuiEditor:= TGuiEditor.Create(['--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Items: string:= TGuiWin.MenuCaptions(Ed.Main);
    Check('menubar.items', Items.Contains('File|Open...') and Items.Contains('Conversion|New Conversion') and Items.Contains('Conversion|Reindex project') and Items.Contains('Mapping|Auto-Match') and
      Items.Contains('Uses Units|Swap...') and Items.Contains('View|Theme') and Items.Contains('View|Work list'), Items);
    Check('toolbar.gone', TGuiWin.Find(Ed.Main, if Planted('toolbar') then 'TComboBox' else 'TToolBar') = nil);
    Derive(Ed);
    AddAndSwap(Ed);
    SwapRows(Ed);
    Popups(Ed);

    var Before: string:= Ed.Raw;
    Check('invoke.unuse', Ed.Menu('Uses Units|Remove unit'));
    var Picker: HWND:= Ed.WaitCaption('Remove unit (#unuse)', STEP_SEC);
    Check('unuse.picker', Picker <> 0, Ed.Forms);
    TGuiWin.SetText(TGuiWin.First(TGuiWin.ByTop(TGuiWin.Find(Picker, 'TEdit'))), 'NotThisUnit');
    TGuiWin.Click(TGuiWin.Button(Picker, if Planted('takeit') then 'OK' else 'Cancel'));
    Ed.WaitGone(Picker, STEP_SEC);
    Ed.Idle;
    Check('unuse.cancel.nothing.written', Ed.Raw = Before, Flat(Ed.Raw));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiUnitRulesTest.V311UnitRulesCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311UnitRulesCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiUnitRulesTest);

end.