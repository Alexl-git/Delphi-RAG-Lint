unit DRagLint.V300.VisualOverlap;

{ dfm-label-overlap, dfm-control-overlap and dfm-controls-same-place (2.10, category visual): two controls of one parent share a
  place on the form. dfm-label-overlap is ON since 2.12, the two others are OFF.

  dfm-label-overlap: drawn pixels of a label or static text lie under another control or on the pixels of another text, 3 or more both
  ways. The empty line above and below the letters does not count, nor does a part of the text the label itself cuts.
  dfm-control-overlap: two controls share a strip at their edges, 3 to 12 pixels or up to a quarter of the smaller one; with 2 only the borders meet. A deeper
  overlap is nearly always wanted (controls shown in turn), so a control that has one is left out.
  dfm-controls-same-place: one control lies inside the other, or the two share more than 80 % of their place.

  SILENT: controls on different pages, hidden ones, decoration, parents that place their children themselves, a control that code moves,
  shows, hides, resizes or hands to a routine, and a text that is not known or was not measured (see TVisualRun.PlaceOf). }

interface

uses
  System.Types,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Simulate,
  DRagLint.Visual.TextPlace;

const
  /// <summary>Rule id: the text of a label lies under another control or on another text.</summary>
  RULE_LABEL_OVERLAP = 'dfm-label-overlap';
  /// <summary>Option of dfm-control-overlap: the narrowest strip in pixels that is reported; 3 when it is not set.</summary>
  OPTION_SMALLEST_OVERLAP = 'smallest_overlap';
  /// <summary>Rule id: two controls share a strip at their edges.</summary>
  RULE_CONTROL_OVERLAP = 'dfm-control-overlap';
  /// <summary>Rule id: one control lies in the place of another.</summary>
  RULE_SAME_PLACE = 'dfm-controls-same-place';

type
  /// <summary>The text of a label that another control or text covers.</summary>
  TVisualLabelOverlap = record
    /// <summary>The label or static text.</summary>
    Obj: TVisualObject;
    /// <summary>The control above it.</summary>
    Other: TVisualObject;
    /// <summary>The text of Obj and its room.</summary>
    Place: TVisualTextPlace;
    /// <summary>The drawn pixels of the text the label does not cut.</summary>
    Ink: TRect;
    /// <summary>What Ink must not touch: the control, or the drawn pixels of its text.</summary>
    Target: TRect;
    /// <summary>What lies where, one sentence without a full stop.</summary>
    Text: string;
  end;

  /// <summary>Finds the overlaps of dfm-label-overlap in a form as it is now.</summary>
  /// <remarks>Keeps nothing of a form between two calls. Not thread-safe.</remarks>
  IVisualLabelOverlaps = interface
    ['{0C3B4B0E-5B0E-4B52-8C5E-2F3C1B7A9D14}']
    /// <summary>All pairs of a form.</summary>
    /// <param name="pForm">The form with its layout calculated.</param>
    /// <returns>One entry per label and control above it; the rule makes one finding per label of them.</returns>
    function Find(const pForm: TVisualForm): TArray<TVisualLabelOverlap>;
  end;

  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless. The rules need the ancestor forms, so they run in lint-all only.</remarks>
  TV300VisualOverlapRules = class
  public
    /// <summary>Declares the three rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks the forms of a project.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>At most one finding per control and rule, on its line in the form file; one 'info' finding 'NOT RUN' when the class
    /// table is missing or damaged.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
    /// <summary>The three rules for one form at a time, as SimulateChange needs them.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
    /// <param name="pRules">The ids to report; an empty list = all three.</param>
    /// <returns>The check. A label whose text cannot be judged is given to TVisualLook.AddNotJudged with the reason.</returns>
    /// <remarks>A finding that an ancestor form has too is reported in each form.</remarks>
    class function CheckOf(const pRun: TVisualRun; const pRules: TArray<string> = nil): IVisualCheck; static;
    /// <summary>The finder behind dfm-label-overlap, for `form-realign`.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer than the result.</param>
    /// <returns>The finder.</returns>
    class function LabelOverlapsOf(const pRun: TVisualRun): IVisualLabelOverlaps; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  DRagLint.Lint.RuleCatalog,
  DRagLint.Storage.SQLite,
  DRagLint.V270.Support,
  DRagLint.V312.ShownByCode,
  DRagLint.Visual.ClassFacts;

const
  CATEGORY_VISUAL = 'visual';
  HINT = 'hint';
  INFO = 'info';

  { drawn pixels: two rows of a text that are gone make it look broken }
  TEXT_PIXELS = 2;
  NAVIGATOR = 'TDBNavigator';
  STRIP_FROM = 3;
  STRIP_TO = 12;
  { of the width or height of the smaller control: 16 pixels of a check box of 120 are its edge, 16 of an edit of 21 are not }
  STRIP_PART = 4;
  { what makes the numbers of the form file say nothing about where a control lies; what code writes into an edit moves nothing }
  MOVES = [ccSize, ccPlace, ccShown, ccWith];
  { the same for a control whose text counts }
  TEXT_MOVES = MOVES + [ccText, ccFont, ccHanded];
  CHECK_PIXELS = 13;
  BEVEL = 'TBevel';
  BEVEL_LINE = 2;
  { so far inside the drawn pixels of a text a line goes through it; nearer to the edge it looks like an underline }
  LINE_INSIDE = 2;
  LINE_FROM = 3;
  SAME_PERCENT = 80;
  WHOLE_PERCENT = 100;
  MOST_SHOWN = 40;
  TOO_DEEP = 'it covers more of another control than a strip at its edge: two that are shown in turn, or one that lies there on purpose';
  { a text of two letters, as short as a label can be }
  SHORT_TEXT = 'Ab';
  RUN_TIME_TEXT = '\d:\d\d|\{.+\}';
  MAY_CHANGE = '%s: its text is a number, a time or a placeholder that the program replaces';
  MAY_SHOW = '%s: a %s has no window of its own, what of the text shows through it is not known';
  MAY_COVER = '%s: what kind of control a %s is, is not known';
  CAUSE_FONT = 'font-size';
  CAUSE_LENGTH = 'text-length';
  CAUSE_PLACE = 'placement';
  { parents whose children are not placed by their stored numbers, or are never seen together }
  NO_PARENT = [vrPages, vrLayout, vrBar, vrReport, vrNonVisual];
  { never one of the two controls }
  NO_BOX = [vrNonVisual, vrLabel, vrDataText, vrDecoration, vrBar, vrPage, vrReport, vrGraphic, vrUnknown];
  { a control on one of these is meant to be there }
  BACKDROP = [vrForm, vrGroup, vrPanel, vrPages, vrScroll, vrLayout, vrRepeater];
  TURNED: array[0..5] of string = ('Angle', 'Properties.Angle', 'Properties.LabelEffect', 'Properties.LabelStyle', 'Properties.Orientation', 'EllipsisPosition');


type
  { One control of a parent, as the user sees it. }
  TItem = record
    Obj: TVisualObject;
    { the control; with AutoSize as large as its text }
    Box: TRect;
    { is Ink known? }
    HasText: Boolean;
    { a data text: Ink is the place of its first line, whatever the data are }
    IsData: Boolean;
    { the drawn pixels of the text that the control itself does not cut }
    Ink: TRect;
    Place: TVisualTextPlace;
    { what of the control another one can hide: a check box is empty where it has neither box nor text }
    Seen: TRect;
    { only while the possible places are looked for: why it is not certain that it looks like this; '' = it is }
    Maybe: string;
    { the drawn lines of a bevel }
    Lines: TArray<TRect>;
    { where code gives it this text; '' = the form file does }
    Source: string;
    function IsLabel: Boolean;
    { covers what lies below it }
    function IsBox: Boolean;
    function Windowed: Boolean;
    { what another text must not touch: the pixels of a text, else the whole control }
    function Target: TRect;
  end;

  { A finding with the forms its two controls come from: one that such a form has too is made there only. }
  TFound = record
    Finding: TLintFinding;
    { the control the finding stands on, and the other one; valid during the call for the form }
    Obj, Other: TVisualObject;
    Pair: string;
    Ancestors: TArray<string>;
    { of a possible place }
    Why: string;
  end;

  { two items, the upper one above the text of the lower one }
  TTextPair = record
    Text, Other: TItem;
    Why: string;
  end;

  TCheck = class(TInterfacedObject, IVisualCheck, IVisualLabelOverlaps)  // dl:ok high-response@a3f2 -- REVIEWED 2026-12-28 FORMS311: one check for three rules that share the reading of the items; findings and possible places take the same way
  strict private
    FRules: TArray<string>;
    FRun: TVisualRun; { not owned }
    FFound: TList<TFound>;
    FLook: TVisualLook; { while Look runs, else nil }
    { looks for the places about which code or an unknown text or class decides, and for no others }
    FPossible: Boolean;
    FWhy: string; { the reason the last call of Judged found }
    FAsShown: TItem; { a text the last call of Judged found in the code: what the user sees of one of the two; Obj = nil: there is none }
    procedure CheckForm(const pForm: TVisualForm);
    function Wants(const pRule: string): Boolean;
    function PairsOf(const pForm: TVisualForm; const pItems: TArray<TItem>): TArray<TTextPair>;
    procedure CheckLabels(const pForm: TVisualForm; const pItems: TArray<TItem>);
    procedure CheckStrips(const pForm: TVisualForm; const pItems: TArray<TItem>);
    procedure NameDeep(const pForm: TVisualForm; const pA, pB: TItem; pFrom: Integer);
    procedure ReadPossible(const pForm: TVisualForm);
    procedure ReadData(const pForm: TVisualForm; var pItem: TItem);
    procedure CheckSamePlace(const pForm: TVisualForm; const pItems: TArray<TItem>);
    function ItemsOf(const pForm: TVisualForm; const pParent: TVisualObject): TArray<TItem>;
    function ItemOf(const pForm: TVisualForm; const pObj: TVisualObject): TItem;
    function Judged(const pForm: TVisualForm; const pA, pB: TItem; const pRule: string): Boolean;
    function ByTextsInCode(const pForm: TVisualForm; const pText, pOther: TItem; pOfText: Boolean): TSeenTogether;
    function LabelCause(const pForm: TVisualForm; const pLabel, pOther: TItem): string;
    function StripCause(const pForm: TVisualForm; const pA, pB: TItem): string;
    function LineHeightGain(const pForm: TVisualForm; const pItem: TItem): Integer;
    procedure Add(const pRule, pSeverity: string; const pForm: TVisualForm; const pFirst, pSecond: TItem; const pMessage, pWhy: string);
  public
    constructor Create(const pRun: TVisualRun; const pRules: TArray<string>);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
    procedure Look(const pForm: TVisualForm; const pLook: TVisualLook);
    function Find(const pForm: TVisualForm): TArray<TVisualLabelOverlap>;
  end;

{ ---------- rectangles ---------- }

function Shared(const pA, pB: TRect): TRect;
begin
  Result:= TRect.Intersect(pA, pB);
end;

function SharesText(const pInk, pTarget: TRect): Boolean;
begin
  var Common:= Shared(pInk, pTarget);
  Result:= (Common.Width >= TEXT_PIXELS) and (Common.Height >= TEXT_PIXELS);
end;

{ Where the data end is not known, so the edge of their place counts as the edge of a control does. }
function IsWorthData(const pCommon: TRect): Boolean;
begin
  Result:= (pCommon.Width >= STRIP_FROM) and (pCommon.Height >= STRIP_FROM);
end;

function Area(const pRect: TRect): Int64;
begin
  Result:= if pRect.IsEmpty then 0 else Int64(pRect.Width) * pRect.Height;
end;

{ One inside the other, or nearly the same rectangle. }
function SamePlace(const pA, pB: TRect): Boolean;
begin
  if pA.Contains(pB) or pB.Contains(pA) then
    Exit(True);
  var Common:= Area(Shared(pA, pB));
  Result:= (Common > 0) and (Common * WHOLE_PERCENT > (Area(pA) + Area(pB) - Common) * SAME_PERCENT);
end;

{ The width of a strip at the edge of two controls; a deeper overlap is none. }
function StripLimit(pSizeA, pSizeB: Integer): Integer;
begin
  Result:= Max(STRIP_TO, Min(pSizeA, pSizeB) div STRIP_PART);
end;

function IsDeep(const pA, pB: TRect): Boolean;
begin
  var Common:= Shared(pA, pB);
  Result:= SamePlace(pA, pB) or (not Common.IsEmpty and (Common.Width > StripLimit(pA.Width, pB.Width)) and (Common.Height > StripLimit(pA.Height, pB.Height)));
end;

{ ---------- one control ---------- }

{ A class nothing is known of, with a size: not a component without a picture. }
function MayCover(const pObj: TVisualObject): Boolean;
begin
  Result:= (pObj.Facts.Role = vrUnknown) and pObj.Has('Width') and pObj.Has('Height');
end;

function TItem.IsLabel: Boolean;
begin
  Result:= Obj.Facts.Role in [vrLabel, vrStaticText];
end;

function TItem.Windowed: Boolean;
begin
  Result:= (Obj.Facts.Windowed = vaYes) or MayCover(Obj) and (Maybe <> '');
end;

{ A bar takes the place its parent gives it, some without saying so in the form file (a ribbon). A navigator without Align lies where the file says. }
function TItem.IsBox: Boolean;
begin
  Result:= (Obj.Facts.Role not in NO_BOX) or (Windowed and (IsLabel or SameText(Obj.ClsName, NAVIGATOR) and MatchText(Obj.Align, ['', 'alNone'])));
end;

function TItem.Target: TRect;
begin
  Result:= if IsLabel then Ink else Box;
end;

{ Is A above B? A control with a window lies above every one without; of two of a kind the later one. }
function IsAbove(const pA, pB: TItem): Boolean;
begin
  Result:= if pA.Windowed <> pB.Windowed then pA.Windowed else pA.Obj.Index > pB.Obj.Index;
end;

{ Measured: a box has lines at all edges (a box of one pixel is counted as one of two), another shape two rows or columns of pixels at one edge. }
function LinesOf(const pObj: TVisualObject): TArray<TRect>;
begin
  Result:= nil;
  if not SameText(pObj.ClsName, BEVEL) or not pObj.Bounds.Known or pObj.Bounds.Rect.IsEmpty then
    Exit;
  var Box:= pObj.Bounds.Rect;
  var Shape:= pObj.Text('Shape');
  var IsAll: Boolean:= MatchText(Shape, ['', 'bsBox', 'bsFrame']);
  if IsAll or SameText(Shape, 'bsTopLine') then
    Result:= Result + [TRect.Create(Box.Left, Box.Top, Box.Right, Box.Top + BEVEL_LINE)];
  if IsAll or SameText(Shape, 'bsBottomLine') then
    Result:= Result + [TRect.Create(Box.Left, Box.Bottom - BEVEL_LINE, Box.Right, Box.Bottom)];
  if IsAll or SameText(Shape, 'bsLeftLine') then
    Result:= Result + [TRect.Create(Box.Left, Box.Top, Box.Left + BEVEL_LINE, Box.Bottom)];
  if IsAll or SameText(Shape, 'bsRightLine') then
    Result:= Result + [TRect.Create(Box.Right - BEVEL_LINE, Box.Top, Box.Right, Box.Bottom)];
end;

{ The part of a line of the bevel that goes through the text; empty = none does. A label that lies over the bevel hides it, unless it is transparent. }
function LineThrough(const pBevel, pText: TItem): TRect;
begin
  Result:= TRect.Empty;
  if pText.IsData or not (IsAbove(pBevel, pText) or (pText.Obj.Flag('Transparent') = vaYes)) then
    Exit;
  var Inside:= pText.Ink;
  for var Line in pBevel.Lines do
  begin
    var Common:= Shared(Line, Inside);
    if Common.IsEmpty then
      Continue;
    if Line.Width > Line.Height then
    begin
      if (Common.Width >= LINE_FROM) and (Line.Top >= Inside.Top + LINE_INSIDE) and (Line.Bottom <= Inside.Bottom - LINE_INSIDE) then
        Exit(Common);
    end
    else if (Common.Height >= LINE_FROM) and (Line.Left >= Inside.Left + LINE_INSIDE) and (Line.Right <= Inside.Right - LINE_INSIDE) then
      Exit(Common);
  end;
end;

{ Written at run time: no letter, a time of day, a binding in braces. }
function IsFixedText(const pText: string): Boolean;
begin
  Result:= False;
  if TRegEx.IsMatch(pText, RUN_TIME_TEXT) then
    Exit;
  for var Ch in pText do
    if Ch.IsLetter then
      Exit(True);
end;

function IsTurned(const pObj: TVisualObject): Boolean;
begin
  Result:= False;
  for var Name in TURNED do
    if pObj.Has(Name) and not MatchText(pObj.Text(Name), ['0', 'epNone']) then
      Exit(True);
end;

{ With WordWrap only a TLabel cuts a word that is too long; how many lines the others make of it was not measured. }
function BreaksWords(const pPlace: TVisualTextPlace; const pObj: TVisualObject): Boolean;
begin
  Result:= pPlace.Style.WordWrap and (pPlace.Size.Width > pPlace.Room.Width) and not SameText(pObj.ClsName, 'TLabel');
end;

function SizeText(const pItem: TItem): string;
begin
  var AutoSize:= if pItem.HasText then (if pItem.Place.AutoSize then vaYes else vaNo) else pItem.Obj.Flag('AutoSize');
  if (AutoSize = vaNotKnown) and (pItem.Obj.Facts.Publishes('AutoSize') = vaNo) then
    AutoSize:= vaNo;
  case AutoSize of
    vaYes: Result:= 'AutoSize';
    vaNo: Result:= 'fixed size';
  else
    Result:= 'size as stored, AutoSize not known';
  end;
end;

function Named(const pItem: TItem): string;
begin
  Result:= Format('%s (%s, %s)', [if pItem.Obj.Key <> '' then pItem.Obj.Key else 'a control without a name', pItem.Obj.ClsName, SizeText(pItem)]);
end;

function ShownText(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' ').Trim;
  if Result.Length > MOST_SHOWN then
    Result:= Result.Substring(0, MOST_SHOWN) + '...';
end;

function MoreText(pCount: Integer): string;
begin
  Result:= if pCount > 1 then Format(' (and %d more)', [pCount - 1]) else '';
end;

{ Does the form file place this control? One of an ancestor or a frame that the form leaves alone is reported there. }
function PlacedHere(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= TVisualRun.BelongsTo(pForm, pObj);
  if not Result and SameText(pObj.Path, pForm.Path) then
    for var Prop in pObj.Props do
      if SameText(Prop.Path, pForm.Path) and MatchText(Prop.Name, ['Left', 'Top', 'Visible']) then
        Exit(True);
end;

{ ---------- the check ---------- }

function OverlapText(const pPair: TTextPair): string;
begin
  if pPair.Other.Lines <> nil then
    Exit(Format('a line of %s goes through the text ''%s''', [Named(pPair.Other), ShownText(pPair.Text.Place.Text)]));
  var Common:= Shared(pPair.Text.Ink, pPair.Other.Target);
  Result:= Format('%d x %d px of %s lie %s %s', [Common.Width, Common.Height, if pPair.Text.IsData then 'the place for its data' else 'the text ''' + ShownText(pPair.Text.Place.Text) + '''',
    if pPair.Other.IsLabel then 'across the text of' else 'under', Named(pPair.Other)]);
end;
constructor TCheck.Create(const pRun: TVisualRun; const pRules: TArray<string>);
begin
  inherited Create;
  FRun:= pRun;
  FRules:= pRules;
  if FRules = nil then
    FRules:= [RULE_LABEL_OVERLAP, RULE_CONTROL_OVERLAP, RULE_SAME_PLACE];
  FFound:= TList<TFound>.Create;
end;

destructor TCheck.Destroy;
begin
  FFound.Free;
  inherited;
end;

function TCheck.Wants(const pRule: string): Boolean;
begin
  Result:= MatchStr(pRule, FRules);
end;

procedure TCheck.Look(const pForm: TVisualForm; const pLook: TVisualLook);
begin
  FFound.Clear;
  FLook:= pLook;
  try
    CheckForm(pForm);
    for var Found in FFound do
      pLook.Add(TVisualFinding.Make(Found.Finding.RuleId, pForm, Found.Obj, Found.Finding.Message, Found.Other));
    ReadPossible(pForm);
  finally
    FLook:= nil;
    FFound.Clear;
  end;
  if Wants(RULE_LABEL_OVERLAP) then
    for var Obj in pForm.Objects do
      if (Obj.Facts.Role in [vrLabel, vrStaticText]) and TVisualRun.BelongsTo(pForm, Obj) and not IsTurned(Obj) and IsFixedText(Obj.Text('Caption')) then
      begin
        var Place:= FRun.PlaceOf(pForm, Obj);
        if not Place.Known then
          pLook.AddNotJudged(RULE_LABEL_OVERLAP, Obj, Place.Why);
      end;
end;

{ A second pass with the same geometry. A control the rule reports anyway is not named again. }
procedure TCheck.ReadPossible(const pForm: TVisualForm);
begin
  FFound.Clear;
  FPossible:= True;
  try
    CheckForm(pForm);
    for var Found in FFound do
      if not FLook.HasFinding(Found.Finding.RuleId, Found.Obj.Index) then
        FLook.AddPossible(TVisualFinding.Make(Found.Finding.RuleId, pForm, Found.Obj, Found.Finding.Message, Found.Other), Found.Why);
  finally
    FPossible:= False;
  end;
end;

function TCheck.Find(const pForm: TVisualForm): TArray<TVisualLabelOverlap>;
begin
  Result:= nil;
  for var Parent in pForm.Objects do
    if Parent.Children.Count > 1 then
      for var Pair in PairsOf(pForm, ItemsOf(pForm, Parent)) do
      begin
        if Pair.Other.Lines <> nil then { no place that a control needs }
          Continue;
        var Overlap: TVisualLabelOverlap;
        Overlap.Obj:= Pair.Text.Obj;
        Overlap.Other:= Pair.Other.Obj;
        Overlap.Place:= Pair.Text.Place;
        Overlap.Ink:= Pair.Text.Ink;
        Overlap.Target:= Pair.Other.Target;
        Overlap.Text:= OverlapText(Pair);
        Result:= Result + [Overlap];
      end;
end;

function TCheck.Run: TArray<TLintFinding>;
begin
  Result:= nil;
  FRun.ForEachLoaded(CheckForm);
  var Made:= TDictionary<string, Boolean>.Create;
  try
    for var Found in FFound do
      Made.AddOrSetValue(Found.Finding.FilePath.ToLower + Found.Pair, True);
    for var Found in FFound do
    begin
      var AlsoThere:= False;
      for var Ancestor in Found.Ancestors do
        AlsoThere:= AlsoThere or Made.ContainsKey(Ancestor + Found.Pair);
      if not AlsoThere then
        Result:= Result + [Found.Finding];
    end;
  finally
    Made.Free;
  end;
end;


{ A speed button or a control of that kind: drawn by its parent, over what comes before it. }
function IsDrawnOnly(const pItem: TItem): Boolean;
begin
  Result:= pItem.IsBox and not pItem.IsLabel and not pItem.Windowed;
end;

{ Two aligned controls: the parent gives each its own place, or lays them over each other to show them in turn. }
function AreDocked(const pA, pB: TItem): Boolean;
begin
  Result:= not MatchText(pA.Obj.Align, ['', 'alNone', 'alCustom']) and not MatchText(pB.Obj.Align, ['', 'alNone', 'alCustom']);
end;

{ Asked about two controls that overlap. When code decides whether they do, that is said, and there is no finding. While the possible places are looked for
  the answer is the other way round. }
function TCheck.Judged(const pForm: TVisualForm; const pA, pB: TItem; const pRule: string): Boolean; // dl:ok too-many-exit-points@320d -- REVIEWED 2026-12-28 FORMS312: one guard for each thing that decides
begin
  FWhy:= '';
  FAsShown:= Default(TItem);
  Result:= not AreDocked(pA, pB) and (PlacedHere(pForm, pA.Obj) or PlacedHere(pForm, pB.Obj));
  if not Result then
    Exit;
  var Settled: TCodeChanges:= [];
  if (ccShown in FRun.ChangesInCode(pForm, pA.Obj, [ccShown])) or (ccShown in FRun.ChangesInCode(pForm, pB.Obj, [ccShown])) then
    case FRun.SeenTogether(pForm, pA.Obj, pB.Obj) of
      stNever: Exit(False);
      stTogether:
        if pRule <> RULE_SAME_PLACE then { there it lies on the other one on purpose }
          Include(Settled, ccShown);
    end;
  for var Item in [pA, pB] do
  begin
    FWhy:= Item.Maybe;
    if FWhy <> '' then
      Exit(True);
    var ByText: Boolean:= Item.IsLabel or (Item.Obj.Facts.Role = vrCheck) or (pRule = RULE_SAME_PLACE);
    var Changes:= FRun.ChangesInCode(pForm, Item.Obj, if ByText then TEXT_MOVES else MOVES) - Settled;
    if (Changes = [ccText]) and (pRule = RULE_LABEL_OVERLAP) then
      case ByTextsInCode(pForm, pA, pB, Item.Obj = pA.Obj) of
        stNever: Exit(False);
        stTogether: Changes:= [];
      end;
    var Why:= TVisualRun.InWords(Changes);
    if Why = '' then
      Continue;
    if FPossible then
      FWhy:= Item.Obj.Key + ': ' + Why
    else if FLook <> nil then
      FLook.AddNotJudged(pRule, Item.Obj, 'it overlaps another control in the form file, but ' + Why);
    Exit(FPossible);
  end;
  if FPossible and (pRule = RULE_LABEL_OVERLAP) and IsDrawnOnly(pB) then
  begin
    FWhy:= Format(MAY_SHOW, [pB.Obj.Key, pB.Obj.ClsName]);
    Exit(True);
  end;
  Result:= not FPossible;
end;

{ The box in the middle of the height and the drawn text beside it; the box is on the side where the text is not. }
function SeenOfCheck(const pBox: TRect; const pPlace: TVisualTextPlace): TRect;
begin
  var Glyph:= TRect.Create(pBox.Left, pBox.CenterPoint.Y - CHECK_PIXELS div 2 - 1, pBox.Left + CHECK_PIXELS, pBox.CenterPoint.Y + CHECK_PIXELS div 2 + 1);
  if pPlace.Room.Right < pBox.Right then
    Glyph.SetLocation(pBox.Right - CHECK_PIXELS, Glyph.Top);
  Result:= TRect.Union(Glyph, pPlace.Ink);
end;

{ What a data field will show is not known, but where it shows it is: a line of its font in its width. }
procedure TCheck.ReadData(const pForm: TVisualForm; var pItem: TItem);
begin
  if (pItem.Obj.Flag('AutoSize') = vaYes) or not pForm.PixelsPerInch.Known or pItem.Box.IsEmpty then
    Exit;
  var Font:= EffectiveFont(pItem.Obj, pForm.PixelsPerInch.Value, DefaultFormFont(0));
  if not Font.Known or (Font.Why <> '') then
    Exit;
  var Size:= FRun.Meter.Measure(Font.Font, SHORT_TEXT, pItem.Place.Style);
  if not Size.Measured then
    Exit;
  pItem.HasText:= True;
  pItem.IsData:= True;
  pItem.Place.Font:= Font;
  pItem.Ink:= pItem.Box;
  if (pItem.Obj.Flag('WordWrap') <> vaYes) and MatchText(pItem.Obj.Text('Layout'), ['', 'tlTop']) then
    pItem.Ink.Height:= Min(pItem.Ink.Height, Size.LineHeight);
end;

function TCheck.ItemOf(const pForm: TVisualForm; const pObj: TVisualObject): TItem;
begin
  Result:= Default(TItem);
  Result.Obj:= pObj;
  if pObj.Bounds.Known then
    Result.Box:= pObj.Bounds.Rect;
  Result.Lines:= LinesOf(pObj);
  Result.Seen:= Result.Box;
  if pObj.Facts.Role = vrCheck then
  begin
    var Check:= FRun.PlaceOf(pForm, pObj);
    if Check.Known and not Check.Ink.IsEmpty then
      Result.Seen:= Shared(Result.Box, SeenOfCheck(Result.Box, Check));
  end;
  if pObj.Facts.Role = vrDataText then
    ReadData(pForm, Result);
  if FPossible and MayCover(pObj) then
    Result.Maybe:= Format(MAY_COVER, [pObj.Key, pObj.ClsName]);
  if not Result.IsLabel or IsTurned(pObj) then
    Exit;
  if pObj.Text('Caption') = '' then
    Exit;
  { where nobody sees a label it does not matter which text it has }
  if FRun.IsCovered(pForm, pObj) then
  begin
    Result.HasText:= True;
    Result.Ink:= Result.Box;
    Exit;
  end;
  if not pObj.CaptionStays and not IsFixedText(pObj.Text('Caption')) then
  begin
    if not FPossible then
      Exit;
    Result.Maybe:= Format(MAY_CHANGE, [pObj.Key]);
  end;
  Result.Place:= FRun.PlaceOf(pForm, pObj);
  if not Result.Place.Known and FPossible then
  begin
    if Result.Maybe = '' then
      Result.Maybe:= pObj.Key + ': ' + Result.Place.Why;
    Result.Place:= FRun.PlaceOf(pForm, pObj, True);
  end;
  if not Result.Place.Known or BreaksWords(Result.Place, pObj) then
    Exit;
  Result.HasText:= True;
  { Align sets the size of an AutoSize label too }
  if not Result.Place.AutoSize or MatchText(pObj.Align, ['', 'alNone']) or not pObj.Bounds.Known then
    Result.Box:= Result.Place.Bounds;
  Result.Ink:= Shared(Result.Place.Ink, Result.Box);
end;

function TCheck.ItemsOf(const pForm: TVisualForm; const pParent: TVisualObject): TArray<TItem>;
begin
  Result:= nil;
  if pParent.Facts.Role in NO_PARENT then
    Exit;
  for var Child in pParent.Children do
  begin
    if (Child.Shown <> vsShown) or Child.Incomplete then
      Continue;
    var Item:= ItemOf(pForm, Child);
    var IsUnknown: Boolean:= (Item.Maybe <> '') and not Item.IsLabel;
    if not Item.Box.IsEmpty and (Item.HasText or Item.IsBox or IsUnknown or (Item.Lines <> nil)) then
      Result:= Result + [Item];
  end;
end;

procedure TCheck.CheckForm(const pForm: TVisualForm);
begin
  for var Parent in pForm.Objects do
  begin
    if Parent.Children.Count < 2 then
      Continue;
    var Items:= ItemsOf(pForm, Parent);
    if Wants(RULE_LABEL_OVERLAP) then
      CheckLabels(pForm, Items);
    if Wants(RULE_CONTROL_OVERLAP) then
      CheckStrips(pForm, Items);
    if Wants(RULE_SAME_PLACE) then
      CheckSamePlace(pForm, Items);
  end;
end;

{ The finding stands on the first of the two that the form file places. }
procedure TCheck.Add(const pRule, pSeverity: string; const pForm: TVisualForm; const pFirst, pSecond: TItem; const pMessage, pWhy: string);
begin
  var Finding:= Default(TLintFinding);
  Finding.RuleId:= pRule;
  Finding.Severity:= pSeverity;
  Finding.FilePath:= pForm.Path;
  Finding.StartLine:= if PlacedHere(pForm, pFirst.Obj) then pFirst.Obj.Line else pSecond.Obj.Line;
  Finding.StartCol:= 1;
  Finding.EndLine:= Finding.StartLine;
  Finding.EndCol:= 1;
  Finding.Message:= pMessage;
  var Found:= Default(TFound);
  Found.Finding:= Finding;
  Found.Why:= pWhy;
  Found.Obj:= if PlacedHere(pForm, pFirst.Obj) then pFirst.Obj else pSecond.Obj;
  Found.Other:= if Found.Obj = pFirst.Obj then pSecond.Obj else pFirst.Obj;
  Found.Pair:= ('|' + pRule + '|' + pFirst.Obj.Key + '|' + pSecond.Obj.Key).ToLower;
  for var Obj in [pFirst.Obj, pSecond.Obj] do
    for var Prop in Obj.Props do
      if not SameText(Prop.Path, pForm.Path) and not MatchText(Prop.Path, Found.Ancestors) then
        Found.Ancestors:= Found.Ancestors + [Prop.Path.ToLower];
  FFound.Add(Found);
end;

{ ---------- dfm-label-overlap ---------- }

{ Does the overlap go away with the font of the parent? With a text of two letters? }
function TCheck.LabelCause(const pForm: TVisualForm; const pLabel, pOther: TItem): string;

  function StillThere: Boolean;
  begin
    var Item:= ItemOf(pForm, pLabel.Obj);
    Result:= not Item.HasText or if pOther.Lines <> nil then not LineThrough(pOther, Item).IsEmpty else SharesText(Item.Ink, pOther.Target);
  end;

begin
  Result:= CAUSE_PLACE;
  var Obj:= pLabel.Obj;
  var Controller:= Obj.StyleController;
  var From:= pLabel.Place.Font.From;
  if (From = Obj) or ((Controller <> nil) and (From = Controller)) then
  begin
    var Own:= Obj.Props.ToArray;
    try
      Obj.StyleController:= nil;
      for var Prop in Own do
        if StartsText('Font.', Prop.Name) or StartsText('Style.Font.', Prop.Name) or SameText(Prop.Name, 'Style.StyleController') then
          Obj.RemoveProp(Prop.Name);
      if not StillThere then
        Exit(CAUSE_FONT);
    finally
      Obj.StyleController:= Controller;
      for var Prop in Own do
        Obj.SetProp(Prop);
    end;
  end;
  var Caption: TVisualProp;
  if not Obj.Find('Caption', Caption) then
    Exit;
  var Short:= Caption;
  Short.Text:= SHORT_TEXT;
  Obj.SetProp(Short);
  try
    if not StillThere then
      Result:= CAUSE_LENGTH;
  finally
    Obj.SetProp(Caption);
  end;
end;

{ Can pOther cover pText? Of two texts the one below is the one that is covered; what two data fields show together is not known. }
function CanCover(const pOther, pText: TItem; pPossible: Boolean): Boolean;
begin
  if (pOther.Obj = pText.Obj) or not IsAbove(pOther, pText) then
    Exit(False);
  if pOther.Windowed or pPossible and IsDrawnOnly(pOther) then
    Exit(True);
  var ShowsThrough: Boolean:= pOther.IsData and (pOther.Obj.Flag('Transparent') = vaYes);
  Result:= pOther.HasText and not pText.IsData and not ShowsThrough;
end;

{ Does pOther hide a part of the text? }
function Covers(const pOther, pText: TItem; pPossible: Boolean): Boolean;
begin
  if not CanCover(pOther, pText, pPossible) or (pOther.IsLabel and not pOther.HasText) then
    Exit(False);
  if pText.IsData and not IsWorthData(Shared(pText.Ink, pOther.Target)) then
    Exit(False);
  Result:= SharesText(pText.Ink, pOther.Target) and not SamePlace(pText.Ink, pOther.Target);
end;

{ The texts the program gives one of the two: do they meet the other control? stTogether: the shortest form of one does. stNever: all are known and none does. }
function TCheck.ByTextsInCode(const pForm: TVisualForm; const pText, pOther: TItem; pOfText: Boolean): TSeenTogether; // dl:ok too-many-exit-points@14a1 -- REVIEWED 2026-12-28 FORMS312: each thing that is not known ends it
begin
  Result:= stNotKnown;
  var Obj:= if pOfText then pText.Obj else pOther.Obj;
  if ccText in FRun.ChangesInCode(pForm, if pOfText then pOther.Obj else pText.Obj, [ccText]) then
    Exit;
  var Texts: TArray<TShownText>;
  var IsWhole:= FRun.TextsInCode(pForm, Obj, Texts);
  if Texts = nil then
    Exit;
  var Item: TItem;
  var Meets:= False;
  var Read: TProc:=
    procedure
    begin
      Item:= ItemOf(pForm, Obj);
      var Upper:= if pOfText then pOther else Item;
      var Lower:= if pOfText then Item else pText;
      Meets:= Item.HasText and (if Upper.Lines <> nil then not LineThrough(Upper, Lower).IsEmpty else Covers(Upper, Lower, FPossible));
    end;
  for var Text in Texts do
  begin
    if Text.Least.Trim = '' then
      Continue;
    TVisualRun.WithCaption(Obj, Text.Least, Read);
    if not Meets then
      Continue;
    FAsShown:= Item;
    FAsShown.Source:= Format(' The text is set in line %d of %s.', [Text.Line, ExtractFileName(Text.FilePath)]);
    Exit(stTogether);
  end;
  if not IsWhole then
    Exit;
  for var Text in Texts do
  begin
    if not Text.IsKnown then
      Exit;
    if Text.Usual.Trim = '' then
      Continue;
    TVisualRun.WithCaption(Obj, Text.Usual, Read);
    if Meets or not Item.HasText then
      Exit;
  end;
  Result:= stNever;
end;

{ Every text with every control above it, in the order of the texts. }
function TCheck.PairsOf(const pForm: TVisualForm; const pItems: TArray<TItem>): TArray<TTextPair>;
begin
  Result:= nil;
  for var Text in pItems do
  begin
    if not Text.HasText or FRun.IsCovered(pForm, Text.Obj) then
      Continue;
    for var Other in pItems do
    begin
      var IsMet: Boolean:= if Other.Lines <> nil then not LineThrough(Other, Text).IsEmpty else Covers(Other, Text, FPossible);
      if not IsMet or not Judged(pForm, Text, Other, RULE_LABEL_OVERLAP) then
        Continue;
      var Pair: TTextPair;
      Pair.Text:= if FAsShown.Obj = Text.Obj then FAsShown else Text;
      Pair.Other:= if FAsShown.Obj = Other.Obj then FAsShown else Other;
      Pair.Why:= FWhy;
      Result:= Result + [Pair];
    end;
  end;
end;

{ One finding per text, about the first control above it. }
procedure TCheck.CheckLabels(const pForm: TVisualForm; const pItems: TArray<TItem>);
begin
  var Pairs:= PairsOf(pForm, pItems);
  for var I:= 0 to High(Pairs) do
  begin
    var First:= Pairs[I];
    if (I > 0) and (Pairs[I - 1].Text.Obj = First.Text.Obj) then
      Continue;
    var Count:= 1;
    while (I + Count <= High(Pairs)) and (Pairs[I + Count].Text.Obj = First.Text.Obj) do
      Inc(Count);
    var Source:= First.Text.Source + First.Other.Source;
    var Cause:= if Source <> '' then CAUSE_LENGTH else LabelCause(pForm, First.Text, First.Other);
    if (Cause = CAUSE_PLACE) and First.Other.HasText then
      Cause:= LabelCause(pForm, First.Other, First.Text);
    Add(RULE_LABEL_OVERLAP, HINT, pForm, First.Text, First.Other, Format('%s: %s%s. Cause: %s.%s', [Named(First.Text), OverlapText(First), MoreText(Count), Cause, Source]), First.Why);
  end;
end;
{ ---------- dfm-control-overlap ---------- }

{ By how many pixels a line of the control's own font is higher than one of its parent's font; 0 without AutoSize. }
function TCheck.LineHeightGain(const pForm: TVisualForm; const pItem: TItem): Integer;
begin
  Result:= 0;
  var Pixels:= pForm.PixelsPerInch;
  if (pItem.Obj.Flag('AutoSize') <> vaYes) or (pItem.Obj.Parent = nil) or not Pixels.Known then
    Exit;
  var Own:= EffectiveFont(pItem.Obj, Pixels.Value, DefaultFormFont(0));
  var Outer:= EffectiveFont(pItem.Obj.Parent, Pixels.Value, DefaultFormFont(0));
  if not Own.Known or not Outer.Known or (Own.From = Outer.From) or (Own.Why <> '') or (Outer.Why <> '') then
    Exit;
  var OwnSize:= FRun.Meter.Measure(Own.Font, SHORT_TEXT, pItem.Place.Style);
  var OuterSize:= FRun.Meter.Measure(Outer.Font, SHORT_TEXT, pItem.Place.Style);
  if OwnSize.Measured and OuterSize.Measured then
    Result:= OwnSize.LineHeight - OuterSize.LineHeight;
end;

function TCheck.StripCause(const pForm: TVisualForm; const pA, pB: TItem): string;
begin
  var Common:= Shared(pA.Box, pB.Box);
  var Upper:= if pA.Box.Top <= pB.Box.Top then pA else pB;
  if (Common.Height <= STRIP_TO) and (Common.Height - LineHeightGain(pForm, Upper) < STRIP_FROM) then
    Exit(CAUSE_FONT);
  Result:= CAUSE_PLACE;
  if Common.Width > STRIP_TO then
    Exit;
  { the control on the left is as wide as it is because its text needs it }
  var LeftOne:= if pA.Box.Left <= pB.Box.Left then pA else pB;
  var Place:= FRun.PlaceOf(pForm, LeftOne.Obj);
  if Place.Known and (Place.Ink.Right > Common.Left) then
    Result:= CAUSE_LENGTH;
end;

{ A label below is the matter of dfm-label-overlap. }
function HasStripUnder(const pLower, pUpper: TItem; pFrom: Integer): Boolean;
begin
  var Common:= Shared(pUpper.Box, pLower.Seen);
  Result:= pLower.IsBox and not pLower.IsLabel and IsAbove(pUpper, pLower) and not Common.IsEmpty and (Min(Common.Width, Common.Height) >= pFrom);
end;

{ Neither is reported by dfm-control-overlap, so the report says why. One that has the place of the other is the matter of dfm-controls-same-place. }
procedure TCheck.NameDeep(const pForm: TVisualForm; const pA, pB: TItem; pFrom: Integer);
begin
  if (FLook = nil) or FPossible or SamePlace(pA.Box, pB.Box) then
    Exit;
  var IsUpper:= IsAbove(pA, pB);
  var Upper:= if IsUpper then pA else pB;
  var Lower:= if IsUpper then pB else pA;
  if HasStripUnder(Lower, Upper, pFrom) and Judged(pForm, Upper, Lower, RULE_CONTROL_OVERLAP) then
    FLook.AddNotJudged(RULE_CONTROL_OVERLAP, Upper.Obj, TOO_DEEP);
end;

procedure TCheck.CheckStrips(const pForm: TVisualForm; const pItems: TArray<TItem>);
begin
  var From:= Max(1, StrToIntDef(FRun.Project.Cfg.RuleParam(RULE_CONTROL_OVERLAP, OPTION_SMALLEST_OVERLAP, ''), STRIP_FROM));
  var Deep: TArray<Boolean>;
  SetLength(Deep, Length(pItems));
  for var I:= 0 to High(pItems) do
    for var J:= 0 to I - 1 do
      if pItems[I].IsBox and pItems[J].IsBox and IsDeep(pItems[I].Box, pItems[J].Box) then
      begin
        Deep[I]:= True;
        Deep[J]:= True;
        NameDeep(pForm, pItems[I], pItems[J], From);
      end;
  for var I:= 0 to High(pItems) do
  begin
    if Deep[I] or not pItems[I].IsBox then
      Continue;
    var First:= -1;
    var Why:= '';
    var Count:= 0;
    for var J:= 0 to High(pItems) do
      if (I <> J) and not Deep[J] and HasStripUnder(pItems[J], pItems[I], From) and Judged(pForm, pItems[I], pItems[J], RULE_CONTROL_OVERLAP) then
      begin
        if First < 0 then
        begin
          First:= J;
          Why:= FWhy;
        end;
        Inc(Count);
      end;
    if Count = 0 then
      Continue;
    var Common:= Shared(pItems[I].Box, pItems[First].Seen);
    Add(RULE_CONTROL_OVERLAP, INFO, pForm, pItems[I], pItems[First], Format('%s covers a strip of %d x %d px of %s%s. Cause: %s.', [Named(pItems[I]),
      Common.Width, Common.Height, Named(pItems[First]), MoreText(Count), StripCause(pForm, pItems[I], pItems[First])]), Why);
  end;
end;

{ ---------- dfm-controls-same-place ---------- }

{ A control on a panel is meant to be there; a panel that is wholly covered is not. A bevel is a frame around what stands in it. }
function TakesPlace(const pLower, pUpper: TItem): Boolean;
begin
  var AreTexts: Boolean:= pUpper.HasText and pLower.HasText and not pUpper.IsData and not pLower.IsData;
  if not IsAbove(pUpper, pLower) or not (pUpper.IsBox or AreTexts) or MayCover(pLower.Obj) or (pLower.Lines <> nil) then
    Exit(False);
  var Place:= if pLower.HasText then pLower.Ink else pLower.Box;
  var Cover:= if AreTexts then pUpper.Ink else pUpper.Box;
  if Place.IsEmpty or Cover.IsEmpty then
    Exit(False);
  Result:= if pLower.Obj.Facts.Role in BACKDROP then Cover.Contains(Place) else SamePlace(Place, Cover);
end;

procedure TCheck.CheckSamePlace(const pForm: TVisualForm; const pItems: TArray<TItem>);
begin
  for var Lower in pItems do
  begin
    var First:= Default(TItem);
    var Why:= '';
    var Count:= 0;
    for var Upper in pItems do
    begin
      if (Upper.Obj = Lower.Obj) or not TakesPlace(Lower, Upper) or not Judged(pForm, Lower, Upper, RULE_SAME_PLACE) then
        Continue;
      if Count = 0 then
      begin
        First:= Upper;
        Why:= FWhy;
      end;
      Inc(Count);
    end;
    if Count = 0 then
      Continue;
    var Hidden:= if Lower.HasText then First.Box.Contains(Lower.Ink) else First.Box.Contains(Lower.Box);
    Add(RULE_SAME_PLACE, INFO, pForm, Lower, First, Format('%s %s %s%s%s. Cause: %s.', [Named(Lower), if Hidden then 'lies wholly under' else 'has in its place',
      Named(First), MoreText(Count), if FPossible then '' else ', and no code shows or hides one of them', CAUSE_PLACE]), Why);
  end;
end;

{ ---------- entry points ---------- }

class procedure TV300VisualOverlapRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_LABEL_OVERLAP, CATEGORY_VISUAL, HINT, 'The text of a label lies under another control or on another text, so the user cannot read ' +
    'all of it; lint-all only'));
  var Option:= Default(TRuleParam);
  Option.Name:= OPTION_SMALLEST_OVERLAP;
  Option.ParamType:= 'int';
  ADecls.Add(V151Rule(RULE_CONTROL_OVERLAP, CATEGORY_VISUAL, INFO, 'Two controls of one parent overlap by a narrow strip at their edges; lint-all only', False, [Option]));
  ADecls.Add(V151Rule(RULE_SAME_PLACE, CATEGORY_VISUAL, INFO, 'Two controls of one parent have the same place, or one lies inside the other, and no code shows ' +
    'or hides one of them; lint-all only', False));
end;

class function TV300VisualOverlapRules.CheckOf(const pRun: TVisualRun; const pRules: TArray<string>): IVisualCheck;
begin
  Result:= TCheck.Create(pRun, pRules);
end;

class function TV300VisualOverlapRules.LabelOverlapsOf(const pRun: TVisualRun): IVisualLabelOverlaps;
begin
  Result:= TCheck.Create(pRun, [RULE_LABEL_OVERLAP]);
end;

class function TV300VisualOverlapRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var Rules: TArray<string>:= nil;
  for var Id in [RULE_LABEL_OVERLAP, RULE_CONTROL_OVERLAP, RULE_SAME_PLACE] do
    if ACtx.Wants(Id) then
      Rules:= Rules + [Id];
  if (Rules = nil) or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then
    Exit;
  try
    var Hold:= TVisualSharing.Take(ACtx);
    var Check:= TCheck.Create(Hold.Run, Rules);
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
