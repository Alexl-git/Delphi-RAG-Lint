unit DLT.T5cs1.V152FuscopeMenu;

/// <summary>Twin of run_v152_FUSCOPE_menu.ps1: the IDE Find Usages submenu (main menu and editor right-click) has the four scopes This symbol / Project / Group / Everywhere in that order, the unit is in the package, the editor menu nests a row with an EditorParent, and the Find Usages panel has the same four-scope combo and hands the scope (and the caret) to the engine. SOURCE guard over src\delphi-plugin.</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1. Pure source-text reads (no engine). Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FUSCOPE_menu.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1V152FuscopeMenuTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152FuscopeMenuCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T5cs1.Common;

const
  ID_01 = 'P0 the command table declares EditorParent';
  ID_02 = 'C1 the unit is in the .dpk and the .dproj';
  ID_03 = 'C2 four rows, captions in menu order';
  ID_04 = 'C3 the ids sort in menu order (the table sorts by Id)';
  ID_05 = 'C4 main menu: under drag-lint > Find Usages; editor: drag-lint > Find Usages';
  ID_06 = 'C5 the four clicks ask the panel in symbol / project / group / everywhere';
  ID_07 = 'E1 the editor menu nests an EditorParent row (own category + .Items)';
  ID_08 = 'E2 the registry path names the editor submenu';
  ID_09 = 'F1 the panel has the four-scope combo';
  ID_10 = 'F2 the dock tab width switch is the scope switch';
  ID_11 = 'F3 the CLI query passes --scope and the caret';
  ID_12 = 'F4 the LSP query is scoped';
  ID_13 = 'F5 Find Usages from the menu / Ctrl+Alt+F binds at the caret';

  MIN_CARET_BINDS = 3;

procedure TDLT5cs1V152FuscopeMenuTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Table: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.Cmd152.pas');
  var Cmd: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.Cmd.FindUsagesScope.pas');
  var Menu: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.EditorLocalMenu.pas');
  var Form: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.UsagesForm.pas');
  var Query: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.UsagesQuery.pas');
  FRec.Add(ID_01, C4Rx(Table, 'EditorParent\s*:\s*string'));
  FRec.Add(ID_02, C4Rx(TT5.Src('src\delphi-plugin\dclDragLintWizard.dpk'), 'DragLint\.Plugin\.Cmd\.FindUsagesScope in')
    and C4Rx(TT5.Src('src\delphi-plugin\dclDragLintWizard.dproj'), 'DragLint\.Plugin\.Cmd\.FindUsagesScope\.pas'));
  var Caps: string:= '';
  for var M: TMatch in TRegEx.Matches(Cmd, '\.Caption:=\s*''([^'']+)''') do
    Caps:= Caps + (if Caps = '' then '' else '|') + TT5.GrpI(M, 1);
  FRec.Add(ID_03, Caps = 'This symbol|Project|Group|Everywhere', 'captions=' + Caps);
  var Ids: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(Cmd, '\.Id:=\s*''([^'']+)''') do
    Ids:= Ids + [TT5.GrpI(M, 1)];
  var Sorted: TArray<string>:= Copy(Ids);
  TArray.Sort<string>(Sorted, TComparer<string>.Construct(
    function(const pA, pB: string): Integer
    begin
      Result:= CompareText(pA, pB);
    end));
  var Same: Boolean:= Length(Ids) = Length(Sorted);
  for var I: Integer:= 0 to Length(Ids) - 1 do
    if Ids[I] <> Sorted[I] then
      Same:= False;
  FRec.Add(ID_04, Same, 'ids sorted differ from table order');
  FRec.Add(ID_05, C4Rx(Cmd, 'PARENT_CAPTION = ''Find Usages''') and C4Rx(Cmd, 'ParentPath:= PARENT_CAPTION')
    and C4Rx(Cmd, 'EditorParent:= PARENT_CAPTION') and C4Rx(Cmd, 'csMainMenu, csEditorContext'));
  FRec.Add(ID_06, C4Rx(Cmd, 'FindUsagesIn\(''symbol''\)') and C4Rx(Cmd, 'FindUsagesIn\(''project''\)')
    and C4Rx(Cmd, 'FindUsagesIn\(''group''\)') and C4Rx(Cmd, 'FindUsagesIn\(''everywhere''\)'));
  FRec.Add(ID_07, C4Rx(Menu, 'Rows\[i\]\.EditorParent') and C4Rx(Menu, '\+ ''\.Items'''));
  FRec.Add(ID_08, C4Rx(Table, 'pCommand\.EditorParent'));
  FRec.Add(ID_09, C4Rx(Form, 'FScopeCombo\.Items\.Add\(''This symbol''\)[\s\S]*''Project''[\s\S]*''Group''[\s\S]*''Everywhere'''));
  FRec.Add(ID_10, C4Rx(Form, 'Combo\.Items\.Add\(''This symbol''') and not C4Rx(Form, 'Combo\.Items\.Add\(''Very wide''\)'));
  FRec.Add(ID_11, C4Rx(Form, ''' --scope '' \+ FScope') and C4Rx(Form, '--in "%s" --line %d --col %d'));
  FRec.Add(ID_12, C4Rx(Form, 'UsagesLspScopedParams\(') and C4Rx(Query, 'AddPair\(''scope'''));
  FRec.Add(ID_13, TT5.CsCount(Form, 'SetPositionFromCaret;') >= MIN_CARET_BINDS);
end;

procedure TDLT5cs1V152FuscopeMenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1V152FuscopeMenuTest.T1V152FuscopeMenuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152FuscopeMenuCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11, ID_12, ID_13]);
  TDUnitX.RegisterTestFixture(TDLT5cs1V152FuscopeMenuTest);

end.
