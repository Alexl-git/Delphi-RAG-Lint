unit DRagLint.V300.VisualCut;

{ dfm-text-cut and dfm-caption-cut (2.10, category visual, both OFF): a text of a form is larger than the room its control gives it, so
  the user sees a part of it. The size of the text is measured with the drawing calls of the VCL, see DRagLint.Visual.Text.

  WHAT COUNTS AS CUT. Two columns or two rows of drawn pixels or more, so no trailing blanks and no empty part of a line; of several
  lines half a line or more. The model was compared with controls that were drawn at the size of the form. A text fits by itself
  with AutoSize, unless Align sets the size of the control.

  SILENT when the answer is not in the form file: a caption that code sets or that is a place holder, a control handed to a
  routine, a font that is not installed or only assumed, a class whose margins were not measured, a button with a picture out of a list, a
  text that is turned. Silent on purpose: a label that ends its text with three dots, a text
  without a letter, with the time of day or with a binding in braces, a control without a size.

  A CONTROL OF AN ANCESTOR OR A FRAME is reported there. An heir that gives it a larger font has the finding on the line of that font. A frame has
  no font of its own, so a text of it is reported where the frame is used. Once for each text: not again in the next heir or for the next use. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate,
  DRagLint.Visual.TextPlace;

const
  /// <summary>Option of both rules: the smallest number of pixels cut that is reported; 2 when it is not set.</summary>
  OPTION_SMALLEST_CUT = 'smallest_cut';
  /// <summary>Rule id: the text of a label or static text is cut, or an edit or data field is lower than a line.</summary>
  RULE_TEXT_CUT = 'dfm-text-cut';
  /// <summary>Rule id: the caption of a button, check box, radio button or group box is cut, or the title of a grid column.</summary>
  RULE_CAPTION_CUT = 'dfm-caption-cut';

type
  /// <summary>What is lost of a text: nothing, columns of pixels, whole lines, rows of pixels.</summary>
  TVisualCutKind = (ckNone, ckWidth, ckLines, ckRows);

  /// <summary>How much of a text is cut.</summary>
  TVisualCut = record
    /// <summary>What is lost.</summary>
    Kind: TVisualCutKind;
    /// <summary>Pixels, or lines for ckLines.</summary>
    Lost: Integer;
  end;

  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms, so they run in lint-all only.</remarks>
  TV300VisualCutRules = class
  public
    /// <summary>Declares the two rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>One finding per control, on its line in the form file; one 'info' finding 'NOT RUN' when the class table is
    /// missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>The two rules for one form at a time, as SimulateChange needs them.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
    /// <param name="pRules">The ids to report; an empty list = both.</param>
    /// <returns>The check. A control whose text cannot be judged is given to TVisualLook.AddNotJudged with the reason.</returns>
    class function CheckOf(const pRun: TVisualRun; const pRules: TArray<string> = nil): IVisualCheck; static;
    /// <summary>The judgement behind a finding, for the check itself and for `form-realign`: is the text of this control cut?</summary>
    /// <param name="pRun">The project.</param>
    /// <param name="pForm">The form with its layout calculated.</param>
    /// <param name="pObj">A control of it.</param>
    /// <param name="pPlace">The text and its room; read only for True.</param>
    /// <param name="pCut">What is lost; read only for True.</param>
    /// <param name="pNotJudged">For False: why the text cannot be judged; empty when it is not cut or no text of these rules.</param>
    /// <returns>True when dfm-text-cut or dfm-caption-cut reports the control in this form.</returns>
    class function FindCut(const pRun: TVisualRun; const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TVisualTextPlace;
      out pCut: TVisualCut; out pNotJudged: string): Boolean; static;
    /// <summary>FindCut for any control the form shows, also one whose finding is made in its ancestor form or frame.</summary>
    /// <param name="pRun">See FindCut.</param>
    /// <param name="pForm">See FindCut.</param>
    /// <param name="pObj">See FindCut.</param>
    /// <param name="pPlace">See FindCut.</param>
    /// <param name="pCut">See FindCut.</param>
    /// <param name="pNotJudged">See FindCut.</param>
    /// <param name="pGiven">What the caller already gave the control as the code does: ccText judges the caption as the form holds it, ccFont the font.</param>
    /// <returns>True when the user sees a part of the text only.</returns>
    class function IsCut(const pRun: TVisualRun; const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TVisualTextPlace;
      out pCut: TVisualCut; out pNotJudged: string; pGiven: TCodeChanges = []): Boolean; static;
    /// <summary>The rule that reports a control.</summary>
    /// <param name="pObj">A control FindCut said True for.</param>
    /// <returns>RULE_TEXT_CUT or RULE_CAPTION_CUT.</returns>
    class function RuleOf(const pObj: TVisualObject): string; static;
    /// <summary>What is lost, in one sentence without a full stop.</summary>
    /// <param name="pPlace">From FindCut.</param>
    /// <param name="pCut">From FindCut.</param>
    /// <returns>The sentence.</returns>
    class function Describe(const pPlace: TVisualTextPlace; const pCut: TVisualCut): string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.V312.FontSizeInCode,
  DRagLint.V312.ShownByCode,
  DRagLint.Report.FontCode,
  DRagLint.Report.FontMeter, // dl:unit DRagLint.Report.FontMeter accepted -- the standard resolution is declared with the meter
  DRagLint.Report.FormImages,
  DRagLint.Visual.ClassFacts,
  DRagLint.Visual.FieldText,
  DRagLint.Visual.Text;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  PIXELS_CUT = 2;
  CX_WORD_WRAP = 'Properties.WordWrap';
  TIME_OF_DAY = '\d:\d\d';
  BINDING = '\{.+\}';
  MOST_SHOWN = 40;
  POINTS_PER_INCH = 72;
  { written with another value than False or none: how the text is drawn was not measured }
  OTHER_DRAWING: array[0..18] of string = ('Glyph', 'OptionsImage', 'ImageIndex', 'ImageName', 'Images', 'Kind', 'Properties.Angle', 'Angle',
    'Properties.Glyph', 'Properties.MultiLine', 'Properties.LabelEffect', 'Properties.LabelStyle', 'Properties.Orientation', 'PanelStyle',
    'CheckBox', 'CommandLinkHint', 'Margin', 'EllipsisPosition', 'Properties.ShowEndEllipsis');
  { Raize group boxes: a check box in the caption, a font for the caption alone }
  OTHER_CAPTION: array[0..1] of string = ('ShowCheckBox', 'CaptionFont');
  { TButton.Style = bsSplitButton, TcxGroupBox.Alignment = alTopCenter }
  STYLE_PLAIN = 'bsPushButton';
  GROUP_PLAIN = 'alTopLeft';
  RUN_TIME_TEXT = 'its text is a number, a time or a placeholder that the program replaces';

  LABELS: array[0..1] of string = ('TLabel', 'TStaticText');
  { what TMargins has when the form file says nothing }
  DEFAULT_MARGIN = 3;
  { frames and bevels of a parent on both sides, where the model does not know them }
  LARGEST_BORDER = 24;
  SPEED_BUTTON = 'TSpeedButton';
  PICTURE_BUTTONS: array[0..1] of string = ('TBitBtn', SPEED_BUTTON);
  NOUNS: array[TVisualRole] of string = ('', '', '', 'label', 'static text', '', '', 'button', 'check box', 'group box', '', '', '', '', '', '', '', '',
    '', '', '');

type

  TCutCheck = class(TInterfacedObject, IVisualCheck)
  strict private
    FRun: TVisualRun;
    FRules: TArray<string>;
    FSizes: TFontSizesInCode; { nil until a control asks }
    procedure CheckObject(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
    procedure CheckInherited(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
    procedure CheckOther(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
    function CheckTextsInCode(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean;
    function CheckFontInCode(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean;
    function CheckUnknownText(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean;
    procedure AddLoss(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pHead: string; const pLoss: TVisualTextLoss; const pLook: TVisualLook;
      const pWhy: string = '');
    function TextFor(const pForm: TVisualForm; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pCut: TVisualCut; const pCause: string): string;
    function CauseOf(const pForm: TVisualForm; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pCut: TVisualCut): string;
  public
    constructor Create(const pRun: TVisualRun; const pRules: TArray<string>);
    destructor Destroy; override;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
  end;

  { The check as a visit of lint-all. }
  TProjectCheck = class
  strict private
    FHold: IVisualRunHold;
    FCheck: IVisualCheck;
    FFindings: TList<TLintFinding>;
    { the findings about a control of another form file, by the place its text is written: the first one counts }
    FInherited: TDictionary<string, TLintFinding>;
    FReported: TDictionary<string, Boolean>; { the same places, for controls reported in their own form }
    procedure CheckForm(const pForm: TVisualForm);
  public
    constructor Create(const pCtx: TV151ProjectCtx; const pRules: TArray<string>);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

{ ---------- what is cut ---------- }

{ Where a text of another size starts, seen from the start of the room, when it lies in the room as the measured one does. }
function StartOf(pRoomFrom, pRoomTo, pBoxFrom, pBoxTo, pSize: Integer): Integer;
begin
  if pBoxFrom = pRoomFrom then
    Result:= 0
  else if pBoxTo = pRoomTo then
    Result:= pRoomTo - pRoomFrom - pSize
  else
    Result:= (pRoomTo - pRoomFrom - pSize) div 2;
end;

{ The drawn pixels outside the room on both sides. What stands out at the start of a text that begins at the start of the room is lost at
  every size of the control, so it does not count. }
function Outside(pStart, pInkFrom, pInkTo, pRoom: Integer): Integer;
begin
  Result:= Max(0, pStart + pInkTo - pRoom);
  if pStart < 0 then
    Inc(Result, Max(0, -(pStart + pInkFrom)));
end;
{ The smallest cut that counts for a rule. }
function LimitOf(const pRun: TVisualRun; const pRule: string): Integer;
begin
  Result:= Max(1, StrToIntDef(pRun.Project.Cfg.RuleParam(pRule, OPTION_SMALLEST_CUT, ''), PIXELS_CUT));
end;

function CutOf(const pPlace: TVisualTextPlace; const pSize: TVisualTextSize; pAcross, pDown: Boolean; pLimit: Integer): TVisualCut;
begin
  Result:= Default(TVisualCut);
  if pAcross then
  begin
    Result.Lost:= Outside(StartOf(pPlace.Room.Left, pPlace.Room.Right, pPlace.Box.Left, pPlace.Box.Right, pSize.Width), pSize.Ink.Left, pSize.Ink.Right,
      pPlace.Room.Width);
    if Result.Lost >= pLimit then
    begin
      Result.Kind:= ckWidth;
      Exit;
    end;
  end;
  Result.Lost:= 0;
  if not pDown then
    Exit;
  if (pSize.Lines > 1) and (pSize.LineHeight > 0) then
  begin
    Result.Lost:= (pSize.Height - pPlace.Room.Height + pSize.LineHeight div 2) div pSize.LineHeight;
    if Result.Lost > 0 then
    begin
      Result.Kind:= ckLines;
      Exit;
    end;
  end;
  Result.Lost:= Outside(StartOf(pPlace.Room.Top, pPlace.Room.Bottom, pPlace.Box.Top, pPlace.Box.Bottom, pSize.Height), pSize.Ink.Top, pSize.Ink.Bottom,
    pPlace.Room.Height);
  if Result.Lost >= pLimit then
    Result.Kind:= ckRows;
end;

function IsCxLabel(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrLabel) and (pObj.Facts.Publishes(CX_WORD_WRAP) = vaYes);
end;

{ Measured: a TcxLabel keeps its margin only on the side the text is tied to, so it draws a text in the middle up to both edges. }
procedure UseCxRoom(var pPlace: TVisualTextPlace; const pObj: TVisualObject);
begin
  if SameText(pObj.Text('Properties.Alignment.Horz'), 'taCenter') then
  begin
    pPlace.Room.Left:= pPlace.Bounds.Left;
    pPlace.Room.Right:= pPlace.Bounds.Right;
  end;
  var Tied:= pObj.Text('Properties.Alignment.Vert');
  if SameText(Tied, 'taVCenter') or SameText(Tied, 'taBottomJustify') then
    pPlace.Room.Top:= pPlace.Bounds.Top;
  if SameText(Tied, 'taVCenter') then
    pPlace.Room.Bottom:= pPlace.Bounds.Bottom;
end;

{ The place that a parent gives along one axis. pStored = the size in the form file: where it is that of the parent without a frame, it is the right one. }
function GivenBy(pParentKnown, pInnerKnown: Boolean; pParentSize, pMargins, pStored: Integer): Integer;
begin
  if not pParentKnown then
    Exit(MaxInt div 2);
  Result:= pParentSize - pMargins;
  if not pInnerKnown and (Result - pStored <= LARGEST_BORDER) then
    Result:= pStored;
end;

{ What the margins on two sides take of the parent. }
function MarginsOf(const pObj: TVisualObject; const pSides: array of string): Integer;
begin
  Result:= 0;
  if not SameText(pObj.Text('AlignWithMargins'), 'True') then
    Exit;
  for var Side in pSides do
    Inc(Result, StrToIntDef(pObj.Text('Margins.' + Side), DEFAULT_MARGIN));
end;

{ An AutoSize control that Align holds: the stored size counts along the axes the parent decides. }
procedure UseStoredSize(var pPlace: TVisualTextPlace; const pObj: TVisualObject);
begin
  var Stored:= pObj.Bounds.Rect;
  pPlace.Room.Left:= Stored.Left + pPlace.Room.Left - pPlace.Bounds.Left;
  pPlace.Room.Top:= Stored.Top + pPlace.Room.Top - pPlace.Bounds.Top;
  pPlace.Room.Right:= Stored.Right + pPlace.Room.Right - pPlace.Bounds.Right;
  pPlace.Room.Bottom:= Stored.Bottom + pPlace.Room.Bottom - pPlace.Bounds.Bottom;
  pPlace.Bounds:= Stored;
  { the size that the parent decides can be older than the parent: a page that was never opened in the designer keeps the size of the text }
  if pObj.Parent = nil then
    Exit;
  var Whole:= if pObj.Parent.Inner.Known then pObj.Parent.Inner else pObj.Parent.Bounds;
  if MatchText(pObj.Align, ['alTop', 'alBottom']) then
    pPlace.Room.Right:= Max(pPlace.Room.Right, pPlace.Room.Left + GivenBy(Whole.Known, pObj.Parent.Inner.Known, Whole.Rect.Width, MarginsOf(pObj, ['Left', 'Right']), Stored.Width))
  else if MatchText(pObj.Align, ['alLeft', 'alRight']) then
    pPlace.Room.Bottom:= Max(pPlace.Room.Bottom, pPlace.Room.Top + GivenBy(Whole.Known, pObj.Parent.Inner.Known, Whole.Rect.Height, MarginsOf(pObj, ['Top', 'Bottom']), Stored.Height));
end;

{ ---------- filters ---------- }

{ TRzGroupBox.Alignment counts only where the caption has the whole width: in the other styles its box is as wide as the text. }
function IsOtherGroup(const pObj: TVisualObject; const pProp: TVisualProp): Boolean;
begin
  if SameText(pProp.Name, 'Alignment') then
    Exit(if StartsText('ta', pProp.Text) then not SameText(pProp.Text, 'taLeftJustify') and MatchText(pObj.Text('GroupStyle'), ['gsBanner', 'gsUnderline'])
      else not SameText(pProp.Text, GROUP_PLAIN));
  Result:= SameText(pProp.Name, 'GroupStyle') and SameText(pProp.Text, 'gsCustom') or MatchText(pProp.Name.Split(['.'])[0], OTHER_CAPTION);
end;

{ The value that makes the control draw its text in a way that was not measured; '' = none. }
function DrawnOtherwise(const pObj: TVisualObject): string;
begin
  Result:= '';
  for var Prop in pObj.Props do
  begin
    if MatchText(Prop.Text, ['False', '0', '-1', '', 'epNone', 'bkCustom', 'cxbkStandard']) then
      Continue;
    for var Name in OTHER_DRAWING do
      if SameText(Prop.Name, Name) or StartsText(Name + '.', Prop.Name) then
        Exit(Prop.Name);
    if (pObj.Facts.Role = vrButton) and SameText(Prop.Name, 'Style') and not SameText(Prop.Text, STYLE_PLAIN) then
      Exit(Prop.Name);
    if (pObj.Facts.Role = vrGroup) and IsOtherGroup(pObj, Prop) then
      Exit(Prop.Name);
  end;
end;

{ The size of the picture that a TSpeedButton takes from an image list of the form; it is drawn like one of its own. }
function ListPicture(const pForm: TVisualForm; const pObj: TVisualObject): string;
begin
  Result:= if SameText(pObj.ClsName, SPEED_BUTTON) and (pObj.Text('Glyph.Data') = '') then TFormImages.SizeInList(pForm, pObj) else '';
end;

{ A caption without a letter is a line or a number; one with the time of day or with a binding in braces is written at run time. }
function IsFixedText(const pText: string): Boolean;
begin
  Result:= False;
  if TRegEx.IsMatch(pText, TIME_OF_DAY) or TRegEx.IsMatch(pText, BINDING) then
    Exit;
  for var Ch in pText do
    if Ch.IsLetter then
      Exit(True);
end;

{ ---------- message ---------- }

function FontText(const pFont: TVisualFont; pPixels: Integer): string;
begin
  Result:= pFont.Name + (if pFont.Height < 0 then Format(' %d', [Round(-pFont.Height * POINTS_PER_INCH / pPixels)]) else Format(' height %d', [pFont.Height]));
  if pFont.Bold then
    Result:= Result + ' bold';
  if pFont.Italic then
    Result:= Result + ' italic';
end;

function ShownText(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' ').Trim;
  if Result.Length > MOST_SHOWN then
    Result:= Result.Substring(0, MOST_SHOWN) + '...';
end;

function CutText(const pPlace: TVisualTextPlace; const pCut: TVisualCut): string;
begin
  var Shown:= ShownText(pPlace.Text);
  case pCut.Kind of
    ckWidth: Result:= Format('the text ''%s'' is %d px wide and has room for %d px: %d px of it are cut', [Shown, pPlace.Size.Width, pPlace.Room.Width, pCut.Lost]);
    ckLines: Result:= Format('the text ''%s'' has %d lines, %d px high, and room for %d px: %d of the lines cannot be read',
      [Shown, pPlace.Size.Lines, pPlace.Size.Height, pPlace.Room.Height, pCut.Lost]);
  else
    Result:= Format('the text ''%s'' is %d px high and has room for %d px: %d rows of its pixels are cut', [Shown, pPlace.Size.Height, pPlace.Room.Height, pCut.Lost]);
  end;
end;

{ ---------- the check ---------- }

constructor TCutCheck.Create(const pRun: TVisualRun; const pRules: TArray<string>);
begin
  inherited Create;
  FRun:= pRun;
  FRules:= pRules;
  if FRules = nil then
    FRules:= [RULE_TEXT_CUT, RULE_CAPTION_CUT];
end;

destructor TCutCheck.Destroy;
begin
  FSizes.Free;
  inherited;
end;

procedure TCutCheck.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  for var Obj in pForm.Objects do
  begin
    CheckObject(pForm, Obj, pLook);
    CheckOther(pForm, Obj, pLook);
  end;
end;

{ pWhy: the reason that makes a loss a possible one only; '' = none. }
procedure TCutCheck.AddLoss(const pRule: string; const pForm: TVisualForm; const pObj: TVisualObject; const pHead: string; const pLoss: TVisualTextLoss; const pLook: TVisualLook;
  const pWhy: string);
begin
  if pLoss.NotJudged <> '' then
    pLook.AddNotJudged(pRule, pObj, pLoss.NotJudged)
  else if (pWhy <> '') and (pLoss.Text <> '') then
    pLook.AddNotJudged(pRule, pObj, pWhy)
  else if pLoss.Looked then
    pLook.AddMeasured(pObj, pRule = RULE_TEXT_CUT);
  if pLoss.Text = '' then
    Exit;
  var Finding:= TVisualFinding.Make(pRule, pForm, pObj, pHead + pLoss.Text + Format('. Font: %s.', [FontText(pLoss.Font, pForm.PixelsPerInch.Value)]));
  if pLoss.Line > 0 then
    Finding.Line:= pLoss.Line;
  Finding.Part:= pLoss.Line;
  if pWhy <> '' then
    pLook.AddPossible(Finding, pWhy)
  else
    pLook.Add(Finding);
end;

{ The texts DRagLint.Visual.FieldText knows. A control of an ancestor or a frame is looked at there. }
procedure TCutCheck.CheckOther(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
begin
  var Pixels:= pForm.PixelsPerInch;
  var Grid:= TVisualFieldText.GridOf(pObj); { a column is no control: it is shown when the grid is }
  if ((if Grid <> nil then Grid else pObj).Shown <> vsShown) or not Pixels.Known or not TVisualRun.BelongsTo(pForm, pObj) then
    Exit;
  var Name:= if pObj.Key <> '' then pObj.Key else pObj.ClsName;
  if Grid <> nil then
  begin
    if MatchStr(RULE_CAPTION_CUT, FRules) then
      AddLoss(RULE_CAPTION_CUT, pForm, pObj, Format('%s (%s)', [Name, pObj.ClsName]), TVisualFieldText.OfGridColumn(FRun.Meter, pObj, Pixels.Value, LimitOf(FRun, RULE_CAPTION_CUT)), pLook,
        TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES)));
    Exit;
  end;
  if MatchStr(RULE_TEXT_CUT, FRules) then
  begin
    { a size in the file says that it is a control; a menu item has none }
    if (pObj.Facts.Role = vrUnknown) and pObj.Has('Width') and (pObj.Text('Caption') <> '') then
      pLook.AddNotJudged(RULE_TEXT_CUT, pObj, Format('the kind of %s is not known, its text was not measured', [pObj.ClsName]));
    var Line:= TVisualFieldText.OfLine(FRun.Meter, pObj, Pixels.Value, LimitOf(FRun, RULE_TEXT_CUT));
    { that code sets the text says nothing new: it is not known anyway }
    AddLoss(RULE_TEXT_CUT, pForm, pObj, Format('%s (%s)', [Name, pObj.ClsName]), Line, pLook, if Line.Text = '' then '' else
      TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES - [ccText])));
    Line:= TVisualFieldText.OfCells(FRun.Meter, pObj, Pixels.Value, LimitOf(FRun, RULE_TEXT_CUT));
    AddLoss(RULE_TEXT_CUT, pForm, pObj, Format('%s (%s)', [Name, pObj.ClsName]), Line, pLook, if Line.Text = '' then '' else TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES)));
    Line:= TVisualFieldText.OfHiddenLines(FRun.Meter, pObj, Pixels.Value);
    if Line.Text <> '' then
      AddLoss(RULE_TEXT_CUT, pForm, pObj, Format('%s (%s)', [Name, pObj.ClsName]), Line, pLook, if FRun.LinesStay(pForm, pObj) then TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES)) else 'code sets its text');
  end;
  if not MatchStr(RULE_CAPTION_CUT, FRules) then
    Exit;
  var Why:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES));
  var Limit:= LimitOf(FRun, RULE_CAPTION_CUT);
  if IsFixedText(pObj.Text('Caption')) then
    AddLoss(RULE_CAPTION_CUT, pForm, pObj, Format('%s (%s, fixed size,', [Name, pObj.ClsName]), TVisualFieldText.OfPicture(FRun.Meter, pObj, Pixels.Value, Limit, ListPicture(pForm, pObj)), pLook, Why);
  var Columns: TVisualProp;

  if TVisualFieldText.HasTitles(pObj) or (pObj.Find('Columns', Columns) or pObj.Find('Sections', Columns) or pObj.Find('TitleCaptions.Strings', Columns)) and SameText(Columns.Path, pForm.Path) then
    for var Loss in TVisualFieldText.OfTitles(FRun.Meter, pObj, Pixels.Value, Limit) do
      AddLoss(RULE_CAPTION_CUT, pForm, pObj, Name, Loss, pLook, Why);
end;

constructor TProjectCheck.Create(const pCtx: TV151ProjectCtx; const pRules: TArray<string>);
begin
  inherited Create;
  FFindings:= TList<TLintFinding>.Create;
  FInherited:= TDictionary<string, TLintFinding>.Create;
  FReported:= TDictionary<string, Boolean>.Create;
  FHold:= TVisualSharing.Take(pCtx);
  FCheck:= TCutCheck.Create(FHold.Run, pRules);
end;

destructor TProjectCheck.Destroy;
begin
  FCheck:= nil;
  FHold:= nil;
  FReported.Free;
  FInherited.Free;
  FFindings.Free;
  inherited;
end;

function TProjectCheck.Run: TArray<TLintFinding>;
begin
  FHold.Run.ForEachLoaded(CheckForm);
  for var Pair in FInherited do
    if not FReported.ContainsKey(Pair.Key) then
      FFindings.Add(Pair.Value);
  Result:= FFindings.ToArray;
end;

{ Where the text of a control is written: the same place for every heir and every use of a frame. }
function OriginOf(const pObj: TVisualObject): string;
begin
  var Caption: TVisualProp;
  Result:= if pObj.Find('Caption', Caption) then LowerCase(Caption.Path) + '|' + IntToStr(Caption.Line) else '';
end;

procedure TProjectCheck.CheckForm(const pForm: TVisualForm);
begin
  var Look:= TVisualLook.Create;
  try
    FCheck.Look(pForm, Look);
    for var Found in Look.Findings do
    begin
      var Finding:= Default(TLintFinding);
      Finding.RuleId:= Found.Rule;
      Finding.Severity:= HINT;
      Finding.FilePath:= Found.Path;
      Finding.StartLine:= Found.Line;
      Finding.StartCol:= 1;
      Finding.EndLine:= Found.Line;
      Finding.EndCol:= 1;
      Finding.Message:= Found.Text;
      var Obj:= pForm.Objects[Found.ObjNo];
      if TVisualRun.BelongsTo(pForm, Obj) then
      begin
        FFindings.Add(Finding);
        FReported.AddOrSetValue(OriginOf(Obj), True);
      end
      else
        FInherited.TryAdd(OriginOf(Obj), Finding);
    end;
  finally
    Look.Free;
  end;
end;
function TCutCheck.CauseOf(const pForm: TVisualForm; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pCut: TVisualCut): string;
begin
  var Pixels:= pForm.PixelsPerInch.Value;
  var OwnFont: Boolean:= (pPlace.Font.From = pObj) or (pPlace.Font.From <> nil) and ((pPlace.Font.From = pObj.StyleController) or
    (pPlace.Font.From = pObj.DefaultController));
  if OwnFont and (pObj.Parent <> nil) then
  begin
    var Outer:= EffectiveFont(pObj.Parent, Pixels, DefaultFormFont(0));
    if Outer.Known and (Outer.Why = '') then
    begin
      var Size:= FRun.Meter.Measure(Outer.Font, pPlace.Text, pPlace.Style);
      if Size.Measured and (CutOf(pPlace, Size, True, True, LimitOf(FRun, TV300VisualCutRules.RuleOf(pObj))).Kind = ckNone) then
        Exit(Format('font size, with the font of its parent (%s) the text fits', [FontText(Outer.Font, Pixels)]));
    end;
  end;
  Result:= if (pCut.Kind = ckRows) and (pPlace.Size.Lines = 1) then 'the control is lower than a line of its font' else 'text length';
end;

class function TV300VisualCutRules.RuleOf(const pObj: TVisualObject): string;
begin
  Result:= if pObj.Facts.Role in [vrLabel, vrStaticText] then RULE_TEXT_CUT else RULE_CAPTION_CUT;
end;

class function TV300VisualCutRules.Describe(const pPlace: TVisualTextPlace; const pCut: TVisualCut): string;
begin
  Result:= CutText(pPlace, pCut);
end;

class function TV300VisualCutRules.FindCut(const pRun: TVisualRun; const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TVisualTextPlace;
  out pCut: TVisualCut; out pNotJudged: string): Boolean;
begin
  pNotJudged:= '';
  Result:= pRun.BelongsTo(pForm, pObj) and IsCut(pRun, pForm, pObj, pPlace, pCut, pNotJudged);
end;

class function TV300VisualCutRules.IsCut(const pRun: TVisualRun; const pForm: TVisualForm; const pObj: TVisualObject; out pPlace: TVisualTextPlace;
  out pCut: TVisualCut; out pNotJudged: string; pGiven: TCodeChanges): Boolean;
begin
  Result:= False;
  pNotJudged:= '';
  pCut:= Default(TVisualCut);
  pPlace:= Default(TVisualTextPlace);
  if (pObj.Facts.Role not in [vrLabel, vrStaticText, vrButton, vrCheck, vrGroup]) or (pObj.Text('Caption') = '') then
    Exit;
  var Otherwise:= DrawnOtherwise(pObj);
  if Otherwise <> '' then
  begin
    { a picture button is the matter of CheckOther }
    pNotJudged:= if MatchText(pObj.ClsName, PICTURE_BUTTONS) and SameText(Otherwise, 'Glyph.Data') or MatchText(Otherwise, ['Images', 'ImageIndex']) and (ListPicture(pForm, pObj) <> '') then '' else Format('how %s draws its text with %s was not measured', [pObj.ClsName, Otherwise]);
    Exit;
  end;
  if (ccText not in pGiven) and not pObj.CaptionStays and not IsFixedText(pObj.Text('Caption')) then
    pNotJudged:= RUN_TIME_TEXT;
  pPlace:= pRun.PlaceOf(pForm, pObj);
  if not pPlace.Known then
  begin
    if pNotJudged = '' then
      pNotJudged:= pPlace.Why;
    pPlace:= pRun.PlaceOf(pForm, pObj, True);
  end;
  if not pObj.Bounds.Known and (pNotJudged = '') then
    pNotJudged:= pObj.Bounds.Why;
  if not pPlace.Known or not pObj.Bounds.Known then
    Exit;
  var Across: Boolean:= not pPlace.AutoSize or MatchText(pObj.Align, ['alTop', 'alBottom', 'alClient']);
  var Down: Boolean:= (pObj.Facts.Role <> vrGroup) and (not pPlace.AutoSize or MatchText(pObj.Align, ['alLeft', 'alRight', 'alClient']));
  if pObj.Bounds.Rect.IsEmpty or not (Across or Down) then
    Exit;
  if pPlace.AutoSize then
    UseStoredSize(pPlace, pObj);
  if IsCxLabel(pObj) then
    UseCxRoom(pPlace, pObj);
  pCut:= CutOf(pPlace, pPlace.Size, Across, Down, LimitOf(pRun, RuleOf(pObj)));
  if pCut.Kind = ckNone then
    Exit;
  if pNotJudged = '' then
    pNotJudged:= TVisualRun.InWords(pRun.ChangesInCode(pForm, pObj, LOOK_CHANGES - pGiven));
  Result:= pNotJudged = '';
end;

{ The text is not known: it is data of the program, or code sets it. The user sees nothing of the caption in the file, but a line must fit. When the caption
  is wider than the label, the text that takes its place can be so too. }
{ The texts the program gives a control, one by one. True = it is decided: the shortest form of one of them is cut, or all of them fit, and no other text can
  come. A text of the form file that is cut keeps the place a possible one. }
function TCutCheck.CheckTextsInCode(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean; // dl:ok too-many-exit-points@36ca -- REVIEWED 2026-12-28 FORMS312: each thing that is not known ends it
begin
  Result:= False;
  var Texts: TArray<TShownText>;
  if FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES) <> [ccText] then
    Exit;
  var IsWhole:= FRun.TextsInCode(pForm, pObj, Texts);
  if Texts = nil then
    Exit;
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged:= '';
  var Look: TProc:=
    procedure
    begin
      TV300VisualCutRules.IsCut(FRun, pForm, pObj, Place, Cut, NotJudged, [ccText]);
    end;
  for var Text in Texts do
  begin
    if Text.Least.Trim = '' then
      Continue;
    TVisualRun.WithCaption(pObj, Text.Least, Look);
    if (Cut.Kind = ckNone) or (NotJudged <> '') then
      Continue;
    pLook.AddMeasured(pObj);
    pLook.Add(TVisualFinding.Make(TV300VisualCutRules.RuleOf(pObj), pForm, pObj, TextFor(pForm, pObj, Place, Cut, 'text-length') +
      Format(' The text is set in line %d of %s%s.', [Text.Line, ExtractFileName(Text.FilePath), if Text.IsKnown then '' else '; it is longer still, the parts that are not known are left out here'])));
    Exit(True);
  end;
  if not IsWhole then
    Exit;
  var OwnText:= pObj.Text('Caption');
  { a label copied from another one still has the name of that one as its text }
  if IsFixedText(OwnText) and not IsPlaceholderCaption(OwnText, pObj.ObjName, pObj.ClsName) and (pForm.Find(OwnText) = nil) then
    Texts:= Texts + [Default(TShownText)];
  for var Text in Texts do
  begin
    var IsOwn:= Text.FilePath = '';
    if not IsOwn and not Text.IsKnown then
      Exit;
    var Shown:= if IsOwn then OwnText else Text.Usual;
    if Shown.Trim = '' then
      Continue;
    TVisualRun.WithCaption(pObj, Shown, Look);
    if (Cut.Kind <> ckNone) or (NotJudged <> '') or not Place.Known then
      Exit;
  end;
  pLook.AddMeasured(pObj);
  Result:= True;
end;

{ The one font size the program gives a control. True = it is decided: the text is cut in that size, or it fits in it and in that of the form file. }
function TCutCheck.CheckFontInCode(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean;
begin
  Result:= False;
  if (FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES) <> [ccFont]) or not pForm.PixelsPerInch.Known then
    Exit;
  if FSizes = nil then
    FSizes:= TFontSizesInCode.Create(FRun);
  var Size: TFontSizePlace;
  if not FSizes.TryOnlySize(pForm, pObj, Size) then
    Exit;
  var Pixels:= pForm.PixelsPerInch.Value;
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged:= '';
  var Look: TProc:=
    procedure
    begin
      TV300VisualCutRules.IsCut(FRun, pForm, pObj, Place, Cut, NotJudged, [ccFont]);
    end;
  TVisualRun.WithFontHeight(pObj, if Size.IsHeight then MulDiv(Size.Value, Pixels, FONT_STANDARD_PIXELS) else TVisualFont.HeightOfSize(Size.Value, Pixels), Look);
  if (NotJudged <> '') or not Place.Known then
    Exit;
  Result:= Cut.Kind <> ckNone;
  if Result then
    pLook.Add(TVisualFinding.Make(TV300VisualCutRules.RuleOf(pObj), pForm, pObj, TextFor(pForm, pObj, Place, Cut, 'font size') +
      Format(' The font size is set in line %d of %s%s.', [Size.Line, ExtractFileName(ChangeFileExt(pForm.Path, '.pas')), if Size.Origin = '' then '' else ': ' + Size.Origin])))
  else
  begin
    { until the statement runs the user sees the font of the form file }
    Look();
    Result:= (NotJudged = '') and (Cut.Kind = ckNone);
  end;
  if Result then
    pLook.AddMeasured(pObj);
end;

function TCutCheck.CheckUnknownText(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook): Boolean;
begin
  if not MatchText(pObj.ClsName, LABELS) or (pObj.Shown <> vsShown) or not pForm.PixelsPerInch.Known or (pObj.Flag('AutoSize') <> vaNo) or (DrawnOtherwise(pObj) <> '') then
    Exit(False);
  var Changes:= FRun.ChangesInCode(pForm, pObj, LOOK_CHANGES);
  var Caption:= pObj.Text('Caption');
  Result:= (ccText in Changes) or (Caption <> '') and not pObj.CaptionStays and (not IsFixedText(Caption) or IsPlaceholderCaption(Caption, pObj.ObjName, pObj.ClsName));
  if not Result then
    Exit;
  var Loss:= TVisualFieldText.OfUnknownText(FRun.Meter, pObj, pForm.PixelsPerInch.Value, LimitOf(FRun, RULE_TEXT_CUT));
  var Why:= TVisualRun.InWords(Changes - [ccText]);
  if Loss.Text = '' then
    Loss.NotJudged:= if Why <> '' then Why else Loss.NotJudged;
  AddLoss(RULE_TEXT_CUT, pForm, pObj, Format('%s (%s, fixed size, %s)', [if pObj.Key <> '' then pObj.Key else NOUNS[pObj.Facts.Role], pObj.ClsName,
    if ccText in Changes then TVisualRun.InWords([ccText]) else RUN_TIME_TEXT]), Loss, pLook, Why);
  if (Loss.Text <> '') or CheckTextsInCode(pForm, pObj, pLook) then
    Exit;
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged: string;
  TV300VisualCutRules.FindCut(FRun, pForm, pObj, Place, Cut, NotJudged);
  if Cut.Kind <> ckNone then
    pLook.AddPossible(TVisualFinding.Make(RULE_TEXT_CUT, pForm, pObj, TextFor(pForm, pObj, Place, Cut, CauseOf(pForm, pObj, Place, Cut))),
      if NotJudged <> '' then NotJudged else RUN_TIME_TEXT);
end;

procedure TCutCheck.CheckObject(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
begin
  var Rule:= TV300VisualCutRules.RuleOf(pObj);
  if not MatchStr(Rule, FRules) then
    Exit;
  if not TVisualRun.BelongsTo(pForm, pObj) then
  begin
    CheckInherited(pForm, pObj, pLook);
    Exit;
  end;
  { nobody sees the text: dfm-controls-same-place names the control }
  if FRun.IsCovered(pForm, pObj) then
    Exit;
  if CheckUnknownText(pForm, pObj, pLook) or CheckTextsInCode(pForm, pObj, pLook) or CheckFontInCode(pForm, pObj, pLook) then
    Exit;
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged: string;
  if not TV300VisualCutRules.FindCut(FRun, pForm, pObj, Place, Cut, NotJudged) then
  begin
    if (NotJudged = '') and Place.Known and not Place.AutoSize then
      NotJudged:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, [ccText]));
    if NotJudged <> '' then
      pLook.AddNotJudged(Rule, pObj, NotJudged)
    else if Place.Known then
      pLook.AddMeasured(pObj);
    if Cut.Kind <> ckNone then
      pLook.AddPossible(TVisualFinding.Make(Rule, pForm, pObj, TextFor(pForm, pObj, Place, Cut, CauseOf(pForm, pObj, Place, Cut))), NotJudged);
    Exit;
  end;
  pLook.AddMeasured(pObj);
  pLook.Add(TVisualFinding.Make(Rule, pForm, pObj, TextFor(pForm, pObj, Place, Cut, CauseOf(pForm, pObj, Place, Cut))));
end;

function TCutCheck.TextFor(const pForm: TVisualForm; const pObj: TVisualObject; const pPlace: TVisualTextPlace; const pCut: TVisualCut;
  const pCause: string): string;
begin
  Result:= Format('%s (%s, %s): %s. Font: %s. Cause: %s.', [if pObj.Key <> '' then pObj.Key else NOUNS[pObj.Facts.Role], pObj.ClsName,
    if pPlace.AutoSize then 'AutoSize, but Align = ' + pObj.Align + ' sets its size' else 'fixed size', CutText(pPlace, pCut),
    FontText(pPlace.Font.Font, pForm.PixelsPerInch.Value), pCause]);
end;

{ The line of this form file that gives an object its font; 0 = another file does. }
function FontLineHere(const pForm: TVisualForm; const pFrom: TVisualObject): Integer;
begin
  Result:= 0;
  if pFrom <> nil then
    for var Name in ['Font.Height', 'Font.Size', 'Font.Name', 'Font.Style'] do
      for var Prefix in ['', 'Style.'] do
      begin
        var Prop: TVisualProp;
        if pFrom.Find(Prefix + Name, Prop) and SameText(Prop.Path, pForm.Path) then
          Exit(Prop.Line);
      end;
end;

{ The frame this form puts a control on; nil = the control comes from an ancestor form. }
function FrameHere(const pForm: TVisualForm; const pObj: TVisualObject): TVisualObject;
begin
  Result:= pObj.Parent;
  while (Result <> nil) and not (SameText(Result.Kind, 'inline') and SameText(Result.Path, pForm.Path)) do
    Result:= Result.Parent;
end;

{ A control of an ancestor or a frame that is cut by the font it has here. The ancestor says so itself when its own font cuts the text. }
procedure TCutCheck.CheckInherited(const pForm: TVisualForm; const pObj: TVisualObject; const pLook: TVisualLook);
begin
  var Place: TVisualTextPlace;
  var Cut: TVisualCut;
  var NotJudged: string;
  if not TV300VisualCutRules.IsCut(FRun, pForm, pObj, Place, Cut, NotJudged) then
    Exit;
  var Frame:= FrameHere(pForm, pObj);
  var Line:= if Frame <> nil then Frame.Line else FontLineHere(pForm, Place.Font.From);
  var Caption: TVisualProp;
  if (Line = 0) or not pObj.Find('Caption', Caption) then
    Exit;
  var Cause:= if Frame = nil then 'the font this form gives it' else CauseOf(pForm, pObj, Place, Cut);
  var Finding:= TVisualFinding.Make(TV300VisualCutRules.RuleOf(pObj), pForm, pObj, TextFor(pForm, pObj, Place, Cut,
    Format('%s; the text comes from %s', [Cause, ExtractFileName(Caption.Path)])));
  Finding.Line:= Line;
  pLook.Add(Finding);
end;

class procedure TV300VisualCutRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  var Option:= Default(TRuleParam);
  Option.Name:= OPTION_SMALLEST_CUT;
  Option.ParamType:= 'int';
  ADecls.Add(V151Rule(RULE_TEXT_CUT, CATEGORY_VISUAL, HINT, 'The text of a label or static text is wider or higher than the control, or an edit or data field is lower than ' +
    'a line of its font, so the user sees a part of it; lint-all only', False, [Option]));
  ADecls.Add(V151Rule(RULE_CAPTION_CUT, CATEGORY_VISUAL, HINT, 'The caption of a button, check box, radio button or group box is wider than the control allows, or the title ' +
    'of a grid column is wider than the column; lint-all only', False, [Option]));
end;

class function TV300VisualCutRules.CheckOf(const pRun: TVisualRun; const pRules: TArray<string>): IVisualCheck;
begin
  Result:= TCutCheck.Create(pRun, pRules);
end;

class function TV300VisualCutRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Rules: TArray<string>:= nil;
  for var Rule in [RULE_TEXT_CUT, RULE_CAPTION_CUT] do
    if ACtx.Wants(Rule) then
      Rules:= Rules + [Rule];
  if (Rules = nil) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Check:= TProjectCheck.Create(ACtx, Rules);
    try
      Result:= Check.Run;
    finally
      Check.Free;
    end;
  except
    on E: EVisualClassTable do
      Result:= NotRunFinding(ACtx.Store, Rules[0], 'the table of control classes: ' + E.Message);
  end;
end;

end.
