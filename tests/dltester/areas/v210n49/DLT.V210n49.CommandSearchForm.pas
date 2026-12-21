unit DLT.V210n49.CommandSearchForm;

/// <summary>Command search popup (2.1, N49 slice 3): the VCL form built in a plain host, and the menu-path runner.</summary>
/// <remarks>White-box on DragLint.Plugin.CommandSearchForm (no ToolsAPI). The form is never shown; keys go through
/// ProcessKey, the same routine the form's KeyDown calls. Category v210n49.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.CommandSearch;

type
  /// <summary>Popup tree, keys and RunMenuPath.</summary>
  [TestFixture]
  [Category('v210n49')]
  TDLTV210n49CommandSearchFormTest = class
  strict private
    FPicked: string;
    FClicks: Integer;
    FOffClicks: Integer;
    procedure CountClick(pSender: TObject);
    procedure CountOffClick(pSender: TObject);
    procedure OnPick(const pCommand: TDLCatalogCommand);
  public
    /// <summary>Typing 'ren' fills the tree: a small group open with its rows, then the flat hits.</summary>
    [Test] procedure Form_FilterFillsTree;
    /// <summary>A group of more than GROUP_OPEN_MAX rows starts collapsed; Right opens it, Left closes it.</summary>
    [Test] procedure Form_BigGroupCollapsedRightOpens;
    /// <summary>Down moves to the next visible row; Enter on a command row fires OnRun with that row.</summary>
    [Test] procedure Form_DownThenEnterRuns;
    /// <summary>Enter on a group row only toggles it: OnRun does not fire.</summary>
    [Test] procedure Form_EnterOnGroupDoesNotRun;
    /// <summary>Esc clears the text first; a second Esc closes (ModalResult mrCancel).</summary>
    [Test] procedure Form_EscClearsThenCloses;
    /// <summary>RunMenuPath clicks the leaf (ignoring '&amp;' and a missing '...'); a missing path or a disabled item
    /// gives False and clicks nothing.</summary>
    [Test] procedure RunMenuPath_ClicksOrReportsMissing;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Vcl.Menus,
  Vcl.Forms,
  Vcl.Controls,
  DragLint.Plugin.CommandSearchForm;

const
  JSON_SMALL = '{"menus":['
    + '{"path":"drag-lint > Refactor > &Rename Symbol...","group":"Refactoring","groupId":"refactoring"},'
    + '{"path":"drag-lint > Refactor > Extract Constant...","group":"Refactoring","groupId":"refactoring"},'
    + '{"path":"drag-lint > Search > Find Callers","group":"Search","groupId":"search"}]}';
  JSON_BIG = '{"menus":['
    + '{"path":"drag-lint > Refactor > Alpha Thing","group":"Refactoring","groupId":"refactoring"},'
    + '{"path":"drag-lint > Refactor > Beta Thing","group":"Refactoring","groupId":"refactoring"},'
    + '{"path":"drag-lint > Refactor > Gamma Thing","group":"Refactoring","groupId":"refactoring"},'
    + '{"path":"drag-lint > Refactor > Delta Thing","group":"Refactoring","groupId":"refactoring"}]}';

procedure TDLTV210n49CommandSearchFormTest.OnPick(const pCommand: TDLCatalogCommand);
begin
  FPicked:= pCommand.Caption;
end;

procedure TDLTV210n49CommandSearchFormTest.CountClick(pSender: TObject);
begin
  Inc(FClicks);
end;

procedure TDLTV210n49CommandSearchFormTest.CountOffClick(pSender: TObject);
begin
  Inc(FOffClicks);
end;

procedure TDLTV210n49CommandSearchFormTest.Form_FilterFillsTree;
var
  lForm: TDLCommandSearchForm;
  lFlat: Integer;
  lI: Integer;
begin
  lForm:= TDLCommandSearchForm.CreateSearch(nil, ParseCatalogJson(JSON_SMALL));
  try
    lForm.ApplyFilter('rename');
    Assert.IsTrue(lForm.Tree.Items.Count >= 1, 'tree is filled');
    lFlat:= 0;
    for lI:= 0 to lForm.Tree.Items.Count - 1 do
      if (lForm.Tree.Items[lI].Data <> nil) and (Pos('Rename Symbol', lForm.Tree.Items[lI].Text) = 1) then
        Inc(lFlat);
    Assert.IsTrue(lFlat >= 1, 'Rename Symbol is a command row');
    lForm.ApplyFilter('');
    Assert.AreEqual(0, lForm.Tree.Items.Count, 'empty text empties the tree');
    lForm.ApplyFilter('zzzzqq');
    Assert.AreEqual(0, lForm.Tree.Items.Count, 'no match, no rows (negative control)');
  finally
    lForm.Free;
  end;
end;

procedure TDLTV210n49CommandSearchFormTest.Form_BigGroupCollapsedRightOpens;
var
  lForm: TDLCommandSearchForm;
  lKey: Word;
begin
  lForm:= TDLCommandSearchForm.CreateSearch(nil, ParseCatalogJson(JSON_BIG));
  try
    lForm.ApplyFilter('refactoring');
    Assert.IsTrue(lForm.Tree.Items.Count >= 1);
    Assert.IsNull(lForm.Tree.Items[0].Data, 'first row is the group');
    Assert.IsFalse(lForm.Tree.Items[0].Expanded, 'four rows: collapsed');
    lForm.Tree.Items[0].Selected:= True;
    lForm.Edit.Text:= 'refactoring';
    lForm.Edit.SelStart:= Length(lForm.Edit.Text);
    lForm.Tree.Items[0].Selected:= True;
    lKey:= VK_RIGHT;
    lForm.ProcessKey(lKey, []);
    Assert.IsTrue(lForm.Tree.Items[0].Expanded, 'Right opens the group');
    Assert.AreEqual(0, Integer(lKey), 'key consumed');
    lForm.Edit.SelStart:= 0;
    lKey:= VK_LEFT;
    lForm.ProcessKey(lKey, []);
    Assert.IsFalse(lForm.Tree.Items[0].Expanded, 'Left closes the group');
  finally
    lForm.Free;
  end;
end;

procedure TDLTV210n49CommandSearchFormTest.Form_DownThenEnterRuns;
var
  lForm: TDLCommandSearchForm;
  lKey: Word;
begin
  FPicked:= '';
  lForm:= TDLCommandSearchForm.CreateSearch(nil, ParseCatalogJson(JSON_SMALL));
  try
    lForm.OnRun:= OnPick;
    lForm.ApplyFilter('find callers');
    lForm.Tree.Items[0].Selected:= True;
    if lForm.Tree.Items[0].Data = nil then
    begin
      lKey:= VK_DOWN;
      lForm.ProcessKey(lKey, []);
      Assert.IsNotNull(lForm.Tree.Selected.Data, 'Down reached a command row');
    end;
    lKey:= VK_RETURN;
    lForm.ProcessKey(lKey, []);
    Assert.AreEqual('Find Callers', FPicked, 'Enter ran the selected row');
    Assert.AreEqual(Integer(mrOk), Integer(lForm.ModalResult));
  finally
    lForm.Free;
  end;
end;

procedure TDLTV210n49CommandSearchFormTest.Form_EnterOnGroupDoesNotRun;
var
  lForm: TDLCommandSearchForm;
  lKey: Word;
begin
  FPicked:= '';
  lForm:= TDLCommandSearchForm.CreateSearch(nil, ParseCatalogJson(JSON_BIG));
  try
    lForm.OnRun:= OnPick;
    lForm.ApplyFilter('refactoring');
    lForm.Tree.Items[0].Selected:= True;
    lKey:= VK_RETURN;
    lForm.ProcessKey(lKey, []);
    Assert.AreEqual('', FPicked, 'group row: no run');
    Assert.IsTrue(lForm.Tree.Items[0].Expanded, 'group row toggled open');
  finally
    lForm.Free;
  end;
end;

procedure TDLTV210n49CommandSearchFormTest.Form_EscClearsThenCloses;
var
  lForm: TDLCommandSearchForm;
  lKey: Word;
begin
  lForm:= TDLCommandSearchForm.CreateSearch(nil, ParseCatalogJson(JSON_SMALL));
  try
    lForm.Edit.Text:= 'rename';
    Assert.IsTrue(lForm.Tree.Items.Count > 0, 'typing filtered');
    lKey:= VK_ESCAPE;
    lForm.ProcessKey(lKey, []);
    Assert.AreEqual('', lForm.Edit.Text, 'first Esc clears');
    Assert.AreEqual(0, lForm.Tree.Items.Count);
    Assert.AreEqual(Integer(mrNone), Integer(lForm.ModalResult), 'first Esc does not close');
    lKey:= VK_ESCAPE;
    lForm.ProcessKey(lKey, []);
    Assert.AreEqual(Integer(mrCancel), Integer(lForm.ModalResult), 'second Esc closes');
  finally
    lForm.Free;
  end;
end;

procedure TDLTV210n49CommandSearchFormTest.RunMenuPath_ClicksOrReportsMissing;
var
  lMenu: TMainMenu;
  lTop, lSub, lLeaf, lOff: TMenuItem;
begin
  FClicks:= 0;
  FOffClicks:= 0;
  lMenu:= TMainMenu.Create(nil);
  try
    lTop:= TMenuItem.Create(lMenu);
    lTop.Caption:= '&drag-lint';
    lMenu.Items.Add(lTop);
    lSub:= TMenuItem.Create(lMenu);
    lSub.Caption:= 'Refactor';
    lTop.Add(lSub);
    lLeaf:= TMenuItem.Create(lMenu);
    lLeaf.Caption:= '&Rename Symbol...';
    lLeaf.OnClick:= CountClick;
    lSub.Add(lLeaf);
    lOff:= TMenuItem.Create(lMenu);
    lOff.Caption:= 'Disabled One';
    lOff.Enabled:= False;
    lOff.OnClick:= CountOffClick;
    lSub.Add(lOff);
    Assert.IsTrue(RunMenuPath(lMenu.Items, 'drag-lint > Refactor > &Rename Symbol...'), 'exact path');
    Assert.AreEqual(1, FClicks);
    Assert.IsTrue(RunMenuPath(lMenu.Items, 'drag-lint > Refactor > Rename Symbol'), 'no ellipsis, no ampersand');
    Assert.AreEqual(2, FClicks);
    Assert.IsFalse(RunMenuPath(lMenu.Items, 'drag-lint > Refactor > Not Here'), 'missing leaf');
    Assert.IsFalse(RunMenuPath(lMenu.Items, 'other > Refactor > Rename Symbol'), 'missing top');
    Assert.IsFalse(RunMenuPath(lMenu.Items, 'drag-lint > Refactor'), 'a submenu is not a command');
    Assert.IsFalse(RunMenuPath(lMenu.Items, 'drag-lint > Refactor > Disabled One'), 'disabled item');
    Assert.AreEqual(0, FOffClicks);
    Assert.AreEqual(2, FClicks, 'nothing else was clicked');
  finally
    lMenu.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210n49CommandSearchFormTest);

end.
