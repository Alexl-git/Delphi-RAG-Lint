unit DRagLint.V312.ShownByCode;

{ drag-lint 2.12 -- Form Check, lane FORMS312: what the user sees of a control when code has a say in it. The form file gives a caption and says that a
  control is visible; the code gives another text later, or shows two controls in turn. Read from the source here, so that a place is either a fault,
  or none, and only what the source does not tell stays "possible".

  Texts: `Label1.Caption:= Format('%d of %d', [A, B])` shows at least "0 of 0". What is too long then is always too long. A text that fits with
  numbers of five digits is taken as one that fits.
  Two controls: `A.Visible:= Mode = 1; B.Visible:= Mode <> 1` are never seen together; with the same condition they are. }

interface

uses
  DRagLint.V270.Support,
  DRagLint.V311.MessageText;

type
  /// <summary>A place where code writes a property of a control or calls a method of it.</summary>
  TShownWrite = record
    /// <summary>The unit.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>First line of the routine around it.</summary>
    RoutineLine: Integer;
    /// <summary>The property or method, lower case.</summary>
    Name: string;
    /// <summary>True = the name before the control is not known, so it can be a control of another form.</summary>
    IsUncertain: Boolean;
  end;

  /// <summary>A text the program gives a control.</summary>
  TShownText = record
    /// <summary>The shortest text the expression can give: every number has one digit, every part that is not known is empty.</summary>
    Least: string;
    /// <summary>The text with numbers of five digits.</summary>
    Usual: string;
    /// <summary>Is every part of the text known, but for the digits?</summary>
    IsKnown: Boolean;
    /// <summary>The unit.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
  end;

  /// <summary>Are two controls visible at the same time?</summary>
  /// <remarks>stNotKnown: the source does not say so plainly.</remarks>
  TSeenTogether = (stNotKnown, stNever, stTogether);

  /// <summary>Reads the source for the visual rules.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TShownByCode = class
  strict private
    FIndex: TIndexReader; { not owned }
    FTexts: TMessageText;
    function ValueOf(const pName: string; const pWrite: TShownWrite; out pValue: string): Boolean;
    function PartOf(const pWrite: TShownWrite; const pPart: string; var pText: TShownText): Boolean;
  public
    /// <summary>Reads through an index.</summary>
    /// <param name="pIndex">The index of the project; stays owned by the caller.</param>
    constructor Create(const pIndex: TIndexReader);
    /// <summary>Frees the reader of constants.</summary>
    destructor Destroy; override;
    /// <summary>The text of a write to Caption.</summary>
    /// <param name="pName">The control.</param>
    /// <param name="pWrite">The place.</param>
    /// <param name="pText">The text.</param>
    /// <returns>False when the assignment cannot be read, or is no assignment to Caption.</returns>
    function TextOf(const pName: string; const pWrite: TShownWrite; out pText: TShownText): Boolean;
    /// <summary>Compares what decides about two controls of one parent that are both visible in the form file.</summary>
    /// <param name="pA">The first control.</param>
    /// <param name="pB">The second one.</param>
    /// <param name="pWritesA">Every place that shows or hides the first one.</param>
    /// <param name="pWritesB">Every place that shows or hides the second one.</param>
    /// <returns>stTogether also when code shows one of them now and then and never hides the other.</returns>
    function Compare(const pA, pB: string; const pWritesA, pWritesB: TArray<TShownWrite>): TSeenTogether;
    /// <summary>Can code reach a control by its number or by a name put together at run time?</summary>
    /// <param name="pPath">The unit.</param>
    /// <param name="pName">The control.</param>
    /// <param name="pClass">Its class.</param>
    /// <returns>True for FindComponent, Components[ and Controls[, unless the name in the code begins otherwise or the code asks for a class that is another one.</returns>
    function Reaches(const pPath, pName, pClass: string): Boolean;
    /// <summary>Is the control handed on or named in another way than by one of its properties?</summary>
    /// <param name="pPath">The unit.</param>
    /// <param name="pName">The control.</param>
    /// <returns>False when the unit only declares it and names its properties.</returns>
    function IsUsed(const pPath, pName: string): Boolean;
    /// <summary>Does code give a memo another text?</summary>
    /// <param name="pPath">The unit.</param>
    /// <param name="pName">The memo.</param>
    /// <returns>True for its Lines, Text, Clear and every other member that can do so.</returns>
    function ChangesLines(const pPath, pName: string): Boolean;
    /// <summary>Does the statement of a `with` change how the control looks?</summary>
    /// <param name="pPath">The unit.</param>
    /// <param name="pLine">1-based line of the name behind `with`.</param>
    /// <returns>True when a name of such a property stands in it without a name before it, and when the end of the statement is not found.</returns>
    function WithChangesLook(const pPath: string; pLine: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.Core.NameRegEx;

const
  VALUE_LINES = 25;
  WITH_LINES = 200;
  ONE_DIGIT = '0';
  FIVE_DIGITS = '88888';
  FLOAT_ARGUMENTS = 4; { value, format, precision, digits }
  IS_TRUE = 'true';
  IS_FALSE = 'false';
  { what a with statement can change of the look; a name behind a dot belongs to something else }
  LOOK_NAMES = '(?<![.\w])(caption|text|left|top|width|height|align|anchors|visible|show|hide|font|parentfont|parent|autosize|wordwrap|boundsrect|setbounds|action|' +
    'bringtofront|sendtoback|controls|components|self)\b';

constructor TShownByCode.Create(const pIndex: TIndexReader);
begin
  inherited Create;
  FIndex:= pIndex;
  FTexts:= TMessageText.Create(pIndex);
end;

destructor TShownByCode.Destroy;
begin
  FTexts.Free;
  inherited;
end;

{ ---------- the source ---------- }

{ The right side of `Name.Property:= ...;` as it stands in the source, comments blanked. }
function TShownByCode.ValueOf(const pName: string; const pWrite: TShownWrite; out pValue: string): Boolean;
begin
  pValue:= '';
  var Source:= FIndex.TextOf(pWrite.FilePath);
  if not Source.Readable then
    Exit(False);
  var Code:= Source.CodeOf(pWrite.Line, pWrite.Line + VALUE_LINES);
  var Start:= TRegEx.Match(Code, '\b' + pName + '\s*\.\s*' + pWrite.Name + '\s*:=', [roIgnoreCase]);
  { a second one in the same line is another write: which one is meant is not known }
  var FirstLine:= Code.Split([#10])[0];
  if not Start.Success or (Start.Index > FirstLine.Length) then
    Exit(False);
  var From:= Start.Index + Start.Length;
  var Finish:= TRegEx.Match(Code.Substring(From - 1), ';|\belse\b|\bend\b', [roIgnoreCase]);
  if not Finish.Success then
    Exit(False);
  var Raw:= Source.RawOf(pWrite.Line, pWrite.Line + VALUE_LINES);
  pValue:= Raw.Substring(From - 1, Finish.Index - 1);
  { the blanked text has the same length: what is blank there and not inside quotes is a comment }
  pValue:= TRegEx.Replace(pValue, '(''(?:[^''\r\n]|'''')*'')|\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', '$1', [roSingleLine]).Trim;
  Result:= pValue <> '';
end;

{ Can an object of pClass be one of pAsked, the class that the code asks for or casts to? No ancestors are looked up: a class that is no base class of the
  VCL and another one than that of the object is taken as another one. }
function MayBeA(const pClass, pAsked: string): Boolean;
const
  BASES: array[0..5] of string = ('TObject', 'TPersistent', 'TComponent', 'TControl', 'TWinControl', 'TGraphicControl');
begin
  var IsBase: Boolean:= MatchText(pAsked, BASES) or StartsText('TCustom', pAsked);
  Result:= IsBase or SameText(pClass, pAsked) or ContainsText(pAsked, pClass.Substring(1)) or ContainsText(pClass, pAsked.Substring(1));
end;

function TShownByCode.Reaches(const pPath, pName, pClass: string): Boolean;
const
  LISTS: array[0..1] of string = ('Components', 'Controls');
  BY_NAME = 'FindComponent';
begin
  var Source:= FIndex.TextOf(pPath);
  Result:= not Source.Readable;
  if Result then
    Exit;
  var NameAsked:= TRegEx.Create('^\s*\(\s*(?:''(\w+)''\s*([+)])?)?');
  for var Place in Source.Places(BY_NAME) do
  begin
    var Asked:= NameAsked.Match(Source.RawOf(Place.Line, Place.Line).Substring(Place.Col - 1 + BY_NAME.Length));
    if Place.InText or not Asked.Success then
      Continue;
    { FindComponent('Edit' + ..) finds no Label1 }
    if (Asked.Groups.Count < 2) or (Asked.Groups[1].Value = '') or (if Asked.Groups[2].Value = ')' then SameText(pName, Asked.Groups[1].Value) else StartsText(Asked.Groups[1].Value, pName)) then
      Exit(True);
  end;
  var ByNumber:= TRegEx.Create('^\s*\[');
  var ClassBehind:= TRegEx.Create('^\s*\[[^\]]*\]\s*(?:is|as)\s+(\w+)', [roIgnoreCase]);
  var ClassBefore:= TRegEx.Create('\b(T\w+)\s*\(\s*(?:\w+\s*\.\s*)?$', [roIgnoreCase]);
  for var Name in LISTS do
    for var Place in Source.Places(Name) do
    begin
      if Place.InText then
        Continue;
      var Code:= Source.CodeOf(Place.Line, Place.Line);
      if not ByNumber.IsMatch(Code.Substring(Place.Col - 1 + Name.Length)) then
        Continue;
      var Asked:= ClassBehind.Match(Code.Substring(Place.Col - 1 + Name.Length));
      if not Asked.Success then
        Asked:= ClassBefore.Match(Code.Substring(0, Place.Col - 1));
      if not Asked.Success or MayBeA(pClass, Asked.Groups[1].Value) then
        Exit(True);
    end;
end;

function TShownByCode.IsUsed(const pPath, pName: string): Boolean;
begin
  var Source:= FIndex.TextOf(pPath);
  Result:= not Source.Readable;
  if Result then
    Exit;
  { Label1: TLabel;  Label1, Label2: TLabel;  Label1.Color }
  var Harmless:= TRegEx.Create('^\w+(\s*,\s*\w+)*\s*:\s*[\w.]+\s*;|^\w+\s*\.');
  for var Place in Source.Places(pName) do
  begin
    if Place.InText then
      Continue;
    var Code:= Source.CodeOf(Place.Line, Place.Line + VALUE_LINES).Substring(Place.Col - 1);
    if not Harmless.IsMatch(Code) then
      Exit(True);
  end;
end;

function TShownByCode.ChangesLines(const pPath, pName: string): Boolean;
begin
  Result:= False;
  var Source:= FIndex.TextOf(pPath);
  var Change:= TRegEx.Create('^\w+\s*\.\s*(Lines|Text|Clear|SetTextBuf|Perform|Handle|SelText|PasteFromClipboard|ScrollBars|ReadOnly)\b', [roIgnoreCase]);
  for var Place in Source.Places(pName) do
    Result:= Result or not Place.InText and Change.IsMatch(Source.CodeOf(Place.Line, Place.Line + 1).Substring(Place.Col - 1));
end;

{ The statement behind `do`; '' = its end was not found. }
function StatementOf(const pCode: string): string;
begin
  Result:= '';
  var Text:= pCode.TrimLeft;
  if not TRegEx.IsMatch(Text, '^begin\b', [roIgnoreCase]) then
  begin
    if TRegEx.IsMatch(Text, '^(case|try|repeat|if|for|while|with)\b', [roIgnoreCase]) then
      Exit;
    var Semicolon:= Pos(';', Text);
    Exit(Copy(Text, 1, Semicolon));
  end;
  var Depth:= 0;
  for var Word in TRegEx.Matches(Text, '\b(begin|case|try|asm|end)\b', [roIgnoreCase]) do
  begin
    Inc(Depth, if SameText(Word.Value, 'end') then -1 else 1);
    if Depth = 0 then
      Exit(Copy(Text, 1, Word.Index + Word.Length));
  end;
end;

function TShownByCode.WithChangesLook(const pPath: string; pLine: Integer): Boolean;
begin
  var Code:= FIndex.TextOf(pPath).CodeOf(pLine, pLine + WITH_LINES);
  var Start:= TRegEx.Match(Code, '\bdo\b', [roIgnoreCase]);
  if not Start.Success then
    Exit(True);
  var Statement:= StatementOf(Code.Substring(Start.Index + Start.Length - 1));
  Result:= (Statement = '') or TRegEx.IsMatch(Statement, LOOK_NAMES, [roIgnoreCase]);
end;

{ ---------- texts ---------- }

function NumberWith(pDecimals: Integer; pLong: Boolean): string;
begin
  Result:= if pLong then FIVE_DIGITS else ONE_DIGIT;
  if pDecimals > 0 then
    Result:= Result + '.' + StringOfChar(if pLong then '8' else '0', pDecimals);
end;

procedure AddText(var pText: TShownText; const pLeast, pUsual: string);
begin
  pText.Least:= pText.Least + pLeast;
  pText.Usual:= pText.Usual + pUsual;
end;

{ The pattern of Format with something in the place of every specifier. False = one stands for a text. }
function AddFormat(const pPattern: string; var pText: TShownText): Boolean;
const
  SPECIFIER = '%(?:%|(?:\d+:)?-?(\d*)(?:\.(\d+))?([a-zA-Z]))';
  USUAL_DECIMALS = 2;
begin
  Result:= True;
  var At:= 1;
  for var Match in TRegEx.Matches(pPattern, SPECIFIER) do
  begin
    var Before:= Copy(pPattern, At, Match.Index - At);
    AddText(pText, Before, Before);
    At:= Match.Index + Match.Length;
    if Match.Value = '%%' then
    begin
      AddText(pText, '%', '%');
      Continue;
    end;
    var Decimals:= StrToIntDef(Match.Groups[2].Value, USUAL_DECIMALS);
    case Match.Groups[3].Value.ToLower[1] of
      'd', 'u', 'x': AddText(pText, ONE_DIGIT, FIVE_DIGITS);
      'f', 'n', 'm': AddText(pText, NumberWith(Decimals, False), NumberWith(Decimals, True));
      'g', 'e': AddText(pText, ONE_DIGIT, NumberWith(USUAL_DECIMALS, True));
    else
      Result:= False;
    end;
  end;
  var Rest:= Copy(pPattern, At, MaxInt);
  AddText(pText, Rest, Rest);
end;

{ One part of a sum of texts. False = some of its text is not known. }
function TShownByCode.PartOf(const pWrite: TShownWrite; const pPart: string; var pText: TShownText): Boolean; // dl:ok too-many-exit-points@44dd -- REVIEWED 2026-12-28 FORMS312: one exit for each kind of call
begin
  var Words:= FTexts.TextOf(pWrite.FilePath, pWrite.Line, pPart);
  if Words.IsWhole and not TRegEx.IsMatch(pPart, '\bFormat\s*\(', [roIgnoreCase]) then
  begin
    AddText(pText, Words.Words, Words.Words);
    Exit(True);
  end;
  var Call:= TRegEx.Match(pPart, '^(?:\w+\.)?(\w+)\s*(\(.*\))$', [roSingleLine]);
  if not Call.Success then
    Exit(False);
  var Name:= Call.Groups[1].Value;
  var Arguments:= CallArguments(Call.Groups[2].Value);
  if Arguments = nil then
    Exit(False);
  if SameText(Name, 'IntToStr') then
  begin
    AddText(pText, ONE_DIGIT, FIVE_DIGITS);
    Exit(True);
  end;
  if SameText(Name, 'Format') then
  begin
    Words:= FTexts.TextOf(pWrite.FilePath, pWrite.Line, Arguments[0]);
    Exit(Words.IsWhole and AddFormat(Words.Words, pText));
  end;
  var Pattern:= if SameText(Name, 'FormatFloat') then TRegEx.Match(Arguments[0], '^''([#,]*0+)(?:\.([0#]*))?''$') else TRegEx.Match('', 'x');
  if Pattern.Success then
  begin
    var Decimals:= if Pattern.Groups.Count > 2 then Pattern.Groups[2].Value else '';
    AddText(pText, NumberWith(Decimals.CountChar('0'), False), NumberWith(Decimals.Length, True));
    Exit(True);
  end;
  var Digits: Integer;
  Result:= SameText(Name, 'FloatToStrF') and (Length(Arguments) = FLOAT_ARGUMENTS) and MatchText(Arguments[1], ['ffFixed', 'ffNumber', 'TFloatFormat.ffFixed']) and TryStrToInt(Arguments[3], Digits);
  if Result then
    AddText(pText, NumberWith(Digits, False), NumberWith(Digits, True));
end;

function TShownByCode.TextOf(const pName: string; const pWrite: TShownWrite; out pText: TShownText): Boolean;
begin
  pText:= Default(TShownText);
  pText.FilePath:= pWrite.FilePath;
  pText.Line:= pWrite.Line;
  var Value: string;
  Result:= (pWrite.Name = 'caption') and ValueOf(pName, pWrite, Value);
  if not Result then
    Exit;
  pText.IsKnown:= True;
  for var Part in PartsOf(Value) do
    pText.IsKnown:= PartOf(pWrite, Part, pText) and pText.IsKnown;
end;

{ ---------- shown in turn ---------- }

type
  { One condition of a chain of `and`: `Kind = 1`; IsNot for `Kind <> 1` and `not (Kind = 1)`. }
  TCondition = record
    Text: string;
    IsNot: Boolean;
    { of a comparison with `=`: both sides }
    Left, Right: string;
  end;

{ Does the bracket at the start end at the end? }
function IsInBrackets(const pText: string): Boolean;
begin
  Result:= pText.StartsWith('(') and pText.EndsWith(')');
  if not Result then
    Exit;
  var Depth:= 0;
  for var I:= 1 to pText.Length do
  begin
    if pText[I] = '(' then
      Inc(Depth)
    else if pText[I] = ')' then
      Dec(Depth);
    if (Depth = 0) and (I < pText.Length) then
      Exit(False);
  end;
end;

function WithoutBrackets(const pText: string): string;
begin
  Result:= pText.Trim;
  while IsInBrackets(Result) do
    Result:= Result.Substring(1, Result.Length - 2).Trim;
end;

{ Splits at a word outside brackets. }
function SplitAt(const pText, pWord: string): TArray<string>;
begin
  Result:= nil;
  var From:= 1;
  for var Match in TRegEx.Matches(pText, '\b' + pWord + '\b', [roIgnoreCase]) do
  begin
    var Before:= Copy(pText, From, Match.Index - From);
    if Before.CountChar('(') <> Before.CountChar(')') then
      Continue;
    Result:= Result + [Before];
    From:= Match.Index + Match.Length;
  end;
  Result:= Result + [Copy(pText, From, MaxInt)];
end;

function ConditionOf(const pText: string): TCondition;
begin
  Result:= Default(TCondition);
  var Text:= WithoutBrackets(pText);
  var StartsWithNot:= TRegEx.Create('^not\b', [roIgnoreCase]);
  while StartsWithNot.IsMatch(Text) and (Length(SplitAt(Text, 'or')) = 1) do
  begin
    Result.IsNot:= not Result.IsNot;
    Text:= WithoutBrackets(Text.Substring('not'.Length));
  end;
  Text:= TRegEx.Replace(LowerCase(Text), '\s+', '');
  var Compared:= TRegEx.Match(Text, '^([^<>=]+)(=|<>)([^<>=]+)$');
  if Compared.Success then
  begin
    Result.Left:= WithoutBrackets(Compared.Groups[1].Value);
    Result.Right:= WithoutBrackets(Compared.Groups[3].Value);
    if Compared.Groups[2].Value = '<>' then
      Result.IsNot:= not Result.IsNot;
    if MatchStr(Result.Right, [IS_TRUE, IS_FALSE]) then
    begin
      if Result.Right = IS_FALSE then
        Result.IsNot:= not Result.IsNot;
      Text:= Result.Left;
      Result.Left:= '';
    end
    else
      Text:= Result.Left + '=' + Result.Right;
  end;
  if Text = IS_FALSE then
  begin
    Text:= IS_TRUE;
    Result.IsNot:= not Result.IsNot;
  end;
  Result.Text:= Text;
end;

function ConditionsOf(const pText: string): TArray<TCondition>;
begin
  Result:= nil;
  var Text:= WithoutBrackets(pText);
  if Length(SplitAt(Text, 'or')) > 1 then
    Exit(TArray<TCondition>.Create(ConditionOf(Text)));
  for var Part in SplitAt(Text, 'and') do
    Result:= Result + [ConditionOf(Part)];
end;

{ A value that is one thing at a time: a number, a name of an enumeration, a text. }
function IsFixedValue(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, '^(-?\d+|''.*''|[a-z_][\w.]*)$');
end;

{ Can the two never be true at the same time? }
function AreApart(const pA, pB: TCondition): Boolean;
begin
  if pA.Text = pB.Text then
    Exit(pA.IsNot <> pB.IsNot);
  { Kind = kdOne, Kind = kdTwo: two names of variables could be equal, two numbers or two constants with one prefix are not }
  if pA.IsNot or pB.IsNot or (pA.Left = '') or (pA.Left <> pB.Left) then
    Exit(False);
  var IsNumber:= TRegEx.Create('^-?\d+$');
  var AreNumbers: Boolean:= IsNumber.IsMatch(pA.Right) and IsNumber.IsMatch(pB.Right);
  var AreTexts: Boolean:= pA.Right.StartsWith('''') and pB.Right.StartsWith('''');
  Result:= (AreNumbers or AreTexts) and IsFixedValue(pA.Right) and IsFixedValue(pB.Right);
end;

{ Is the one condition of pOf the whole of pText, turned round? }
function IsReverse(const pOf: TArray<TCondition>; const pText: string): Boolean;
begin
  Result:= (Length(pOf) = 1) and pOf[0].IsNot and (ConditionOf('(' + pText + ')').Text = pOf[0].Text);
end;

function CompareConditions(const pA, pB: string): TSeenTogether;
begin
  var A:= ConditionsOf(pA);
  var B:= ConditionsOf(pB);
  for var One in A do
    for var Other in B do
      if AreApart(One, Other) then
        Exit(stNever);
  { the whole of a longer condition turned round: X = (A and B), Y = not (A and B) }
  if TRegEx.Replace(LowerCase(WithoutBrackets(pA)), '\s+', '') = TRegEx.Replace(LowerCase(WithoutBrackets(pB)), '\s+', '') then
    Exit(stTogether);
  if IsReverse(A, pB) or IsReverse(B, pA) then
    Exit(stNever);
  Result:= stNotKnown;
end;

{ True / False: only two that stand in the same block belong together. }
function IsConstant(const pValue: string): Boolean;
begin
  Result:= MatchText(WithoutBrackets(pValue), [IS_TRUE, IS_FALSE]);
end;

function InRoutine(const pWrites: TArray<TShownWrite>; const pLike: TShownWrite): TArray<TShownWrite>;
begin
  Result:= nil;
  for var Write in pWrites do
    if SameText(Write.FilePath, pLike.FilePath) and (Write.RoutineLine = pLike.RoutineLine) then
      Result:= Result + [Write];
end;

function TShownByCode.Compare(const pA, pB: string; const pWritesA, pWritesB: TArray<TShownWrite>): TSeenTogether; // dl:ok too-many-exit-points@41bb -- REVIEWED 2026-12-28 FORMS312: one exit for each answer that is certain

  function Read(const pName: string; const pWrite: TShownWrite; out pValue: string): Boolean;
  begin
    if pWrite.IsUncertain then
      Exit(False);
    if pWrite.Name <> 'visible' then
    begin
      pValue:= if pWrite.Name = 'show' then IS_TRUE else IS_FALSE;
      Exit(True);
    end;
    Result:= ValueOf(pName, pWrite, pValue);
  end;

begin
  if (pWritesA = nil) and (pWritesB = nil) then
    Exit(stTogether);
  if (pWritesA = nil) or (pWritesB = nil) then
  begin
    { one is always there: they are seen together as soon as code can show the other }
    for var Write in pWritesA + pWritesB do
    begin
      var Value: string;
      if not Read(if pWritesA = nil then pB else pA, Write, Value) then
        Exit(stNotKnown);
      if not SameText(WithoutBrackets(Value), IS_FALSE) then
        Exit(stTogether);
    end;
    Exit(stNotKnown);
  end;
  Result:= stNotKnown;
  var BlockEdge:= TRegEx.Create('\b(begin|end|else|then|exit|case|try)\b', [roIgnoreCase]);
  var AllApart:= True;
  for var Write in pWritesA do
  begin
    var OfA:= InRoutine(pWritesA, Write);
    var OfB:= InRoutine(pWritesB, Write);
    if (OfB = nil) or (Length(OfA) <> Length(OfB)) then
    begin
      AllApart:= False;
      Continue;
    end;
    for var I:= 0 to High(OfA) do
    begin
      var ValueA, ValueB: string;
      if not Read(pA, OfA[I], ValueA) or not Read(pB, OfB[I], ValueB) then
        Exit(stNotKnown);
      var Between:= FIndex.TextOf(Write.FilePath).CodeOf(Min(OfA[I].Line, OfB[I].Line), Max(OfA[I].Line, OfB[I].Line));
      var InOneBlock: Boolean:= not BlockEdge.IsMatch(Between);
      if (IsConstant(ValueA) or IsConstant(ValueB)) and not InOneBlock then
      begin
        AllApart:= False;
        Continue;
      end;
      case CompareConditions(ValueA, ValueB) of
        stTogether:
          if not SameText(WithoutBrackets(ValueA), IS_FALSE) then
            Exit(stTogether);
        stNotKnown: AllApart:= False;
      end;
    end;
  end;
  for var Write in pWritesB do
    AllApart:= AllApart and (InRoutine(pWritesA, Write) <> nil);
  if AllApart then
    Result:= stNever;
end;

end.