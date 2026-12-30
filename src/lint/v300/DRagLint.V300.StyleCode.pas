unit DRagLint.V300.StyleCode;

{ drag-lint 2.10, lane STYLE300: colours in code that a dark style, a skin or a high-contrast theme takes apart. Per file, from the syntax tree.

  colour-fixed-in-code: `Edit1.Color:= clWhite` outside paint routines where a system colour fits, and a control that gets a real background
    colour while its text colour stays with Windows.
  paint-colour-half-pair: an owner-draw or custom-draw handler that sets the brush to a fixed colour and leaves the text colour to the control,
    or the reverse. A style or skin gives the canvas light text before the handler runs.
  paint-colour-not-styled: a program with a VCL style paints with clWindow, clBtnFace ...: ColorToRGB asks Windows, not the style.

  SILENT: a text colour that reads on a light and on a dark window (clRed); both colours set for the same control in the same block with enough
  contrast; a control or variable whose name says error, warning, status ... (option meaning_names); printing and pictures.
  component-hardcoded-color reports numbers in paint routines; where both rules run, a number is left to it. }

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.V151.Api;

const
  /// <summary>Rule id: a fixed colour given to a control in code.</summary>
  RULE_COLOUR_CODE = 'colour-fixed-in-code';
  /// <summary>Rule id: a drawing handler that sets one of the two colours.</summary>
  RULE_PAINT_HALF = 'paint-colour-half-pair';
  /// <summary>Rule id: own painting with a system colour in a program with a VCL style.</summary>
  RULE_PAINT_SYSTEM = 'paint-colour-not-styled';

type
  /// <summary>One statement that gives a control a colour.</summary>
  TColourStatement = record
    /// <summary>The object in lower case: edit1, self.edit1, tedit(sender); '' in a method that sets its own colour.</summary>
    Owner: string;
    /// <summary>True for Font.Color, False for Color.</summary>
    IsText: Boolean;
    /// <summary>The colour when it is a constant; '' for everything that is calculated.</summary>
    Colour: string;
    /// <summary>The value as written; '' when it is more than one name or number.</summary>
    Token: string;
    /// <summary>Which occurrence of Token in the text of the unit it is, from 1.</summary>
    Ordinal: Integer;
    /// <summary>Line of the value, 1-based.</summary>
    Line: Integer;
    /// <summary>The class of the method in lower case; '' for a routine without one.</summary>
    OfClass: string;
    /// <summary>The name of the routine in lower case.</summary>
    Routine: string;
    /// <summary>In a routine that paints or gets a canvas.</summary>
    Paints: Boolean;
  end;

  /// <summary>Entry points that TV151Dispatch calls.</summary>
  TV300StyleCodeRules = class
  public
    /// <summary>Declares the three rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Checks one unit.</summary>
    /// <param name="ACtx">The file being linted; without an index paint-colour-not-styled is silent.</param>
    /// <returns>The findings.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>The statements of a unit that set Color or Font.Color of an object.</summary>
    /// <param name="ACtx">The unit; no rule has to be switched on.</param>
    /// <returns>In reading order, those of a brush left out; nil for a unit that cannot be parsed.</returns>
    class function StatementsOf(const ACtx: TV151FileCtx): TArray<TColourStatement>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  Vcl.Graphics,
  TreeSitter,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.V210.Ast, // dl:unit DRagLint.V210.Ast accepted -- the names of syntax nodes and fields travel with the tree functions this unit calls
  DRagLint.V300.ColourPairs,
  DRagLint.V300.VisualColours,
  DRagLint.Visual.Colours;

const
  CATEGORY_VISUAL = 'visual';
  RULE_PAINT_NUMBER = 'component-hardcoded-color';
  FONT_END = 'font.color';
  BRUSH_END = 'brush.color';
  COLOUR_END = 'color';
  { the canvas or the object belongs to paper, a picture, a document or a chart: no style changes its background }
  NOT_A_SCREEN = '\b\w*(print|report|preview|pdf|bmp|bitmap|image|img|metafile|excel|sheet|range|cells|interior|word|series|chart|page|html|qr|frx|shape|' +
    'pen|brush|canvas|border|line|selattributes|defattributes)\w*\b';
  CLEAR_BRUSH = '\bbsClear\b';
  FILLS = '\bFillRect\b';
  { a handler that draws an item, a cell or a node on a canvas the control prepared }
  DRAW_HEADER = '\b(TOwnerDrawState|TGridDrawState|TCustomDrawState|TCustomDrawStage|Tcx\w*ViewInfo|Tdx\w*ViewInfo|TcxCustomTreeListCellViewInfo)\b';
  { the control writes the text itself after or before the handler }
  DRAWN_BY_CONTROL = '\b(TCustomDrawState|TCustomDrawStage|T[cd]x\w*ViewInfo)\b';
  WRITES_TEXT = '\b(TextOut|TextRect|DrawText\w*|DrawTexT|DefaultDraw\w*|DrawColumnCell|TextOutW?|ExtTextOut\w?)\b';
  SETS_TEXT_COLOUR = '\b(Font\s*:=|Font\.Assign|SetTextColor|TextColor\s*:=|Font\.Color\s*:=)|\bParams\.TextColor\b';
  SETS_BACKGROUND = '\b(Brush\s*:=|Brush\.Assign|Brush\.Color\s*:=|SetBkColor|FillRect|Params\.Color\s*:=)';
  { a routine for paper or a picture }
  NOT_ON_SCREEN = '(print|report|preview|pdf|bitmap|metafile|excel|TQR|Tfrx|Tppx?)';
  PAINTING = '(paint|draw|TCanvas|TcxCanvas)';
  ASKS_THE_STYLE = '\b(StyleServices|GetSystemColor|GetStyleColor|IsCustomStyleActive|TStyleManager|Painter|LookAndFeelPainter|Skin\w*)\b';

type
  { `Edit1.Font.Color:= clNavy` }
  TColourWrite = record
    Node, Block: TTSNode;
    { edit1 }
    Owner: string;
    IsText: Boolean;
    IsBrush: Boolean;
    IsNumber: Boolean;
    { clNavy, or a number as $00BBGGRR }
    Colour: string;
  end;

  TProgramsCache = record
    Generation: Integer;
    Store: Pointer;
    Programs: TStylePrograms;
  end;

  TCodeCheck = class
  strict private
    FUnit: TV210Unit;
    FOut: TList<TLintFinding>;
    FMeanings: TArray<string>;
    function ColourText(const pNode: TTSNode; out pIsNumber: Boolean): string;
    function HasMeaning(const pName: string): Boolean;
    procedure CheckControls(const pWrites: TArray<TColourWrite>);
    procedure CheckHandler(const pRoutine: TTSNode; const pHeader, pBody: string; const pWrites: TArray<TColourWrite>);
    procedure CheckStyled(const pBody: string; const pWrites: TArray<TColourWrite>);
  public
    constructor Create(const pUnit: TV210Unit; const pOut: TList<TLintFinding>);
    procedure Run;
    function WritesIn(const pRoutine: TTSNode): TArray<TColourWrite>;
  end;

var
  GPrograms: TProgramsCache;

{ The programs of the index, read once per run. }
function IsStyled(const pCtx: TV151FileCtx): Boolean;
begin
  if pCtx.Store = nil then
    Exit(False);
  if (GPrograms.Programs = nil) or (GPrograms.Generation <> V151RunGeneration) or (GPrograms.Store <> Pointer(pCtx.Store)) then
  begin
    FreeAndNil(GPrograms.Programs);
    var Paths: TArray<string>:= nil;
    for var Id in pCtx.Store.GetAllFileIds do
      if pCtx.Store.GetFilePath(Id).EndsWith('.dpr', True) then
        Paths:= Paths + [pCtx.Store.GetFilePath(Id)];
    GPrograms.Programs:= TStylePrograms.Create('', Paths, pCtx.Store);
    GPrograms.Generation:= V151RunGeneration;
    GPrograms.Store:= Pointer(pCtx.Store);
  end;
  Result:= GPrograms.Programs.SourceOf(pCtx.Path) = csVclStyle;
end;

{ The statement list a statement stands in: one branch of an if, or the body. }
function BlockOf(const pNode: TTSNode): TTSNode;
const
  BLOCKS: array[0..3] of string = ('block', 'statements', 'repeat', V210_ROUTINE);
begin
  Result:= pNode;
  repeat
    var Inner:= Result;
    Result:= Result.Parent;
    if not Result.IsNull and StartsStr('if', Result.NodeType) then
      Exit(Inner);
  until Result.IsNull or MatchStr(Result.NodeType, BLOCKS);
end;

{ The object of the with statement around a node. }
function WithOwner(const pUnit: TV210Unit; const pNode: TTSNode): string;
begin
  Result:= '';
  var Up:= pNode.Parent;
  while not Up.IsNull and (Up.NodeType <> V210_ROUTINE) do
  begin
    if Up.NodeType = 'with' then
      Exit(pUnit.Low(V210Children(Up)[0]));
    Up:= Up.Parent;
  end;
end;

constructor TCodeCheck.Create(const pUnit: TV210Unit; const pOut: TList<TLintFinding>);
begin
  inherited Create;
  FUnit:= pUnit;
  FOut:= pOut;
  FMeanings:= MeaningNames(pUnit.Ctx.Cfg, RULE_COLOUR_CODE);
end;

function TCodeCheck.HasMeaning(const pName: string): Boolean;
begin
  Result:= False;
  for var Word in FMeanings do
    if ContainsText(pName, Word) then
      Exit(True);
end;

{ clRed, $00FF80FF, RGB(1, 2, 3), TColor($..); '' for everything that is not known here. }
function TCodeCheck.ColourText(const pNode: TTSNode; out pIsNumber: Boolean): string;
const
  RGB_PARTS = 3;
begin
  Result:= '';
  pIsNumber:= False;
  var Node:= V210Unwrap(pNode);
  if Node.IsNull then
    Exit;
  if Node.NodeType = V210_IDENT then
    Exit(if FUnit.Low(Node).StartsWith('cl') then FUnit.Text(Node) else '');
  pIsNumber:= True;
  if Node.NodeType = 'literalNumber' then
    Exit(FUnit.Text(Node));
  if Node.NodeType <> V210_CALL then
    Exit;
  var Name:= FUnit.Low(Node.ChildByField(V210_F_ENTITY));
  var Args:= V210Args(Node);
  if (Name = 'tcolor') and (Length(Args) = 1) then
    Exit(ColourText(Args[0], pIsNumber));
  var Red, Green, Blue: Integer;
  if (Name = 'rgb') and (Length(Args) = RGB_PARTS) and TryStrToInt(FUnit.Text(Args[0]), Red) and TryStrToInt(FUnit.Text(Args[1]), Green) and TryStrToInt(FUnit.Text(Args[2]), Blue) then
    Result:= Format('$00%.2x%.2x%.2x', [Blue, Green, Red]);
end;

function TCodeCheck.WritesIn(const pRoutine: TTSNode): TArray<TColourWrite>;
begin
  Result:= nil;
  var Nodes:= TList<TTSNode>.Create;
  try
    V210Collect(pRoutine.ChildByField(V210_F_BODY), V210_ASSIGN, Nodes);
    for var Node in Nodes do
    begin
      var Left:= FUnit.Low(Node.ChildByField(V210_F_LHS)).Replace(' ', '');
      if not Left.EndsWith(COLOUR_END) or not V210Same(V210Routine(Node), pRoutine) then
        Continue;
      var Write:= Default(TColourWrite);
      Write.Node:= Node;
      Write.Block:= BlockOf(Node);
      Write.IsText:= Left.EndsWith(FONT_END);
      Write.IsBrush:= Left.EndsWith(BRUSH_END);
      var Tail:= if Write.IsText then FONT_END else if Write.IsBrush then BRUSH_END else COLOUR_END;
      Write.Owner:= Left.Substring(0, Left.Length - Tail.Length);
      { BorderColor, FooColor: another property }
      if (Write.Owner <> '') and not Write.Owner.EndsWith('.') then
        Continue;
      Write.Owner:= Write.Owner.TrimRight(['.']);
      var Around:= WithOwner(FUnit, Node);
      if Around <> '' then
        Write.Owner:= (Around + '.' + Write.Owner).TrimRight(['.']);
      { with Label1.Font do Color:= ... }
      if not Write.IsText and not Write.IsBrush and Write.Owner.EndsWith('font') then
      begin
        Write.IsText:= True;
        Write.Owner:= Write.Owner.Substring(0, Write.Owner.Length - Length('font')).TrimRight(['.']);
      end;
      Write.Colour:= ColourText(Node.ChildByField(V210_F_RHS), Write.IsNumber);
      Result:= Result + [Write];
    end;
  finally
    Nodes.Free;
  end;
end;

{ Edit1.Color, Edit1.Font.Color: outside paint routines. }
procedure TCodeCheck.CheckControls(const pWrites: TArray<TColourWrite>);

  { The colour the other half gets in the same block; '' = none. }
  function OtherHalf(const pWrite: TColourWrite; out pSet: Boolean): string;
  begin
    Result:= '';
    pSet:= False;
    for var Other in pWrites do
      if (Other.IsText <> pWrite.IsText) and not Other.IsBrush and (Other.Owner = pWrite.Owner) and V210Same(Other.Block, pWrite.Block) then
      begin
        pSet:= True;
        Exit(Other.Colour);
      end;
  end;

begin
  var First:= Default(TLintFinding);
  var Count:= 0;
  var NotAScreen:= TRegEx.Create(NOT_A_SCREEN, [roIgnoreCase]);
  for var Write in pWrites do
  begin
    var Value: TColor;
    if Write.IsBrush or not FixedColour(Write.Colour, Value) or NotAScreen.IsMatch(Write.Owner) or HasMeaning(Write.Owner) then
      Continue;
    if Write.IsText and ReadsOnBoth(Value) then
      Continue;
    var IsSet: Boolean;
    var Other:= OtherHalf(Write, IsSet);
    var OtherValue: TColor;
    { both are set: a complete pair, unless the other half follows Windows or both are only black and white }
    if IsSet and not SystemColour(Other) and not (FixedColour(Other, OtherValue) and IsGrey(Value) and IsGrey(OtherValue)) then
      Continue;
    var Better:= SystemColourFor(Value, Write.IsText, False);
    if (Better = '') and (Write.IsText or CarriesBoth(Value) or IsGrey(Value)) then
      Continue;
    Inc(Count);
    if Count > 1 then
      Continue;
    First:= FUnit.Finding(RULE_COLOUR_CODE, V210_HINT, if Better <> '' then
      Format('%s is fixed and stays as it is in a dark style or a high-contrast theme. %s looks the same today and follows Windows.', [Write.Colour, Better]) else
      Format('The background becomes %s, but the text colour stays with Windows or the style and can become just as light or dark. Set Font.Color here too.', [Write.Colour]),
      Write.Node);
  end;
  if Count > 1 then
    First.Message:= First.Message + Format(' %d more in this routine.', [Count - 1]);
  if Count > 0 then
    FOut.Add(First);
end;

{ OnDrawCell, OnCustomDrawItem ... }
procedure TCodeCheck.CheckHandler(const pRoutine: TTSNode; const pHeader, pBody: string; const pWrites: TArray<TColourWrite>);

  { A brush for a bar or a line is no background of a text; a text over a clear brush stands on what was drawn before. }
  function MeetsText(const pWrite: TColourWrite): Boolean;
  begin
    if pWrite.IsText then
      Exit(not TRegEx.IsMatch(pBody, CLEAR_BRUSH, [roIgnoreCase]));
    var Whole:= FUnit.Text(pRoutine);
    var Rest:= Whole.Substring(Whole.IndexOf(FUnit.Text(pWrite.Node)));
    Result:= TRegEx.IsMatch(Rest, WRITES_TEXT, [roIgnoreCase]) or
      (TRegEx.IsMatch(pHeader, DRAWN_BY_CONTROL, [roIgnoreCase]) and not TRegEx.IsMatch(Rest, FILLS, [roIgnoreCase]));
  end;

begin
  if not TRegEx.IsMatch(pHeader, DRAW_HEADER, [roIgnoreCase]) or
    not (TRegEx.IsMatch(pHeader, DRAWN_BY_CONTROL, [roIgnoreCase]) or TRegEx.IsMatch(pBody, WRITES_TEXT, [roIgnoreCase])) then
    Exit;
  var SetsText:= TRegEx.IsMatch(pBody, SETS_TEXT_COLOUR, [roIgnoreCase]);
  var SetsBack:= TRegEx.IsMatch(pBody, SETS_BACKGROUND, [roIgnoreCase]);
  if SetsText and SetsBack then
    Exit;
  var LeaveNumbers:= FUnit.Ctx.Wants(RULE_PAINT_NUMBER) and TRegEx.IsMatch(pHeader, 'paint|draw', [roIgnoreCase]);
  var First: TColourWrite;
  var Count:= 0;
  for var Write in pWrites do
  begin
    var Value: TColor;
    if not (Write.IsBrush or Write.IsText) or not FixedColour(Write.Colour, Value) or (Write.IsNumber and LeaveNumbers) then
      Continue;
    if (if Write.IsText then ReadsOnBoth(Value) else CarriesBoth(Value)) or not MeetsText(Write) then
      Continue;
    Inc(Count);
    if Count = 1 then
      First:= Write;
  end;
  if Count = 0 then
    Exit;
  var More:= if Count > 1 then Format(' (%d more in this routine)', [Count - 1]) else '';
  FOut.Add(FUnit.Finding(RULE_PAINT_HALF, V210_HINT, Format(if First.IsText then
    'The text is drawn in %s, but the background stays the one of the control%s: on a dark style or skin it cannot be read. Set Brush.Color too, or use a colour that reads on both.' else
    'The background is %s, but the text colour stays the one of the control%s: a dark style or skin gives light text, which cannot be read on it. Set Font.Color too.',
    [First.Colour, More]), First.Node));
end;

procedure TCodeCheck.CheckStyled(const pBody: string; const pWrites: TArray<TColourWrite>);
begin
  if TRegEx.IsMatch(pBody, ASKS_THE_STYLE, [roIgnoreCase]) then
    Exit;
  var OnCanvas:= TRegEx.Create('\bcanvas\b|canvas$');
  var OnPaper:= TRegEx.Create('(print|report|preview|pdf|bmp|bitmap)', [roIgnoreCase]);
  for var Write in pWrites do
    if (Write.IsBrush or (Write.IsText and OnCanvas.IsMatch(Write.Owner))) and SystemColour(Write.Colour) and
      not OnPaper.IsMatch(Write.Owner) then
    begin
      FOut.Add(FUnit.Finding(RULE_PAINT_SYSTEM, V210_HINT, Format('The program has a VCL style, but %s asks Windows for its colour: beside the styled controls it is the wrong one. ' +
        'Use StyleServices.GetSystemColor(%0:s).', [Write.Colour]), Write.Node));
      Exit;
    end;
end;

procedure TCodeCheck.Run;
begin
  var NotOnScreen:= TRegEx.Create(NOT_ON_SCREEN, [roIgnoreCase]);
  if NotOnScreen.IsMatch(TPath.GetFileNameWithoutExtension(FUnit.Ctx.Path)) then
    Exit;
  var Dots:= TRegEx.Create('\s*\.\s*');
  var Paints:= TRegEx.Create(PAINTING, [roIgnoreCase]);
  var DevExpress:= TRegEx.Create('\bT[cd]x\w+', [roIgnoreCase]);
  var Styled:= (FUnit.Ctx.Wants(RULE_PAINT_SYSTEM) or FUnit.Ctx.Wants(RULE_COLOUR_CODE)) and IsStyled(FUnit.Ctx);
  var Routines:= TList<TTSNode>.Create;
  try
    V210Collect(FUnit.Root, V210_ROUTINE, Routines);
    for var Routine in Routines do
    begin
      var Writes:= WritesIn(Routine);
      if Writes = nil then
        Continue;
      var Body:= FUnit.Text(Routine.ChildByField(V210_F_BODY));
      var Whole:= FUnit.Text(Routine);
      var Header:= Whole.Substring(0, Whole.Length - Body.Length);
      { ACanvas.Font  .Color, as some formatters align it }
      Body:= Dots.Replace(Body, '.');
      if NotOnScreen.IsMatch(Header) then
        Continue;
      if Paints.IsMatch(Header) then
      begin
        if FUnit.Ctx.Wants(RULE_PAINT_HALF) then
          CheckHandler(Routine, Header, Body, Writes);
      end
      { a style ignores Color and Font.Color while StyleElements is complete }
      else if FUnit.Ctx.Wants(RULE_COLOUR_CODE) and not Styled then
        CheckControls(Writes);
      { DevExpress takes its colours from the skin, not from the VCL style }
      if Styled and FUnit.Ctx.Wants(RULE_PAINT_SYSTEM) and not DevExpress.IsMatch(Header) then
        CheckStyled(Body, Writes);
    end;
  finally
    Routines.Free;
  end;
end;

procedure Scan(const pUnit: TV210Unit; const pOut: TList<TLintFinding>);
begin
  var Check:= TCodeCheck.Create(pUnit, pOut);
  try
    Check.Run;
  finally
    Check.Free;
  end;
end;

class procedure TV300StyleCodeRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_COLOUR_CODE, CATEGORY_VISUAL, V210_HINT, 'Code gives a control black, white or grey where a system colour fits, or a real background colour without a text ' +
    'colour: a dark style or a high-contrast theme makes the text unreadable', False, MeaningParams));
  ADecls.Add(V151Rule(RULE_PAINT_HALF, CATEGORY_VISUAL, V210_HINT, 'An owner-draw or custom-draw handler sets a fixed background and leaves the text colour to the control, or the ' +
    'reverse: with a dark style or skin the text cannot be read', False));
  ADecls.Add(V151Rule(RULE_PAINT_SYSTEM, CATEGORY_VISUAL, V210_HINT, 'A program with a VCL style paints with a system colour (clWindow, clBtnFace) without StyleServices.GetSystemColor: ' +
    'Windows gives its own colour, not the one of the style', False));
end;

class function TV300StyleCodeRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  for var Rule in [RULE_COLOUR_CODE, RULE_PAINT_HALF, RULE_PAINT_SYSTEM] do
    if ACtx.Wants(Rule) then
      Exit(V210Run(ACtx, Rule, [COLOUR_END], Scan));
end;

{ How often a word starts in the text up to and with a place. }
function OrdinalAt(const pSource: TBytes; const pWord: string; pPlace: Integer): Integer;
begin
  Result:= 0;
  var Before:= TSourcePage.ByteText(pSource, 0, pPlace + Length(pWord));
  var At:= Before.IndexOf(pWord);
  while At >= 0 do
  begin
    Inc(Result);
    At:= Before.IndexOf(pWord, At + 1);
  end;
end;

class function TV300StyleCodeRules.StatementsOf(const ACtx: TV151FileCtx): TArray<TColourStatement>;
begin
  Result:= nil;
  var Parsed:= TAstParseCache.Get(ACtx.Path);
  if (Parsed.Tree = nil) or (Parsed.Src = nil) then
    Exit;
  var Source:= TV210Unit.Create(ACtx, Parsed.Src, Parsed.Tree.RootNode);
  var Check:= TCodeCheck.Create(Source, nil);
  var Routines:= TList<TTSNode>.Create;
  try
    var Paints:= TRegEx.Create(PAINTING, [roIgnoreCase]);
    var Method:= TRegEx.Create('^\s*(?:class\s+)?(?:procedure|function|constructor|destructor)\s+(?:(?:\w+\.)*?(\w+)\.)?(\w+)\s*[(:;]', [roIgnoreCase]);
    V210Collect(Source.Root, V210_ROUTINE, Routines);
    for var Routine in Routines do
    begin
      var Whole:= Source.Text(Routine);
      var Header:= Whole.Substring(0, Whole.Length - Source.Text(Routine.ChildByField(V210_F_BODY)).Length);
      var OfClass:= Method.Match(Header);
      for var Write in Check.WritesIn(Routine) do
      begin
        if Write.IsBrush then
          Continue;
        var One:= Default(TColourStatement);
        One.Owner:= Write.Owner;
        One.IsText:= Write.IsText;
        One.Colour:= Write.Colour;
        One.Paints:= Paints.IsMatch(Header);
        if OfClass.Success then
        begin
          One.OfClass:= OfClass.Groups[1].Value.ToLower;
          One.Routine:= OfClass.Groups[OfClass.Groups.Count - 1].Value.ToLower;
        end;
        var Value:= Write.Node.ChildByField(V210_F_RHS);
        One.Line:= Value.StartPoint.row + 1;
        if (Value.NodeType = V210_IDENT) or (Value.NodeType = 'literalNumber') then
        begin
          One.Token:= Source.Text(Value);
          One.Ordinal:= OrdinalAt(Parsed.Src, One.Token, Value.StartByte);
        end;
        Result:= Result + [One];
      end;
    end;
  finally
    Routines.Free;
    Check.Free;
    Source.Free;
  end;
end;

initialization

finalization
  GPrograms.Programs.Free;

end.