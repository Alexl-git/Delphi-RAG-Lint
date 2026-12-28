unit DRagLint.Charts.Trace.Payload;

(* What a request certainly says: the keys of a payload that the client writes as literals ('TABLE=' + Name + '|BLOBS=0'), and
  conditions of the server that these keys decide. Three-valued: whatever is not certain stays unknown, and a caller leaves a
  branch out only on True or False. Pure text; no index and no file is read here.

  A variable that stands alone between `KEY=` and the next separator is taken as the value of that key and nothing more. A variable
  at any other place (behind a literal value, behind another variable, in the place of a key) may bring further keys with it: then
  no missing key is certain. *)

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>What is known about a text at the place where a condition reads it.</summary>
  /// <remarks>Known False: the text is not known. Key: the payload key it came from, '' for any other text.</remarks>
  TKnownText = record
    /// <summary>True when Text is certain.</summary>
    Known: Boolean;
    /// <summary>The text, when known.</summary>
    Text: string;
    /// <summary>The payload key that gave it, '' for a literal or a constant.</summary>
    Key: string;
    /// <summary>A certain text.</summary>
    /// <param name="pText">The text.</param>
    /// <param name="pKey">The payload key it came from.</param>
    /// <returns>The record.</returns>
    class function Make(const pText: string; const pKey: string = ''): TKnownText; static;
    /// <summary>An uncertain text.</summary>
    /// <returns>The record with Known False.</returns>
    class function Unknown: TKnownText; static;
  end;

  /// <summary>The outcome of a condition.</summary>
  TTruth = (trUnknown, trFalse, trTrue);

  /// <summary>The keys that a payload expression certainly holds, and whether it certainly holds no other.</summary>
  /// <remarks>Immutable after Create.</remarks>
  TRequestPayload = class
  strict private
    FValues: TDictionary<string, TKnownText>;
    FClosed: Boolean;
  public
    /// <summary>Reads a concatenation such as `'TABLE=' + Name + '|BLOBS=0|WHERE=' + Filter`.</summary>
    /// <param name="pExpr">The expression, as in the source.</param>
    constructor Create(const pExpr: string);
    /// <summary>Frees the keys.</summary>
    destructor Destroy; override;
    /// <summary>The value of a key.</summary>
    /// <param name="pKey">The key, without '='.</param>
    /// <returns>'' when the payload certainly has no such key; unknown when a variable gives the value or could give the key.</returns>
    function Value(const pKey: string): TKnownText;
    /// <summary>True when the payload has the key, whatever its value.</summary>
    /// <param name="pKey">The key, without '='.</param>
    /// <returns>True when a literal names it.</returns>
    function Has(const pKey: string): Boolean;
    /// <summary>True when the expression names at least one key.</summary>
    /// <returns>False for a text without `KEY=`.</returns>
    function HasKeys: Boolean;
  end;

  /// <summary>Evaluates the conditions of one routine.</summary>
  /// <remarks>Reads: `not`, `and`, `or`, `xor`-free Boolean text, `=`, `<>`, SameText, Contains, StartsWith and Pos with literals.
  /// Anything else is unknown.</remarks>
  TConditionReader = class
  strict private
    FKeys: TList<string>;
    FText: TFunc<string, TKnownText>;
    FTruth: TFunc<string, TTruth>;
    function Compare(const pLeft, pRight: string; pIgnoreCase: Boolean): TTruth;
    function Atom(const pText: string): TTruth;
    procedure Use(const pValue: TKnownText);
  public
    /// <summary>Creates the reader.</summary>
    /// <param name="pText">Gives the text of an operand that is not a literal: a constant, a variable, a call that reads the payload.</param>
    /// <param name="pTruth">Gives the outcome of a Boolean name, trUnknown when not known. May be nil.</param>
    constructor Create(const pText: TFunc<string, TKnownText>; const pTruth: TFunc<string, TTruth>);
    /// <summary>Frees the list of used keys.</summary>
    destructor Destroy; override;
    /// <summary>The outcome of a condition.</summary>
    /// <param name="pCondition">Its text, without `if` and `then`.</param>
    /// <returns>trUnknown when a part that matters is not certain.</returns>
    function Read(const pCondition: string): TTruth;
    /// <summary>What is known about the text of an operand.</summary>
    /// <param name="pText">A literal, a name or a call, also with .ToUpper, .ToLower or Trim around it.</param>
    /// <returns>The text, or unknown.</returns>
    function Operand(const pText: string): TKnownText;
    /// <summary>Forgets the keys used so far; call it before a Read whose keys are asked for.</summary>
    procedure Forget;
    /// <summary>The payload keys used since Forget, in the order of use, each once.</summary>
    /// <returns>The keys.</returns>
    function UsedKeys: TArray<string>;
  end;

/// <summary>Splits a text at a separator that stands outside brackets and literals.</summary>
/// <param name="pText">The text.</param>
/// <param name="pSep">One character, or a word such as 'and'; a word is matched whole and in any case.</param>
/// <returns>The parts, trimmed; the text itself when the separator does not occur.</returns>
function SplitOutside(const pText, pSep: string): TArray<string>;

/// <summary>The text of the statement that starts on a line, without comments, up to its `;`.</summary>
/// <param name="pLines">The source lines.</param>
/// <param name="pLine">The first line, counted from 1.</param>
/// <param name="pCol">The first column, counted from 1.</param>
/// <returns>The text in one line, the literals as written.</returns>
function StatementText(const pLines: TArray<string>; pLine: Integer; pCol: Integer = 1): string;

/// <summary>The arguments of the first call of a routine in a statement.</summary>
/// <param name="pStatement">The text of the statement.</param>
/// <param name="pName">The name of the routine.</param>
/// <returns>The arguments; none when it is not called with parentheses.</returns>
function ArgumentsOf(const pStatement, pName: string): TArray<string>;

/// <summary>Removes calls that only change the form of a text: `TEncoding.UTF8.GetBytes(X)` gives `X`.</summary>
/// <param name="pExpr">The expression.</param>
/// <returns>The inner expression.</returns>
function UnwrapText(const pExpr: string): string;

/// <summary>True when an expression holds a literal with `KEY=`.</summary>
/// <param name="pExpr">The expression.</param>
/// <returns>True for a payload as TRequestPayload reads it.</returns>
function NamesKeys(const pExpr: string): Boolean;

implementation

uses
  System.StrUtils, System.RegularExpressions;

const
  QUOTE = '''';
  ARGUMENT_GROUP = 3;    // the group of RE_HAS that holds the argument of Contains / StartsWith
  HOLE = #1;             // a part of the payload that a variable gives
  RE_LITERAL = '^''((?:[^'']|'''')*)''$';
  RE_KEYS = '''(?:[^'']*[|;])?[A-Za-z_]\w*=';
  RE_PART = '^([A-Za-z_]\w*)=([\s\S]*)$';
  RE_WRAPPER = '^[A-Za-z_][\w.]*\.(?:GetBytes|GetString|Trim|ToUpper|ToLower)\s*\(([\s\S]*)\)$|^(?:UTF8String|UTF8Encode|AnsiString|string|Trim|BytesOf|RawByteString)\s*\(([\s\S]*)\)$';
  RE_METHOD = '^([\s\S]+?)\.(ToUpper|ToLower|Trim|ToUpperInvariant|ToLowerInvariant)(?:\(\s*\))?$';
  RE_SAMETEXT = '^(?:SameText|SameStr|AnsiSameText)\s*\(([\s\S]*)\)$';
  RE_POS = '^Pos\s*\(([\s\S]*)\)$';
  RE_HAS = '^([\s\S]+)\.(Contains|StartsWith|IsEmpty)(?:\s*\(([\s\S]*)\))?$';
  WORD_OR = 'or';
  WORD_AND = 'and';
  WORD_NOT = 'not';

function IsWordChar(pChar: Char): Boolean;
begin
  Result:= CharInSet(pChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

{ no letter, digit or underscore before or after the part }
function StandsAlone(const pText: string; pStart, pLength: Integer): Boolean;
begin
  Result:= (pStart = 1) or not IsWordChar(pText[pStart - 1]);
  if pStart + pLength <= Length(pText) then
    Result:= Result and not IsWordChar(pText[pStart + pLength]);
end;

function SplitOutside(const pText, pSep: string): TArray<string>;
begin
  Result:= [];
  var Word_:= (pSep <> '') and IsWordChar(pSep[1]);
  var Depth:= 0;
  var Quoted:= False;
  var From:= 1;
  var I:= 1;
  while I <= Length(pText) do
  begin
    var C:= pText[I];
    if C = QUOTE then
      Quoted:= not Quoted
    else if not Quoted then
    begin
      if CharInSet(C, ['(', '[']) then
        Inc(Depth)
      else if CharInSet(C, [')', ']']) then
        Dec(Depth)
      else if (Depth = 0) and SameText(Copy(pText, I, Length(pSep)), pSep) and (not Word_ or StandsAlone(pText, I, Length(pSep))) then
      begin
        Result:= Result + [Trim(Copy(pText, From, I - From))];
        Inc(I, Length(pSep));
        From:= I;
        Continue;
      end;
    end;
    Inc(I);
  end;
  Result:= Result + [Trim(Copy(pText, From, MaxInt))];
end;

function StatementText(const pLines: TArray<string>; pLine: Integer; pCol: Integer): string;
begin
  var Sb:= TStringBuilder.Create;
  try
    var Quoted:= False;
    var Depth:= 0;
    var Closer:= '';   // the end of the comment we are in
    for var L:= pLine to Length(pLines) do
    begin
      var S:= pLines[L - 1];
      var I:= if L = pLine then pCol else 1;
      while I <= Length(S) do
      begin
        if Closer <> '' then
        begin
          var E:= Pos(Closer, S, I);
          if E = 0 then
            Break;
          I:= E + Length(Closer);
          Closer:= '';
          Continue;
        end;
        var C:= S[I];
        if C = QUOTE then
          Quoted:= not Quoted
        else if not Quoted then
        begin
          if Copy(S, I, 2) = '//' then
            Break;
          if (C = '{') or (Copy(S, I, 2) = '(*') then
          begin
            Closer:= if C = '{' then '}' else '*)';
            Continue;
          end;
          if C = '(' then
            Inc(Depth)
          else if C = ')' then
            Dec(Depth)
          else if (C = ';') and (Depth <= 0) then
            Exit(Trim(Sb.ToString));
        end;
        Sb.Append(C);
        Inc(I);
      end;
      Quoted:= False;
      Sb.Append(' ');
    end;
    Result:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
end;

{ the text between the bracket at pOpen and its partner; '' when it has none }
function Inside(const pText: string; pOpen: Integer; out pClose: Integer): string;
begin
  var Depth:= 0;
  var Quoted:= False;
  pClose:= 0;
  for var I:= pOpen to Length(pText) do
  begin
    var C:= pText[I];
    if C = QUOTE then
      Quoted:= not Quoted
    else if not Quoted and CharInSet(C, ['(', '[']) then
      Inc(Depth)
    else if not Quoted and CharInSet(C, [')', ']']) then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        pClose:= I;
        Exit(Copy(pText, pOpen + 1, I - pOpen - 1));
      end;
    end;
  end;
  Result:= '';
end;

function ArgumentsOf(const pStatement, pName: string): TArray<string>;
begin
  Result:= [];
  var M:= TRegEx.Match(pStatement, '(?i)(?<!\w)' + TRegEx.Escape(pName) + '\s*\(');
  if not M.Success then
    Exit;
  var Close: Integer;
  var Text:= Inside(pStatement, M.Index + M.Length - 1, Close);
  if Trim(Text) <> '' then
    Result:= SplitOutside(Text, ',');
end;

function UnwrapText(const pExpr: string): string;
begin
  Result:= Trim(pExpr);
  while True do
  begin
    var M:= TRegEx.Match(Result, RE_WRAPPER, [roIgnoreCase]);  // dl:ok regex-created-in-loop@3b27 -- one or two passes, one per wrapper
    var Close: Integer;
    if not M.Success or (Inside(Result, Pos('(', Result), Close) = '') or (Close <> Length(Result)) then
      Exit;
    Result:= Trim(Inside(Result, Pos('(', Result), Close));
  end;
end;

function NamesKeys(const pExpr: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pExpr, RE_KEYS);
end;

{ the content of a literal; False for anything else }
function LiteralText(const pText: string; out pValue: string): Boolean;
begin
  var M:= TRegEx.Match(pText, RE_LITERAL);
  Result:= M.Success;
  pValue:= if Result then M.Groups[1].Value.Replace(QUOTE + QUOTE, QUOTE) else '';
end;

{ TKnownText }

class function TKnownText.Make(const pText: string; const pKey: string): TKnownText;
begin
  Result.Known:= True;
  Result.Text:= pText;
  Result.Key:= pKey;
end;

class function TKnownText.Unknown: TKnownText;
begin
  Result:= Default(TKnownText);
end;

{ TRequestPayload }

constructor TRequestPayload.Create(const pExpr: string);
begin
  inherited Create;
  FValues:= TDictionary<string, TKnownText>.Create;
  var Pattern:= '';
  for var Term in SplitOutside(UnwrapText(pExpr), '+') do
  begin
    var Text: string;
    Pattern:= Pattern + (if LiteralText(Term, Text) then Text else HOLE);  // dl:ok concat-in-loop@0d22 -- a request has a handful of terms
  end;
  FClosed:= True;
  var Sep:= if Pattern.Contains('|') then '|' else ';';
  for var Part in Pattern.Split([Sep]) do
  begin
    var M:= TRegEx.Match(Part, RE_PART);  // dl:ok regex-created-in-loop@2cfb -- a payload has a handful of parts
    if not M.Success then
    begin
      if Part.Contains(HOLE) then
        FClosed:= False;
      Continue;
    end;
    var Key:= M.Groups[1].Value;
    var Given:= M.Groups[2].Value;
    { a variable behind another part of the value may bring further keys with it }
    if Given.Contains(HOLE) and (Given <> HOLE) then
      FClosed:= False;
    { twice the same key: which one a reader takes is not certain }
    if FValues.ContainsKey(Key) or Given.Contains(HOLE) then
      FValues.AddOrSetValue(Key, TKnownText.Unknown)
    else
      FValues.Add(Key, TKnownText.Make(Given, Key));
  end;
end;

destructor TRequestPayload.Destroy;
begin
  FValues.Free;
  inherited Destroy;
end;

function TRequestPayload.Value(const pKey: string): TKnownText;
begin
  if FValues.TryGetValue(pKey, Result) then
    Exit;
  for var K in FValues.Keys do
    if SameText(K, pKey) then
      Exit(TKnownText.Unknown);   { another case: whether the reader minds is not known }
  Result:= if FClosed then TKnownText.Make('', pKey) else TKnownText.Unknown;
end;

function TRequestPayload.Has(const pKey: string): Boolean;
begin
  Result:= False;
  for var K in FValues.Keys do
    Result:= Result or SameText(K, pKey);
end;

function TRequestPayload.HasKeys: Boolean;
begin
  Result:= FValues.Count > 0;
end;

{ TConditionReader }

constructor TConditionReader.Create(const pText: TFunc<string, TKnownText>; const pTruth: TFunc<string, TTruth>);
begin
  inherited Create;
  FKeys:= TList<string>.Create;
  FText:= pText;
  FTruth:= pTruth;
end;

destructor TConditionReader.Destroy;
begin
  FKeys.Free;
  inherited Destroy;
end;

function TConditionReader.UsedKeys: TArray<string>;
begin
  Result:= FKeys.ToArray;
end;

procedure TConditionReader.Forget;
begin
  FKeys.Clear;
end;

procedure TConditionReader.Use(const pValue: TKnownText);
begin
  if (pValue.Key <> '') and not FKeys.Contains(pValue.Key) then
    FKeys.Add(pValue.Key);
end;

function Opposite(pTruth: TTruth): TTruth;
begin
  Result:= if pTruth = trTrue then trFalse else if pTruth = trFalse then trTrue else trUnknown;
end;

function TruthOf(pValue: Boolean): TTruth;
begin
  Result:= if pValue then trTrue else trFalse;
end;

function TConditionReader.Read(const pCondition: string): TTruth;

  { one certain part decides: False for `and`, True for `or` }
  function Joined(const pParts: TArray<string>; pDecides: TTruth): TTruth;
  begin
    Result:= Opposite(pDecides);
    for var P in pParts do
    begin
      var Before:= FKeys.Count;
      var T:= Read(P);
      if T = pDecides then
      begin
        { only the keys of the deciding part explain the outcome }
        FKeys.DeleteRange(0, Before);
        Exit(pDecides);
      end;
      if T = trUnknown then
        Result:= trUnknown;
    end;
  end;

begin
  var Text:= Trim(pCondition);
  var Parts:= SplitOutside(Text, WORD_OR);
  if Length(Parts) > 1 then
    Exit(Joined(Parts, trTrue));
  Parts:= SplitOutside(Text, WORD_AND);
  if Length(Parts) > 1 then
    Exit(Joined(Parts, trFalse));
  if TRegEx.IsMatch(Text, '(?i)^' + WORD_NOT + '\b') then
    Exit(Opposite(Read(Copy(Text, Length(WORD_NOT) + 1, MaxInt))));
  var Close: Integer;
  if Text.StartsWith('(') then
  begin
    var Inner:= Inside(Text, 1, Close);
    if Close = Length(Text) then
      Exit(Read(Inner));
  end;
  Result:= Atom(Text);
end;

function TConditionReader.Operand(const pText: string): TKnownText;
begin
  var Text:= Trim(pText);
  var Lit: string;
  if LiteralText(Text, Lit) then
    Exit(TKnownText.Make(Lit));
  var M:= TRegEx.Match(Text, RE_METHOD, [roIgnoreCase]);
  if M.Success then
  begin
    Result:= Operand(M.Groups[1].Value);
    if Result.Known then
      Result.Text:= if StartsText('ToUpper', M.Groups[2].Value) then Result.Text.ToUpperInvariant
        else if StartsText('ToLower', M.Groups[2].Value) then Result.Text.ToLowerInvariant else Trim(Result.Text);
    Exit;
  end;
  if SameText(Copy(Text, 1, Length('Trim(')), 'Trim(') then
  begin
    var Close: Integer;
    var Inner:= Inside(Text, Pos('(', Text), Close);
    if Close = Length(Text) then
    begin
      Result:= Operand(Inner);
      Result.Text:= Trim(Result.Text);
      Exit;
    end;
  end;
  Result:= if Assigned(FText) then FText(Text) else TKnownText.Unknown;
end;

function TConditionReader.Compare(const pLeft, pRight: string; pIgnoreCase: Boolean): TTruth;
begin
  var A:= Operand(pLeft);
  if not A.Known then
    Exit(trUnknown);
  var B:= Operand(pRight);
  if not B.Known then
    Exit(trUnknown);
  Use(A);
  Use(B);
  Result:= TruthOf(if pIgnoreCase then SameText(A.Text, B.Text) else A.Text = B.Text);
end;

function TConditionReader.Atom(const pText: string): TTruth;  // dl:ok too-many-exit-points@eb8a -- one Exit per form of condition the reader knows
begin
  if SameText(pText, 'True') then
    Exit(trTrue);
  if SameText(pText, 'False') then
    Exit(trFalse);
  var Sides:= SplitOutside(pText, '<>');
  if Length(Sides) = 2 then
    Exit(Opposite(Compare(Sides[0], Sides[1], False)));
  { `>` and its relatives: only `Pos(<text>, <text>) > 0` }
  Sides:= SplitOutside(pText, '>');
  if (Length(Sides) = 2) and (Sides[1] = '0') then
  begin
    var M:= TRegEx.Match(Sides[0], RE_POS, [roIgnoreCase]);
    var Args: TArray<string>:= if M.Success then SplitOutside(M.Groups[1].Value, ',') else nil;
    if Length(Args) <> 2 then
      Exit(trUnknown);
    Exit(Atom(Args[1] + '.Contains(' + Args[0] + ')'));
  end;
  if pText.Contains('>') or TRegEx.IsMatch(pText, '<(?!>)') then
    Exit(trUnknown);
  Sides:= SplitOutside(pText, '=');
  if Length(Sides) = 2 then
    Exit(Compare(Sides[0], Sides[1], False));
  var Same:= TRegEx.Match(pText, RE_SAMETEXT, [roIgnoreCase]);
  if Same.Success then
  begin
    Sides:= SplitOutside(Same.Groups[1].Value, ',');
    Exit(if Length(Sides) = 2 then Compare(Sides[0], Sides[1], True) else trUnknown);
  end;
  var Has:= TRegEx.Match(pText, RE_HAS, [roIgnoreCase]);
  if Has.Success then
  begin
    var Subject:= Operand(Has.Groups[1].Value);
    if not Subject.Known then
      Exit(if Assigned(FTruth) then FTruth(pText) else trUnknown);
    if SameText(Has.Groups[2].Value, 'IsEmpty') then
    begin
      Use(Subject);
      Exit(TruthOf(Subject.Text = ''));
    end;
    var Sought:= Operand(if Has.Groups.Count > ARGUMENT_GROUP then Has.Groups[ARGUMENT_GROUP].Value else '');
    if not Sought.Known then
      Exit(trUnknown);
    Use(Subject);
    Exit(TruthOf(if SameText(Has.Groups[2].Value, 'Contains') then Subject.Text.Contains(Sought.Text) else Subject.Text.StartsWith(Sought.Text)));
  end;
  Result:= if Assigned(FTruth) then FTruth(pText) else trUnknown;
end;

end.