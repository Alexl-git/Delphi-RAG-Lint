unit DRagLint.V312.FontSizeRules;

{ drag-lint 2.12 -- lane FONTSIZE312: can the texts of a form be read in their font and size?

  font-too-small-to-read: the small letters are lower than those of Tahoma 8. font-size-not-in-font: a bitmap font in a size it does not
  have. font-not-made-for-size: a font for headings at the size of a text, or strokes so thin that the letters turn grey.
  font-not-on-this-pc: the developer does not see the font the form names.

  THE LIMIT. Microsoft names 8 points of MS Shell Dlg 2 (Tahoma) for dialogs, 9 points for Segoe UI and 12 pixels (9 points) as the least
  for a regular text; the small letters of all of them are 6 pixels high at 96 dpi. 6 pixels are 1.6 mm, 0.2 degrees at 45 cm, where fluent
  reading begins (Legge and Bigelow, Journal of Vision 2011). Links: docs\research\font-sizes-2026-12\README.md.

  The first three give the same result on every PC: sizes count at 96 dpi, letters are drawn without smoothing, and a usual font that is not
  installed is taken from a table. The last one is about this PC by its nature; it is OFF, so that a build server says nothing.

  SILENT for the size of a text that is small on purpose (copyright, version), a sign font, a control whose font code sets (its line in
  the code is looked at instead), a report, a hidden control, and a font nobody could measure. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: small letters lower than those of Tahoma 8.</summary>
  RULE_FONT_TOO_SMALL = 'font-too-small-to-read';
  /// <summary>Rule id: a bitmap font in a size it does not have.</summary>
  RULE_FONT_SIZE_MISSING = 'font-size-not-in-font';
  /// <summary>Rule id: a font used at a size it is not made for.</summary>
  RULE_FONT_WRONG_SIZE = 'font-not-made-for-size';
  /// <summary>Rule id: a font that is not on this PC.</summary>
  RULE_FONT_NOT_HERE = 'font-not-on-this-pc';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms, so they run in lint-all and form-check only.</remarks>
  TV312FontSizeRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project and the code that sets a font size.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per form, font and size, one per line of code, one per font that is not on this PC; one 'info' finding
    /// 'NOT RUN' when the class table is missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Winapi.Windows,
  DRagLint.Core.Encoding,
  DRagLint.Report.FontCode,
  DRagLint.Report.FontMeter, // dl:unit DRagLint.Report.FontMeter accepted -- the limit is declared with the meter
  DRagLint.Report.FontsInstalled,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.V300.VisualRun,
  DRagLint.V312.LoadedFonts,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.MissingFonts,
  DRagLint.Visual.Model,
  DRagLint.Visual.TextPlace;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  NAMED_CONTROLS = 3;
  POINTS_PER_INCH = 72;
  THOUSAND = 1000;
  { a stroke of less than this many thousandths of a pixel is drawn as light grey }
  THIN_STROKE = 600;
  { the least points for a font whose name says that it is for headings }
  HEADING_POINTS = 12;
  { from here on a font for captions looks coarse }
  CAPTION_POINTS = 18;
  { a name and a size this many lines apart belong to one font }
  SAME_FONT_LINES = 8;
  OWN_FONTS: array[0..2] of string = ('Style.Font.', 'Font.', 'TitleFont.');
  HEADING_WORDS: array[0..2] of string = ('Display', 'Heading', 'Banner');
  CAPTION_WORDS: array[0..1] of string = ('Small', 'Caption');
  { a sign is no text }
  SIGN_FONTS: array[0..10] of string = ('Wingdings', 'Webdings', 'Marlett', 'Symbol', 'Segoe MDL2', 'Segoe Fluent', 'Segoe UI Symbol', 'Segoe UI Emoji',
    'Bookshelf Symbol', 'MT Extra', 'FontAwesome');
  { a text that is small on purpose }
  SMALL_ON_PURPOSE: array[0..8] of string = ('copyright', '(c)', #$00A9, 'version', 'all rights reserved', 'disclaimer', 'legal', 'license', 'licence');
  TEXT_ROLES = [vrLabel, vrStaticText, vrDataText, vrEdit, vrButton, vrCheck, vrGroup];
  NO_TEXT_ROLES = [vrNonVisual, vrDecoration, vrReport];
  SQL_CODE = 'SELECT DISTINCT f.path FROM refs r JOIN files f ON f.id = r.file_id WHERE LOWER(r.name_text) IN (''size'', ''height'', ''name'') ' +
    'AND LOWER(COALESCE(r.receiver_text, '''')) LIKE ''%font'' ORDER BY f.path';
  MSG_SMALL = '%s %s pt in %d control(s) (%s): its %s are %d pixels high at 96 dpi, those of Tahoma 8 are %d.%s';
  MSG_SMALL_CODE = 'The code gives %s the font %s in %s pt: its small letters are %d pixels high at 96 dpi, those of Tahoma 8 are %d.%s';
  SQL_CONSTANT = 'SELECT DISTINCT f.path FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.kind = ''const'' AND s.name = :p0 COLLATE NOCASE ' +
    'ORDER BY f.path';
  MSG_FROM = ' The size is %s.';
  MSG_BETTER = ' %s %d pt gives %d.';
  MSG_TRY = ' What then no longer fits: drag-lint form-check "%s" --font-change "%s:%d=%s:%d".';
  MSG_OTHER = ' Take a font with larger letters: this one does not reach them in any size up to %d pt.';
  MSG_ONE_PIXEL = ' Font.Height is %d at 96 dpi; %d pt is %d.';
  MSG_TABLE = ' (Numbers from the table of drag-lint: the font is not on this PC or is a bitmap font.)';
  MSG_NOT_IN_FONT = '%s %s pt in %d control(s) (%s): this bitmap font has only %s pt. %s Take one of its sizes, or a font with outlines such as %s, ' +
    'which has every size.';
  MSG_DRAWS = 'Windows draws its letters of %d pt.';
  MSG_COARSE = 'Windows enlarges smaller letters, so their edges are coarse.';
  MSG_THIN = '%s %s pt in %d control(s) (%s): its strokes are %s pixel wide at 96 dpi, so the letters turn pale grey. Take the regular font, or a larger size.';
  MSG_HEADING = '%s %s pt in %d control(s) (%s): this font is made for headings: its letters stand close and its strokes are fine. Take %s for texts below %s pt.';
  MSG_CAPTION = '%s %s pt in %d control(s) (%s): this font is made for small texts and looks wide and coarse at this size. Take %s from %s pt on.';
  MSG_NOT_HERE = 'The font %s is not on this PC%s. %d place(s) in %d form(s) or unit(s): %s. Windows draws %s instead, so you do not see the form as others do: sizes and ' +
    'cut-off texts are not reliable here, and AutoSize or scaling can store them when you save such a form. %s%s';
  MSG_INSTALL = 'Install the font first.';
  MSG_SIMILAR = 'This PC has %s: is that the font you mean?';
  MSG_KNOWN = ' Known of this font: at %s pt its small letters are %d pixels high%s.';

type
  { One font in one size on one form. }
  TUse = record
    Font: string;
    Pixels: Integer; { at 96 dpi }
    Line: Integer;
    Count: Integer;
    Controls: string;
    Capitals: Boolean; { only capitals and digits so far }
    Bold: Boolean; { of a single control }
    Regular: Integer; { how many are not bold: bold strokes are thick enough at every size }
    RegularControls: string;
    function Points: Integer; { as Font.Size shows them }
  end;

  { One font that is not here. }
  TAbsent = record
    First: TMissingFont;
    Path: string;
    Pixels: Integer; { at 96 dpi }
    Places: Integer;
    Where: TArray<string>; { forms and units }
  end;

  TCheck = class  // dl:ok high-response@62d0 -- 2026-12-28 FONTSIZE312: four rules share one pass over the form; two classes would read it twice
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold;
    FRun: TVisualRun; { of FHold }
    FMeter: TFontMeter;
    FHere: TFontLookup;
    FIndex: TIndexReader;
    FFindings: TList<TLintFinding>;
    FUnits: TObjectList<TFontCodeUnit>;
    FConstants: TFontConstants;
    FAbsent: TList<TAbsent>;
    procedure Add(const pRule, pPath: string; pLine: Integer; const pMessage: string);
    function AddUnit(const pPath: string): Boolean;
    procedure ReadCode;
    procedure ReadConstantUnits;
    function CodeOf(const pForm: TVisualForm): TFontCodeUnit;
    function FormFontSetInCode(const pForm: TVisualForm): Boolean;
    function UseOf(const pForm: TVisualForm; const pObj: TVisualObject; pPixelsPerInch: Integer; pFormFontSet: Boolean; out pUse: TUse): Boolean;
    procedure CheckForm(const pForm: TVisualForm);
    procedure CheckUse(const pForm: TVisualForm; const pUse: TUse);
    function Advice(const pFont: string; pPixels: Integer; const pForm: string): string;
    procedure CheckSmall(const pForm: TVisualForm; const pUse: TUse);
    procedure CheckBitmap(const pForm: TVisualForm; const pUse: TUse);
    procedure CheckMade(const pForm: TVisualForm; const pUse: TUse);
    procedure CheckCode(const pForm: TVisualForm);
    procedure CountAbsent(const pPlace: TMissingFont; const pPath, pWhere: string; pPixels: Integer);
    procedure NoteAbsent(const pForm: TVisualForm);
    procedure NoteAbsentInCode;
    procedure AddAbsent;
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ The first names, then dots. }
procedure AddControl(var pCount: Integer; var pNames: string; const pControl: string);
begin
  Inc(pCount);
  if pCount = 1 then
    pNames:= pControl
  else if pCount <= NAMED_CONTROLS then
    pNames:= pNames + ', ' + pControl
  else if pCount = NAMED_CONTROLS + 1 then
    pNames:= pNames + ' ...';
end;

function TUse.Points: Integer;
begin
  Result:= MulDiv(Pixels, POINTS_PER_INCH, FONT_STANDARD_PIXELS);
end;

{ ---------- the text of a control ---------- }

function StartsWithOneOf(const pText: string; const pWords: array of string): Boolean;
begin
  Result:= False;
  for var Word in pWords do
    if StartsText(Word, pText) then
      Exit(True);
end;

function IsSmallOnPurpose(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Word in SMALL_ON_PURPOSE do
    if ContainsText(pObj.Text('Caption'), Word) or ((Word.Length > NAMED_CONTROLS) and ContainsText(pObj.ObjName, Word)) then
      Exit(True);
end;

{ Has the caption letters and no small one? Its height is that of the capitals. A caption nobody knows can hold any letter. }
function OnlyCapitals(const pCaption: string): Boolean;
begin
  Result:= pCaption.Trim <> '';
  for var Letter in pCaption do
    if Letter.IsLower then
      Exit(False);
end;

{ An arrow, a dot, a degree sign: something to see, not to read. }
function IsSign(const pCaption: string): Boolean;
begin
  Result:= pCaption.Trim <> '';
  for var Letter in pCaption do
    if Letter.IsLetterOrDigit then
      Exit(False);
end;

{ The height at 96 dpi. A form saved at another setting goes by its points: 13 pixels at 120 dpi are 8 points, which are 11 pixels, not 10. }
function StandardPixels(pPixels, pPixelsPerInch: Integer): Integer;
begin
  Result:= if pPixelsPerInch = FONT_STANDARD_PIXELS then pPixels else PixelsOfPoints(MulDiv(pPixels, POINTS_PER_INCH, pPixelsPerInch), FONT_STANDARD_PIXELS);
end;

function HasOwnFont(const pObj: TVisualObject): Boolean;
begin
  Result:= pObj.Has('Font.Height') or pObj.Has('Style.Font.Height');
end;

{ The line that sets the font in the file of the form; 0 = it is set in another file. }
function FontLine(const pFrom: TVisualObject; const pPath: string): Integer;
begin
  Result:= 0;
  if pFrom = nil then
    Exit;
  for var Prefix in OWN_FONTS do
    for var Name in ['Height', 'Size', 'Name'] do
    begin
      var Prop: TVisualProp;
      if pFrom.Find(Prefix + Name, Prop) and SameText(Prop.Path, pPath) then
        Exit(Prop.Line);
    end;
end;

{ ---------- the check ---------- }

constructor TCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FFindings:= TList<TLintFinding>.Create;
  FAbsent:= TList<TAbsent>.Create;
  FUnits:= TObjectList<TFontCodeUnit>.Create;
  FConstants:= TFontConstants.Create(FUnits);
  FHere:= InstalledFontLookup();
  FMeter:= TFontMeter.Create(FHere);
  FIndex:= TIndexReader.Create(pCtx.Store);
  FHold:= TVisualSharing.Take(pCtx);
  FRun:= FHold.Run;
end;

destructor TCheck.Destroy;
begin
  FIndex.Free;
  FMeter.Free;
  FConstants.Free;
  FUnits.Free;
  FAbsent.Free;
  FFindings.Free;
  inherited;
end;

procedure TCheck.Add(const pRule, pPath: string; pLine: Integer; const pMessage: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= HINT;
  Finding.FilePath:= pPath;
  Finding.StartLine:= pLine;
  Finding.StartCol:= 1;
  Finding.EndLine:= pLine;
  Finding.EndCol:= 1;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

{ False for a file that is there already, for a form file and for one that is gone. }
function TCheck.AddUnit(const pPath: string): Boolean;
begin
  Result:= FileExists(pPath) and not SameText(ExtractFileExt(pPath), '.dfm');
  for var CodeUnit in FUnits do
    Result:= Result and not SameText(CodeUnit.Path, pPath);
  if Result then
    FUnits.Add(TFontCodeUnit.Create(pPath, ReadSourceFileText(pPath)));
end;

{ The units that set the name or size of a font, found in the index: only these are read. }
procedure TCheck.ReadCode;
begin
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_CODE, []);
  try
    while not Query.Eof do
    begin
      AddUnit(Query.Fields[0].AsString);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
  ReadConstantUnits;
end;

{ A unit that only declares sizes sets no font, so ReadCode did not take it. A constant can lead to the next one. }
procedure TCheck.ReadConstantUnits;
begin
  var Asked:= TDictionary<string, Boolean>.Create;
  try
    var More:= True;
    while More do
    begin
      for var CodeUnit in FUnits do
        CodeUnit.SizePlaces(FConstants);
      More:= False;
      for var Name in FConstants.TakeUnknown do
      begin
        if not Asked.TryAdd(Name, True) then
          Continue;
        var Query:= FIndex.Open(SQL_CONSTANT, [Name]);
        try
          while not Query.Eof do
          begin
            More:= AddUnit(Query.Fields[0].AsString) or More;
            Query.Next;
          end;
        finally
          Query.Free;
        end;
      end;
    end;
  finally
    Asked.Free;
  end;
end;

function TCheck.CodeOf(const pForm: TVisualForm): TFontCodeUnit;
begin
  Result:= nil;
  var Path:= ChangeFileExt(pForm.Path, '.pas');
  for var CodeUnit in FUnits do
    if SameText(CodeUnit.Path, Path) then
      Exit(CodeUnit);
end;

function IsForm(const pForm: TVisualForm; const pComponent: string): Boolean;
begin
  Result:= SameText(pComponent, 'Self') or SameText(pComponent, pForm.Root.ObjName);
end;

{ Every control without a font of its own follows the form, so the file no longer says what the user sees. }
function TCheck.FormFontSetInCode(const pForm: TVisualForm): Boolean;
begin
  Result:= False;
  var Code:= CodeOf(pForm);
  if Code = nil then
    Exit;
  for var Place in Code.FontPlaces(FConstants) do
    Result:= Result or IsForm(pForm, Place.Component) and SameText(Place.Prop, 'Font');
  for var Place in Code.SizePlaces(FConstants) do
    Result:= Result or IsForm(pForm, Place.Component);
end;

{ A height above 0 counts the gap between lines in. }
function CanMeasure(const pFont: TVisualFontAnswer): Boolean;
begin
  if not pFont.Known or (pFont.Why <> '') or (pFont.From = nil) then
    Exit(False);
  Result:= (pFont.Font.Height < 0) and not StartsWithOneOf(pFont.Font.Name, SIGN_FONTS);
end;

{ False for a control whose text, font or size is not known or that shows no text. }
function TCheck.UseOf(const pForm: TVisualForm; const pObj: TVisualObject; pPixelsPerInch: Integer; pFormFontSet: Boolean; out pUse: TUse): Boolean;
begin
  pUse:= Default(TUse);
  Result:= False;
  if (pObj = pForm.Root) or (pObj.Shown <> vsShown) or (pObj.Facts.Role in NO_TEXT_ROLES) or not SameText(pObj.Path, pForm.Path) or pObj.Incomplete then
    Exit;
  if (pObj.Facts.Role not in TEXT_ROLES) and not HasOwnFont(pObj) then
    Exit;
  var Font:= EffectiveFont(pObj, pPixelsPerInch, DefaultFormFont(0));
  if not CanMeasure(Font) or pFormFontSet and (Font.From = pForm.Root) then
    Exit;
  pUse.Line:= FontLine(Font.From, pForm.Path);
  if pUse.Line = 0 then
  begin
    { the font of an ancestor form is a finding there; that of a style controller belongs to every form that uses it }
    if (Font.From <> pObj.StyleController) and (Font.From <> pObj.DefaultController) then
      Exit;
    pUse.Line:= pObj.Line;
  end;
  if IsSmallOnPurpose(pObj) or IsSign(pObj.Text('Caption')) or (FRun.ChangesInCode(pForm, pObj, [ccFont, ccWith]) <> []) then
    Exit;
  pUse.Font:= Font.Font.Name;
  pUse.Pixels:= StandardPixels(-Font.Font.Height, pPixelsPerInch);
  pUse.Capitals:= OnlyCapitals(pObj.Text('Caption'));
  pUse.Bold:= Font.Font.Bold;
  Result:= True;
end;

procedure TCheck.CheckForm(const pForm: TVisualForm);
begin
  if pForm.RootKind = rkDataModule then
    Exit;
  if FCtx.Wants(RULE_FONT_NOT_HERE) then
    NoteAbsent(pForm);
  if not (FCtx.Wants(RULE_FONT_TOO_SMALL) or FCtx.Wants(RULE_FONT_SIZE_MISSING) or FCtx.Wants(RULE_FONT_WRONG_SIZE)) or not pForm.PixelsPerInch.Known then
    Exit;
  var Found:= TList<TUse>.Create;
  try
    var FormFontSet:= FormFontSetInCode(pForm);
    for var Obj in pForm.Objects do
    begin
      var Use: TUse;
      if not UseOf(pForm, Obj, pForm.PixelsPerInch.Value, FormFontSet, Use) then
        Continue;
      var At:= 0;
      while (At < Found.Count) and not (SameText(Found[At].Font, Use.Font) and (Found[At].Pixels = Use.Pixels)) do
        Inc(At);
      if At = Found.Count then
        Found.Add(Use);
      var Known:= Found[At];
      AddControl(Known.Count, Known.Controls, Obj.Key);
      if not Use.Bold then
        AddControl(Known.Regular, Known.RegularControls, Obj.Key);
      Known.Capitals:= Known.Capitals and Use.Capitals;
      Found[At]:= Known;
    end;
    for var Use in Found do
      CheckUse(pForm, Use);
  finally
    Found.Free;
  end;
  if FCtx.Wants(RULE_FONT_TOO_SMALL) then
    CheckCode(pForm);
end;

procedure TCheck.CheckUse(const pForm: TVisualForm; const pUse: TUse);
begin
  if FCtx.Wants(RULE_FONT_TOO_SMALL) then
    CheckSmall(pForm, pUse);
  if FCtx.Wants(RULE_FONT_SIZE_MISSING) then
    CheckBitmap(pForm, pUse);
  if FCtx.Wants(RULE_FONT_WRONG_SIZE) then
    CheckMade(pForm, pUse);
end;

{ What to do, and how to see what the larger font does to the form. }
function TCheck.Advice(const pFont: string; pPixels: Integer; const pForm: string): string;
begin
  var Shown:= MulDiv(pPixels, POINTS_PER_INCH, FONT_STANDARD_PIXELS);
  var Better:= FMeter.ReadablePoints(pFont);
  if Better = 0 then
    Exit(Format(MSG_OTHER, [FONT_LARGEST_ADVICE]));
  Result:= Format(MSG_BETTER, [pFont, Better, FMeter.Measure(pFont, PixelsOfPoints(Better, FONT_STANDARD_PIXELS)).SmallLetter]);
  if Better = Shown then { 10 pixels are 7.5 points, which Font.Size shows as 8 }
    Result:= Result + Format(MSG_ONE_PIXEL, [-pPixels, Better, -PixelsOfPoints(Better, FONT_STANDARD_PIXELS)])
  else if pForm <> '' then
    Result:= Result + Format(MSG_TRY, [ExtractFileName(pForm), pFont, Shown, pFont, Better]);
end;

procedure TCheck.CheckSmall(const pForm: TVisualForm; const pUse: TUse);
begin
  var Size:= FMeter.Measure(pUse.Font, pUse.Pixels);
  if Size.Numbers = fnNone then
    Exit;
  var Height:= if pUse.Capitals then Size.Capital else Size.SmallLetter;
  var Least:= if pUse.Capitals then FONT_COMPARED_CAPITAL else FONT_COMPARED_SMALL;
  if Height >= Least then
    Exit;
  Add(RULE_FONT_TOO_SMALL, pForm.Path, pUse.Line, Format(MSG_SMALL, [pUse.Font, PointsText(pUse.Pixels), pUse.Count, pUse.Controls,
    if pUse.Capitals then 'capitals' else 'small letters', Height, Least, Advice(pUse.Font, pUse.Pixels, pForm.Path)]) +
    (if Size.Numbers = fnTable then MSG_TABLE else ''));
end;

procedure TCheck.CheckBitmap(const pForm: TVisualForm; const pUse: TUse);
begin
  var Sizes:= BitmapSizes(pUse.Font);
  if (Sizes = nil) or TArray.Contains<Integer>(Sizes, pUse.Points) then
    Exit;
  var Drawn:= FMeter.Measure(pUse.Font, pUse.Pixels);
  var Effect:= MSG_COARSE;
  var Names: TArray<string>:= nil;
  for var Size in Sizes do
  begin
    Names:= Names + [Size.ToString];
    var Own:= FMeter.Measure(pUse.Font, PixelsOfPoints(Size, FONT_STANDARD_PIXELS));
    if (Own.Numbers <> fnNone) and (Own.SmallLetter = Drawn.SmallLetter) and (Own.Capital = Drawn.Capital) then
      Effect:= Format(MSG_DRAWS, [Size]);
  end;
  var Better:= if MatchText(pUse.Font, ['Courier', 'Fixedsys']) then 'Courier New' else if MatchText(pUse.Font, ['MS Serif', 'Tms Rmn']) then
    'Times New Roman' else 'Tahoma';
  Add(RULE_FONT_SIZE_MISSING, pForm.Path, pUse.Line, Format(MSG_NOT_IN_FONT, [pUse.Font, PointsText(pUse.Pixels), pUse.Count, pUse.Controls, string.Join(', ', Names),
    Effect, Better]));
end;

{ The last word of the name that is one of pWords, '' = none. }
function WordIn(const pFont: string; const pWords: array of string): string;
begin
  Result:= '';
  for var Part in pFont.Split([' ']) do
    if MatchText(Part, pWords) then
      Result:= Part;
end;

procedure TCheck.CheckMade(const pForm: TVisualForm; const pUse: TUse);
begin
  var Traits:= FMeter.Traits(pUse.Font);
  if (Traits.Numbers = fnNone) or Traits.Bitmap then
    Exit;
  var Points:= pUse.Pixels * POINTS_PER_INCH / FONT_STANDARD_PIXELS;
  var Text:= PointsText(pUse.Pixels);
  var Heading:= WordIn(pUse.Font, HEADING_WORDS);
  var Caption:= WordIn(pUse.Font, CAPTION_WORDS);
  var Least:= if Traits.MostPoints > 0 then Traits.LeastPoints else if Heading <> '' then HEADING_POINTS else 0;
  var Most:= if Traits.MostPoints > 0 then Traits.MostPoints else if Caption <> '' then CAPTION_POINTS else 0;
  var Family:= if (Heading <> '') or (Caption <> '') then pUse.Font.Replace(Heading + Caption, 'Text') else 'another font';
  if (Points < Least) and (pUse.Regular > 0) then
    Add(RULE_FONT_WRONG_SIZE, pForm.Path, pUse.Line, Format(MSG_HEADING, [pUse.Font, Text, pUse.Regular, pUse.RegularControls, Family,
      FormatFloat('0.#', Least, TFormatSettings.Invariant)]))
  else if (Most > 0) and (Points >= Most) then
    Add(RULE_FONT_WRONG_SIZE, pForm.Path, pUse.Line, Format(MSG_CAPTION, [pUse.Font, Text, pUse.Count, pUse.Controls, Family,
      FormatFloat('0.#', Most, TFormatSettings.Invariant)]))
  else if ContainsText(pUse.Font, 'Light') and (pUse.Regular > 0) and (Traits.Stem > 0) and (Traits.Stem * pUse.Pixels < THIN_STROKE) then
    Add(RULE_FONT_WRONG_SIZE, pForm.Path, pUse.Line, Format(MSG_THIN, [pUse.Font, Text, pUse.Regular, pUse.RegularControls,
      FormatFloat('0.0', Traits.Stem * pUse.Pixels / THOUSAND, TFormatSettings.Invariant)]));
end;

{ `Label1.Font.Size:= 7`, or a constant or a sum of them, for a control of the form, or for the form. A canvas can be a printer, and a control made at run time has no known font. }
procedure TCheck.CheckCode(const pForm: TVisualForm);
begin
  var Code:= CodeOf(pForm);
  if Code = nil then
    Exit;
  var Names:= Code.FontPlaces(FConstants);
  for var Place in Code.SizePlaces(FConstants) do
  begin
    if not Place.Known or not SameText(Place.Prop, 'Font') then
      Continue;
    var Parts:= Place.Component.Split(['.']);
    var Obj:= if IsForm(pForm, Place.Component) then pForm.Root else if (Length(Parts) = 1) or ((Length(Parts) = 2) and IsForm(pForm, Parts[0])) then
      pForm.Find(Parts[High(Parts)]) else nil;
    if (Obj = nil) or (Obj.Facts.Role in NO_TEXT_ROLES) or (Obj.Shown = vsReport) or IsSmallOnPurpose(Obj) then
      Continue;
    var Font:= '';
    var Unsure:= False;
    for var Name in Names do
      if SameText(Name.Component, Place.Component) and SameText(Name.Prop, Place.Prop) then
        if (Name.Kind = fckNamed) and (Abs(Name.Line - Place.Line) <= SAME_FONT_LINES) then
          Font:= Name.Font
        else
          Unsure:= True;
    if Font = '' then
    begin
      var Stored:= EffectiveFont(Obj, pForm.PixelsPerInch.Value, DefaultFormFont(0));
      if Unsure or not Stored.Known or (Stored.Why <> '') then
        Continue;
      Font:= Stored.Font.Name;
    end;
    var Pixels:= if Place.IsHeight then -Place.Value else PixelsOfPoints(Place.Value, FONT_STANDARD_PIXELS);
    if (Pixels <= 0) or StartsWithOneOf(Font, SIGN_FONTS) then
      Continue;
    var Size:= FMeter.Measure(Font, Pixels);
    var Capitals:= OnlyCapitals(Obj.Text('Caption')) and (FRun.ChangesInCode(pForm, Obj, [ccText]) = []);
    if (Size.Numbers <> fnNone) and (Size.SmallLetter < FONT_COMPARED_SMALL) and not (Capitals and (Size.Capital >= FONT_COMPARED_CAPITAL)) then
      Add(RULE_FONT_TOO_SMALL, Code.Path, Place.Line, Format(MSG_SMALL_CODE, [Place.Component, Font, PointsText(Pixels), Size.SmallLetter, FONT_COMPARED_SMALL,
        Advice(Font, Pixels, '')]) + (if Place.Origin = '' then '' else Format(MSG_FROM, [Place.Origin])) + (if Size.Numbers = fnTable then MSG_TABLE else ''));
  end;
end;

{ ---------- not on this PC ---------- }

procedure TCheck.CountAbsent(const pPlace: TMissingFont; const pPath, pWhere: string; pPixels: Integer);
begin
  var At:= 0;
  while (At < FAbsent.Count) and not SameText(FAbsent[At].First.Font, pPlace.Font) do
    Inc(At);
  if At = FAbsent.Count then
  begin
    var Made:= Default(TAbsent);
    Made.First:= pPlace;
    Made.Path:= pPath;
    Made.Pixels:= pPixels;
    FAbsent.Add(Made);
  end;
  var Known:= FAbsent[At];
  Inc(Known.Places);
  if not MatchText(pWhere, Known.Where) then
    Known.Where:= Known.Where + [pWhere];
  FAbsent[At]:= Known;
end;

procedure TCheck.NoteAbsent(const pForm: TVisualForm);
begin
  for var Place in MissingFontsOf(pForm, FHere) do
    CountAbsent(Place, pForm.Path, pForm.Root.ObjName, if (Place.Height < 0) and pForm.PixelsPerInch.Known then StandardPixels(-Place.Height, pForm.PixelsPerInch.Value) else 0);
end;

{ `Label1.Font.Name:= 'X'`; not where the unit asks Windows for the font first. }
procedure TCheck.NoteAbsentInCode;
begin
  for var CodeUnit in FUnits do
  begin
    var Checked:= CodeUnit.CheckedFonts(FConstants);
    for var Name in CodeUnit.FontPlaces(FConstants) do
    begin
      var Place:= Default(TMissingFont);
      Place.Font:= Name.Font.TrimLeft(['@']);
      if (Name.Kind <> fckNamed) or (Place.Font = '') or IsGarbledFontName(Place.Font) or MatchText(Name.Font, Checked) then
        Continue;
      var Here:= LookAtFont(FHere, Place.Font);
      Place.DrawnWith:= Here.DrawnWith;
      Place.Line:= Name.Line;
      if Here.State = fstMissing then
        CountAbsent(Place, CodeUnit.Path, ChangeFileExt(ExtractFileName(CodeUnit.Path), ''), 0);
    end;
  end;
end;
procedure TCheck.AddAbsent;
begin
  if FAbsent.Count = 0 then
    Exit;
  var Loaded:= LoadedFontNames(FIndex);
  for var Font in FAbsent do
  begin
    var Forms:= string.Join(', ', Copy(Font.Where, 0, NAMED_CONTROLS)) + (if Length(Font.Where) > NAMED_CONTROLS then ' ...' else '');
    var Drawn:= Font.First.DrawnWith;
    var Size:= FMeter.Measure(Font.First.Font, Font.Pixels);
    var Similar:= SimilarFont(Font.First.Font);
    var Known:= '';
    if Size.Numbers <> fnNone then
    begin
      var Instead:= FMeter.Measure(Drawn, Font.Pixels);
      Known:= Format(MSG_KNOWN, [PointsText(Font.Pixels), Size.SmallLetter, if Instead.Numbers = fnNone then '' else Format(', those of %s %d', [Drawn, Instead.SmallLetter])]);
    end;
    Add(RULE_FONT_NOT_HERE, Font.Path, Font.First.Line, Format(MSG_NOT_HERE, [Font.First.Font, if MatchText(Font.First.Font, Loaded) then ', the program loads it itself' else '',
      Font.Places, Length(Font.Where), Forms, if Drawn = '' then 'another font' else Drawn,
      if Similar = '' then MSG_INSTALL else Format(MSG_SIMILAR, [Similar]), Known]));
  end;
end;

function TCheck.Run: TArray<TLintFinding>;
begin
  ReadCode;
  FRun.ForEach(CheckForm);
  if FCtx.Wants(RULE_FONT_NOT_HERE) then
    NoteAbsentInCode;
  AddAbsent;
  Result:= FFindings.ToArray;
end;

class procedure TV312FontSizeRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FONT_TOO_SMALL, CATEGORY_VISUAL, HINT, 'The small letters of a font are lower than those of Tahoma 8 in the size a form or code gives it ' +
    '(Calibri 8, Courier New 8, Tahoma 7): one finding per form, font and size, with the size that reaches them; lint-all only', False));
  ADecls.Add(V151Rule(RULE_FONT_SIZE_MISSING, CATEGORY_VISUAL, HINT, 'A form uses a bitmap font (MS Sans Serif, Small Fonts, Courier) in a size the font does not have: ' +
    'Windows takes another size or enlarges the letters; lint-all only', False));
  ADecls.Add(V151Rule(RULE_FONT_WRONG_SIZE, CATEGORY_VISUAL, HINT, 'A font made for headings at the size of a text, one made for small texts in a large size, or a light font so small ' +
    'that its strokes turn grey; lint-all only', False));
  ADecls.Add(V151Rule(RULE_FONT_NOT_HERE, CATEGORY_VISUAL, HINT, 'A form names a font that is not on this PC, so Windows draws another one and the developer does not see the real ' +
    'form: one finding per font; the result depends on the PC, so leave it off on a build server; lint-all only', False));
end;

class function TV312FontSizeRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Rule:= '';
  for var Id in [RULE_FONT_NOT_HERE, RULE_FONT_WRONG_SIZE, RULE_FONT_SIZE_MISSING, RULE_FONT_TOO_SMALL] do
    if ACtx.Wants(Id) then
      Rule:= Id;
  if (Rule = '') or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Check:= TCheck.Create(ACtx);
    try
      Result:= Check.Run;
    finally
      Check.Free;
    end;
  except
    on E: EVisualClassTable do
      Result:= NotRunFinding(ACtx.Store, Rule, 'the table of control classes: ' + E.Message);
  end;
end;

end.
