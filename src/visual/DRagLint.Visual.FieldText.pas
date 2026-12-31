unit DRagLint.Visual.FieldText;

{ Form Check: texts that stand not simply in the caption of a control.

  AN EDIT OR A DATA FIELD. What it shows is not known, but every text needs the height of a line. An edit with a border and AutoSize takes that height
  by itself when the form opens, whatever the file says; so do combo boxes. Measured: the first line starts at the top of the room, and the
  room is the whole control without a border, 2 pixels less on each side with one.
  A BUTTON WITH A PICTURE (TBitBtn, TSpeedButton). TButtonGlyph.CalcButtonLayout puts picture, gap and text into the middle of the button as one block;
  measured, no border takes room from it. A block that is too wide loses the outer side of the text on one side and of the picture on the other.
  THE GRIDS OF THE JEDI LIBRARY AND TValueListEditor have rules of their own, see the constants. TwwDBGrid (InfoPower) and TdxDBGrid (DevExpress before 5) are named as not judged.
  THE TITLE OF A GRID COLUMN (TDBGrid). It starts 3 pixels behind the edge of the column, 1 without lines, and ends at the next column. The grid gives
  its title row the height of the font. A column without a width in the file takes the width it needs.

  Measured with Delphi 13 on Windows 11 with a theme, 96 pixels per inch. }

interface

uses
  DRagLint.Visual.Model,
  DRagLint.Visual.Text;

type
  /// <summary>A text that does not fit, or why that is not known.</summary>
  TVisualTextLoss = record
    /// <summary>What is lost, a sentence without a full stop that starts with a colon or a comma and follows the name of the control; '' = nothing.</summary>
    Text: string;
    /// <summary>Why the text was not judged; '' when it was, or when there is none.</summary>
    NotJudged: string;
    /// <summary>The font; read only when Text is not empty.</summary>
    Font: TVisualFont;
    /// <summary>The line of the form file the text is written in; 0 = that of the control.</summary>
    Line: Integer;
    /// <summary>The control has a text of this kind, and it was compared with its room.</summary>
    Looked: Boolean;
  end;

  /// <summary>The judgements.</summary>
  /// <remarks>Stateless. The meter is not owned.</remarks>
  TVisualFieldText = class
  public
    /// <summary>Is an edit, a memo or a data field lower than a line of its font?</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object with its layout calculated.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixel rows that counts.</param>
    /// <returns>Nothing for a class other than TEdit, TMaskEdit, TDBEdit, TMemo, TDBMemo and TDBText, and for one that takes the height it needs.</returns>
    /// <remarks>A memo with a horizontal scroll bar has the room above it.</remarks>
    class function OfLine(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss; static;
    /// <summary>Is a label of a fixed size lower than a line of its font? For a label whose text is not known.</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">A TLabel or TStaticText with its layout calculated and with AutoSize = False.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixel rows that counts.</param>
    /// <returns>The answer; Looked = False for a control without a place.</returns>
    /// <remarks>A caption without a letter stands for a number: digits are measured, which have no part below the line.</remarks>
    class function OfUnknownText(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss; static;
    /// <summary>Is the caption beside or below a picture cut?</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object with its layout calculated.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixels that counts.</param>
    /// <param name="pListPicture">The size, 16x16, when the picture comes from an image list; '' = it is in Glyph.</param>
    /// <returns>Nothing for a control without a picture and for a class other than TBitBtn and TSpeedButton.</returns>
    class function OfPicture(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer; const pListPicture: string = ''): TVisualTextLoss; static;
    /// <summary>Has this object titles, although its form file has no property Columns?</summary>
    /// <param name="pObj">Any object.</param>
    /// <returns>True for the grids that were not measured.</returns>
    class function HasTitles(const pObj: TVisualObject): Boolean; static;
    /// <summary>The titles of a grid, of a list view or of a header that are wider than their columns.</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixels that counts.</param>
    /// <returns>One entry for each such column; one with NotJudged when the font is not known or the class was not measured.</returns>
    class function OfTitles(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TArray<TVisualTextLoss>; static;
    /// <summary>The TcxGrid of a column, an object of its own in the form file.</summary>
    /// <param name="pObj">Any object.</param>
    /// <returns>nil for an object that is no such column.</returns>
    class function GridOf(const pObj: TVisualObject): TVisualObject; static;
    /// <summary>Does a text that can only be read stand in a TMemo or TRichEdit that shows a part of it and has no scroll bar?</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <returns>Nothing when at least a part of the last line is seen, when the user can edit the text, and for every other class.</returns>
    /// <remarks>Lines are broken at the whole inner width, so that there are never more of them than on the screen.</remarks>
    class function OfHiddenLines(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch: Integer): TVisualTextLoss; static;
    /// <summary>Are the rows of a TStringGrid, a TJvStringGrid or a TValueListEditor lower than a line of its font?</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixels that counts.</param>
    /// <returns>Nothing for another class, for a grid that draws its cells itself and for one with single row heights.</returns>
    class function OfCells(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss; static;
    /// <summary>Is the title of a column of a TcxGrid wider than the column?</summary>
    /// <param name="pMeter">Measures texts.</param>
    /// <param name="pObj">Any object; see GridOf.</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <param name="pLimit">The smallest number of pixels that counts.</param>
    /// <returns>Nothing for another class, for a column without Caption or Width, and for a view that fits the columns into its width, makes the titles as high as
    /// they need or shows none. NotJudged for a title with a picture or a style.</returns>
    /// <remarks>Measured without a skin; a skin can take some pixels more.</remarks>
    class function OfGridColumn(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss; static;
  end;

implementation

uses
  System.Character,
  System.Math,
  System.StrUtils,
  System.SysUtils,
  System.Types,
  DRagLint.Visual.TextPlace;

const
  { the highest and the lowest letters }
  LINE = #$C5'gj';
  DIGIT = '0';
  ONLY_BELOW = ', only of letters that reach below the line (g, j, p); a number loses nothing';
  EDITS: array[0..2] of string = ('TEdit', 'TMaskEdit', 'TDBEdit');
  MEMOS: array[0..1] of string = ('TMemo', 'TDBMemo');
  RICH_EDITS: array[0..1] of string = ('TRichEdit', 'TDBRichEdit');
  RICH_TOP = 1; { the first line of a rich edit starts one pixel lower }
  { the classes that write their cells themselves, and the row height that the form file omits }
  STRING_GRID = 'TStringGrid';
  ROW_HEIGHT = 24;
  CELL_EDGE = 2;
  { the letters of a cell, without accents }
  CELL = 'dgj';
  SCROLL_BAR = 17;
  DATA_TEXT = 'TDBText';
  WITH_PICTURE: array[0..1] of string = ('TBitBtn', 'TSpeedButton');
  GRID = 'TDBGrid';
  EDIT_BORDER = 2;
  FLAT_BORDER = 1;
  BLOCK_GAP = 4; { TBitBtn.Spacing }
  TITLE_GAP = 3;
  TITLE_GAP_PLAIN = 1;
  { the grid of the JEDI library: measured in five fonts, with and without lines, the column needs 4 pixels more than the title }
  JEDI_GRIDS: array[0..1] of string = ('TJvDBGrid', 'TJvDBUltimGrid');
  JEDI_GAP = 4;
  JEDI_STRINGS = 'TJvStringGrid';
  VALUE_LIST = 'TValueListEditor';
  VALUE_WIDTH = 150;
  VALUE_HEIGHT = 18;
  VALUE_GAP = 4;
  { grids with titles that nobody could draw here: named, never judged }
  NOT_MEASURED: array[0..3] of string = ('TwwDBGrid', 'TdxDBGrid', 'TdxDBTreeList', 'TdxTreeList');
  { what the header of Windows needs beside a title, with and without a theme; one pixel less, and it writes dots for the end }
  LIST_VIEW = 'TListView';
  HEADER = 'THeaderControl';
  LIST_GAP = 12;
  LIST_WIDTH = 50; { of a column that says none }
  GRID_COLUMNS: array[0..2] of string = ('TcxGridDBColumn', 'TcxGridColumn', 'TcxGridDBBandedColumn');
  GRID_GAP = 6;
  MOST_PICTURES = 4; { TButtonGlyph.SetGlyph: more pictures side by side are one }

function FontMissing(const pFont: TVisualFont): string;
begin
  Result:= 'font ' + pFont.Name + ' is not installed on this machine';
end;

{ The font of an object that is known without an assumption; else False with the reason. }
function FontOf(const pObj: TVisualObject; pPixelsPerInch: Integer; var pLoss: TVisualTextLoss; out pFont: TVisualFontAnswer): Boolean;
begin
  pFont:= EffectiveFont(pObj, pPixelsPerInch, DefaultFormFont(0));
  pLoss.NotJudged:= pFont.Why;
  var Up:= pObj;
  while (Up <> nil) and (Up <> pFont.From) do
  begin
    Up:= Up.Parent;
    if (Up <> nil) and Up.Incomplete then
      pLoss.NotJudged:= 'the form or frame that gives the font was not found';
  end;
  Result:= pFont.Known and (pLoss.NotJudged = '');
end;

{ The pixels on each side that the border of an edit takes. }
function BorderOf(const pObj: TVisualObject): Integer;
begin
  if SameText(pObj.Text('BorderStyle'), 'bsNone') then
    Exit(0);
  Result:= EDIT_BORDER;
  var Up:= pObj;
  while Up <> nil do
  begin
    if SameText(Up.Text('Ctl3D'), 'False') then
      Exit(FLAT_BORDER);
    Up:= Up.Parent;
  end;
end;

function HasLetter(const pText: string): Boolean;
begin
  Result:= False;
  for var Ch in pText do
    if Ch.IsLetter then
      Exit(True);
end;

{ Compares pSample with pRoom pixel rows. A text that does not start at the top loses rows on both sides; the empty rows over the letters are used up first. }
function LineLoss(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit, pRoom: Integer; pFromTop: Boolean; const pSample: string = LINE): TVisualTextLoss;

  function LostOf(const pSize: TVisualTextSize): Integer;
  begin
    Result:= (if pFromTop then pSize.Ink.Bottom else pSize.Ink.Height) - pRoom;
  end;

begin
  Result:= Default(TVisualTextLoss);
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Result, Font) then
    Exit;
  var Size:= pMeter.Measure(Font.Font, pSample, TVisualTextStyle.Plain);
  if not Size.Measured then
  begin
    Result.NotJudged:= FontMissing(Font.Font);
    Exit;
  end;
  Result.Looked:= True;
  var Lost:= LostOf(Size);
  if Lost < pLimit then
    Exit;
  var Digits:= pMeter.Measure(Font.Font, DIGIT, TVisualTextStyle.Plain);
  Result.Font:= Font.Font;
  Result.Text:= Format(': a line of its font is %d px high and has room for %d px: %d rows of its pixels are cut', [Size.LineHeight, pRoom, Lost]) + (if Digits.Measured and (LostOf(Digits) <= 0) then ONLY_BELOW else '');
end;

class function TVisualFieldText.OfUnknownText(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss;
begin
  if not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit(Default(TVisualTextLoss));
  var Caption:= pObj.Text('Caption').Trim;
  Result:= LineLoss(pMeter, pObj, pPixelsPerInch, pLimit, pObj.Bounds.Rect.Height, MatchText(pObj.Text('Layout'), ['', 'tlTop']),
    if (Caption = '') or HasLetter(Caption) then LINE else Caption + DIGIT);
end;

class function TVisualFieldText.OfLine(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var IsRich:= MatchText(pObj.ClsName, RICH_EDITS);
  var IsMemo:= IsRich or MatchText(pObj.ClsName, MEMOS);
  var IsEdit:= IsMemo or MatchText(pObj.ClsName, EDITS);
  if not IsEdit and not SameText(pObj.ClsName, DATA_TEXT) then
    Exit;
  var Border:= if IsEdit then BorderOf(pObj) else 0;
  { a rich edit shows its bar only when it is needed }
  var Bar:= if IsRich then RICH_TOP else if IsMemo and MatchText(pObj.Text('ScrollBars'), ['ssHorizontal', 'ssBoth']) then SCROLL_BAR else 0;
  { a known default is AutoSize = True for an edit and False for a data field; a memo has none }
  var ByItself: Boolean:= not IsMemo and if pObj.Has('AutoSize') then SameText(pObj.Text('AutoSize'), 'True') else IsEdit;
  if not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit;
  if ByItself and (not IsEdit or (Border > 0)) then
    Result.Looked:= True { it takes the height it needs }
  else
    Result:= LineLoss(pMeter, pObj, pPixelsPerInch, pLimit, Max(0, pObj.Bounds.Rect.Height - 2 * Border - Bar), True);
end;

type
  { Picture and gap beside or over the text. }
  TBlock = record
    Picture, Gap: Integer;
    { the picture stands before the text }
    First: Boolean;
    { side by side, not one over the other }
    Across: Boolean;
    function Lost(pRoom, pSize, pFrom, pTo: Integer): Integer;
  end;

{ The drawn pixels pFrom to pTo of a text of pSize that lie outside pRoom. }
function TBlock.Lost(pRoom, pSize, pFrom, pTo: Integer): Integer;
begin
  var Start:= (pRoom - Picture - Gap - pSize + 1) div 2;
  if First then
    Inc(Start, Picture + Gap);
  Result:= Max(0, Start + pTo - pRoom) + Max(0, -(Start + pFrom));
end;

function BlockOf(const pObj: TVisualObject; const pPicture: string; pFromList: Boolean; out pBlock: TBlock): Boolean;
begin
  var Parts:= pPicture.Split(['x']);
  var Width, Height: Integer;
  if (Length(Parts) <> 2) or not TryStrToInt(Parts[0], Width) or not TryStrToInt(Parts[1], Height) or (Width <= 0) or (Height <= 0) then
    Exit(False);
  var Count:= if pFromList then 1 else if pObj.Has('NumGlyphs') then StrToIntDef(pObj.Text('NumGlyphs'), 1) else if (Width mod Height = 0) and (Width div Height <= MOST_PICTURES) then Width div Height else 1;
  var Layout:= pObj.Text('Layout');
  pBlock.Across:= not MatchText(Layout, ['blGlyphTop', 'blGlyphBottom']);
  pBlock.First:= not MatchText(Layout, ['blGlyphRight', 'blGlyphBottom']);
  pBlock.Picture:= if pBlock.Across then Width div Max(1, Count) else Height;
  pBlock.Gap:= if pObj.Has('Spacing') then StrToIntDef(pObj.Text('Spacing'), -1) else BLOCK_GAP;
  { Margin fixes the picture to an edge, and Spacing = -1 puts the text into the middle of what is left: not measured }
  Result:= (pBlock.Gap >= 0) and (StrToIntDef(pObj.Text('Margin'), -1) = -1) and not SameText(pObj.Text('WordWrap'), 'True');
end;

class function TVisualFieldText.OfPicture(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer; const pListPicture: string): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var Block: TBlock;
  if not MatchText(pObj.ClsName, WITH_PICTURE) or not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty or not BlockOf(pObj, if pListPicture <> '' then pListPicture else pObj.Text('Glyph.Data'), pListPicture <> '', Block) then
    Exit;
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Result, Font) then
    Exit;
  var Shown:= pObj.Text('Caption');
  var Size:= pMeter.Measure(Font.Font, Shown, TVisualTextStyle.Plain);
  if not Size.Measured then
  begin
    Result.NotJudged:= FontMissing(Font.Font);
    Exit;
  end;
  Result.Looked:= True;
  Result.Font:= Font.Font;
  var Place:= pObj.Bounds.Rect;
  var Head:= Format(' with a picture of %d px and a gap of %d px): the text ''%s'' is ', [Block.Picture, Block.Gap, Shown]);
  var None:= Default(TBlock);
  var Lost:= if Block.Across then Block.Lost(Place.Width, Size.Width, Size.Ink.Left, Size.Ink.Right) else None.Lost(Place.Width, Size.Width, Size.Ink.Left, Size.Ink.Right);
  if Lost >= pLimit then
  begin
    Result.Text:= Head + Format('%d px wide and has room for %d px: %d px of it are cut', [Size.Width, Max(0, Place.Width - (if Block.Across then Block.Picture + Block.Gap else 0)), Lost]);
    Exit;
  end;
  Lost:= if Block.Across then None.Lost(Place.Height, Size.Height, Size.Ink.Top, Size.Ink.Bottom) else Block.Lost(Place.Height, Size.Height, Size.Ink.Top, Size.Ink.Bottom);
  if Lost >= pLimit then
    Result.Text:= Head + Format('%d px high and has room for %d px: %d rows of its pixels are cut', [Size.Height, Max(0, Place.Height - (if Block.Across then 0 else Block.Picture + Block.Gap)), Lost]);
end;

class function TVisualFieldText.OfHiddenLines(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch: Integer): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var IsRich:= MatchText(pObj.ClsName, RICH_EDITS);
  var Shown:= pObj.Text('Lines.Strings').TrimRight;
  if (Shown = '') or not (IsRich or MatchText(pObj.ClsName, MEMOS)) then
    Exit;
  if not SameText(pObj.Text('ReadOnly'), 'True') or not MatchText(pObj.Text('ScrollBars'), ['', 'ssNone']) or not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit;
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Result, Font) then
    Exit;
  var Border:= BorderOf(pObj);
  var Style:= TVisualTextStyle.Plain;
  Style.ShowAccelChar:= False;
  if not SameText(pObj.Text('WordWrap'), 'False') then
  begin
    Style:= TVisualTextStyle.Wrapped(Max(1, pObj.Bounds.Rect.Width - 2 * Border));
    Style.ShowAccelChar:= False;
    Style.BreaksWords:= True;
  end;
  var Size:= pMeter.Measure(Font.Font, Shown, Style);
  if not Size.Measured then
  begin
    Result.NotJudged:= FontMissing(Font.Font);
    Exit;
  end;
  Result.Looked:= True;
  Result.Font:= Font.Font;
  var Room:= Max(0, pObj.Bounds.Rect.Height - 2 * Border - (if IsRich then RICH_TOP else 0));
  var Hidden:= (Size.Height - Room) div Size.LineHeight;
  if Hidden > 0 then
    Result.Text:= Format(': its text has %d lines and there is room for %d; it can only be read and has no scroll bar, so %d %s not seen', [Size.Lines, Size.Lines - Hidden, Hidden, if Hidden = 1 then 'line is' else 'lines are']);
end;

{ Does the program draw the cells? }
function DrawsItself(const pObj: TVisualObject): Boolean;
begin
  Result:= pObj.Has('OnDrawCell') or pObj.Has('OnSetCanvasProperties') or SameText(pObj.Text('DefaultDrawing'), 'False');
end;

{ A TJvStringGrid leaves a cell empty when its row is lower than a line. }
function JediCells(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pHeight: Integer): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Result, Font) then Exit;
  var Size: TVisualTextSize:= pMeter.Measure(Font.Font, CELL, TVisualTextStyle.Plain);
  if not Size.Measured then
  begin
    Result.NotJudged:= FontMissing(Font.Font);
    Exit;
  end;
  Result.Looked:= True;
  Result.Font:= Font.Font;
  if pHeight < Size.LineHeight then
    Result.Text:= Format(', rows of %d px: a line of its font is %d px high, and this grid leaves a cell empty when the line does not fit', [pHeight, Size.LineHeight]);
end;

class function TVisualFieldText.OfCells(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var IsJedi: Boolean:= SameText(pObj.ClsName, JEDI_STRINGS);
  var IsValues: Boolean:= SameText(pObj.ClsName, VALUE_LIST);
  if not (IsJedi or IsValues or SameText(pObj.ClsName, STRING_GRID)) or pObj.Has('RowHeights') or DrawsItself(pObj) then
    Exit;
  var Height:= StrToIntDef(pObj.Text('DefaultRowHeight'), if IsValues then VALUE_HEIGHT else ROW_HEIGHT);
  if IsJedi then Exit(JediCells(pMeter, pObj, pPixelsPerInch, Height));
  Result:= LineLoss(pMeter, pObj, pPixelsPerInch, pLimit, Max(0, Height - CELL_EDGE), False, CELL);
  if Result.Text <> '' then
    Result.Text:= Format(', rows of %d px', [Height]) + Result.Text;
end;

{ The font of a title: its own values over those of the grid. }
function TitleFont(const pColumn: TVisualColumn; const pGrid: TVisualFont): TVisualFont;
begin
  Result:= if pColumn.HasStyle then TVisualFont.Make(pGrid.Name, pGrid.Height, pColumn.FontStyle) else pGrid;
  if pColumn.FontName <> '' then
    Result.Name:= pColumn.FontName;
  if pColumn.FontHeight <> 0 then
    Result.Height:= pColumn.FontHeight;
end;

{ The columns of a list view or header. Windows gives a title that has no room dots for its end, so a title one pixel too wide loses some letters. }
function ListTitles(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch: Integer; const pColumns: TArray<TVisualColumn>): TArray<TVisualTextLoss>;
begin
  Result:= nil;
  if SameText(pObj.ClsName, LIST_VIEW) and (not SameText(pObj.Text('ViewStyle'), 'vsReport') or SameText(pObj.Text('ShowColumnHeaders'), 'False')) then
    Exit;
  var Loss:= Default(TVisualTextLoss);
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Loss, Font) then
    Exit(TArray<TVisualTextLoss>.Create(Loss));
  for var I:= 0 to High(pColumns) do
  begin
    var Column:= pColumns[I];
    var Width:= if Column.Width = 0 then LIST_WIDTH else Column.Width;
    { a negative width means that Windows finds it }
    if (Column.Caption.Trim = '') or Column.IsSpecial or (Width < 0) then
      Continue;
    Loss:= Default(TVisualTextLoss);
    Loss.Font:= Font.Font;
    Loss.Line:= Column.Line;
    Loss.Looked:= True;
    var Style:= TVisualTextStyle.Plain;
    Style.ShowAccelChar:= False;
    var Size:= pMeter.Measure(Font.Font, Column.Caption, Style);
    var Room:= Max(0, Width - LIST_GAP);
    if not Size.Measured then
      Loss.NotJudged:= FontMissing(Font.Font)
    else if Size.Width > Room then
      Loss.Text:= Format(', column %d: the title ''%s'' is %d px wide and has room for %d px, so it ends with dots', [I + 1, Column.Caption, Size.Width, Room]);
    Result:= Result + [Loss];
  end;
end;

class function TVisualFieldText.GridOf(const pObj: TVisualObject): TVisualObject;
begin
  Result:= if MatchText(pObj.ClsName, GRID_COLUMNS) and (pObj.Parent <> nil) then pObj.Parent.Parent else nil; { between them is the view }
end;

class function TVisualFieldText.OfGridColumn(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TVisualTextLoss;
begin
  Result:= Default(TVisualTextLoss);
  var Width:= StrToIntDef(pObj.Text('Width'), 0);
  var Grid:= GridOf(pObj);
  if (Grid = nil) or (Width <= 0) or (pObj.Text('Caption').Trim = '') or SameText(pObj.Text('Visible'), 'False') then
    Exit;
  var View:= pObj.Parent;
  if SameText(View.Text('OptionsView.ColumnAutoWidth'), 'True') or SameText(View.Text('OptionsView.HeaderAutoHeight'), 'True') or SameText(View.Text('OptionsView.Header'), 'False') then
    Exit;
  for var Owner in [pObj, View] do
    for var Prop in Owner.Props do
      if MatchText(Prop.Name, ['Styles.Header', 'Styles.StyleSheet']) or StartsText('HeaderGlyph', Prop.Name) or StartsText('HeaderImage', Prop.Name) then
      begin
        Result.NotJudged:= 'how a title with ' + Prop.Name + ' looks was not measured';
        Exit;
      end;
  var Font: TVisualFontAnswer;
  if not FontOf(Grid, pPixelsPerInch, Result, Font) then
    Exit;
  var Style:= TVisualTextStyle.Plain;
  Style.ShowAccelChar:= False;
  var Size:= pMeter.Measure(Font.Font, pObj.Text('Caption'), Style);
  if not Size.Measured then
  begin
    Result.NotJudged:= FontMissing(Font.Font);
    Exit;
  end;
  Result.Looked:= True;
  Result.Font:= Font.Font;
  var Room:= Max(0, Width - GRID_GAP);
  if Size.Ink.Width - Room >= pLimit then
    Result.Text:= Format(': the title ''%s'' is %d px wide and has room for %d px: %d px of it are cut', [pObj.Text('Caption'), Size.Width, Room, Size.Ink.Width - Room]);
end;

{ The titles of a TValueListEditor. The first column keeps its width; the second one takes the rest, unless the options say otherwise. }
function ValueListTitles(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TArray<TVisualTextLoss>;
begin
  Result:= nil;
  var Options: string:= pObj.Text('DisplayOptions');
  if (pObj.Has('DisplayOptions') and not ContainsText(Options, 'doColumnTitles')) or DrawsItself(pObj) or (pObj.Has('DisplayOptions') and not ContainsText(Options, 'doKeyColFixed')) then Exit;
  var Prop: TVisualProp;
  if not pObj.Find('TitleCaptions.Strings', Prop) then Exit; { Key and Value }
  var Loss: TVisualTextLoss:= Default(TVisualTextLoss);
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Loss, Font) then Exit(TArray<TVisualTextLoss>.Create(Loss));
  var Texts: TArray<string>:= Prop.Text.Split([sLineBreak]);
  var Widths: TArray<string>:= pObj.Text('ColWidths').Split([' ']);
  { the second title needs the width of the grid without its scroll bar, which the number of rows decides }
  if (Length(Texts) = 0) or (Texts[0].Trim = '') then Exit;
  Loss.Font:= Font.Font;
  Loss.Line:= Prop.Line;
  Loss.Looked:= True;
  var Style: TVisualTextStyle:= TVisualTextStyle.Plain;
  Style.ShowAccelChar:= False;
  var Size: TVisualTextSize:= pMeter.Measure(Font.Font, Texts[0], Style);
  var Width: Integer:= if Length(Widths) > 0 then StrToIntDef(Widths[0], VALUE_WIDTH) else VALUE_WIDTH;
  var Room: Integer:= Max(0, Width - VALUE_GAP);
  if not Size.Measured then
    Loss.NotJudged:= FontMissing(Font.Font)
  else if Size.Ink.Width - Room >= pLimit then
    Loss.Text:= Format(', column 1: the title ''%s'' is %d px wide and has room for %d px: %d px of it are cut', [Texts[0], Size.Width, Room, Size.Ink.Width - Room]);
  Result:= [Loss];
end;

class function TVisualFieldText.HasTitles(const pObj: TVisualObject): Boolean;
begin
  Result:= MatchText(pObj.ClsName, NOT_MEASURED);
end;

class function TVisualFieldText.OfTitles(const pMeter: TVisualTextMeter; const pObj: TVisualObject; pPixelsPerInch, pLimit: Integer): TArray<TVisualTextLoss>;
begin
  Result:= nil;
  var Prop: TVisualProp;
  if SameText(pObj.ClsName, HEADER) and pObj.Find('Sections', Prop) or SameText(pObj.ClsName, LIST_VIEW) and pObj.Find('Columns', Prop) then
    Exit(ListTitles(pMeter, pObj, pPixelsPerInch, Prop.Columns));
  if SameText(pObj.ClsName, VALUE_LIST) then
    Exit(ValueListTitles(pMeter, pObj, pPixelsPerInch, pLimit));
  if not MatchText(pObj.ClsName, NOT_MEASURED) and (not pObj.Find('Columns', Prop) or (Prop.Columns = nil)) then
    Exit;
  var Loss:= Default(TVisualTextLoss);
  var IsJedi: Boolean:= MatchText(pObj.ClsName, JEDI_GRIDS);
  { with these the grid gives the columns other widths or breaks the titles into lines }
  if IsJedi and (SameText(pObj.Text('WordWrap'), 'True') or SameText(pObj.Text('AutoSizeColumns'), 'True') or pObj.Has('OnDrawColumnTitle')) then
    Exit;
  if not SameText(pObj.ClsName, GRID) and not IsJedi then
  begin
    Loss.NotJudged:= 'how ' + pObj.ClsName + ' draws the titles of its columns was not measured';
    Exit(TArray<TVisualTextLoss>.Create(Loss));
  end;
  var Options:= pObj.Text('Options');
  if pObj.Has('Options') and not ContainsText(Options, 'dgTitles') then
    Exit;
  var Font: TVisualFontAnswer;
  if not FontOf(pObj, pPixelsPerInch, Loss, Font) then
    Exit(TArray<TVisualTextLoss>.Create(Loss));
  var Gap:= if IsJedi then JEDI_GAP else if not pObj.Has('Options') or ContainsText(Options, 'dgColLines') then TITLE_GAP else TITLE_GAP_PLAIN;
  var Titles:= FontUnder(pObj, 'TitleFont.', pPixelsPerInch, Font.Font);
  for var I:= 0 to High(Prop.Columns) do
  begin
    var Column:= Prop.Columns[I];
    if (Column.Caption.Trim = '') or (Column.Width <= 0) or not Column.Visible then
      Continue;
    Loss:= Default(TVisualTextLoss);
    Loss.Font:= TitleFont(Column, Titles);
    Loss.Line:= Column.Line;
    var Style:= TVisualTextStyle.Plain;
    Style.ShowAccelChar:= False;
    var Size:= pMeter.Measure(Loss.Font, Column.Caption, Style);
    if Size.Measured then
    begin
      var Room:= Max(0, Column.Width - Gap);
      var Lost:= Size.Ink.Width - Room;
      { the grid of the JEDI library writes dots for the end, so one pixel too few costs some letters }
      if IsJedi then Lost:= if Size.Width > Room then Max(pLimit, Size.Width - Room) else 0;
      if Lost < pLimit then
        Continue;
      Loss.Text:= Format(', column %d (%s): the title ''%s'' is %d px wide and has room for %d px' + (if IsJedi then ', so it ends with dots' else ': %d px of it are cut'),
        [I + 1, if Column.FieldName = '' then pObj.ClsName else Column.FieldName, Column.Caption, Size.Width, Room, Lost]);
    end;
    Result:= Result + [Loss];
  end;
end;

end.
