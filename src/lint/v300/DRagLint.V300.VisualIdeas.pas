unit DRagLint.V300.VisualIdeas;

{ dfm-accelerator-twice, dfm-text-low-contrast, dfm-colour-fixed and dfm-mixed-fonts (2.10, category visual; the first is ON): letters, colours and fonts
  of a form as the user meets them, with ancestor forms and frames put in.

  dfm-accelerator-twice speaks where dfm-conflicting-accelerator cannot: that rule compares the children of one parent in one file, this
  one compares controls of different containers, and of a form with its ancestor or its frames. A pair is reported by one of the two.

  The colours are those of Windows with its standard light theme. Where a theme or an old property can give one of two backgrounds, a text
  is reported only when it is hard to read on both.

  SILENT when the answer is not in the form file: code sets the property, shows and hides the control or one it lies in, names it in a with
  statement or hands it to a routine; a picture lies behind the text; the class draws its own background. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: one Alt key for two controls in different containers of a form.</summary>
  RULE_ACCELERATOR_TWICE = 'dfm-accelerator-twice';
  /// <summary>Rule id: a text whose colour is close to its background.</summary>
  RULE_LOW_CONTRAST = 'dfm-text-low-contrast';
  /// <summary>Rule id: a form with colours that do not follow Windows.</summary>
  RULE_COLOUR_FIXED = 'dfm-colour-fixed';
  /// <summary>Rule id: one colour of a control is fixed, the other follows Windows, the style or the skin.</summary>
  RULE_HALF_PAIR = 'dfm-colour-half-pair';
  /// <summary>Rule id: a system background with the text colour of another one.</summary>
  RULE_PAIR_MIXED = 'dfm-colour-pair-mixed';
  /// <summary>Rule id: a colour that the VCL style of the program never shows.</summary>
  RULE_COLOUR_IGNORED = 'dfm-colour-ignored-by-style';
  /// <summary>Rule id: a DevExpress control with a skin setting that differs from the controller.</summary>
  RULE_SKIN_DIFFERS = 'dfm-skin-differs';
  /// <summary>Rule id: a form with several font faces or many sizes.</summary>
  RULE_MIXED_FONTS = 'dfm-mixed-fonts';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms, so they run in lint-all only.</remarks>
  TV300VisualIdeasRules = class
  public
    /// <summary>Declares the rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per control (letters, contrast) or per form (colours, fonts); one 'info' finding 'NOT RUN' when the class
    /// table is missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math,
  Vcl.Graphics,
  DRagLint.Hover.Contrast,
  DRagLint.Storage.SQLite,
  DRagLint.V154.DFM.Support,
  DRagLint.V270.Support,
  DRagLint.V300.ColourPairs,
  DRagLint.V300.VisualColours,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Colours, // dl:unit DRagLint.Visual.Colours accepted -- the contrast limits travel with the colour functions this unit calls
  DRagLint.Visual.Model,
  DRagLint.Visual.TextPlace;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  { a title, the texts and a small remark are three sizes }
  MOST_SIZES = 3;
  NAMED_CONTROLS = 3;
  POINTS_PER_INCH = 72;
  VARIABLE_FACE = 'Segoe UI Variable';
  TAB_SHEETS: array[0..1] of string = ('TTabSheet', 'TcxTabSheet');
  BACKGROUNDS: array[0..1] of string = ('Color', 'Style.Color');
  TEXT_COLOURS: array[0..3] of string = ('Font.Color', 'Style.TextColor', 'Style.Font.Color', 'TitleFont.Color');
  { a sign is no text, and code is written in a fixed-pitch font on purpose }
  FONTS_WITH_A_PURPOSE: array[0..15] of string = ('Wingdings', 'Webdings', 'Marlett', 'Symbol', 'Segoe MDL2', 'Segoe Fluent', 'Segoe UI Symbol',
    'Segoe UI Emoji', 'Courier', 'Consolas', 'Lucida Console', 'Cascadia', 'Fixedsys', 'Terminal', 'Bookshelf Symbol', 'MT Extra');

type
  { A control that answers to Alt and a letter. }
  TLetter = record
    Obj: TVisualObject;
    Key: Char;
    { the form file its caption is written in }
    Path: string;
    { the caption is a value of the control itself, not of its action }
    OwnCaption: Boolean;
  end;

  TCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold;  // dl:ok field-could-be-local@bdae -- REVIEWED 2026-12-27 INT30: the interface reference keeps the shared run alive as long as the check uses it
    FRun: TVisualRun; { of FHold }
    FFindings: TList<TLintFinding>;
    FChanges: TVisualChanges;
    FPairs: TColourPairs;
    FReported: TDictionary<TVisualObject, Boolean>; { controls of the form a more exact colour rule has named }
    FMeanings: TArray<string>;
    procedure Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
    procedure CheckForm(const pForm: TVisualForm);
    procedure CheckLetters(const pForm: TVisualForm);
    function BothAtOnce(const pForm: TVisualForm; const pFirst, pSecond: TLetter): Boolean;
    procedure CheckContrast(const pForm: TVisualForm);
    procedure CheckStyleContrast(const pForm: TVisualForm; const pObj: TVisualObject);
    procedure AddHits(const pRule: string; const pForm: TVisualForm; const pHits: TArray<TColourHit>; const pStart, pEnd: string);
    procedure CheckPairs(const pForm: TVisualForm);
    function HasMeaning(const pObj: TVisualObject): Boolean;
    function BetterColour(const pForm: TVisualForm; const pObj: TVisualObject; const pProp: TVisualProp): string;
    procedure CheckColours(const pForm: TVisualForm);
    procedure CheckFonts(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;


{ The contrast on the background where the text reads best, and that background; 0 when a colour is not known. }
function BestContrast(const pText: string; const pBehind: TColourNames; out pBest: string): Double;
begin
  Result:= 0;
  pBest:= '';
  var Text, Behind: TColor;
  if not ColourOf(pText, Text) then
    Exit;
  for var Name in pBehind do
  begin
    if not ColourOf(Name, Behind) then
      Exit(0);
    if ContrastRatio(Text, Behind) > Result then
    begin
      Result:= ContrastRatio(Text, Behind);
      pBest:= Name;
    end;
  end;
end;

function HasLetter(const pText: string): Boolean;
begin
  Result:= False;
  for var Ch in pText do
    if Ch.IsLetter then
      Exit(True);
end;

{ ---------- letters ---------- }

{ The part of the key in front of the name: '' in the form itself, 'Frame1.' in a frame. }
function InstanceOf(const pObj: TVisualObject): string;
begin
  Result:= pObj.Key.Substring(0, pObj.Key.LastIndexOf('.') + 1);
end;

{ The child of pOuter that holds pObj, or pObj itself. }
function BranchOf(const pObj, pOuter: TVisualObject): TVisualObject;
begin
  Result:= pObj;
  while (Result.Parent <> nil) and (Result.Parent <> pOuter) do
    Result:= Result.Parent;
end;

function CommonOuter(const pFirst, pSecond: TVisualObject): TVisualObject;
begin
  Result:= pFirst.Parent;
  while (Result <> nil) and (Result <> pSecond.Parent) and not pSecond.IsInside(Result) do
    Result:= Result.Parent;
end;

{ Is it on a page of a notebook, or in a container nothing more is known about, which can be a page too? A page of a notebook is stored without
  a name. }
function InsideUnknown(const pObj, pOuter: TVisualObject): Boolean;
begin
  Result:= False;
  var Up:= pObj.Parent;
  while (Up <> nil) and (Up <> pOuter) do
  begin
    if (Up.Facts.Role in [vrUnknown, vrWindowed]) or (Up.ObjName = '') then
      Exit(True);
    Up:= Up.Parent;
  end;
end;

{ Two controls in one place are shown in turn. }
function InOnePlace(const pFirst, pSecond: TVisualObject): Boolean;
begin
  if (pFirst = pSecond) or not pFirst.Bounds.Known or not pSecond.Bounds.Known then
    Exit(False);
  var Shared:= TRect.Intersect(pFirst.Bounds.Rect, pSecond.Bounds.Rect);
  var Smaller:= Min(pFirst.Bounds.Rect.Width * pFirst.Bounds.Rect.Height, pSecond.Bounds.Rect.Width * pSecond.Bounds.Rect.Height);
  Result:= not Shared.IsEmpty and (Shared.Width * Shared.Height * 2 > Smaller);
end;

{ A label without FocusControl does nothing with its letter: label-accelerator-without-focuscontrol says so. }
function AnswersToLetter(const pObj: TVisualObject): Boolean;
begin
  if (pObj.Shown <> vsShown) or SameText(pObj.Text('ShowAccelChar'), 'False') or SameText(pObj.Text('Properties.ShowAccelChar'), 'False') then
    Exit(False);
  case pObj.Facts.Role of
    vrLabel, vrStaticText: Result:= pObj.Has('FocusControl');
    vrButton, vrCheck, vrGroup: Result:= True;
    vrPage: Result:= MatchText(pObj.ClsName, TAB_SHEETS);
  else
    Result:= False;
  end;
end;

function LetterOf(const pForm: TVisualForm; const pObj: TVisualObject; out pLetter: TLetter): Boolean;
begin
  pLetter:= Default(TLetter);
  if not AnswersToLetter(pObj) then
    Exit(False);
  var Caption: TVisualProp;
  pLetter.Obj:= pObj;
  pLetter.OwnCaption:= pObj.Find('Caption', Caption);
  if not pLetter.OwnCaption then
  begin
    var Action:= if pObj.Has('Action') then pForm.Find(InstanceOf(pObj) + pObj.Text('Action')) else nil;
    if (Action = nil) or not Action.Find('Caption', Caption) then
      Exit(False);
  end;
  pLetter.Path:= Caption.Path;
  pLetter.Key:= AcceleratorOf(Caption.Text);
  Result:= pLetter.Key <> #0;
end;

{ Is the pair a finding of dfm-conflicting-accelerator, or one of the ancestor form or frame both come from? }
function ReportedElsewhere(const pForm: TVisualForm; const pFirst, pSecond: TLetter): Boolean;
begin
  if not SameText(pFirst.Path, pSecond.Path) or not SameText(InstanceOf(pFirst.Obj), InstanceOf(pSecond.Obj)) then
    Exit(False);
  if not SameText(pFirst.Path, pForm.Path) then
    Exit(True);
  var Siblings:= (pFirst.Obj.Parent = pSecond.Obj.Parent) and pFirst.OwnCaption and pSecond.OwnCaption;
  Result:= Siblings and IsAcceleratorClass(pFirst.Obj.ClsName) and IsAcceleratorClass(pSecond.Obj.ClsName);
end;

{ The line in the form file for a control that can come from an ancestor or a frame. }
function LineOf(const pForm: TVisualForm; const pObj: TVisualObject): Integer;
begin
  var Up:= pObj;
  while (Up.Parent <> nil) and not SameText(Up.Path, pForm.Path) do
    Up:= Up.Parent;
  Result:= Up.Line;
end;

{ ---------- fonts ---------- }

{ 'Segoe UI Semibold' and 'Segoe UI' are one face for the eye, and so are the kinds of 'Segoe UI Variable'. }
function SameFace(const pFirst, pSecond: string): Boolean;
begin
  Result:= StartsText(pFirst, pSecond) or StartsText(pSecond, pFirst) or (StartsText(VARIABLE_FACE, pFirst) and StartsText(VARIABLE_FACE, pSecond));
end;

function HasPurpose(const pFont: string): Boolean;
begin
  Result:= False;
  for var Name in FONTS_WITH_A_PURPOSE do
    if StartsText(Name, pFont) then
      Exit(True);
end;

{ ---------- the check ---------- }

constructor TCheck.Create(const pCtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= pCtx;
  FFindings:= TList<TLintFinding>.Create;
  FChanges:= TVisualChanges.Create(pCtx);
  FHold:= TVisualSharing.Take(pCtx);
  FRun:= FHold.Run;
  FPairs:= TColourPairs.Create(pCtx, FRun, FChanges);
  FReported:= TDictionary<TVisualObject, Boolean>.Create;
  FMeanings:= MeaningNames(pCtx.Cfg, RULE_COLOUR_FIXED);
end;

destructor TCheck.Destroy;
begin
  FReported.Free;
  FPairs.Free;
  FChanges.Free;
  FFindings.Free;
  inherited;
end;

function TCheck.Run: TArray<TLintFinding>;
begin
  FRun.ForEach(CheckForm);
  Result:= FFindings.ToArray;
end;

procedure TCheck.Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= HINT;
  Finding.FilePath:= pForm.Path;
  Finding.StartLine:= pLine;
  Finding.StartCol:= 1;
  Finding.EndLine:= pLine;
  Finding.EndCol:= 1;
  Finding.Message:= pMessage;
  FFindings.Add(Finding);
end;

procedure TCheck.CheckForm(const pForm: TVisualForm);
begin
  FReported.Clear;
  if FCtx.Wants(RULE_LOW_CONTRAST) then
    CheckContrast(pForm);
  CheckPairs(pForm);
  if pForm.RootKind = rkDataModule then
    Exit;
  if FCtx.Wants(RULE_ACCELERATOR_TWICE) then
    CheckLetters(pForm);
  if FCtx.Wants(RULE_COLOUR_FIXED) then
    CheckColours(pForm);
  if FCtx.Wants(RULE_MIXED_FONTS) then
    CheckFonts(pForm);
end;

{ Can the user see both at the same time? Not on two pages of one page control, not in one place, not when code shows and hides one. }
function TCheck.BothAtOnce(const pForm: TVisualForm; const pFirst, pSecond: TLetter): Boolean;
begin
  var Outer:= CommonOuter(pFirst.Obj, pSecond.Obj);
  var First:= BranchOf(pFirst.Obj, Outer);
  var Second:= BranchOf(pSecond.Obj, Outer);
  if (First <> pFirst.Obj) and (Second <> pSecond.Obj) and (First.Facts.Role = vrPage) and (Second.Facts.Role = vrPage) then
    Exit(False);
  Result:= not InsideUnknown(pFirst.Obj, Outer) and not InsideUnknown(pSecond.Obj, Outer) and not InOnePlace(First, Second) and
    not FChanges.ChangedUpTo(pForm, pFirst.Obj, Outer, chShown) and not FChanges.ChangedUpTo(pForm, pSecond.Obj, Outer, chShown);
end;

procedure TCheck.CheckLetters(const pForm: TVisualForm);
begin
  var Letters: TArray<TLetter>:= nil;
  for var Obj in pForm.Objects do
  begin
    var Letter: TLetter;
    if not LetterOf(pForm, Obj, Letter) then
      Continue;
    for var First in Letters do
      if (First.Key = Letter.Key) and not ReportedElsewhere(pForm, First, Letter) and BothAtOnce(pForm, First, Letter) and
        not FChanges.ChangedInCode(pForm, First.Obj, chLetter) and not FChanges.ChangedInCode(pForm, Obj, chLetter) then
      begin
        Add(RULE_ACCELERATOR_TWICE, pForm, LineOf(pForm, Obj), Format('%s (%s) answers to Alt+%s, and so does %s (%s) in another part of the form: the key reaches only one of them.',
          [Obj.Key, Obj.ClsName, Letter.Key, First.Obj.Key, First.Obj.ClsName]));
        Break;
      end;
    Letters:= Letters + [Letter];
  end;
end;

{ Text of 18 points, or bold text of 14, may have less contrast (WCAG 2.1, 1.4.3). A font that is not known counts as large: silence is cheaper
  than a wrong finding. }
function IsLargeText(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
const
  LARGE_POINTS = 18;
  LARGE_BOLD_POINTS = 14;
begin
  var Pixels:= pForm.PixelsPerInch;
  if not Pixels.Known then
    Exit(True);
  var Font:= EffectiveFont(pObj, Pixels.Value, DefaultFormFont(0));
  if not Font.Known then
    Exit(True);
  var Points:= Abs(Font.Font.Height) * POINTS_PER_INCH / Pixels.Value;
  Result:= Points >= (if Font.Font.Bold then LARGE_BOLD_POINTS else LARGE_POINTS);
end;

{ 4.5 : 1 for text of normal size when the form fixes both colours, so that no theme can repair or explain it; 3 : 1 otherwise. }
function LeastContrast(const pForm: TVisualForm; const pObj: TVisualObject; const pText: string; const pBehind: TColourNames): Double;
begin
  Result:= LEAST_CONTRAST;
  var AllFixed:= FixedColour(pText);
  for var Name in pBehind do
    AllFixed:= AllFixed and FixedColour(Name);
  if AllFixed and not IsLargeText(pForm, pObj) then
    Result:= NORMAL_CONTRAST;
end;

{ A TcxStyle with two fixed colours: cells of a grid, tree or scheduler. }
procedure TCheck.CheckStyleContrast(const pForm: TVisualForm; const pObj: TVisualObject);
begin
  var Text, Back: TColor;
  if not SameText(pObj.Path, pForm.Path) or not FixedColour(pObj.Text('TextColor'), Text) or not FixedColour(pObj.Text('Color'), Back) or
    FChanges.ChangedInCode(pForm, pObj, chColour) or StyleWithoutText(pForm, pObj) then
    Exit;
  var Contrast:= ContrastRatio(Text, Back);
  { the same colour twice hides the text on purpose: dfm-colour-fixed is silent about it too }
  if Text = Back then
    FReported.AddOrSetValue(pObj, True);
  if (Text = Back) or (Contrast >= NORMAL_CONTRAST) or ((Contrast >= LEAST_CONTRAST) and pObj.Has('Font.Height')) then
    Exit;
  FReported.AddOrSetValue(pObj, True);
  Add(RULE_LOW_CONTRAST, pForm, pObj.Line, Format('%s (%s): the text is %s on %s, a contrast of %.1f : 1; below 4.5 : 1 a text of normal size is hard to read.',
    [pObj.Key, pObj.ClsName, pObj.Text('TextColor'), pObj.Text('Color'), Contrast], TFormatSettings.Invariant));
end;

procedure TCheck.CheckContrast(const pForm: TVisualForm);
begin
  for var Obj in pForm.Objects do
  begin
    if SameText(Obj.ClsName, 'TcxStyle') then
    begin
      CheckStyleContrast(pForm, Obj);
      Continue;
    end;
    if (Obj.Shown <> vsShown) or (Obj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrEdit, vrPanel]) or not FRun.BelongsTo(pForm, Obj) or
      SameText(Obj.Text('Enabled'), 'False') then
      Continue;
    if (Obj.Facts.Role in [vrLabel, vrStaticText, vrPanel]) and not HasLetter(Obj.Text('Caption')) then
      Continue;
    { a caption that is still the name was not written to be read, and mostly other controls cover it }
    if (Obj.Facts.Role = vrPanel) and not ShowsCaption(Obj) then
      Continue;
    var Text:= TextColourOf(Obj);
    var Behind: string;
    var Backs:= BehindText(Obj);
    var Best:= BestContrast(Text, Backs, Behind);
    if (Best = 0) or (Best >= NORMAL_CONTRAST) then
      Continue;
    var Least:= LeastContrast(pForm, Obj, Text, Backs);
    if (Best >= Least) or LiesOnPicture(Obj) or FChanges.ChangedUpTo(pForm, Obj, nil, chColour) then
      Continue;
    FReported.AddOrSetValue(Obj, True);
    Add(RULE_LOW_CONTRAST, pForm, Obj.Line, Format('%s (%s): the text is %s on %s, a contrast of %.1f : 1; below %.1f : 1 %sis hard to read.',
      [Obj.Key, Obj.ClsName, Text, Behind, Best, Least, if SameValue(Least, LEAST_CONTRAST) then 'it ' else 'a text of normal size '], TFormatSettings.Invariant));
  end;
end;

{ One finding per form with the count and the first places. pEnd says what goes wrong. }
procedure TCheck.AddHits(const pRule: string; const pForm: TVisualForm; const pHits: TArray<TColourHit>; const pStart, pEnd: string);
begin
  if pHits = nil then
    Exit;
  var Names: TArray<string>:= nil;
  for var Hit in pHits do
  begin
    if Hit.Obj <> nil then
      FReported.AddOrSetValue(Hit.Obj, True);
    if Length(Names) < NAMED_CONTROLS then
      Names:= Names + [Format('%s (line %d)', [Hit.Text, Hit.Line])];
  end;
  Add(pRule, pForm, pHits[0].Line, Format('%s: %s. %s%s. %s', [pForm.Root.ObjName, Format(pStart, [Length(pHits)]), string.Join('; ', Names),
    if Length(pHits) > NAMED_CONTROLS then '; ...' else '', pEnd]));
end;

procedure TCheck.CheckPairs(const pForm: TVisualForm);
begin
  if FCtx.Wants(RULE_HALF_PAIR) then
    AddHits(RULE_HALF_PAIR, pForm, FPairs.HalfPairs(pForm), '%d colour(s) without the other half', 'In a dark style, skin or high-contrast theme the text and its background can ' +
      'become equally light or dark. Set both, or neither.');
  if FCtx.Wants(RULE_PAIR_MIXED) then
    AddHits(RULE_PAIR_MIXED, pForm, FPairs.MixedPairs(pForm), '%d system colour(s) of two different pairs', 'Windows promises contrast only inside a pair.');
  if FCtx.Wants(RULE_COLOUR_IGNORED) then
    AddHits(RULE_COLOUR_IGNORED, pForm, FPairs.Ignored(pForm), '%d colour(s) that a VCL style of the program hides', 'The style draws the control in its own colours. Take the element ' +
      'out of StyleElements and set both colours, or remove the colour.');
  if FCtx.Wants(RULE_SKIN_DIFFERS) then
    AddHits(RULE_SKIN_DIFFERS, pForm, FPairs.OwnSkins(pForm), '%d control(s) with a skin setting of their own', 'They keep it when the user chooses another skin.');
end;

{ Does the name say that the colour is meant: ErrorLabel, pnlWarning? }
function TCheck.HasMeaning(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Word in FMeanings do
    if ContainsText(pObj.ObjName, Word) then
      Exit(True);
end;

{ The system colour for a fixed one, '' when the colour is allowed or not used: a text that reads on light and dark, a real colour, a pair the
  form sets completely, a colour the VCL style replaces. }
function TCheck.BetterColour(const pForm: TVisualForm; const pObj: TVisualObject; const pProp: TVisualProp): string;
begin
  Result:= '';
  var Value: TColor;
  var IsText:= MatchText(pProp.Name, TEXT_COLOURS);
  if not (IsText or MatchText(pProp.Name, BACKGROUNDS)) or not FixedColour(pProp.Text, Value) then
    Exit;
  if IsText and ReadsOnBoth(Value) then
    Exit;
  var Element:= if IsText then 'seFont' else 'seClient';
  if (FPairs.SourceOf(pForm.Path) = csVclStyle) and not (pObj.Has('StyleElements') and not ContainsText(pObj.Text('StyleElements'), Element)) then
    Exit;
  if IsText then
  begin
    { black on a yellow note: both halves are fixed, and the background carries the meaning }
    var Behind: TColourNames:= [pObj.Text('Style.Color')];
    if not pObj.Has('Style.Color') then
      Behind:= BehindText(pObj);
    var Back: TColor;
    if (Length(Behind) = 1) and FixedColour(Behind[0], Back) and not IsGrey(Back) then
      Exit;
    if SameText(pProp.Name, 'Style.Font.Color') then
      Exit; { DevExpress reads TextColor }
  end;
  Result:= SystemColourFor(Value, IsText, pObj.Facts.Role = vrEdit);
end;

{ A panel of one or two pixels is a line and has to differ from the form; a control for pictures shows them on a colour of its own; a report is paper. }
function IsLineOrPicture(const pObj: TVisualObject): Boolean;
const
  LINE = 4;
begin
  Result:= (StrToIntDef(pObj.Text('Height'), LINE) < LINE) or (StrToIntDef(pObj.Text('Width'), LINE) < LINE);
  for var Word in ['Image', 'ImgView', 'PaintBox', 'Picture', 'Chart', 'Tfrx', 'TQR'] do
    Result:= Result or ContainsText(pObj.ClsName, Word);
end;

procedure TCheck.CheckColours(const pForm: TVisualForm);
begin
  var Hits: TArray<TColourHit>:= nil;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Facts.Role in [vrNonVisual, vrReport, vrDecoration]) or (Obj.Shown = vsReport) or FReported.ContainsKey(Obj) or HasMeaning(Obj) or IsLineOrPicture(Obj) then
      Continue;
    for var Prop in Obj.Props do
    begin
      if not SameText(Prop.Path, pForm.Path) then
        Continue;
      var Better:= BetterColour(pForm, Obj, Prop);
      if (Better = '') or FChanges.ChangedInCode(pForm, Obj, chColour) then
        Continue;
      var Hit: TColourHit;
      Hit.Obj:= Obj;
      Hit.Line:= Prop.Line;
      Hit.Text:= Format('%s.%s = %s, better %s', [if Obj.Key <> '' then Obj.Key else Obj.ObjName, Prop.Name, Prop.Text, Better]);
      Hits:= Hits + [Hit];
    end;
  end;
  AddHits(RULE_COLOUR_FIXED, pForm, Hits, '%d colour(s) that do not follow Windows', 'In a dark style or a high-contrast theme they stay as they are.');
end;

procedure TCheck.CheckFonts(const pForm: TVisualForm);
type
  TFace = record
    Name, Controls: string;
    Count: Integer;
  end;
begin
  var Pixels:= pForm.PixelsPerInch;
  if not Pixels.Known then
    Exit;
  var Faces: TArray<TFace>:= nil;
  var Sizes: TArray<Integer>:= nil;
  var Own:= False;
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or (Obj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrEdit, vrButton, vrCheck, vrGroup]) then
      Continue;
    var Font:= EffectiveFont(Obj, Pixels.Value, DefaultFormFont(0));
    if not Font.Known or (Font.Why <> '') or HasPurpose(Font.Font.Name) then
      Continue;
    Own:= Own or SameText(Obj.Path, pForm.Path);
    var Size:= Round(Abs(Font.Font.Height) * POINTS_PER_INCH / Pixels.Value);
    if not TArray.Contains<Integer>(Sizes, Size) then
      Sizes:= Sizes + [Size];
    var At:= 0;
    while (At < Length(Faces)) and not SameFace(Faces[At].Name, Font.Font.Name) do
      Inc(At);
    if At = Length(Faces) then
    begin
      SetLength(Faces, At + 1);
      Faces[At].Name:= Font.Font.Name;
    end;
    Inc(Faces[At].Count);
    if Faces[At].Count <= NAMED_CONTROLS then
      Faces[At].Controls:= Faces[At].Controls + (if Faces[At].Count > 1 then ', ' else '') + Obj.Key;
  end;
  if not Own or ((Length(Faces) < 2) and (Length(Sizes) <= MOST_SIZES)) then
    Exit;
  var Parts: TArray<string>:= nil;
  for var Face in Faces do
    Parts:= Parts + [Format('%s in %d (%s%s)', [Face.Name, Face.Count, Face.Controls, if Face.Count > NAMED_CONTROLS then ' ...' else ''])];
  TArray.Sort<Integer>(Sizes);
  var Points: TArray<string>:= nil;
  for var Size in Sizes do
    Points:= Points + [Size.ToString];
  Add(RULE_MIXED_FONTS, pForm, pForm.Root.Line, Format('%s mixes fonts: %s. Sizes in points: %s.', [pForm.Root.ObjName, string.Join('; ', Parts), string.Join(', ', Points)]));
end;

class procedure TV300VisualIdeasRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_ACCELERATOR_TWICE, CATEGORY_VISUAL, HINT, 'Two controls in different containers of a form, or in a form and its ancestor or frame, answer to the same ' +
    'Alt key; siblings are reported by dfm-conflicting-accelerator; lint-all only', True));
  ADecls.Add(V151Rule(RULE_LOW_CONTRAST, CATEGORY_VISUAL, HINT, 'The colour of a text is so close to its background that it is hard to read: contrast below 3 : 1, ' +
    'below 4.5 : 1 for text of normal size when the form fixes both colours; lint-all only', True));
  ADecls.Add(V151Rule(RULE_COLOUR_FIXED, CATEGORY_VISUAL, HINT, 'A form stores black, white or grey where a system colour fits (clWindow, clBtnFace, clWindowText): one finding per ' +
    'form with the first places; lint-all only', False, MeaningParams));
  ADecls.Add(V151Rule(RULE_MIXED_FONTS, CATEGORY_VISUAL, HINT, 'The texts of a form use several font faces, or more than three sizes: one finding per form; lint-all only', False));
  ADecls.Add(V151Rule(RULE_HALF_PAIR, CATEGORY_VISUAL, HINT, 'A control has a fixed background and a text colour that follows Windows, the style or the skin, or the reverse: ' +
    'in a dark style the text cannot be read; one finding per form; lint-all only', True));
  ADecls.Add(V151Rule(RULE_PAIR_MIXED, CATEGORY_VISUAL, HINT, 'A control has the background of one pair of system colours and the text colour of another, for example ' +
    'clHighlight without clHighlightText; one finding per form; lint-all only', False));
  ADecls.Add(V151Rule(RULE_COLOUR_IGNORED, CATEGORY_VISUAL, HINT, 'The program sets a VCL style and a control has a colour that the style never shows, because StyleElements holds ' +
    'seClient or seFont; one finding per form; lint-all only', False));
  ADecls.Add(V151Rule(RULE_SKIN_DIFFERS, CATEGORY_VISUAL, HINT, 'A DevExpress control has its own SkinName, NativeStyle or Kind, different from the skin controller of the ' +
    'program; one finding per form; lint-all only', False));
end;

class function TV300VisualIdeasRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Rule:= '';
  for var Id in [RULE_SKIN_DIFFERS, RULE_COLOUR_IGNORED, RULE_PAIR_MIXED, RULE_HALF_PAIR, RULE_MIXED_FONTS, RULE_COLOUR_FIXED, RULE_LOW_CONTRAST, RULE_ACCELERATOR_TWICE] do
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
