unit DRagLint.Report.FormPicture;

{ drag-lint 2.10, Form Check, lane FORM-V12: a form as SVG, drawn from the layout model, with a numbered frame around each control that has
  a finding. The form is not started. Coordinates are pixels of the client area of the form, as in TVisualObject.OnForm.

  A control is drawn as a simple shape of its role. What the model does not know is not drawn: a control without a place is left out, a
  text without a font or a place is missing in its control. A parent cuts its children as Windows does; frames are never cut.

  Pages: the first picture shows the form as it opens. Another page has a picture of its page control with that page open. }

interface

uses
  System.Types,
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text,
  DRagLint.Visual.TextPlace,
  DRagLint.Report.FormImages;

type
  /// <summary>A frame to draw.</summary>
  TFormMark = record
    /// <summary>The number shown at the frame.</summary>
    No: Integer;
    /// <summary>The control. Not owned.</summary>
    Obj: TVisualObject;
    /// <summary>The text of the tooltip.</summary>
    Tip: string;
  end;

  /// <summary>One picture.</summary>
  TFormPicture = record
    /// <summary>'' for the form as it opens, else the name of the page that is shown.</summary>
    PageName: string;
    /// <summary>The visible area in pixels of the form.</summary>
    Area: TRect;
    /// <summary>The svg element, 7-bit text. Its root has the class `form`; a frame is a rect of the class `mark` with the number in
    /// data-no.</summary>
    Svg: string;
    /// <summary>The numbers of the frames in it.</summary>
    Marks: TArray<Integer>;
  end;

  /// <summary>Draws one form.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TFormPainter = class
  strict private
    FForm: TVisualForm;
    FMeter: TVisualTextMeter;
    FIdPrefix: string;
    FOpen: TVisualObject;
    FImages: TFormImages;
    FText: TStringBuilder;
    class function HomePage(const pPages: TVisualObject): TVisualObject; static;
    class function OriginOf(const pParent: TVisualObject): TVisualRect; static;
    function IsOpen(const pPage: TVisualObject): Boolean;
    function LinesOf(const pText: string; const pFont: TVisualFont; const pStyle: TVisualTextStyle): TArray<string>;
    procedure AddRect(const pArea: TRect; const pLook: string);
    procedure AddImage(const pImage: TFormImage; pLeft, pTop: Integer);
    function AddPicture(const pObj: TVisualObject; const pArea: TRect; const pPlace: TVisualTextPlace): TPoint;
    procedure AddText(const pObj: TVisualObject; const pArea: TVisualRect);
    procedure AddTabs(const pObj: TVisualObject; const pArea: TRect);
    procedure AddShape(const pObj: TVisualObject; const pArea: TRect);
    procedure AddChildren(const pObj: TVisualObject);
    procedure AddObject(const pObj: TVisualObject);
    procedure AddMarks(const pMarks: TArray<TFormMark>; const pView: TRect);
    function HomeOf(const pShown: TVisualObject): TRect;
    function DrawOne(const pPage: TVisualObject; const pMarks: TArray<TFormMark>): TFormPicture;
  public
    /// <summary>Prepares the drawing.</summary>
    /// <param name="pForm">The form with its layout calculated. Not owned.</param>
    /// <param name="pMeter">Measures the texts. Not owned.</param>
    /// <param name="pIdPrefix">Begins the id of every frame: `<prefix>m<number>`; a frame is a link to `#<prefix>r<number>`.</param>
    constructor Create(const pForm: TVisualForm; const pMeter: TVisualTextMeter; const pIdPrefix: string);
    /// <summary>Frees the text.</summary>
    destructor Destroy; override;
    /// <summary>The rectangle of a control on the form.</summary>
    /// <param name="pObj">An object of a calculated form.</param>
    /// <param name="pMeter">Measures the text that gives the size of a control that stores none (TcxLabel with AutoSize).</param>
    /// <param name="pPixelsPerInch">Of the form.</param>
    /// <returns>The rectangle, or why it is not known.</returns>
    class function FrameOf(const pObj: TVisualObject; const pMeter: TVisualTextMeter; pPixelsPerInch: Integer): TVisualRect; static;
    /// <summary>The page whose picture shows an object.</summary>
    /// <param name="pObj">An object of a calculated form.</param>
    /// <returns>nil: the picture of the form as it opens.</returns>
    class function PictureOf(const pObj: TVisualObject): TVisualObject; static;
    /// <summary>Draws the form and its other pages.</summary>
    /// <param name="pMarks">The frames; one whose control has no known rectangle is left out.</param>
    /// <param name="pAllPages">False: of the other pages only the ones with a frame.</param>
    /// <returns>The form as it opens first, then the other pages; a hidden page has no picture.</returns>
    function Draw(const pMarks: TArray<TFormMark>; pAllPages: Boolean): TArray<TFormPicture>;
  end;

implementation

uses
  System.Classes,
  System.Math,
  System.StrUtils,
  DRagLint.Site.Html;

const
  LF = #10;
  MARGIN = 12;       { room for the number of a frame at the edge }
  BADGE_WIDTH = 18;
  BADGE_HEIGHT = 14;
  CHECK_BOX = 13;
  TEXT_SIZE = 11;    { of the names drawn by this unit, not of the form }
  TAB_WIDTH = 6;     { of one character of a page name }
  TAB_GAP = 14;
  RECT_XML = 'x="%d" y="%d" width="%d" height="%d"';
  INK = '#1b2430';
  SVG_START = '<svg class="form" xmlns="http://www.w3.org/2000/svg" viewBox="%d %d %d %d" width="%d" height="%d" role="img" aria-label="%s">';
  LOOK_FORM = 'fill="#f0f0f0" stroke="#8a94a3"';
  LOOK_PANEL = 'fill="none" stroke="#c4cad3"';
  LOOK_PAGE = 'fill="#f9f9f9" stroke="#b3bac5"';
  LOOK_EDIT = 'fill="#fff" stroke="#7a8494"';
  LOOK_BUTTON = 'fill="#e1e4e9" stroke="#7a8494" rx="3"';
  LOOK_LABEL = 'fill="none" stroke="#c4cad3" stroke-dasharray="2 2"';
  LOOK_OTHER = 'fill="#e8ecf2" stroke="#9aa4b2"';
  LOOK_FLAT = 'fill="#e8ecf2" fill-opacity=".3" stroke="#9aa4b2"'; { without a window: what lies below can show through }
  LOOK_MARK = 'fill="#d1242f" fill-opacity=".08" stroke="#d1242f" stroke-width="2"';

{ ---------- where things are ---------- }

{ The page a page control opens with. Without an answer in the file it is the first one, so that the picture shows something. }
class function TFormPainter.HomePage(const pPages: TVisualObject): TVisualObject;
begin
  Result:= nil;
  for var Page in pPages.Children do
  begin
    if (Page.Facts.Role <> vrPage) or (Page.Shown <> vsShown) then
      Continue;
    if (Page.OnActivePage = vaYes) or MatchText(Page.ObjName, [pPages.Text('ActivePage'), pPages.Text('Properties.ActivePage'), pPages.Text('ActiveCard')]) then
      Exit(Page);
    if Result = nil then
      Result:= Page;
  end;
end;

class function TFormPainter.PictureOf(const pObj: TVisualObject): TVisualObject;
begin
  Result:= pObj;
  while (Result <> nil) and ((Result.Facts.Role <> vrPage) or (Result.Parent = nil) or (HomePage(Result.Parent) = Result)) do
    Result:= Result.Parent;
end;

{ Where the client area of an object starts on the form, as Left and Top of the answer. }
class function TFormPainter.OriginOf(const pParent: TVisualObject): TVisualRect;
begin
  if pParent.Parent = nil then
    Exit(TVisualRect.Make(TRect.Empty));
  for var Child in pParent.Children do
    if Child.OnForm.Known and Child.Bounds.Known then
    begin
      var Corner: TPoint:= Child.OnForm.Rect.TopLeft - Child.Bounds.Rect.TopLeft;
      Exit(TVisualRect.Make(TRect.Create(Corner, 0, 0)));
    end;
  Result:= TVisualRect.NotKnown('the place of ' + pParent.Key + ' is not known');
end;

class function TFormPainter.FrameOf(const pObj: TVisualObject; const pMeter: TVisualTextMeter; pPixelsPerInch: Integer): TVisualRect;
begin
  Result:= pObj.OnForm;
  if Result.Known or (pObj.Parent = nil) then
    Exit;
  var Place:= PlaceText(pMeter, pObj, pPixelsPerInch, DefaultFormFont(0));
  var Origin:= OriginOf(pObj.Parent);
  if not Place.Known or not Origin.Known then
    Exit;
  Place.Bounds.Offset(Origin.Rect.TopLeft);
  Result:= TVisualRect.Make(Place.Bounds);
end;

{ In the picture being drawn: the asked page and the pages around it, everywhere else the page a control opens with. }
function TFormPainter.IsOpen(const pPage: TVisualObject): Boolean;
begin
  if (FOpen <> nil) and ((pPage = FOpen) or FOpen.IsInside(pPage)) then
    Exit(True);
  Result:= (pPage.Parent <> nil) and not ((FOpen <> nil) and FOpen.IsInside(pPage.Parent)) and (HomePage(pPage.Parent) = pPage);
end;

{ ---------- drawing ---------- }

constructor TFormPainter.Create(const pForm: TVisualForm; const pMeter: TVisualTextMeter; const pIdPrefix: string);
begin
  inherited Create;
  FForm:= pForm;
  FMeter:= pMeter;
  FIdPrefix:= pIdPrefix;
  FImages:= TFormImages.Create(pForm);
  FText:= TStringBuilder.Create;
end;

destructor TFormPainter.Destroy;
begin
  FText.Free;
  FImages.Free;
  inherited;
end;

procedure TFormPainter.AddRect(const pArea: TRect; const pLook: string);
begin
  FText.AppendFormat('<rect ' + RECT_XML + ' %s/>', [pArea.Left, pArea.Top, Max(0, pArea.Width), Max(0, pArea.Height), pLook]).Append(LF);
end;

{ The accelerator mark is not drawn; the text is broken at blanks as Windows does it. }
function TFormPainter.LinesOf(const pText: string; const pFont: TVisualFont; const pStyle: TVisualTextStyle): TArray<string>;
const
  DOUBLED = #1;
begin
  Result:= nil;
  var Text:= pText;
  if pStyle.ShowAccelChar then
    Text:= Text.Replace('&&', DOUBLED).Replace('&', '').Replace(DOUBLED, '&');
  var Style:= TVisualTextStyle.Plain;
  Style.ShowAccelChar:= False;
  for var Line in Text.Replace(#13#10, #10).Replace(#13, #10).Split([#10]) do
  begin
    if not pStyle.WordWrap then
    begin
      Result:= Result + [Line];
      Continue;
    end;
    var Part:= '';
    for var Word in Line.Split([' ']) do
    begin
      var Longer:= if Part = '' then Word else Part + ' ' + Word;
      if (Part <> '') and (FMeter.Measure(pFont, Longer, Style).Width > pStyle.BoxWidth) then
      begin
        Result:= Result + [Part];
        Part:= Word;
      end
      else
        Part:= Longer;
    end;
    Result:= Result + [Part];
  end;
end;

{ A picture that could not be read is a frame of its size. }
procedure TFormPainter.AddImage(const pImage: TFormImage; pLeft, pTop: Integer);
begin
  if pImage.Address = '' then
    AddRect(TRect.Create(Point(pLeft, pTop), pImage.Width, pImage.Height), LOOK_LABEL)
  else
    FText.AppendFormat('<image ' + RECT_XML + ' href="%s"/>' + LF, [pLeft, pTop, pImage.Width, pImage.Height, pImage.Address]);
end;

{ The picture of a button: with its text it stands in the middle, before it, behind, over or under it. The answer is how far the text moves for it. }
function TFormPainter.AddPicture(const pObj: TVisualObject; const pArea: TRect; const pPlace: TVisualTextPlace): TPoint;
const
  GAP = 4;
begin
  Result:= Point(0, 0);
  var Image:= FImages.OfObject(pObj);
  if not Image.Exists then
    Exit;
  var Middle:= pArea.CenterPoint;
  Middle.Offset(-(Image.Width div 2), -(Image.Height div 2));
  if pPlace.Known and (pPlace.Text.Trim <> '') then
  begin
    var Layout:= pObj.Text(if pObj.Has('ImageAlignment') then 'ImageAlignment' else 'Layout');
    var Moved:= if MatchText(Layout, ['blGlyphTop', 'iaTop']) then Point(0, 1) else if MatchText(Layout, ['blGlyphBottom', 'iaBottom']) then Point(0, -1)
      else if MatchText(Layout, ['blGlyphRight', 'iaRight']) then Point(-1, 0) else Point(1, 0);
    Result:= Point(Moved.X * (Image.Width + GAP) div 2, Moved.Y * (Image.Height + GAP) div 2);
    Middle.Offset(-Moved.X * (pPlace.Size.Width + GAP) div 2, -Moved.Y * (pPlace.Size.Height + GAP) div 2);
  end;
  AddImage(Image, Middle.X, Middle.Y);
end;

{ The text at its place, cut at the edge of the control as on the screen. One line gets exactly the measured width. }
procedure TFormPainter.AddText(const pObj: TVisualObject; const pArea: TVisualRect);
const
  ANCHORS: array[TAlignment] of string = ('start', 'end', 'middle');
begin
  var Place:= PlaceText(FMeter, pObj, FForm.PixelsPerInch.Value, DefaultFormFont(0));
  var Beside:= Point(0, 0);
  if pArea.Known and (pObj.Facts.Role = vrButton) then
    Beside:= AddPicture(pObj, pArea.Rect, Place);
  var Origin:= OriginOf(pObj.Parent);
  if not Place.Known or not Origin.Known or (Place.Text.Trim = '') then
    Exit;
  Place.Bounds.Offset(Origin.Rect.TopLeft);
  Place.Box.Offset(Origin.Rect.TopLeft + Beside);
  if Place.Bounds.IsEmpty then
    Exit;
  var Font:= Place.Font.Font;
  var Lines:= LinesOf(Place.Text, Font, Place.Style);
  var Across:= if pObj.Facts.Role = vrButton then taCenter else Place.Style.Alignment;
  var X:= if Across = taCenter then Place.Box.CenterPoint.X else if Across = taRightJustify then Place.Box.Right else Place.Box.Left;
  FText.AppendFormat('<svg ' + RECT_XML + ' viewBox="%0:d %1:d %2:d %3:d">', [Place.Bounds.Left, Place.Bounds.Top, Place.Bounds.Width, Place.Bounds.Height]);
  FText.AppendFormat('<g font-family="''%s'', sans-serif" font-size="%d" fill="%s" text-anchor="%s"%s%s%s>', [HtmlEscape(Font.Name.Replace('''', '')), Abs(Font.Height), INK,
    ANCHORS[Across], if Font.Bold then ' font-weight="bold"' else '', if Font.Italic then ' font-style="italic"' else '',
    if Font.Underline then ' text-decoration="underline"' else if Font.StrikeOut then ' text-decoration="line-through"' else '']);
  for var I:= 0 to High(Lines) do
    FText.AppendFormat('<text x="%d" y="%d" dominant-baseline="text-before-edge" xml:space="preserve"%s>%s</text>', [X, Place.Box.Top + I * Place.Size.LineHeight,
      if (Length(Lines) = 1) and (Place.Size.Width > 0) then Format(' textLength="%d" lengthAdjust="spacingAndGlyphs"', [Place.Size.Width]) else '', HtmlEscape(Lines[I])]);
  FText.Append('</g></svg>' + LF);
end;

{ The names of the pages in the strip above the page; their real width is not known. }
procedure TFormPainter.AddTabs(const pObj: TVisualObject; const pArea: TRect);
begin
  var X:= pArea.Left + TAB_WIDTH;
  for var Page in pObj.Children do
  begin
    if (Page.Facts.Role <> vrPage) or (Page.Shown <> vsShown) then
      Continue;
    var Name:= if Page.Text('Caption') <> '' then Page.Text('Caption') else Page.ObjName;
    var Image:= FImages.OfObject(Page);
    if Image.Exists then
    begin
      AddImage(Image, X, pArea.Top + TAB_WIDTH div 2);
      Inc(X, Image.Width + TAB_WIDTH div 2);
    end;
    FText.AppendFormat('<text x="%d" y="%d" font-family="sans-serif" font-size="%d" fill="%s"%s>%s</text>' + LF, [X, pArea.Top + TEXT_SIZE + TAB_WIDTH, TEXT_SIZE, INK,
      if IsOpen(Page) then ' font-weight="bold"' else ' fill-opacity=".6"', HtmlEscape(Name)]);
    Inc(X, Name.Length * TAB_WIDTH + TAB_GAP);
  end;
end;

procedure TFormPainter.AddShape(const pObj: TVisualObject; const pArea: TRect);
begin
  case pObj.Facts.Role of
    vrForm: AddRect(pArea, LOOK_FORM);
    vrLabel, vrStaticText, vrDataText: AddRect(pArea, LOOK_LABEL);
    vrEdit: AddRect(pArea, LOOK_EDIT);
    vrButton: AddRect(pArea, LOOK_BUTTON);
    vrCheck: AddRect(TRect.Create(TPoint.Create(pArea.Left, pArea.CenterPoint.Y - CHECK_BOX div 2), CHECK_BOX, CHECK_BOX), LOOK_EDIT);
    vrGroup, vrPanel, vrLayout, vrRepeater, vrScroll, vrDecoration: AddRect(pArea, LOOK_PANEL);
    vrPages, vrPage: AddRect(pArea, LOOK_PAGE);
  else
    AddRect(pArea, if pObj.Facts.Windowed = vaNo then LOOK_FLAT else LOOK_OTHER);
    if pObj.Children.Count = 0 then
      FText.AppendFormat('<svg ' + RECT_XML + ' viewBox="%0:d %1:d %2:d %3:d"><text x="%4:d" y="%5:d" font-family="sans-serif" font-size="%6:d" fill="%7:s" fill-opacity=".6">%8:s</text></svg>' + LF,
        [pArea.Left, pArea.Top, Max(0, pArea.Width), Max(0, pArea.Height), pArea.Left + TAB_WIDTH div 2, pArea.Top + TEXT_SIZE, TEXT_SIZE, INK, HtmlEscape(pObj.ClsName)]);
  end;
end;

{ Windows draws the controls without a window first, whatever their order is. }
procedure TFormPainter.AddChildren(const pObj: TVisualObject);
begin
  if pObj.Children.Count = 0 then
    Exit;
  var Origin:= OriginOf(pObj);
  var Clip: Boolean:= Origin.Known and pObj.Client.Known;
  if Clip then
    FText.AppendFormat('<svg ' + RECT_XML + ' viewBox="%0:d %1:d %2:d %3:d">' + LF, [Origin.Rect.Left, Origin.Rect.Top, Max(0, pObj.Client.Rect.Width),
      Max(0, pObj.Client.Rect.Height)]);
  for var Below in [True, False] do
    for var Child in pObj.Children do
      if (Child.Facts.Windowed = vaNo) = Below then
        AddObject(Child);
  if Clip then
    FText.Append('</svg>' + LF);
end;

procedure TFormPainter.AddObject(const pObj: TVisualObject);
begin
  if (pObj.Shown <> vsShown) or ((pObj.Facts.Role = vrPage) and (pObj.Parent <> nil) and not IsOpen(pObj)) then
    Exit;
  FText.Append('<g><title>').Append(HtmlEscape((if pObj.Key = '' then pObj.ObjName else pObj.Key) + ': ' + pObj.ClsName)).Append('</title>');
  var Area:= FrameOf(pObj, FMeter, FForm.PixelsPerInch.Value);
  if Area.Known then
    AddShape(pObj, Area.Rect);
  if Area.Known and (pObj.Facts.Role = vrPages) then
    AddTabs(pObj, Area.Rect);
  if pObj.Parent <> nil then
    AddText(pObj, Area);
  AddChildren(pObj);
  FText.Append('</g>' + LF);
end;

{ The number stands on the upper left corner of its frame; frames of one control stand side by side. }
procedure TFormPainter.AddMarks(const pMarks: TArray<TFormMark>; const pView: TRect);
begin
  var Before:= TDictionary<TVisualObject, Integer>.Create;
  try
    for var Mark in pMarks do
    begin
      var Area:= FrameOf(Mark.Obj, FMeter, FForm.PixelsPerInch.Value).Rect;
      var Shift: Integer;
      if not Before.TryGetValue(Mark.Obj, Shift) then
        Shift:= 0;
      Before.AddOrSetValue(Mark.Obj, Shift + BADGE_WIDTH);
      var X:= Max(pView.Left, Area.Left - BADGE_WIDTH div 2) + Shift;
      var Y:= Max(pView.Top, Area.Top - BADGE_HEIGHT + 2);
      FText.AppendFormat('<a id="%sm%d" href="#%0:sr%1:d"><title>%2:s</title>', [FIdPrefix, Mark.No, HtmlEscape(Format('%d: %s', [Mark.No, Mark.Tip]))]);
      FText.AppendFormat('<rect class="mark" data-no="%d" ' + RECT_XML + ' %s/>', [Mark.No, Area.Left, Area.Top, Max(0, Area.Width), Max(0, Area.Height), LOOK_MARK]);
      FText.AppendFormat('<rect ' + RECT_XML + ' rx="3" fill="#d1242f"/>', [X, Y, BADGE_WIDTH, BADGE_HEIGHT]);
      FText.AppendFormat('<text x="%d" y="%d" font-family="sans-serif" font-size="%d" font-weight="bold" fill="#fff" text-anchor="middle">%d</text></a>' + LF,
        [X + BADGE_WIDTH div 2, Y + TEXT_SIZE, TEXT_SIZE, Mark.No]);
    end;
  finally
    Before.Free;
  end;
end;

{ What the picture shows: the form, or the page control, and the frames around it. A control that is parked further away than the form is
  large does not make the picture smaller. }
function ViewOf(const pHome: TRect; const pFrames: TArray<TRect>): TRect;
begin
  Result:= pHome;
  var Limit:= pHome;
  Limit.Inflate(pHome.Width, pHome.Height);
  for var Frame in pFrames do
  begin
    var Seen:= TRect.Intersect(Frame, Limit);
    if pHome.IsEmpty then
      Seen:= Frame;
    if not Seen.IsEmpty then
      Result:= if Result.IsEmpty then Seen else TRect.Union(Result, Seen);
  end;
  Result.Inflate(MARGIN, MARGIN);
end;

{ The place of the form or page control. A form file without the client size (old forms) gives none: then the controls in it. }
function TFormPainter.HomeOf(const pShown: TVisualObject): TRect;
begin
  var Home:= FrameOf(pShown, FMeter, FForm.PixelsPerInch.Value);
  if Home.Known then
    Exit(Home.Rect);
  Result:= TRect.Empty;
  for var Child in pShown.Children do
  begin
    if (Child.Shown <> vsShown) or ((Child.Facts.Role = vrPage) and not IsOpen(Child)) then
      Continue;
    var Frame:= FrameOf(Child, FMeter, FForm.PixelsPerInch.Value);
    if Frame.Known and not Frame.Rect.IsEmpty then
      Result:= if Result.IsEmpty then Frame.Rect else TRect.Union(Result, Frame.Rect);
  end;
end;

function TFormPainter.DrawOne(const pPage: TVisualObject; const pMarks: TArray<TFormMark>): TFormPicture;
begin
  Result:= Default(TFormPicture);
  FOpen:= pPage;
  var Shown:= if pPage = nil then FForm.Root else pPage.Parent;
  if pPage <> nil then
    Result.PageName:= if pPage.Text('Caption') <> '' then pPage.Text('Caption') else pPage.ObjName;
  var Own: TArray<TFormMark>:= nil;
  var Frames: TArray<TRect>:= nil;
  for var Mark in pMarks do
  begin
    var Frame:= FrameOf(Mark.Obj, FMeter, FForm.PixelsPerInch.Value);
    if (PictureOf(Mark.Obj) = pPage) and Frame.Known then
    begin
      Own:= Own + [Mark];
      Frames:= Frames + [Frame.Rect];
      Result.Marks:= Result.Marks + [Mark.No];
    end;
  end;
  Result.Area:= ViewOf(HomeOf(Shown), Frames);
  FText.Clear;
  FText.AppendFormat(SVG_START + LF, [Result.Area.Left, Result.Area.Top, Result.Area.Width, Result.Area.Height, Result.Area.Width, Result.Area.Height,
    HtmlEscape(FForm.Root.ObjName + (if Result.PageName = '' then '' else ', page ' + Result.PageName))]);
  AddObject(Shown);
  AddMarks(Own, Result.Area);
  FText.Append('</svg>');
  Result.Svg:= FText.ToString;
end;

function TFormPainter.Draw(const pMarks: TArray<TFormMark>; pAllPages: Boolean): TArray<TFormPicture>;
begin
  Result:= [DrawOne(nil, pMarks)];
  for var Page in FForm.Objects do
    if (Page.Facts.Role = vrPage) and (Page.Shown = vsShown) and (PictureOf(Page) = Page) then
    begin
      var Picture:= DrawOne(Page, pMarks);
      if pAllPages or (Picture.Marks <> nil) then
        Result:= Result + [Picture];
    end;
end;

end.
