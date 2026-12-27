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
  /// <summary>Rule id: a form with several font faces or many sizes.</summary>
  RULE_MIXED_FONTS = 'dfm-mixed-fonts';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms, so they run in lint-all only.</remarks>
  TV300VisualIdeasRules = class
  public
    /// <summary>Declares the four rules.</summary>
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
  System.RegularExpressions,
  Vcl.Graphics,
  DRagLint.Hover.Contrast,
  DRagLint.Storage.SQLite,
  DRagLint.V154.DFM.Support,
  DRagLint.V270.Support,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.Model,
  DRagLint.Visual.TextPlace;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  UNIT_EXTENSION = '.pas';
  { WCAG 2.1, 1.4.3: the ratio for large text; below it a text of any size is hard to read }
  LEAST_CONTRAST = 3.0;
  { a title, the texts and a small remark are three sizes }
  MOST_SIZES = 3;
  NAMED_CONTROLS = 3;
  POINTS_PER_INCH = 72;
  ONLY_RGB = $FFFFFF;
  VARIABLE_FACE = 'Segoe UI Variable';
  CX_CONTROLLER = 'Style.StyleController';
  TAB_SHEETS: array[0..1] of string = ('TTabSheet', 'TcxTabSheet');
  { containers whose background was looked up in the VCL source; others can draw a picture or a gradient }
  PLAIN_CONTAINERS: array[0..4] of string = ('TPanel', 'TGroupBox', 'TRadioGroup', 'TScrollBox', 'TTabSheet');
  BACKGROUNDS: array[0..1] of string = ('Color', 'Style.Color');
  TEXT_COLOURS: array[0..3] of string = ('Font.Color', 'Style.TextColor', 'Style.Font.Color', 'TitleFont.Color');
  { a sign is no text, and code is written in a fixed-pitch font on purpose }
  FONTS_WITH_A_PURPOSE: array[0..15] of string = ('Wingdings', 'Webdings', 'Marlett', 'Symbol', 'Segoe MDL2', 'Segoe Fluent', 'Segoe UI Symbol',
    'Segoe UI Emoji', 'Courier', 'Consolas', 'Lucida Console', 'Cascadia', 'Fixedsys', 'Terminal', 'Bookshelf Symbol', 'MT Extra');
  SQL_CHANGES = 'SELECT f.path, r.receiver_text, LOWER(r.name_text) FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE COALESCE(r.receiver_text, '''') <> '''' AND ' +
    '(((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''visible'', ''parent'', ''caption'', ''action'', ''focuscontrol'', ' +
    '''color'', ''textcolor'', ''parentcolor'', ''parentfont'', ''font'', ''style'', ''transparent'', ''parentbackground'')) ' +
    'OR LOWER(r.name_text) IN (''show'', ''hide'', ''bringtofront'', ''sendtoback'', ''assign''))';

type
  { What code can change about a control. }
  TChange = (chShown, chLetter, chColour);
  TChanges = set of TChange;

  { A control that answers to Alt and a letter. }
  TLetter = record
    Obj: TVisualObject;
    Key: Char;
    { the form file its caption is written in }
    Path: string;
    { the caption is a value of the control itself, not of its action }
    OwnCaption: Boolean;
  end;

  { Colours as the form file writes them. }
  TColours = TArray<string>;

  TSystemColour = record
    Name: string;
    Value: TColor;
  end;

  TCheck = class
  strict private
    FCtx: TV151ProjectCtx;
    FHold: IVisualRunHold;  // dl:ok field-could-be-local@bdae -- REVIEWED 2026-12-27 INT30: the interface reference keeps the shared run alive as long as the check uses it
    FRun: TVisualRun; { of FHold }
    FIndex: TIndexReader;
    FFindings: TList<TLintFinding>;
    FChanges: TDictionary<string, TChanges>;
    FCode: TDictionary<string, string>;
    procedure LoadChanges;
    procedure AddChange(const pPath, pReceiver: string; pChange: TChange);
    function CodeOf(const pUnit: string): string;
    function ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pChange: TChange): Boolean;
    function ChangedUpTo(const pForm: TVisualForm; const pObj, pOuter: TVisualObject; pChange: TChange): Boolean;
    procedure Add(const pRule: string; const pForm: TVisualForm; pLine: Integer; const pMessage: string);
    procedure CheckForm(const pForm: TVisualForm);
    procedure CheckLetters(const pForm: TVisualForm);
    function BothAtOnce(const pForm: TVisualForm; const pFirst, pSecond: TLetter): Boolean;
    procedure CheckContrast(const pForm: TVisualForm);
    procedure CheckColours(const pForm: TVisualForm);
    procedure CheckFonts(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

const
  { Windows 10 and 11 with the standard light theme, $BBGGRR }
  SYSTEM_COLOURS: array[0..19] of TSystemColour = (
    (Name: 'clWindow'; Value: $FFFFFF), (Name: 'clWindowText'; Value: 0), (Name: 'clBtnFace'; Value: $F0F0F0), (Name: 'clBtnText'; Value: 0),
    (Name: 'clGrayText'; Value: $6D6D6D), (Name: 'clHighlight'; Value: $D77800), (Name: 'clHighlightText'; Value: $FFFFFF),
    (Name: 'clInfoBk'; Value: $E1FFFF), (Name: 'clInfoText'; Value: 0), (Name: 'clBtnShadow'; Value: $A0A0A0), (Name: 'clBtnHighlight'; Value: $FFFFFF),
    (Name: 'clMenu'; Value: $F0F0F0), (Name: 'clMenuText'; Value: 0), (Name: 'clAppWorkSpace'; Value: $ABABAB), (Name: 'cl3DLight'; Value: $E3E3E3),
    (Name: 'cl3DDkShadow'; Value: $696969), (Name: 'clCaptionText'; Value: 0), (Name: 'clActiveCaption'; Value: $D1B499),
    (Name: 'clInactiveCaption'; Value: $DBCDBF), (Name: 'clScrollBar'; Value: $C8C8C8));

{ ---------- colours ---------- }

{ A colour of its own: clRed, $00C08000. clNone and clDefault are large positive numbers and no colour. }
function FixedColour(const pText: string; out pColour: TColor): Boolean;
begin
  var Value: Integer;
  Result:= (IdentToColor(pText, Value) or TryStrToInt(pText, Value)) and (Value >= 0) and (Value < clNone);
  pColour:= Value and ONLY_RGB;
end;

{ A colour as a form file writes it. False for clNone, clDefault and a name nobody knows. }
function ColourOf(const pText: string; out pColour: TColor): Boolean;
begin
  for var Known in SYSTEM_COLOURS do
    if SameText(Known.Name, pText) then
    begin
      pColour:= Known.Value;
      Exit(True);
    end;
  Result:= FixedColour(pText, pColour);
end;

{ A colour that stays the same when the user or a style changes the colours of Windows. }
function IsFixedColour(const pText: string): Boolean;
begin
  var Colour: TColor;
  Result:= FixedColour(pText, Colour);
end;
function IsCx(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Publishes(CX_CONTROLLER) = vaYes) or pObj.Has('Style.Color') or pObj.Has('Style.TextColor') or pObj.Has('Style.Font.Color');
end;

{ The colour of a text as written; '' when a style controller, a skin or a missing form decides it. }
function TextColourOf(const pObj: TVisualObject): string;
begin
  if IsCx(pObj) then
    Exit(pObj.Text(if pObj.Has('Style.TextColor') then 'Style.TextColor' else 'Style.Font.Color'));
  Result:= 'clWindowText';
  var Up:= pObj;
  while Up <> nil do
  begin
    if Up.Incomplete then
      Exit('');
    if Up.Has('Font.Color') then
      Exit(Up.Text('Font.Color'));
    Up:= Up.Parent;
  end;
end;

{ Both sets; nil when one of them is not known. }
function Either(const pFirst, pSecond: TColours): TColours;
begin
  Result:= if (pFirst = nil) or (pSecond = nil) then nil else pFirst + pSecond;
end;

{ The colours the area inside a container can have; nil when that is not known. With a theme a panel shows the background of its parent
  unless ParentBackground is False, without one its own colour. }
function SurfaceOf(const pObj: TVisualObject): TColours;
begin
  if (pObj = nil) or pObj.Incomplete or pObj.Has('OnPaint') then
    Exit(nil);
  if pObj.Parent = nil then
  begin
    Result:= nil;
    if pObj.Has('Color') then
      Result:= [pObj.Text('Color')]
    else if pObj.Facts.Role = vrForm then
      Result:= ['clBtnFace'];
    Exit;
  end;
  if (pObj.Facts.Role <> vrForm) and not MatchText(pObj.ClsName, PLAIN_CONTAINERS) then
    Exit(nil);
  if pObj.Has('Color') and SameText(pObj.Text('ParentBackground'), 'False') then
    Exit(TColours.Create(pObj.Text('Color')));
  Result:= SurfaceOf(pObj.Parent);
  if pObj.Has('Color') then
    Result:= Either(Result, TColours.Create(pObj.Text('Color')))
  else if SameText(pObj.ClsName, 'TTabSheet') then
    Result:= Either(TColours.Create('clBtnFace'), TColours.Create('clWindow'))
  else if SameText(pObj.ClsName, 'TPanel') and not SameText(pObj.Text('ParentColor'), 'True') then
    Result:= Either(Result, TColours.Create('clBtnFace'));
end;

{ The colours that can lie behind the text of a control; nil when that is not known. }
function BehindText(const pObj: TVisualObject): TColours;
begin
  var Name:= if IsCx(pObj) then 'Style.Color' else 'Color';
  if pObj.Facts.Role = vrPanel then
    Exit(SurfaceOf(pObj));
  if pObj.Facts.Role = vrEdit then
  begin
    if pObj.Has(Name) then
      Result:= [pObj.Text(Name)]
    else if SameText(pObj.Text('ParentColor'), 'True') then
      Result:= SurfaceOf(pObj.Parent)
    else
      Result:= ['clWindow'];
    Exit;
  end;
  if not pObj.Has(Name) or SameText(pObj.Text('Transparent'), 'True') then
    Exit(SurfaceOf(pObj.Parent));
  Result:= TColours.Create(pObj.Text(Name));
  if not SameText(pObj.Text('Transparent'), 'False') then
    Result:= Either(Result, SurfaceOf(pObj.Parent));
end;

{ The contrast on the background where the text reads best, and that background; 0 when a colour is not known. }
function BestContrast(const pText: string; const pBehind: TColours; out pBest: string): Double;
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

{ Does a picture, a shape or a control nobody knows lie where the control is? }
function LiesOnPicture(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  if (pObj.Parent = nil) or (pObj.Facts.Role = vrEdit) then
    Exit;
  for var Other in pObj.Parent.Children do
    if (Other <> pObj) and (Other.Facts.Role in [vrDecoration, vrGraphic, vrUnknown]) and Other.Bounds.Known and pObj.Bounds.Known and
      Other.Bounds.Rect.IntersectsWith(pObj.Bounds.Rect) then
      Exit(True);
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
  FChanges:= TDictionary<string, TChanges>.Create;
  FCode:= TDictionary<string, string>.Create;
  FIndex:= TIndexReader.Create(pCtx.Store);
  FHold:= TVisualSharing.Take(pCtx);
  FRun:= FHold.Run;
  LoadChanges;
end;

destructor TCheck.Destroy;
begin
  FIndex.Free;
  FCode.Free;
  FChanges.Free;
  FFindings.Free;
  inherited;
end;

function TCheck.Run: TArray<TLintFinding>;
begin
  FRun.ForEach(CheckForm);
  Result:= FFindings.ToArray;
end;

procedure TCheck.LoadChanges;
begin
  if not FIndex.Ready then
    Exit;
  var Query:= FIndex.Open(SQL_CHANGES, []);
  try
    while not Query.Eof do
    begin
      var Name:= Query.Fields[2].AsString;
      AddChange(LowerCase(Query.Fields[0].AsString), LowerCase(Query.Fields[1].AsString),
        if MatchStr(Name, ['visible', 'parent', 'show', 'hide', 'bringtofront', 'sendtoback']) then chShown
        else if MatchStr(Name, ['caption', 'action', 'focuscontrol']) then chLetter else chColour);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

{ Kept as `unit|control`, and for a control behind the name of a form or variable (`Form2.Label1`) also as `|control`: any unit. }
procedure TCheck.AddChange(const pPath, pReceiver: string; pChange: TChange);
begin
  var Before:= '';
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= Part.Trim;
    if Name = 'self' then
      Continue;
    var Places: TArray<string>:= [pPath];
    if Before <> '' then
      Places:= Places + [''];
    for var Place in Places do
    begin
      var Changes: TChanges;
      if not FChanges.TryGetValue(Place + '|' + Name, Changes) then
        Changes:= [];
      FChanges.AddOrSetValue(Place + '|' + Name, Changes + [pChange]);
    end;
    Before:= Name;
  end;
end;

function TCheck.CodeOf(const pUnit: string): string;
begin
  if FCode.TryGetValue(LowerCase(pUnit), Result) then
    Exit;
  Result:= FIndex.TextOf(pUnit).CodeOf(1, MaxInt);
  FCode.Add(LowerCase(pUnit), Result);
end;

{ Also True when the unit of the form, of an ancestor or of a frame names the control in a with statement or hands it to a routine. }
function TCheck.ChangedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pChange: TChange): Boolean;
begin
  if (pObj.ObjName = '') or (pObj.Parent = nil) then
    Exit(False);
  var Changes: TChanges;
  if FChanges.TryGetValue('|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes) then
    Exit(True);
  var Units: TArray<string>:= [LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION))];
  for var Prop in pObj.Props do
  begin
    var Beside:= LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION));
    if not MatchStr(Beside, Units) then
      Units:= Units + [Beside];
  end;
  var Handed:= TRegEx.Create(Format('\bwith\b[^;]*\b%0:s\b(?!\.)[^;]*\bdo\b|[(,\[]\s*%0:s\s*[),\]](?!\s*:)', [TRegEx.Escape(pObj.ObjName)]), [roIgnoreCase]);
  for var CodeUnit in Units do
    if (FChanges.TryGetValue(CodeUnit + '|' + LowerCase(pObj.ObjName), Changes) and (pChange in Changes)) or
      Handed.IsMatch(CodeOf(CodeUnit)) then
      Exit(True);
  Result:= False;
end;

{ The control and every one around it, without pOuter. }
function TCheck.ChangedUpTo(const pForm: TVisualForm; const pObj, pOuter: TVisualObject; pChange: TChange): Boolean;
begin
  Result:= False;
  var Up:= pObj;
  while (Up <> nil) and (Up <> pOuter) do
  begin
    if ChangedInCode(pForm, Up, pChange) then
      Exit(True);
    Up:= Up.Parent;
  end;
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
  if pForm.RootKind = rkDataModule then
    Exit;
  if FCtx.Wants(RULE_ACCELERATOR_TWICE) then
    CheckLetters(pForm);
  if FCtx.Wants(RULE_LOW_CONTRAST) then
    CheckContrast(pForm);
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
    not ChangedUpTo(pForm, pFirst.Obj, Outer, chShown) and not ChangedUpTo(pForm, pSecond.Obj, Outer, chShown);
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
        not ChangedInCode(pForm, First.Obj, chLetter) and not ChangedInCode(pForm, Obj, chLetter) then
      begin
        Add(RULE_ACCELERATOR_TWICE, pForm, LineOf(pForm, Obj), Format('%s (%s) answers to Alt+%s, and so does %s (%s) in another part of the form: the key reaches only one of them.',
          [Obj.Key, Obj.ClsName, Letter.Key, First.Obj.Key, First.Obj.ClsName]));
        Break;
      end;
    Letters:= Letters + [Letter];
  end;
end;

procedure TCheck.CheckContrast(const pForm: TVisualForm);
begin
  for var Obj in pForm.Objects do
  begin
    if (Obj.Shown <> vsShown) or (Obj.Facts.Role not in [vrLabel, vrStaticText, vrDataText, vrEdit, vrPanel]) or not FRun.BelongsTo(pForm, Obj) then
      Continue;
    if (Obj.Facts.Role in [vrLabel, vrStaticText, vrPanel]) and not HasLetter(Obj.Text('Caption')) then
      Continue;
    var Text:= TextColourOf(Obj);
    var Behind: string;
    var Best:= BestContrast(Text, BehindText(Obj), Behind);
    if (Best = 0) or (Best >= LEAST_CONTRAST) or LiesOnPicture(Obj) or ChangedUpTo(pForm, Obj, nil, chColour) then
      Continue;
    Add(RULE_LOW_CONTRAST, pForm, Obj.Line, Format('%s (%s): the text is %s on %s, a contrast of %.1f : 1; below 3 : 1 it is hard to read.',
      [Obj.Key, Obj.ClsName, Text, Behind, Best], TFormatSettings.Invariant));
  end;
end;
procedure TCheck.CheckColours(const pForm: TVisualForm);
begin
  var Backs:= 0;
  var Texts:= 0;
  var Names: TArray<string>:= nil;
  for var Obj in pForm.Objects do
  begin
    if Obj.Facts.Role in [vrNonVisual, vrReport] then
      Continue;
    var Before:= Backs + Texts;
    for var Prop in Obj.Props do
      if SameText(Prop.Path, pForm.Path) and IsFixedColour(Prop.Text) then
        if MatchText(Prop.Name, BACKGROUNDS) then
          Inc(Backs)
        else if MatchText(Prop.Name, TEXT_COLOURS) then
          Inc(Texts);
    if (Backs + Texts > Before) and (Length(Names) < NAMED_CONTROLS) then
      Names:= Names + [if Obj.Key <> '' then Obj.Key else Obj.ObjName];
  end;
  if Names <> nil then
    Add(RULE_COLOUR_FIXED, pForm, pForm.Root.Line, Format('%s has %d background and %d text colours that do not follow the colours of Windows (%s%s): with a dark or a high-contrast ' +
      'theme they can be unreadable beside the others.', [pForm.Root.ObjName, Backs, Texts, string.Join(', ', Names), if Backs + Texts > Length(Names) then ' ...' else '']));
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
  ADecls.Add(V151Rule(RULE_LOW_CONTRAST, CATEGORY_VISUAL, HINT, 'The colour of a text is so close to its background that it is hard to read (contrast below 3 : 1); ' +
    'lint-all only', False));
  ADecls.Add(V151Rule(RULE_COLOUR_FIXED, CATEGORY_VISUAL, HINT, 'A form stores colours that do not follow the colours of Windows: one finding per form with the counts; ' +
    'lint-all only', False));
  ADecls.Add(V151Rule(RULE_MIXED_FONTS, CATEGORY_VISUAL, HINT, 'The texts of a form use several font faces, or more than three sizes: one finding per form; lint-all only', False));
end;

class function TV300VisualIdeasRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Rule:= '';
  for var Id in [RULE_MIXED_FONTS, RULE_COLOUR_FIXED, RULE_LOW_CONTRAST, RULE_ACCELERATOR_TWICE] do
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
