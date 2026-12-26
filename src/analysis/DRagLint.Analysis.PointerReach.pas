unit DRagLint.Analysis.PointerReach;

/// <summary>2.6 EFFFREE26: which memory a routine body writes through a pointer, a dynamic array or an object
/// reference. The purity stage sees a write ref only for a bare name and for a member; <c>P[0]:=</c>, <c>P^:=</c>,
/// <c>PByte(P)[1]:=</c>, <c>TBuf(Buf):=</c> and a write through a local that was assigned from a parameter are read
/// here, from the tokens of the body.</summary>
/// <remarks>Pure code: no store, no file access. What a name stands for comes from the caller (TNameLookup). The
/// answer is an upper bound -- a source that cannot be followed is Unknown, never nothing -- because the caller
/// stores "Effect-free (proven)" on the strength of it.</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>What a name in a routine body stands for.</summary>
  /// <remarks><c>nkValue</c> storage of the routine's own (a scalar, a record, a static array, a by-value copy);
  /// <c>nkAlias</c> a local reference (pointer, dynamic array, object) whose target its assignments decide;
  /// <c>nkParam</c> a parameter through which the caller's memory is reached; <c>nkSelf</c> Self or a field;
  /// <c>nkProperty</c> a property; <c>nkOuter</c> a name of an enclosing routine that cannot be followed;
  /// <c>nkGlobal</c> anything else.</remarks>
  TNameKind = (nkValue, nkAlias, nkParam, nkSelf, nkProperty, nkOuter, nkGlobal);

  /// <summary>One looked-up name.</summary>
  /// <remarks><c>Ordinal</c> is the parameter's 0-based position, -1 for none. <c>IsScalar</c> marks a value that
  /// carries no address (a number, a string): in <c>P + N</c> it is the offset. <c>IsText</c> marks a string: its
  /// characters are shared with the string it was copied from until it is written as a string. <c>IsUntyped</c> marks a
  /// local whose type is not known: a number assigned to it makes it a number, not an address.</remarks>
  TNameInfo = record
    Kind    : TNameKind;
    Ordinal : Integer;
    IsScalar: Boolean;
    IsText  : Boolean;
    IsUntyped: Boolean;
    { 2.8: the storage belongs to an enclosing routine }
    IsOuter : Boolean;
  end;

  /// <summary>Tells what a lowercased name stands for in the body.</summary>
  TNameLookup = reference to function(const AKey: string): TNameInfo;
  /// <summary>Whether a lowercased name followed by `(` is a type cast.</summary>
  TCastTest = reference to function(const AKey: string): Boolean;

  /// <summary>The memory an expression can point into, or a write can change.</summary>
  /// <remarks>Empty = nothing outside the routine. The flags add up: every one that is set may be the target.
  /// <c>Fresh</c> says that a followed source is the routine's own or newly created memory; it is no effect.
  /// <c>OuterFrame</c>: memory held by a variable of an enclosing routine; not foreign for that routine's callers.</remarks>
  TReach = record
    Params     : TArray<Integer>;
    OwnFields  : Boolean;
    GlobalState: Boolean;
    Unknown    : Boolean;
    OuterFrame : Boolean;
    Fresh      : Boolean;
    /// <summary>Whether memory outside the routine can be reached.</summary>
    /// <returns>True when a parameter, a field, global state or an unknown target is in the set.</returns>
    function IsForeign: Boolean;
    /// <summary>Adds the targets of <c>AOther</c>.</summary>
    /// <param name="AOther">The set to add.</param>
    procedure Join(const AOther: TReach);
    /// <summary>The set of one unknown target.</summary>
    /// <returns>A set with <c>Unknown</c> only.</returns>
    class function Anything: TReach; static;
  end;

  /// <summary>One write through a designator that is more than a name.</summary>
  /// <remarks><c>Text</c> is the designator as the tokens spell it, in lower case. <c>IsCacheFill</c>: the routine has
  /// already answered from a table (<c>Exit(X[..])</c>, <c>X.TryGetValue(..)</c>) and looked into the table this write
  /// goes to, so the write may only remember an answer.</remarks>
  TPointerWrite = record
    Line       : Integer;
    Text       : string;
    Reach      : TReach;
    IsCacheFill: Boolean;
  end;

  /// <summary>One token of a masked body: lowercased text, 1-based line and column.</summary>
  TBodyToken = record
    Text: string;
    Line: Integer;
    Col : Integer;
  end;

  /// <summary>A range of source lines, 1-based, both ends included.</summary>
  TLineRange = TPair<Integer, Integer>;

  /// <summary>The tokens of one routine body with the assignments found in it.</summary>
  /// <remarks>Not thread-safe. Lookup and IsCast must be set before ReachOfName or PointerWrites is called; the
  /// answers of ReachOfName are kept.</remarks>
  TPointerBody = class
  private type
    TSpan = record
      First  : Integer;
      Last   : Integer;
      Element: Boolean;    // a for-in source: the elements, not the container
    end;
  private
    FToks    : TArray<TBodyToken>;
    FSkip    : TArray<TLineRange>;
    FSources : TObjectDictionary<string, TList<TSpan>>;
    FAbsolute: TDictionary<string, string>;
    FWrites  : TList<TSpan>;
    FResized : TObjectDictionary<string, TList<TSpan>>;   // array name -> where a SetLength made it the routine's own
    FAllotted: TObjectDictionary<string, TList<TSpan>>;   // pointer name -> where a New / GetMem gave it new memory
    FReach   : TDictionary<string, TReach>;
    FBusy    : TDictionary<string, Boolean>;
    FSeeds   : TDictionary<string, TReach>;
    FLookup  : TNameLookup;
    FIsCast  : TCastTest;
    function Tok(AIndex: Integer): string;
    function IsWordAt(AIndex: Integer): Boolean;
    function OpensAt(AIndex: Integer): Boolean;
    function ClosesAt(AIndex: Integer): Boolean;
    function BlockEnd(AFrom: Integer): Integer;
    procedure CollectOwned(AIndex: Integer; AInto: TObjectDictionary<string, TList<TSpan>>);
    function IsOwned(AFrom: TObjectDictionary<string, TList<TSpan>>; const AKey: string; AWrite: Integer): Boolean;
    function FillsCache(AWrite: Integer): Boolean;
    function CloseOf(AOpen: Integer): Integer;
    function OpenOf(AClose: Integer): Integer;
    function GenericEnd(AOpen: Integer): Integer;
    function Info(const AKey: string): TNameInfo;
    function OverlayAt(AIndex: Integer; out AName: string): Boolean;
    function IfOfBranch(ABranch: Integer): Integer;
    function StartsStatement(AIndex: Integer): Boolean;
    function ElementStatement(ALast: Integer): Boolean;
    function InSkippedLines(ALine: Integer): Boolean;
    function StoredUnder(const AKey: string): string;
    procedure AddSource(const AName: string; AFirst, ALast: Integer; AElement: Boolean);
    procedure Tokenise(const ALines: TArray<string>; AFrom, ATo: Integer);
    procedure CollectAssignments;
    procedure CollectForIn(AFor: Integer);
    function StatementStart(AAssign: Integer): Integer;
    function DeclaredNames(AStart: Integer; out ANames: TArray<string>): Boolean;
    function ExpressionEnd(AFirst: Integer): Integer;
    function PathEnd(AFirst, ALast: Integer; out ALastWord: Integer; out AGeneric: Boolean): Integer;
    function RootReach(const AKey: string; AHasSuffix, APointerCast: Boolean; out AScalar: Boolean): TReach;
    function TermReach(AFirst, ALast: Integer; APointerCast: Boolean; out AScalar: Boolean): TReach;
    function ExprReach(AFirst, ALast: Integer; APointerCast: Boolean; out AScalar: Boolean): TReach;
    function AddressReach(AFirst, ALast: Integer): TReach;
    function PointeeOf(AFirst, ALast: Integer): TReach;
    function CastWrite(AFirst, AClose, ALast: Integer): TReach;
    function PathWrite(AFirst, ALast: Integer): TReach;
    function WriteReach(AFirst, ALast: Integer): TReach;
    function TextOf(AFirst, ALast: Integer): string;
  public
    /// <summary>Reads the tokens of a routine and its assignments.</summary>
    /// <param name="ALines">The unit's lines.</param>
    /// <param name="AFrom">1-based first line of the implementation.</param>
    /// <param name="ATo">1-based last line, inclusive; both are clamped to the array.</param>
    /// <param name="ANested">The line ranges of the nested routines: an assignment there is still a source of a name,
    /// a write there belongs to the nested routine.</param>
    constructor Create(const ALines: TArray<string>; AFrom, ATo: Integer; const ANested: TArray<TLineRange>);
    destructor Destroy; override;
    /// <summary>The lines of the inline assembler blocks of the routine itself, nested routines left out.</summary>
    /// <returns>One range per <c>asm</c> .. <c>end</c>.</returns>
    function AsmBlocks: TArray<TLineRange>;
    /// <summary>Whether the routine itself calls what an expression yields: an array element (<c>F[1](X)</c>, the
    /// statement <c>F[1];</c>), a call result (<c>G()()</c>), a cast (<c>(X as T)()</c>, <c>T(X)()</c>) or a pointer
    /// target (<c>P^()</c>).</summary>
    /// <returns>False for a call by name or through a member. An element read as a value without parentheses
    /// (<c>X:= F[1]</c>) needs the element's type: TPurityRun.SubscriptRef.</returns>
    function CallsExpression: Boolean;
    /// <summary>The locals of the routine itself that lie on another variable: <c>X: T absolute Y</c>.</summary>
    /// <returns>Pairs of the lowercased name and the lowercased first word of what it lies on, a chain followed to its
    /// end; nested routines left out.</returns>
    function Overlays: TArray<TPair<string, string>>;
    /// <summary>The names whose own address is taken: <c>@X</c>, not <c>@X[1]</c> or <c>@X.F</c>.</summary>
    /// <returns>Lowercased names; one may occur more than once.</returns>
    function AddressedNames: TArray<string>;
    /// <summary>The memory a local reference can point into: the union over everything assigned to it.</summary>
    /// <param name="AKey">The lowercased name.</param>
    /// <returns>Empty when nothing is assigned to it.</returns>
    function ReachOfName(const AKey: string): TReach;
    /// <summary>Adds memory a name can point into that no assignment in this body shows: a routine it is a var
    /// argument of sets it, or it is a local of an enclosing routine.</summary>
    /// <param name="AKey">The lowercased name.</param>
    /// <param name="AReach">What it can point into.</param>
    procedure Seed(const AKey: string; const AReach: TReach);
    /// <summary>The names passed alone as an argument of the call whose name is at the given place.</summary>
    /// <param name="ALine">1-based line of the call's name.</param>
    /// <param name="ACol">1-based column of the call's name.</param>
    /// <returns>Per argument its lowercased name, '' for an argument that is more than a name.</returns>
    function BareArguments(ALine, ACol: Integer): TArray<string>;
    /// <summary>The writes of the routine itself through a designator that is more than a name, a member path
    /// (<c>A.B:=</c>, which has its own ref) left out.</summary>
    /// <returns>Only the writes that reach memory outside the routine.</returns>
    function PointerWrites: TArray<TPointerWrite>;
    /// <summary>Whether the routine itself holds a <c>raise</c>; one in a nested routine does not count.</summary>
    /// <returns>True for <c>raise X</c> and for a bare <c>raise;</c>.</returns>
    function Raises: Boolean;
    /// <summary>What a name stands for; see TNameLookup.</summary>
    property Lookup: TNameLookup read FLookup write FLookup;
    /// <summary>Whether a name is a type; see TCastTest.</summary>
    property IsCast: TCastTest read FIsCast write FIsCast;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Analysis.Purity;

const
  TOK_ASSIGN   = ':=';
  TOK_OPEN     = '(';
  TOK_CLOSE    = ')';
  TOK_SUB      = '[';
  TOK_SUB_END  = ']';
  TOK_DEREF    = '^';
  TOK_AT       = '@';
  TOK_DOT      = '.';
  TOK_COLON    = ':';
  TOK_COMMA    = ',';
  TOK_SEMICOLON= ';';
  WORD_ABSOLUTE= 'absolute';
  WORD_ASM     = 'asm';
  WORD_ELSE    = 'else';
  WORD_FOR     = 'for';
  WORD_SETLENGTH = 'setlength';
  WORD_IF      = 'if';
  WORD_OF      = 'of';
  WORD_RAISE   = 'raise';
  WORD_SELF    = 'self';
  WORD_THEN    = 'then';
  WORD_VAR     = 'var';
  { A word that ends the statement before an assignment. }
  START_WORDS: array[0..14] of string = ('begin', WORD_THEN, WORD_ELSE, 'do', WORD_OF, 'try', 'finally', 'except',
    'repeat', WORD_FOR, WORD_VAR, 'const', 'end', 'until', 'initialization');
  { A word that ends the expression on the right of an assignment. }
  STOP_WORDS: array[0..8] of string = ('end', 'to', 'downto', 'do', 'until', 'except', 'finally', 'begin', WORD_OF);
  { Calls whose result is new memory. }
  FRESH_CALLS: array[0..8] of string = ('allocmem', 'getmemory', 'copy', 'concat', 'default', 'stralloc', 'ansistralloc',
    'widestralloc', 'bytesof');
  { Calls whose result carries no address. }
  SCALAR_CALLS: array[0..15] of string = ('length', 'high', 'low', 'ord', 'chr', 'sizeof', 'trunc', 'round', 'pos', 'succ',
    'pred', 'min', 'max', 'abs', 'odd', 'swap');
  { Methods whose result is a new array. }
  FRESH_METHODS: array[0..4] of string = ('toarray', 'getbytes', 'split', 'tobytes', 'tochararray');
  CREATE_PREFIX = 'create';

function IsWordChar(AC: Char): Boolean;
begin
  Result:= CharInSet(AC, ['a'..'z', '0'..'9', '_']);
end;

{ ------------------------------------------------------------------- TReach }

function TReach.IsForeign: Boolean;
begin
  Result:= (Length(Params) > 0) or OwnFields or GlobalState or Unknown;
end;

procedure TReach.Join(const AOther: TReach);
begin
  for var K: Integer in AOther.Params do
    if TArray.IndexOf<Integer>(Params, K) < 0 then Params:= Params + [K];
  OwnFields  := OwnFields or AOther.OwnFields;
  GlobalState:= GlobalState or AOther.GlobalState;
  Unknown    := Unknown or AOther.Unknown;
  OuterFrame := OuterFrame or AOther.OuterFrame;
  Fresh      := Fresh or AOther.Fresh;
end;

class function TReach.Anything: TReach;
begin
  Result:= Default(TReach);
  Result.Unknown:= True;
end;

function FreshReach: TReach;
begin
  Result:= Default(TReach);
  Result.Fresh:= True;
end;

{ What a member or an element of AReach holds: an element of a new container may still be somebody else's object. }
function Inside(const AReach: TReach): TReach;
begin
  Result:= AReach;
  if Result.Fresh or not Result.IsForeign then Result.Unknown:= True;
  Result.Fresh:= False;
end;

{ -------------------------------------------------------------- TPointerBody }

constructor TPointerBody.Create(const ALines: TArray<string>; AFrom, ATo: Integer; const ANested: TArray<TLineRange>);
begin
  inherited Create;
  FSkip    := ANested;
  FSources := TObjectDictionary<string, TList<TSpan>>.Create([doOwnsValues]);
  FAbsolute:= TDictionary<string, string>.Create;
  FWrites  := TList<TSpan>.Create;
  FResized := TObjectDictionary<string, TList<TSpan>>.Create([doOwnsValues]);
  FAllotted:= TObjectDictionary<string, TList<TSpan>>.Create([doOwnsValues]);
  FReach   := TDictionary<string, TReach>.Create;
  FBusy    := TDictionary<string, Boolean>.Create;
  FSeeds   := TDictionary<string, TReach>.Create;
  Tokenise(ALines, Max(AFrom, 1), Min(ATo, Length(ALines)));
  CollectAssignments;
end;

destructor TPointerBody.Destroy;
begin
  FSeeds.Free;
  FBusy.Free;
  FReach.Free;
  FAllotted.Free;
  FResized.Free;
  FWrites.Free;
  FAbsolute.Free;
  FSources.Free;
  inherited Destroy;
end;

{ The text of token AIndex; '' outside the body, so a look past either end matches nothing. }
function TPointerBody.Tok(AIndex: Integer): string;
begin
  Result:= if InRange(AIndex, 0, High(FToks)) then FToks[AIndex].Text else '';
end;

function TPointerBody.IsWordAt(AIndex: Integer): Boolean;
begin
  var T: string:= Tok(AIndex);
  Result:= (T <> '') and IsWordChar(T[1]) and not CharInSet(T[1], ['0'..'9']);
end;

function TPointerBody.OpensAt(AIndex: Integer): Boolean;
begin
  Result:= InRange(AIndex, 0, High(FToks)) and CharInSet(FToks[AIndex].Text[1], ['(', '[']);
end;

function TPointerBody.ClosesAt(AIndex: Integer): Boolean;
begin
  Result:= InRange(AIndex, 0, High(FToks)) and CharInSet(FToks[AIndex].Text[1], [')', ']']);
end;

{ The index of the bracket that closes the one at AOpen; the last token when none does. }
function TPointerBody.CloseOf(AOpen: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for var I: Integer:= AOpen to High(FToks) do
  begin
    if OpensAt(I) then Inc(Depth)
    else if ClosesAt(I) then Dec(Depth);
    if Depth = 0 then Exit(I);
  end;
  Result:= High(FToks);
end;

{ The index of the bracket that the one at AClose closes; 0 when none does. }
function TPointerBody.OpenOf(AClose: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for var I: Integer:= AClose downto 0 do
  begin
    if ClosesAt(I) then Inc(Depth)
    else if OpensAt(I) then Dec(Depth);
    if Depth = 0 then Exit(I);
  end;
  Result:= 0;
end;

{ The index past the generic argument list that opens at AOpen (`<` .. `>` holding type names only); AOpen itself when
  the `<` is a comparison. }
function TPointerBody.GenericEnd(AOpen: Integer): Integer;
begin
  Result:= AOpen;
  if Tok(AOpen) <> '<' then Exit;
  var Depth: Integer:= 0;
  for var I: Integer:= AOpen to High(FToks) do
  begin
    if Tok(I) = '<' then Inc(Depth)
    else if Tok(I) = '>' then Dec(Depth)
    else if not (IsWordAt(I) or (Tok(I) = TOK_COMMA) or (Tok(I) = TOK_DOT)) then Exit;
    if Depth = 0 then Exit(if MatchStr(Tok(I + 1), [TOK_DOT, TOK_OPEN]) then I + 1 else AOpen);
  end;
end;

function TPointerBody.TextOf(AFirst, ALast: Integer): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= AFirst to ALast do
    begin
      if (I > AFirst) and IsWordChar(FToks[I].Text[1]) and IsWordChar(FToks[I - 1].Text[1]) then Sb.Append(' ');
      Sb.Append(FToks[I].Text);
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TPointerBody.InSkippedLines(ALine: Integer): Boolean;
begin
  for var R: TLineRange in FSkip do
    if InRange(ALine, R.Key, R.Value) then Exit(True);
  Result:= False;
end;

{ ------------------------------------------------------------- assignments }

{ 2.9 W3-3: the variable whose storage AKey names: a chain of `absolute` followed to its end, a trailing `^` kept. What is
  assigned to one name of an overlaid pair is in the other. }
function TPointerBody.StoredUnder(const AKey: string): string;
begin
  if FAbsolute.Count = 0 then Exit(AKey);
  Result:= AKey.TrimRight(['^']);
  var Derefs: string:= Copy(AKey, Length(Result) + 1, MaxInt);
  var Target: string;
  for var Hop: Integer:= 1 to FAbsolute.Count do
    if FAbsolute.TryGetValue(Result, Target) then Result:= Target;
  Result:= Result + Derefs;
end;

procedure TPointerBody.AddSource(const AName: string; AFirst, ALast: Integer; AElement: Boolean);
begin
  var List: TList<TSpan>;
  var Key: string:= StoredUnder(AName);
  if not FSources.TryGetValue(Key, List) then
  begin
    List:= TList<TSpan>.Create;
    FSources.Add(Key, List);
  end;
  var S: TSpan;
  S.First  := AFirst;
  S.Last   := ALast;
  S.Element:= AElement;
  List.Add(S);
end;

procedure TPointerBody.Tokenise(const ALines: TArray<string>; AFrom, ATo: Integer);
begin
  var Toks: TList<TBodyToken>:= TList<TBodyToken>.Create;
  try
    var InBrace: Boolean:= False;
    var InParen: Boolean:= False;
    for var L: Integer:= AFrom to ATo do
    begin
      var M: string:= LowerCase(MaskLineKeepingColumns(ALines[L - 1], InBrace, InParen));
      var P: Integer:= 1;
      while P <= Length(M) do
      begin
        var S: Integer:= P;
        if IsWordChar(M[P]) then
        begin
          while (P <= Length(M)) and IsWordChar(M[P]) do Inc(P);
        end
        else if (P < Length(M)) and (M[P] = ':') and (M[P + 1] = '=') then Inc(P, Length(TOK_ASSIGN))
        else Inc(P);
        if M[S] <= ' ' then Continue;
        var T: TBodyToken;
        T.Text:= Copy(M, S, P - S);
        T.Line:= L;
        T.Col := S;
        Toks.Add(T);
      end;
    end;
    FToks:= Toks.ToArray;
  finally
    Toks.Free;
  end;
end;

{ The first token of the statement whose `:=` is at AAssign. }
function TPointerBody.StatementStart(AAssign: Integer): Integer;
begin
  var I: Integer:= AAssign - 1;
  while I >= 0 do
  begin
    if ClosesAt(I) then I:= OpenOf(I)
    else if (FToks[I].Text = WORD_OF) and MatchStr(Tok(I - 1), ['array', TOK_SUB_END]) then Dec(I)   { an inline var's array type }
    else if MatchStr(FToks[I].Text, [';', TOK_COLON, TOK_OPEN, TOK_SUB, TOK_ASSIGN]) or MatchStr(FToks[I].Text, START_WORDS) then
      Exit(I + 1);
    Dec(I);
  end;
  Result:= 0;
end;

{ True when the tokens before AStart make the assignment the initialiser of an inline `var A, B: T:=` / `var A:=`. }
function TPointerBody.DeclaredNames(AStart: Integer; out ANames: TArray<string>): Boolean;
begin
  ANames:= nil;
  if MatchStr(Tok(AStart - 1), [WORD_VAR, 'const']) then
  begin
    ANames:= [Tok(AStart)];
    Exit(True);
  end;
  if Tok(AStart - 1) <> TOK_COLON then Exit(False);
  var I: Integer:= AStart - 2;
  while IsWordAt(I) do
  begin
    ANames:= ANames + [Tok(I)];
    if Tok(I - 1) <> TOK_COMMA then Break;
    Dec(I, 2);
  end;
  Result:= (Length(ANames) > 0) and MatchStr(Tok(I - 1), [WORD_VAR, 'const']);
end;

{ The last token of the expression that starts at AFirst. An `else` belongs to the expression while an `if` in it is
  open. }
function TPointerBody.ExpressionEnd(AFirst: Integer): Integer;
begin
  var OpenIfs: Integer:= 0;
  var I: Integer:= AFirst;
  while I <= High(FToks) do
  begin
    var T: string:= FToks[I].Text;
    if OpensAt(I) then I:= CloseOf(I)
    else if MatchStr(T, [';', TOK_CLOSE, TOK_SUB_END]) or MatchStr(T, STOP_WORDS) then Exit(I - 1)
    else if T = WORD_IF then Inc(OpenIfs)
    else if T = WORD_ELSE then
    begin
      if OpenIfs = 0 then Exit(I - 1);
      Dec(OpenIfs);
    end;
    Inc(I);
  end;
  Result:= High(FToks);
end;

{ `for X in E do`, `for var X: T in E do`: X holds the elements of E. }
procedure TPointerBody.CollectForIn(AFor: Integer);
begin
  var I: Integer:= AFor + 1;
  if Tok(I) = WORD_VAR then Inc(I);
  if not IsWordAt(I) then Exit;
  var Name: string:= Tok(I);
  Inc(I);
  if Tok(I) = TOK_COLON then
    while (I <= High(FToks)) and not MatchStr(Tok(I), ['in', TOK_ASSIGN, ';', 'do']) do Inc(I);
  if Tok(I) = 'in' then AddSource(Name, I + 1, ExpressionEnd(I + 1), True);
end;

{ The end of the begin / try / case / repeat block that holds token AFrom. }
function TPointerBody.BlockEnd(AFrom: Integer): Integer;
begin
  var Depth: Integer:= 0;
  for var I: Integer:= AFrom to High(FToks) do
  begin
    if MatchStr(FToks[I].Text, ['begin', 'try', 'case', 'repeat', WORD_ASM]) then Inc(Depth)
    else if MatchStr(FToks[I].Text, ['end', 'until']) then Dec(Depth);
    if Depth < 0 then Exit(I);
  end;
  Result:= High(FToks);
end;

{ `SetLength(X, N);`, `New(X);`, `GetMem(X, N);` as a statement of its block that always runs: from there to the end of
  the block X is a reference to memory of its own (SetLength copies a shared array), as long as nothing else is
  assigned to it. }
procedure TPointerBody.CollectOwned(AIndex: Integer; AInto: TObjectDictionary<string, TList<TSpan>>);
begin
  if (Tok(AIndex + 1) <> TOK_OPEN) or not IsWordAt(AIndex + 2) or not MatchStr(Tok(AIndex + 3), [TOK_COMMA, TOK_CLOSE]) or
     not MatchStr(Tok(AIndex - 1), [';', 'begin', 'try', 'repeat']) then Exit;
  var List: TList<TSpan>;
  if not AInto.TryGetValue(Tok(AIndex + 2), List) then
  begin
    List:= TList<TSpan>.Create;
    AInto.Add(Tok(AIndex + 2), List);
  end;
  var S: TSpan;
  S.First  := AIndex;
  S.Last   := BlockEnd(AIndex);
  S.Element:= False;
  List.Add(S);
end;

{ The write at token AWrite lies in a block part where a statement of AFrom gave AKey memory of the routine's own. An
  assignment in a nested routine can run anywhere. }
function TPointerBody.IsOwned(AFrom: TObjectDictionary<string, TList<TSpan>>; const AKey: string; AWrite: Integer): Boolean;
begin
  Result:= False;
  var List: TList<TSpan>;
  var Storage: string:= StoredUnder(AKey);
  if FSeeds.ContainsKey(Storage) or not AFrom.TryGetValue(AKey, List) then Exit;
  var Sources: TList<TSpan>;
  var HasSources: Boolean:= FSources.TryGetValue(Storage, Sources);
  for var S: TSpan in List do
  begin
    if not InRange(AWrite, S.First, S.Last) then Continue;
    var Reassigned: Boolean:= False;
    if HasSources then
      for var A: TSpan in Sources do
        Reassigned:= Reassigned or InRange(A.First, S.First, S.Last) or InSkippedLines(FToks[A.First].Line);
    if not Reassigned then Exit(True);
  end;
end;
procedure TPointerBody.CollectAssignments;
begin
  for var I: Integer:= 0 to High(FToks) do
  begin
    if FToks[I].Text = WORD_FOR then CollectForIn(I)
    else if FToks[I].Text = WORD_SETLENGTH then CollectOwned(I, FResized)
    else if MatchStr(FToks[I].Text, ['new', 'getmem']) then CollectOwned(I, FAllotted)
    else if FToks[I].Text = WORD_ABSOLUTE then
    begin
      var Name: string;
      if OverlayAt(I, Name) then FAbsolute.AddOrSetValue(Name, Tok(I + 1));
    end
    else if FToks[I].Text = TOK_ASSIGN then
    begin
      var S: TSpan;
      S.First  := StatementStart(I);
      S.Last   := I - 1;
      S.Element:= False;
      var Names: TArray<string>;
      var Rhs: Integer:= ExpressionEnd(I + 1);
      if DeclaredNames(S.First, Names) then
      begin
        for var N: string in Names do AddSource(N, I + 1, Rhs, False);
      end
      else if S.First = S.Last then AddSource(Tok(S.First), I + 1, Rhs, False)
      else if S.First < S.Last then
      begin
        if (Tok(S.First) = TOK_AT) and (S.First + 1 = S.Last) then AddSource(Tok(S.Last), I + 1, Rhs, False)
        else
        begin
          { `P^:= A`: what an element of P^ belongs to }
          if (Tok(S.Last) = TOK_DEREF) and (S.First + 1 = S.Last) then AddSource(Tok(S.First) + TOK_DEREF, I + 1, Rhs, False);
          if not InSkippedLines(FToks[I].Line) then FWrites.Add(S);
        end;
      end;
    end;
  end;
end;

{ The name declared by the `absolute` at AIndex: `B: array[0..3] of Byte absolute D` -> B. }
function TPointerBody.OverlayAt(AIndex: Integer; out AName: string): Boolean;
begin
  var C: Integer:= AIndex - 1;
  while (C > 0) and not MatchStr(Tok(C), [TOK_COLON, TOK_SEMICOLON]) do Dec(C);
  Result:= IsWordAt(C - 1) and (Tok(AIndex + 1) <> '');
  AName:= if Result then Tok(C - 1) else '';
end;

function TPointerBody.Overlays: TArray<TPair<string, string>>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(FToks) do
  begin
    var Name: string;
    if (FToks[I].Text <> WORD_ABSOLUTE) or InSkippedLines(FToks[I].Line) or not OverlayAt(I, Name) then Continue;
    var Target: string:= Tok(I + 1);
    { only an earlier variable can be named, so a chain ends }
    for var P: TPair<string, string> in Result do
      if P.Key = Target then Target:= P.Value;
    if Target <> Name then Result:= Result + [TPair<string, string>.Create(Name, Target)];
  end;
end;

{ The `if` that the `then` or `else` at ABranch belongs to; -1 when none is found. }
function TPointerBody.IfOfBranch(ABranch: Integer): Integer;
begin
  Result:= ABranch;
  var Elses: Integer:= 0;
  while (Result >= 0) and ((Tok(Result) <> WORD_THEN) or (Elses > 0)) do
  begin
    if Tok(Result) = WORD_ELSE then Inc(Elses);
    Dec(Result);
    if Tok(Result) = WORD_THEN then Dec(Elses);
  end;
  var Thens: Integer:= 0;
  while Result >= 0 do
  begin
    if Tok(Result) = WORD_THEN then Inc(Thens)
    else if Tok(Result) = WORD_IF then Dec(Thens);
    if Thens = 0 then Exit;
    Dec(Result);
  end;
end;

{ Whether a statement starts at AIndex. A branch of `X:= if C then A else B` is an expression: a `then` or `else` before
  AIndex counts only when its `if` starts a statement itself. }
function TPointerBody.StartsStatement(AIndex: Integer): Boolean;
begin
  var I: Integer:= AIndex;
  while (I > 0) and MatchStr(Tok(I - 1), [WORD_THEN, WORD_ELSE]) do I:= IfOfBranch(I - 1);
  Result:= (I > 0) and (MatchStr(Tok(I - 1), START_WORDS) or MatchStr(Tok(I - 1), [TOK_SEMICOLON, TOK_COLON]));
end;

{ `F[1];` / `P^;`: a designator that ends at ALast in an index or a dereference and is a whole statement. Only a call
  can be one; `S: string[10];` is a declaration. }
function TPointerBody.ElementStatement(ALast: Integer): Boolean;
begin
  Result:= False;
  if not MatchStr(Tok(ALast), [TOK_SUB_END, TOK_DEREF]) or not MatchStr(Tok(ALast + 1), [TOK_SEMICOLON, 'end', WORD_ELSE, 'until']) then
    Exit;
  var I: Integer:= ALast;
  while (I > 0) and (ClosesAt(I) or IsWordAt(I) or MatchStr(Tok(I), [TOK_DOT, TOK_DEREF])) do
  begin
    if ClosesAt(I) then I:= OpenOf(I)
    else if IsWordAt(I) and (Tok(I - 1) <> TOK_DOT) then Break;
    Dec(I);
  end;
  Result:= IsWordAt(I) and (Tok(I) <> 'string') and StartsStatement(I);
end;

function TPointerBody.CallsExpression: Boolean;
begin
  for var I: Integer:= 1 to High(FToks) do
  begin
    var Yields: Boolean:= (Tok(I) = TOK_OPEN) and MatchStr(Tok(I - 1), [TOK_CLOSE, TOK_SUB_END, TOK_DEREF]);
    if (Yields or ElementStatement(I)) and not InSkippedLines(FToks[I].Line) then Exit(True);
  end;
  Result:= False;
end;

function TPointerBody.AsmBlocks: TArray<TLineRange>;
begin
  Result:= nil;
  var I: Integer:= 0;
  while I <= High(FToks) do
  begin
    if (FToks[I].Text = WORD_ASM) and not InSkippedLines(FToks[I].Line) then
    begin
      var First: Integer:= FToks[I].Line;
      while (I < High(FToks)) and (FToks[I].Text <> 'end') do Inc(I);
      Result:= Result + [TLineRange.Create(First, FToks[I].Line)];
    end;
    Inc(I);
  end;
end;

function TPointerBody.AddressedNames: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(FToks) do
    if (FToks[I].Text = TOK_AT) and IsWordAt(I + 1) and not MatchStr(Tok(I + 2), [TOK_DOT, TOK_SUB, TOK_DEREF, TOK_OPEN]) then
      Result:= Result + [Tok(I + 1)];
end;

function TPointerBody.BareArguments(ALine, ACol: Integer): TArray<string>;
begin
  Result:= nil;
  { the tokens are in line / column order }
  var FromTok: Integer:= 0;
  var ToTok: Integer:= High(FToks);
  while FromTok < ToTok do
  begin
    var Mid: Integer:= (FromTok + ToTok) div 2;
    if (FToks[Mid].Line < ALine) or ((FToks[Mid].Line = ALine) and (FToks[Mid].Col < ACol)) then FromTok:= Mid + 1
    else ToTok:= Mid;
  end;
  if (FromTok > High(FToks)) or (FToks[FromTok].Line <> ALine) or (FToks[FromTok].Col <> ACol) then Exit;
  var Open: Integer:= GenericEnd(FromTok + 1);
  if Tok(Open) <> TOK_OPEN then Exit;
  var Close: Integer:= CloseOf(Open);
  var First: Integer:= Open + 1;
  var I: Integer:= First;
  while I <= Close do
  begin
    if (I < Close) and OpensAt(I) then I:= CloseOf(I)
    else if (I = Close) or (FToks[I].Text = TOK_COMMA) then
    begin
      Result:= Result + [if (I - First = 1) and IsWordAt(First) then Tok(First) else ''];
      First:= I + 1;
    end;
    Inc(I);
  end;
end;

{ --------------------------------------------------------- what is reached }

{ The caller's answer, an `absolute` name taken as the name it lies on, through a chain of them. }
function TPointerBody.Info(const AKey: string): TNameInfo;
begin
  Result:= FLookup(StoredUnder(AKey));
end;

procedure TPointerBody.Seed(const AKey: string; const AReach: TReach);
begin
  var R: TReach;
  var Key: string:= StoredUnder(AKey);
  if not FSeeds.TryGetValue(Key, R) then R:= Default(TReach);
  R.Join(AReach);
  FSeeds.AddOrSetValue(Key, R);
end;

function TPointerBody.ReachOfName(const AKey: string): TReach;
begin
  var Storage: string:= StoredUnder(AKey);
  if Storage <> AKey then Exit(ReachOfName(Storage));
  if FReach.TryGetValue(AKey, Result) then Exit;
  Result:= Default(TReach);
  if FBusy.ContainsKey(AKey) then Exit;   { `P:= P + 1`: the other sources decide }
  FBusy.Add(AKey, True);
  try
    var Known: TReach;
    if FSeeds.TryGetValue(AKey, Known) then Result.Join(Known);
    var Untyped: Boolean:= Info(AKey).IsUntyped;
    var List: TList<TSpan>;
    if FSources.TryGetValue(AKey, List) then
      for var S: TSpan in List do
      begin
        var Scalar: Boolean;
        var R: TReach:= ExprReach(S.First, S.Last, False, Scalar);
        if Scalar and not Untyped then R.Unknown:= True;       { an address made from a number }
        Result.Join(if S.Element then Inside(R) else R);
      end;
  finally
    FBusy.Remove(AKey);
  end;
  { Inside a cycle the answer lacks the name still being followed: keep complete answers only. }
  if FBusy.Count = 0 then FReach.AddOrSetValue(AKey, Result);
end;

function TPointerBody.RootReach(const AKey: string; AHasSuffix, APointerCast: Boolean; out AScalar: Boolean): TReach;
begin
  Result:= Default(TReach);
  AScalar:= False;
  if AKey = WORD_SELF then
  begin
    Result.OwnFields:= True;
    Exit;
  end;
  var N: TNameInfo:= Info(AKey);
  case N.Kind of
    nkValue:
      if N.IsText and APointerCast and not AHasSuffix then
      begin
        { PChar(S): S may share its characters with the string it was copied from }
        if N.Ordinal >= 0 then Result.Params:= [N.Ordinal]
        else Result:= ReachOfName(AKey);
        Result.Fresh:= not Result.IsForeign;
      end
      else if N.IsScalar and not AHasSuffix then AScalar:= True
      else Result.Unknown:= True;
    nkAlias:
      begin
        Result:= if AHasSuffix then Inside(ReachOfName(AKey)) else ReachOfName(AKey);
        Result.OuterFrame:= Result.OuterFrame or N.IsOuter;
      end;
    nkParam: Result.Params:= [N.Ordinal];
    nkSelf : Result.OwnFields:= True;
  else
    Result.Unknown:= True;
  end;
end;

{ Walks the path a.b<T>.c(x)[i]^ that starts at AFirst; returns its last token. ALastWord is the last name on the path. }
function TPointerBody.PathEnd(AFirst, ALast: Integer; out ALastWord: Integer; out AGeneric: Boolean): Integer;
begin
  ALastWord:= AFirst;
  AGeneric:= False;
  Result:= AFirst;
  while Result < ALast do
  begin
    var Nx: string:= Tok(Result + 1);
    if (Nx = TOK_DOT) and IsWordAt(Result + 2) then
    begin
      Inc(Result, 2);
      ALastWord:= Result;
    end
    else if OpensAt(Result + 1) then Result:= CloseOf(Result + 1)
    else if Nx = TOK_DEREF then Inc(Result)
    else if (Nx = '<') and (GenericEnd(Result + 1) > Result + 1) then
    begin
      Result:= GenericEnd(Result + 1) - 1;
      AGeneric:= True;
    end
    else
      Break;
  end;
end;

function TPointerBody.TermReach(AFirst, ALast: Integer; APointerCast: Boolean; out AScalar: Boolean): TReach;
begin
  Result:= Default(TReach);
  AScalar:= False;
  var T: string:= Tok(AFirst);
  if (AFirst > ALast) or (T = '') then Exit(TReach.Anything);
  if T = TOK_AT then Exit(AddressReach(AFirst + 1, ALast));
  if MatchStr(T, ['nil', TOK_SUB, 'procedure', 'function']) then Exit(FreshReach);
  if CharInSet(T[1], ['0'..'9', '$', '''', '#', '-', '+']) or (T = 'not') then
  begin
    AScalar:= True;
    Exit;
  end;
  if T = TOK_OPEN then
  begin
    var Close: Integer:= CloseOf(AFirst);
    Result:= ExprReach(AFirst + 1, Close - 1, APointerCast, AScalar);
    if (Close < ALast) and MatchStr(Tok(Close + 1), [TOK_DOT, TOK_DEREF, TOK_SUB]) then
    begin
      Result:= Inside(Result);
      AScalar:= False;
    end;
    Exit;
  end;
  if not IsWordAt(AFirst) or (T = 'inherited') then Exit(TReach.Anything);
  var LastWord: Integer;
  var Generic: Boolean;
  var Last: Integer:= PathEnd(AFirst, ALast, LastWord, Generic);
  if (Tok(AFirst + 1) = TOK_OPEN) and (AFirst < ALast) then
  begin
    var Close: Integer:= CloseOf(AFirst + 1);
    if MatchStr(T, SCALAR_CALLS) then
    begin
      AScalar:= True;
      Exit;
    end;
    if T = 'addr' then Exit(AddressReach(AFirst + 2, Close - 1));
    if MatchStr(T, FRESH_CALLS) and (Close >= Last) then Exit(FreshReach);
    if not FIsCast(T) then Exit(TReach.Anything);
    Result:= ExprReach(AFirst + 2, Close - 1, APointerCast or StartsStr('p', T), AScalar);
    if Close < Last then
    begin
      Result:= Inside(Result);
      AScalar:= False;
    end;
    Exit;
  end;
  if LastWord > AFirst then
  begin
    { TFoo.Create(..), TList<Integer>.Create: a new object. A routine named Create.. of anything else is not followed. }
    if StartsStr(CREATE_PREFIX, Tok(LastWord)) and (Generic or CharInSet(T[1], ['t', 'e'])) and
       (Info(T).Kind = nkGlobal) and (Last <= CloseOf(LastWord + 1)) then Exit(FreshReach);
    if MatchStr(Tok(LastWord), FRESH_METHODS) then Exit(FreshReach);
  end;
  Result:= RootReach(T, Last > AFirst, APointerCast, AScalar);
end;

{ The union over the terms of an expression. `P + N`: the first term that carries an address decides, what is added to
  it is an offset. `if C then A else B`: both. }
function TPointerBody.ExprReach(AFirst, ALast: Integer; APointerCast: Boolean; out AScalar: Boolean): TReach;
begin
  Result:= Default(TReach);
  AScalar:= False;
  if AFirst > ALast then Exit(TReach.Anything);
  if Tok(AFirst) = WORD_IF then
  begin
    var ThenAt: Integer:= AFirst + 1;
    var Depth: Integer:= 0;
    while (ThenAt < ALast) and ((Tok(ThenAt) <> WORD_THEN) or (Depth > 0)) do
    begin
      if Tok(ThenAt) = WORD_IF then Inc(Depth)
      else if Tok(ThenAt) = WORD_THEN then Dec(Depth);
      ThenAt:= if OpensAt(ThenAt) then CloseOf(ThenAt) + 1 else ThenAt + 1;
    end;
    var ThenEnd: Integer:= ExpressionEnd(ThenAt + 1);
    if (ThenEnd >= ALast) or (Tok(ThenEnd + 1) <> WORD_ELSE) then Exit(TReach.Anything);
    var ScalarA, ScalarB: Boolean;
    Result:= ExprReach(ThenAt + 1, ThenEnd, APointerCast, ScalarA);
    Result.Join(ExprReach(ThenEnd + 2, ALast, APointerCast, ScalarB));
    AScalar:= ScalarA and ScalarB;
    if ScalarA and not ScalarB or (ScalarB and not ScalarA) then Result.Unknown:= True;
    Exit;
  end;
  var First: Integer:= AFirst;
  var I: Integer:= AFirst;
  while I <= ALast do
  begin
    if OpensAt(I) then I:= CloseOf(I)
    else if (I > First) and MatchStr(Tok(I), ['+', '-']) then
    begin
      Result:= TermReach(First, I - 1, APointerCast, AScalar);
      if not AScalar then Exit;
      First:= I + 1;
    end;
    Inc(I);
  end;
  Result:= TermReach(First, ALast, APointerCast, AScalar);
end;

{ What `@X`, `@X[i]`, `@X.F`, `Addr(X)` point into. }
function TPointerBody.AddressReach(AFirst, ALast: Integer): TReach;
begin
  while (Tok(AFirst) = TOK_OPEN) and (CloseOf(AFirst) = ALast) do
  begin
    Inc(AFirst);
    Dec(ALast);
  end;
  if (AFirst > ALast) or not IsWordAt(AFirst) then Exit(TReach.Anything);
  var T: string:= Tok(AFirst);
  if (Tok(AFirst + 1) = TOK_OPEN) and (AFirst < ALast) then
  begin
    var Close: Integer:= CloseOf(AFirst + 1);
    if not FIsCast(T) then Exit(TReach.Anything);
    Exit(if Close >= ALast then AddressReach(AFirst + 2, Close - 1) else PointeeOf(AFirst + 2, Close - 1));
  end;
  var LastWord: Integer;
  var Generic: Boolean;
  var Last: Integer:= PathEnd(AFirst, ALast, LastWord, Generic);
  Result:= Default(TReach);
  var Scalar: Boolean;
  if T = WORD_SELF then Exit(RootReach(T, False, False, Scalar));
  var N: TNameInfo:= Info(T);
  var Derefs: Boolean:= False;
  for var I: Integer:= AFirst + 1 to Last do Derefs:= Derefs or (Tok(I) = TOK_DEREF);
  case N.Kind of
    nkValue: Result:= if Derefs then TReach.Anything else FreshReach;
    nkAlias:
      if Last = AFirst then Result:= FreshReach
      else
      begin
        Result:= ReachOfName(T);
        if (LastWord > AFirst) and not Result.IsForeign and Derefs then Result.Unknown:= True;
      end;
    nkGlobal: Result.GlobalState:= True;
  else
    Result:= RootReach(T, False, False, Scalar);
  end;
  Result.OuterFrame:= Result.OuterFrame or N.IsOuter;
end;

{ The memory the pointer expression points into; a number used as an address is anything. }
function TPointerBody.PointeeOf(AFirst, ALast: Integer): TReach;
begin
  var Scalar: Boolean;
  Result:= ExprReach(AFirst, ALast, True, Scalar);
  if Scalar then Result.Unknown:= True;
end;

{ `T(X):=`, `PByte(X)^:=`, `PByte(X)[1]:=`, `TBuf(X)[1]:=`. A pointer cast writes where X points; any other cast writes X
  itself, and where X points when X is a reference. }
function TPointerBody.CastWrite(AFirst, AClose, ALast: Integer): TReach;
begin
  if not FIsCast(Tok(AFirst)) then Exit(TReach.Anything);
  if (AClose < ALast) and (StartsStr('p', Tok(AFirst)) or (Tok(AClose + 1) = TOK_DEREF)) then
    Exit(PointeeOf(AFirst + 2, AClose - 1));
  Result:= AddressReach(AFirst + 2, AClose - 1);
  if (AClose < ALast) and (Info(Tok(AFirst + 2)).Kind = nkAlias) then Result.Join(PointeeOf(AFirst + 2, AClose - 1));
end;

{ `X[i]:=`, `X^:=`, `X^[i]:=`, `X.Y[i]:=`, `X.P^:=`. }
function TPointerBody.PathWrite(AFirst, ALast: Integer): TReach;
begin
  Result:= Default(TReach);
  var Derefs: Boolean:= False;    { a `^` past the first selector: what a member or an element points to }
  var Selects: Boolean:= False;
  var I: Integer:= AFirst + 1;
  while I <= ALast do
  begin
    if Tok(I) = TOK_DEREF then
    begin
      Derefs:= Derefs or (I > AFirst + 1);
      Selects:= True;
    end
    else if MatchStr(Tok(I), [TOK_SUB, TOK_OPEN]) then
    begin
      Selects:= Selects or (Tok(I) = TOK_SUB);
      I:= CloseOf(I);
    end;
    Inc(I);
  end;
  if not Selects then Exit;       { A.B:= has its own write ref }
  var Root: string:= Tok(AFirst);
  if Root = WORD_SELF then
  begin
    Result.OwnFields:= True;
    Exit;
  end;
  var N: TNameInfo:= Info(Root);
  case N.Kind of
    nkValue : Result.Unknown:= Derefs or (Tok(AFirst + 1) = TOK_DEREF);
    nkAlias :
      begin
        { `X[i]:=` after SetLength(X, ..) writes the routine's own copy }
        var IsSub: Boolean:= (Tok(AFirst + 1) = TOK_SUB) and (CloseOf(AFirst + 1) = ALast);
        if IsSub and IsOwned(FResized, Root, AFirst) then Exit;
        { `P^:=`, `P[i]:=` after New(P) / GetMem(P, ..) writes the new memory }
        if (IsSub or (AFirst + 1 = ALast)) and IsOwned(FAllotted, Root, AFirst) then Exit;
        Result:= if Derefs then Inside(ReachOfName(Root)) else ReachOfName(Root);
        { `P^[i]:=`: P^ may be an array assigned from somewhere else }
        if (Tok(AFirst + 1) = TOK_DEREF) and (AFirst + 1 < ALast) then Result.Join(ReachOfName(Root + TOK_DEREF));
      end;
    nkParam : Result.Params:= [N.Ordinal];
    nkSelf  : Result.OwnFields:= True;
    nkGlobal: Result.GlobalState:= True;
  else
    Result.Unknown:= True;
  end;
end;

function TPointerBody.WriteReach(AFirst, ALast: Integer): TReach;
begin
  Result:= Default(TReach);
  if Tok(AFirst) = TOK_AT then Inc(AFirst);
  if (AFirst >= ALast) or (Tok(ALast - 1) = TOK_DOT) then Exit;   { a name, or a member with its own ref }
  if Tok(AFirst) = TOK_OPEN then
  begin
    var Close: Integer:= CloseOf(AFirst);
    Exit(if Close >= ALast then WriteReach(AFirst + 1, ALast - 1) else PointeeOf(AFirst + 1, Close - 1));
  end;
  if not IsWordAt(AFirst) then Exit(TReach.Anything);
  Result:= if Tok(AFirst + 1) = TOK_OPEN then CastWrite(AFirst, CloseOf(AFirst + 1), ALast) else PathWrite(AFirst, ALast);
end;

{ `if Keys[S] = K then Exit(Names[S]); .. Names[S]:= R; Keys[S]:= K;`: before the write at token AWrite the routine
  answered from a table and looked into the one written. }
function TPointerBody.FillsCache(AWrite: Integer): Boolean;
begin
  var Answered: Boolean:= False;
  var LookedUp: Boolean:= False;
  for var I: Integer:= 0 to AWrite - 1 do
  begin
    if not IsWordAt(I) or (Tok(I - 1) = TOK_DOT) then Continue;
    var IsProbe: Boolean:= (Tok(I + 1) = TOK_DOT) and (Tok(I + 2) = 'trygetvalue');
    var IsSlot: Boolean:= (Tok(I + 1) = TOK_SUB) and (Tok(CloseOf(I + 1) + 1) <> TOK_ASSIGN);
    if IsProbe or (IsSlot and (Tok(I - 1) = TOK_OPEN) and (Tok(I - 2) = 'exit')) then Answered:= True;
    if (IsProbe or IsSlot) and (Tok(I) = Tok(AWrite)) then LookedUp:= True;
  end;
  Result:= Answered and LookedUp;
end;

function TPointerBody.Raises: Boolean;
begin
  Result:= False;
  for var T: TBodyToken in FToks do
    if (T.Text = WORD_RAISE) and not InSkippedLines(T.Line) then Exit(True);
end;

function TPointerBody.PointerWrites: TArray<TPointerWrite>;
begin
  Result:= nil;
  for var S: TSpan in FWrites do
  begin
    var W: TPointerWrite;
    W.Reach:= WriteReach(S.First, S.Last);
    { Seen[I]:= True in a nested routine: any variable of the enclosing routine in the designator counts as the target }
    for var I: Integer:= S.First to S.Last do
      if IsWordAt(I) and (Tok(I - 1) <> TOK_DOT) and Info(Tok(I)).IsOuter then W.Reach.OuterFrame:= True;
    if not (W.Reach.IsForeign or W.Reach.OuterFrame) then Continue;
    W.Line:= FToks[S.First].Line;
    W.Text:= TextOf(S.First, S.Last);
    W.IsCacheFill:= FillsCache(S.First);
    Result:= Result + [W];
  end;
end;

end.
