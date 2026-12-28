unit DLT.V311guiconv.GlyphLink;

/// <summary>Links with a picture expression: the menu item, the dialog, the greyed book of an engine without support, and both lines kept byte for byte.</summary>
/// <remarks>Twin of src\tools\convrules-editor\tests\gui\drive-glyph-link.ps1: the same steps on the launched editor, the same checks under the same names.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V311guiconv.Editor;

type
  /// <summary>Links with a picture expression: the menu item, the dialog, the greyed book of an engine without support, and both lines kept byte for byte.</summary>
  [TestFixture]
  [Category('v311guiconv')]
  TV311GuiGlyphLinkTest = class(TGuiFixture)
  strict private
    procedure BadBook(pEd: TGuiEditor; const pBad: string);
    procedure CountBox(pEd: TGuiEditor);
    procedure MatchAndSave(pEd: TGuiEditor);
    procedure WithoutSupport(const pBook, pForm, pDb: string);
  protected
    /// <summary>The steps of the driver.</summary>
    procedure Drive; override;
  public
    /// <summary>Reports one check of the run.</summary>
    /// <param name="pId">Its name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V311GlyphLinkCheck(const pId: string);
  end;

implementation

uses
  Winapi.Messages,
  Winapi.Windows,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  DLT.T2c4.Common,
  DLT.V311guiconv.ConvertTab,
  DLT.V311guiconv.Stage,
  DLT.V311guiconv.Win;

const
  CHECKS: array[0..23] of string = (
    'glyph.fixture.index', 'glyph.main', 'glyph.menu.present', 'glyph.menu.disabled.no.rule', 'glyph.open.invoke', 'glyph.open.good',
    'glyph.rule.loaded', 'glyph.menu.enabled.rule', 'glyph.convert.book.listed', 'glyph.convert.book.greyed', 'glyph.convert.book.never.checked',
    'glyph.dialog.count.box.checked', 'glyph.automatch.invoke', 'glyph.automatch', 'glyph.saveas.invoke', 'glyph.saveas.written',
    'glyph.saveas.glink.exact', 'glyph.saveas.count.exact', 'glyph.saveas.no.duplicate', 'glyph.bad.open.invoke', 'glyph.bad.open',
    'glyph.bad.save.invoke', 'glyph.bad.save.error', 'glyph.exit');

  ITEM = 'Mapping|Glyph expression...';
  PICTURE_LINK = '#link OptionsImage.Glyph <- Glyph G[*/4], G[1/2]G[2/2] : AssignGraphic';
  COUNT_LINK = '#link OptionsImage.NumGlyphs <- Glyph G[count]';
  BAD_LINK = '#link OptionsImage.Glyph <- Glyph G[5/4] : AssignGraphic';
  HEAD = '// a book with picture links'#13#10'#convert Vcl.Buttons.TBitBtn -> cxButtons.TcxButton, cxButtons, dxCore'#13#10;
  TAIL = '#link Caption <- Caption'#13#10'#link Enabled <- Enabled'#13#10;
  PLAIN = HEAD + '#link OptionsImage.Glyph <- Glyph : AssignGraphic'#13#10'#link OptionsImage.NumGlyphs <- NumGlyphs'#13#10 + TAIL;
  PENDING = 'BitBtn-glyph.rules  (glyph links: engine support pending)';
  COL_NOTE = 7;
  FIRST_ROW = 60 or (31 shl 16); // a point in the first row of the grid
  BOX_X = 6;

{ How often a line, or the start of a line, stands in a file. }
function LineCount(const pPath, pLine: string; pWhole: Boolean): Integer;
begin
  Result:= 0;
  if not TFile.Exists(pPath) then Exit;
  for var Line: string in TFile.ReadAllLines(pPath) do
    if (Line = pLine) or (not pWhole and Line.StartsWith(pLine)) then Inc(Result);
end;

{ File > Open, with No to the question about changes. }
function OpenBook(pEd: TGuiEditor; const pPath: string): string;
begin
  if pEd.WaitCls(CLS_MESSAGE, ABSENT_SEC) <> 0 then pEd.Answer('No');
  Result:= pEd.OpenFrom(pPath);
  pEd.WaitStatus('^Loaded ' + ExtractFileName(pPath).Replace('.', '\.'), STEP_SEC);
end;

function BookItem(pBooks: HWND): string;
begin
  Result:= '';
  for var S: string in TGuiWin.ListTexts(pBooks) do
    if S.StartsWith('BitBtn-glyph.rules') then Result:= S;
end;

procedure TV311GuiGlyphLinkTest.WithoutSupport(const pBook, pForm, pDb: string);
begin
  if not Planted('support') then TGuiStage.Hide('glyph_stitch');
  try
    var Ed: TGuiEditor:= TGuiEditor.Create([pBook, '--form', pForm, '--project-db', pDb]);
    try
      Ed.Idle;
      var Tab: TConvertTab:= TConvertTab.Open(Ed);
      var Item: string:= BookItem(Tab.Books);
      Check('glyph.convert.book.greyed', Item = PENDING, string.Join(' | ', TGuiWin.ListTexts(Tab.Books)));
      { by the button, by the space bar and by a click on its box }
      Tab.CheckAll;
      var Row: Integer:= IndexText(Item, TGuiWin.ListTexts(Tab.Books));
      if not Planted('support') then
      begin
        SendMessage(Tab.Books, LB_SETCURSEL, Row, 0);
        SendMessage(Tab.Books, WM_CHAR, VK_SPACE, 0);
        var Height: Integer:= SendMessage(Tab.Books, LB_GETITEMHEIGHT, 0, 0);
        var Point: LPARAM:= ((Row * Height + Height div 2) shl 16) or BOX_X;
        SendMessage(Tab.Books, WM_LBUTTONDOWN, MK_LBUTTON, Point);
        SendMessage(Tab.Books, WM_LBUTTONUP, 0, Point);
      end;
      var Line: string:= Tab.Run;
      Check('glyph.convert.book.never.checked', Line.Contains('No rule book is checked.') and not JoinedColumn(Tab.Grid, COL_NOTE).Contains('support pending'), Line + ' ' + JoinedColumn(Tab.Grid, COL_NOTE));
    finally
      Ed.Free;
    end;
  finally
    TGuiStage.Hide('');
  end;
end;

procedure TV311GuiGlyphLinkTest.CountBox(pEd: TGuiEditor);
begin
  var Grid: HWND:= TGuiWin.First(TGuiWin.FindShown(pEd.Main, 'TStringGrid'));
  { the edits of the filter bar beside the grid; the second one is for the target }
  var Filters: TWnds:= nil;
  for var E: HWND in TGuiWin.ByLeft(TGuiWin.Find(pEd.Main, 'TEdit')) do
    if (Grid <> 0) and (GetParent(GetParent(GetParent(E))) = GetParent(Grid)) then Filters:= Filters + [E];
  var Text: string:= '';
  var Checked: Boolean:= False;
  if Length(Filters) >= 2 then
  begin
    TGuiWin.SetText(Filters[1], if Planted('otherrow') then 'Caption' else 'OptionsImage.Glyph');
    pEd.Idle;
    PostMessage(Grid, WM_LBUTTONDOWN, MK_LBUTTON, FIRST_ROW);
    PostMessage(Grid, WM_LBUTTONUP, 0, FIRST_ROW);
    pEd.Idle;
    pEd.Menu(ITEM);
    var Dialog: HWND:= pEd.WaitCls('TGlyphExprForm', ABSENT_SEC * 5);
    var Box: HWND:= TGuiWin.First(TGuiWin.Find(Dialog, 'TCheckBox'));
    Text:= TGuiWin.Txt(Box);
    Checked:= (Box <> 0) and TGuiWin.Shown(Box) and (SendMessage(Box, BM_GETCHECK, 0, 0) = BST_CHECKED);
    TGuiWin.Click(TGuiWin.Button(Dialog, 'Cancel'));
    pEd.WaitGone(Dialog, STEP_SEC);
    TGuiWin.SetText(Filters[1], '');
    pEd.Idle;
  end;
  Check('glyph.dialog.count.box.checked', Checked and (Text = 'Keep ' + COUNT_LINK), Format('box "%s" checked=%s filters=%d status %s', [Text, BoolToStr(Checked, True), Length(Filters), pEd.Status]));
end;

procedure TV311GuiGlyphLinkTest.MatchAndSave(pEd: TGuiEditor);
begin
  pEd.Idle;
  Check('glyph.automatch.invoke', pEd.Menu('Mapping|Auto-Match'));
  var Line: string:= pEd.WaitStatus('^Auto-Match: ', STEP_SEC);
  Check('glyph.automatch', Match(Line, '^Auto-Match: \d+ unambiguous assignment'), Line);
  pEd.Idle;
  var Saved: string:= P('rules\out.rules');
  Check('glyph.saveas.invoke', pEd.Menu('File|Save As...'));
  var Why: string:= pEd.SaveTo(Saved);
  pEd.WaitStatus('Validate:', SLOW_SEC);
  pEd.Idle;
  Check('glyph.saveas.written', (Why = '') and TFile.Exists(Saved), Why + ' ' + pEd.Status);
  Check('glyph.saveas.glink.exact', LineCount(Saved, PICTURE_LINK, True) = 1, Flat(Load(Saved)));
  Check('glyph.saveas.count.exact', LineCount(Saved, COUNT_LINK, True) = 1, Flat(Load(Saved)));
  Check('glyph.saveas.no.duplicate', LineCount(Saved, '#link OptionsImage.Glyph ', False) = 1, Flat(Load(Saved)));
end;

procedure TV311GuiGlyphLinkTest.BadBook(pEd: TGuiEditor; const pBad: string);
begin
  Check('glyph.bad.open.invoke', pEd.Menu('File|Open...'));
  var Why: string:= OpenBook(pEd, pBad);
  pEd.Idle;
  var Raw: string:= pEd.Raw;
  Check('glyph.bad.open', (Why = '') and Raw.Contains(BAD_LINK), Why + ' ' + Flat(Raw));
  pEd.ShowTab('Classes');
  pEd.Idle;
  Check('glyph.bad.save.invoke', pEd.Menu('File|Save'));
  var Line: string:= pEd.WaitStatus('G-expression column|Validate:', SLOW_SEC);
  Check('glyph.bad.save.error', Line.Contains('G-expression column'), Line);
  pEd.Idle;
end;

procedure TV311GuiGlyphLinkTest.Drive;
begin
  var Db: string:= TGuiStage.Project(P('prj'), FIX_PAS, FIX_DFM);
  Check('glyph.fixture.index', TFile.Exists(Db));
  var Good: string:= Put('rules\BitBtn-glyph.rules', if Planted('noglyph') then PLAIN else HEAD + PICTURE_LINK + #13#10 + COUNT_LINK + #13#10 + TAIL);
  { in a folder of its own: the tab Convert lists the books beside the open one }
  var Bad: string:= Put('bad\BitBtn-glyph-bad.rules', if Planted('noglyph') then PLAIN else HEAD + BAD_LINK + #13#10 + COUNT_LINK + #13#10 + TAIL);
  var Form: string:= Put('Fx.dfm', 'object Fx: TFx'#13#10'  object B1: TBitBtn'#13#10'  end'#13#10'end'#13#10);
  WithoutSupport(Good, Form, Db);
  var Ed: TGuiEditor:= TGuiEditor.Create([Good, '--form', Form, '--project-db', Db]);
  try
    if not Check('glyph.main', Ed.Main <> 0) then Exit;
    Ed.Idle;
    var Items: string:= TGuiWin.MenuCaptions(Ed.Main);
    Check('glyph.menu.present', Items.Contains(ITEM), Items);
    if Planted('loadfirst') then
    begin
      Ed.OpenClass('TBitBtn');
      Ed.Idle;
    end;
    Check('glyph.menu.disabled.no.rule', Items.Contains(ITEM) and not TGuiWin.MenuEnabled(Ed.Main, ITEM));

    { a new book first: the status line of the opened one was there from the start }
    Ed.Menu('File|New');
    var Before: string:= Ed.WaitStatus('^New rule book', STEP_SEC);
    Check('glyph.open.invoke', Ed.Menu('File|Open...'));
    var Why: string:= OpenBook(Ed, Good);
    Check('glyph.open.good', Before.StartsWith('New rule book') and (Why = '') and Ed.StatusIs('^Loaded BitBtn-glyph\.rules \(ASCII-7\): 6 line\(s\), 1 rule\(s\)'), Why + ' ' + Ed.Status);
    Ed.Idle;
    Why:= Ed.OpenClass(if Planted('noload') then 'TNone' else 'TBitBtn');
    Ed.WaitStatus('^Loaded Vcl', STEP_SEC);
    Ed.Idle;
    Check('glyph.rule.loaded', Ed.StatusIs('^Loaded Vcl\.Buttons\.TBitBtn -> cxButtons\.TcxButton from BitBtn-glyph\.rules'), Why + ' ' + Ed.Status);
    Check('glyph.menu.enabled.rule', TGuiWin.MenuEnabled(Ed.Main, ITEM));

    var Tab: TConvertTab:= TConvertTab.Open(Ed);
    Check('glyph.convert.book.listed', BookItem(Tab.Books) = (if Planted('noglyph') then 'red' else 'BitBtn-glyph.rules'), string.Join(' | ', TGuiWin.ListTexts(Tab.Books)));
    Ed.ShowTab('Classes');
    CountBox(Ed);
    MatchAndSave(Ed);
    BadBook(Ed, Bad);
    Ed.Menu('File|Exit');
    if Ed.WaitCls(CLS_MESSAGE, ABSENT_SEC) <> 0 then Ed.Answer(if Planted('stay') then 'Cancel' else 'No');
    Check('glyph.exit', Ed.Ended(ABSENT_SEC * 10), Ed.Forms);
  finally
    Ed.Free;
  end;
end;

procedure TV311GuiGlyphLinkTest.V311GlyphLinkCheck(const pId: string);
begin
  Verdict(pId);
end;

initialization
  TC4Registry.Add('V311GlyphLinkCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TV311GuiGlyphLinkTest);

end.