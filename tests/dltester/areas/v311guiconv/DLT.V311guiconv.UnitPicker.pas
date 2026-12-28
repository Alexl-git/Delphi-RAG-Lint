unit DLT.V311guiconv.UnitPicker;

/// <summary>The window that picks a unit: both lists, the name and the search filter, Enter, Esc and OK.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-unit-picker.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>The window that picks a unit: both lists, the name and the search filter, Enter, Esc and OK.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiUnitPickerTest = class(TGuiFixture)
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311UnitPickerCheck(const pId: string);
  end;

implementation

uses
  Winapi.Messages,
  Winapi.Windows,
  System.Math,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..19] of string = (
    'main.window', 'main.has.pick.button', 'main.from-unit.combo', 'picker.opens', 'picker.controls', 'picker.project.loaded', 'picker.library.loaded',
    'filter.name.narrows.library', 'filter.name.narrows.project', 'filter.search.narrows.further', 'filter.search.invalid.ignored',
    'filter.exact.visible', 'accept.list.enter.closes', 'accept.list.enter.result', 'reopen.cached.fast', 'reopen.prefilled', 'cancel.esc.closes',
    'cancel.esc.unchanged', 'accept.ok.closes', 'accept.ok.typed.text');

  PICKER_CAPTION = 'From Unit: the unit to convert';
  CACHED_SEC = 10; // with a cached list; a load costs the delay below
  LOAD_MS = 20_000;
  ROW_PX = 6;

{ Polls the length of a list until it is what the filter must leave; the filter runs a moment after the last key. }
function Settled(pList: HWND; const pCond: TFunc<Integer, Boolean>): Integer;
begin
  var N: Integer:= 0;
  TGuiEditor.Wait(STEP_SEC,
    function: Boolean
    begin
      N:= TGuiWin.ListCount(pList);
      Result:= pCond(N);
    end);
  Result:= N;
end;

function NameBox(pPicker: HWND): HWND;
begin
  Result:= TGuiWin.First(TGuiWin.ByTop(TGuiWin.Find(pPicker, 'TEdit')));
end;

procedure TV311GuiUnitPickerTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  var Ed: TGuiEditor:= TGuiEditor.Create(['--project-db', Db]);
  try
    if not Check('main.window', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Pick: TWnds:= TGuiWin.Find(Ed.Main, 'TButton', if Planted('nobutton') then 'Pick!' else 'Pick...');
    if not Check('main.has.pick.button', Length(Pick) = 1, Format('found=%d', [Length(Pick)])) then Exit;
    { the box just left of the button }
    var Box: HWND:= 0;
    for var H: HWND in TGuiWin.ByLeft(TGuiWin.Find(Ed.Main, if Planted('nocombo') then 'TNoBox' else 'TComboBox')) do
      if (Abs(TGuiWin.Rect(H).Top - TGuiWin.Rect(Pick[0]).Top) < ROW_PX) and (TGuiWin.Rect(H).Left < TGuiWin.Rect(Pick[0]).Left) then Box:= H;
    Check('main.from-unit.combo', Box <> 0);

    if not Planted('noopen') then TGuiWin.Click(Pick[0]);
    var Picker: HWND:= Ed.WaitCaption(PICKER_CAPTION, STEP_SEC);
    if not Check('picker.opens', Picker <> 0, Ed.Forms) then Exit;
    var Edits: TWnds:= TGuiWin.ByTop(TGuiWin.Find(Picker, 'TEdit'));
    var Lists: TWnds:= TGuiWin.ByLeft(TGuiWin.Find(Picker, if Planted('nolists') then 'TNoBox' else 'TListBox'));
    if not Check('picker.controls', (Length(Edits) = 2) and (Length(Lists) = 2), Format('edits=%d lists=%d', [Length(Edits), Length(Lists)])) then Exit;
    var Prj: HWND:= Lists[0];
    var Lib: HWND:= Lists[1];
    var AllPrj: Integer:= TGuiWin.ListCount(Prj);
    var AllLib: Integer:= TGuiWin.ListCount(Lib);
    Check('picker.project.loaded', (AllPrj > 0) and TGuiWin.ListTexts(Prj)[0].StartsWith('FixU'), Format('project=%d', [AllPrj])); // a virtual list hands another process the first four letters only
    Check('picker.library.loaded', AllLib = TGuiStage.LibraryUnits, Format('library=%d, units in it=%d', [AllLib, TGuiStage.LibraryUnits]));

    if not Planted('nofilter') then TGuiWin.SetText(Edits[0], 'Grid');
    var ByName: Integer:= Settled(Lib,
      function(pN: Integer): Boolean
      begin
        Result:= pN < AllLib;
      end);
    Check('filter.name.narrows.library', InRange(ByName, 2, AllLib - 1), Format('library=%d of %d', [ByName, AllLib]));
    Check('filter.name.narrows.project', TGuiWin.ListCount(Prj) < AllPrj, Format('project=%d of %d', [TGuiWin.ListCount(Prj), AllPrj]));

    if not Planted('nosearch') then TGuiWin.SetText(Edits[1], 'cx*');
    var Both: Integer:= Settled(Lib,
      function(pN: Integer): Boolean
      begin
        Result:= pN < ByName;
      end);
    Check('filter.search.narrows.further', InRange(Both, 1, ByName - 1), Format('library=%d (was %d)', [Both, ByName]));

    TGuiWin.SetText(Edits[1], if Planted('goodsearch') then 'cx*' else '[cx');
    var Bad: Integer:= Settled(Lib,
      function(pN: Integer): Boolean
      begin
        Result:= pN = ByName;
      end);
    Check('filter.search.invalid.ignored', Bad = ByName, Format('library=%d (name only=%d)', [Bad, ByName]));

    TGuiWin.SetText(Edits[1], '');
    TGuiWin.SetText(Edits[0], if Planted('otherunit') then 'No.Such.Unit' else 'System.SysUtils');
    var Exact: Integer:= Settled(Lib,
      function(pN: Integer): Boolean
      begin
        Result:= pN = 1;
      end);
    Check('filter.exact.visible', Exact >= 1, Format('library=%d', [Exact]));
    SendMessage(Lib, LB_SETCURSEL, 0, 0);
    if not Planted('noenter') then TGuiWin.Key(Lib, VK_RETURN);
    Check('accept.list.enter.closes', Ed.WaitGone(Picker, STEP_SEC));
    Ed.Idle;
    Check('accept.list.enter.result', TGuiWin.Txt(Box) = 'System.SysUtils', 'box=' + TGuiWin.Txt(Box));

    { a second load would now cost twenty seconds }
    var Before: string:= TGuiWin.Txt(Box);
    TGuiStage.Slow('sql', LOAD_MS);
    var Clicked: UInt64:= GetTickCount64;
    TGuiWin.Click(Pick[0]);
    Picker:= Ed.WaitCaption(PICKER_CAPTION, STEP_SEC);
    var Took: Double:= (GetTickCount64 - Clicked) / MSecsPerSec;
    Check('reopen.cached.fast', (Picker <> 0) and (Took < CACHED_SEC) and (TGuiStage.Calls(if Planted('nocache') then 0 else Clicked) = nil),
      Format('%.1f s, engine calls: %d', [Took, Length(TGuiStage.Calls(Clicked))]));
    TGuiStage.Slow('none', 0);
    if Planted('noprefill') then TGuiWin.SetText(NameBox(Picker), '');
    Check('reopen.prefilled', TGuiWin.Txt(NameBox(Picker)) = Before, 'edit=' + TGuiWin.Txt(NameBox(Picker)));
    TGuiWin.SetText(NameBox(Picker), 'SHOULD.NOT.LAND');
    if Planted('land') then TGuiWin.Click(TGuiWin.Button(Picker, 'OK')) else if not Planted('noesc') then TGuiWin.Key(NameBox(Picker), VK_ESCAPE);
    Check('cancel.esc.closes', Ed.WaitGone(Picker, STEP_SEC));
    Ed.Idle;
    Check('cancel.esc.unchanged', TGuiWin.Txt(Box) = Before, 'box=' + TGuiWin.Txt(Box));

    if not Planted('nook') then TGuiWin.Click(Pick[0]);
    var Why: string:= Ed.PickTyped(PICKER_CAPTION, 'NotIndexed.Unit');
    Check('accept.ok.closes', Why = '', Why);
    Ed.Idle;
    Check('accept.ok.typed.text', TGuiWin.Txt(Box) = 'NotIndexed.Unit', 'box=' + TGuiWin.Txt(Box));
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiUnitPickerTest.V311UnitPickerCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311UnitPickerCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiUnitPickerTest);

end.