unit DRagLint.V290.NewaCalls;

{ The routines of a project whose every call is known, each with all its calls: what stands around the call and which literals it passes.
  For rules that say "no caller" or "every caller".

  A routine is LEFT OUT as soon as one use of it is not a plain call that the index bound to it with certainty:
    * it can be reached another way: virtual, message, published, external, exported, a calling convention for a foreign caller, part of an
      interface, the accessor of a property, taken as a value (`@F`, an event), looked up by name (MethodAddress);
    * it is generic, or a method of a generic type: a call that names the type argument has no row in the index;
    * a call with its name could not be bound to anything, or stands in a branch of a conditional directive that this index did not compile;
    * the file of a call changed since it was indexed;
    * the index is one of a package, or of a folder without a program, and the routine can be seen from outside;
    * it has the name of a routine of the RTL or of Windows, and stands in for it;
    * only automated tests call it, and it is no part of a test: what they do with it says nothing about the program;
    * another program lists the unit and names the routine, or its index cannot be asked. }

interface

uses
  System.Generics.Collections
  , DRagLint.V151.Api
  ;

type
  /// <summary>What an argument of a call is.</summary>
  TArgumentKind = (akOther, akLiteral, akName);

  /// <summary>One argument of a call.</summary>
  TCallArgument = record
    Kind: TArgumentKind;
    /// <summary>A literal in one spelling (numbers and True / False / nil in lower case); a plain name in lower case; else ''.</summary>
    Text: string;
  end;

  /// <summary>One call.</summary>
  TKnownCall = record
    Path: string;
    Line: Integer;
    /// <summary>Symbol id of the routine that holds the call; 0 in an initialization section.</summary>
    CallerId: Int64;
    /// <summary>True when the call is a statement of its own: nobody looks at the result.</summary>
    IsStatement: Boolean;
    Arguments: TArray<TCallArgument>;
  end;

  /// <summary>One parameter in a stored signature.</summary>
  TKnownParameter = record
    Name: string;
    TypeName: string;
    /// <summary>The default value as TCallArgument.Text; '' when there is none.</summary>
    Default: string;
    /// <summary>True for var and out.</summary>
    IsByRef: Boolean;
    /// <summary>True when it is declared together with others, X, Y: Integer.</summary>
    IsGrouped: Boolean;
  end;

  /// <summary>One routine with all its calls.</summary>
  /// <remarks>Owned by TKnownCalls.</remarks>
  TKnownRoutine = class
  strict private
    FId: Int64;
    FName: string;
    FShown: string;
    FPath: string;
    FLine: Integer;
    FCol: Integer;
    FSignature: string;
    FOwner: string;
    FOwnerIsClass: Boolean;
    FCalls: TArray<TKnownCall>;
    FIsOfTest: Boolean;
    FIsDoubtful: Boolean;
  public
    /// <summary>The calls in file and line order.</summary>
    property Calls: TArray<TKnownCall> read FCalls write FCalls;
    /// <summary>True when it is declared in a unit of an automated test.</summary>
    property IsOfTest: Boolean read FIsOfTest write FIsOfTest;
    /// <summary>Set while the index is read: one use is not a known call.</summary>
    property IsDoubtful: Boolean read FIsDoubtful write FIsDoubtful;
    /// <summary>Creates the row.</summary>
    /// <param name="ARow">The columns of the query in TKnownCalls, in its order.</param>
    constructor Create(const ARow: TArray<string>);
    /// <summary>The parameters in order.</summary>
    /// <returns>nil for a routine without parameters.</returns>
    function Parameters: TArray<TKnownParameter>;
    /// <summary>The type of the result, as written.</summary>
    /// <returns>'' for a procedure or a constructor.</returns>
    function ResultType: string;
    /// <summary>The first calls as `Unit.pas:12, Other.pas:40 and 3 more`.</summary>
    /// <returns>Up to three places.</returns>
    function PlacesText: string;
    property Id: Int64 read FId;
    property Name: string read FName;
    /// <summary>Name with its class, without the unit.</summary>
    property Shown: string read FShown;
    /// <summary>Place of the declaration.</summary>
    property Path: string read FPath;
    property Line: Integer read FLine;
    property Col: Integer read FCol;
    property Signature: string read FSignature;
    /// <summary>Name of the class, record or unit that declares it.</summary>
    property Owner: string read FOwner;
    property OwnerIsClass: Boolean read FOwnerIsClass;
  end;

  /// <summary>Reads the calls of a project once.</summary>
  /// <remarks>Not thread-safe. Empties the parse cache while it reads.</remarks>
  TKnownCalls = class
  strict private
    type
      TPlace = record
        Line, Col: Integer;
        Caller: Int64;
        Routine: TKnownRoutine;
      end;
      TDoubt = record
        Key: string;
        Name: string;
        Receiver: string;
        Id: Int64;
      end;
  strict private
    FCtx: TV151ProjectCtx;
    FById: TObjectDictionary<Int64, TKnownRoutine>;
    FByName: TObjectDictionary<string, TList<TKnownRoutine>>;
    FPlaces: TObjectDictionary<string, TList<TPlace>>;
    FTypes: TDictionary<string, Boolean>;
    FTests: TDictionary<string, Boolean>;
    procedure LoadRoutines;
    procedure LoadPlaces;
    procedure AddPlace(const ARow: TArray<string>);
    function SetsOwnResult(const ARow: TArray<string>): Boolean;
    function IsDoubt(const ARow: TArray<string>; out AId: Int64): Boolean;
    procedure DoubtRows(const ADoubts: TList<TDoubt>; const ACertain: TDictionary<string, Boolean>);
    procedure DoubtName(const AName, AReceiver: string);
    procedure DoubtLookups;
    class procedure ReadFile(const APath: string; APlaces: TList<TPlace>); static;
    function IsType(const AName: string): Boolean;
    function IsStandIn(ARoutine: TKnownRoutine): Boolean;
    function IsTest(const APath: string): Boolean;
    function OnlyTestsCall(ARoutine: TKnownRoutine): Boolean;
    procedure DoubtInactive(const APath: string);
  public
    /// <summary>Reads the routines of the files the run lints, and every call of them.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    constructor Create(const ACtx: TV151ProjectCtx);
    destructor Destroy; override;
    /// <summary>The routines with at least one call and no doubtful use.</summary>
    /// <returns>Sorted by file and line; owned by this object.</returns>
    function Routines: TArray<TKnownRoutine>;
    /// <summary>Whether another routine beside this one has a parameter of the same name.</summary>
    /// <param name="ARoutine">A row of Routines.</param>
    /// <param name="AParameter">Name of one of its parameters.</param>
    /// <returns>True for a family of routines with one shape, such as ReadString and ReadInteger with a Section each.</returns>
    function SharesParameter(ARoutine: TKnownRoutine; const AParameter: string): Boolean;
    /// <summary>Whether this routine wraps a routine of the RTL or of Windows and took the parameter over from its heading.</summary>
    /// <param name="ARoutine">A row of Routines.</param>
    /// <param name="AParameter">Name of one of its parameters.</param>
    /// <returns>True when it calls a library routine whose name is part of its own (RegOpenKeyExView calls RegOpenKeyEx) and which
    /// has a parameter of this name. False without a library index.</returns>
    function RepeatsLibraryParameter(ARoutine: TKnownRoutine; const AParameter: string): Boolean;
    /// <summary>Keeps the routines that no other program contradicts which lists their unit.</summary>
    /// <param name="ARule">The rule that asks, for the note about indexes that could not be asked.</param>
    /// <param name="ARoutines">Rows of Routines.</param>
    /// <returns>The kept rows in the same order.</returns>
    function WithoutOtherUsers(const ARule: string; const ARoutines: TArray<TKnownRoutine>): TArray<TKnownRoutine>;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.IOUtils
  , System.Generics.Defaults
  , TreeSitter
  , DRagLint.Core.Encoding
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Diagnostics.TestUnits
  , DRagLint.Lint.SharedScope
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V270.CallPaths
  , DRagLint.V270.Support
  ;

const
  DOT = '.';
  TEST = 'test';
  TESTS = 'tests';
  SCOPE_RTL = 'System.';
  SCOPE_WINDOWS = 'Winapi.';
  SHOWN_PLACES = 3;
  DIRECTIVE_MARK = '{$IF';
  DIRECTIVE_MARK_OLD = '(*$IF';
  KIND_WRITE = 'write';
  CERTAIN = 'certain';
  AMBIGUOUS = 'ambiguous';
  N_IF_VALUE = 'exprIf';
  N_INHERITED = 'inherited';
  BODY_FIELDS: array[0..2] of string = ('then', 'else', V210_F_BODY);
  LITERALS: array[0..4] of string = ('literalString', 'literalNumber', 'kTrue', 'kFalse', 'kNil');
  OWNER_CLASSES: array[0..2] of string = ('class', 'record', 'object');
  WORD_VAR = 'var';
  WORD_OUT = 'out';
  WORD_CONST = 'const';

  { routines with a body that only calls by their name can reach }
  ROUTINE_NAMES = 's.impl_start_line > 0 AND s.kind IN (''procedure'', ''function'', ''method'', ''constructor'')';
  SQL_ROUTINES =
    'SELECT s.id, s.name, s.qualified_name, f.path, s.start_line, s.start_col, COALESCE(s.signature, ''''), COALESCE(p.name, ''''), COALESCE(p.kind, '''') ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id ' +
    'WHERE ' + ROUTINE_NAMES + ' AND COALESCE(s.is_virtual, 0) = 0 AND COALESCE(s.modifiers, '''') NOT LIKE ''%published%'' ' +
    'AND COALESCE(s.modifiers, '''') NOT LIKE ''%message%'' ' +
    'AND NOT EXISTS (SELECT 1 FROM dispatch_edges d WHERE d.impl_symbol_id = s.id) ' +
    'AND NOT EXISTS (SELECT 1 FROM dispatch_edges d WHERE d.base_symbol_id = s.id) ' +
    'AND COALESCE(s.generic_params, '''') = '''' AND COALESCE(p.generic_params, '''') = ''''';
  { in a package or a library folder everything the interface section shows has users nobody knows }
  SQL_HIDDEN_ONLY = ' AND (COALESCE(s.section, ''implementation'') = ''implementation'' OR COALESCE(s.modifiers, '''') LIKE ''%private%'')';
  SQL_TYPES = 'SELECT DISTINCT name FROM symbols WHERE kind IN (''class'', ''record'')';
  SQL_OPEN_ENDED = 'SELECT 1 WHERE EXISTS (SELECT 1 FROM symbols WHERE kind = ''package'') OR NOT EXISTS (SELECT 1 FROM symbols WHERE kind = ''program'')';
  SQL_DIRECTIVES = 'SELECT s.id, s.directives FROM symbols s WHERE ' + ROUTINE_NAMES + ' AND COALESCE(s.directives, '''') <> ''''';
  FOREIGN: array[0..10] of string = ('virtual', 'dynamic', 'override', 'abstract', 'message', 'external', 'export', 'stdcall', 'cdecl', 'safecall',
    'winapi');
  U_PATH = 0;  { the columns of SQL_USES }
  U_KIND = 1;
  U_NAME = 2;
  U_LINE = 3;
  U_COL = 4;
  U_RECEIVER = 5;
  U_SYMBOL = 6;
  U_EXTERNAL = 7;
  U_TARGET = 8;
  U_CONFIDENCE = 9;
  U_EDGE = 10;
  U_CALLER = 11;
  SQL_USES =
    'SELECT f.path, r.kind, r.name_text, r.start_line, r.start_col, COALESCE(r.receiver_text, ''''), COALESCE(r.symbol_id, 0), ' +
    'COALESCE(r.external_target, '''') || COALESCE(r.external_kind, ''''), COALESCE(ce.target_symbol_id, 0), COALESCE(ce.confidence, ''''), ' +
    'COALESCE(ce.edge_kind, ''''), COALESCE(r.enclosing_symbol_id, 0) FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'WHERE r.name_text COLLATE NOCASE IN (SELECT s.name FROM symbols s WHERE ' + ROUTINE_NAMES + ') ' +
    'AND r.kind NOT IN (''type_use'', ''handle'', ''handle-all'', ''raise'', ''attribute'', ''record-field'')';
  SQL_SOURCES = 'SELECT path FROM files WHERE path LIKE ''%.pas'' OR path LIKE ''%.dpr'' OR path LIKE ''%.dpk'' OR path LIKE ''%.inc''';
  SQL_SAME_PARAMETER = 'SELECT 1 FROM symbols p JOIN symbols r ON r.id = p.parent_id WHERE p.kind = ''param'' AND p.name = ''%0:s'' COLLATE NOCASE ' +
    'AND r.id <> %1:d AND r.parent_id = (SELECT parent_id FROM symbols WHERE id = %1:d) LIMIT 1';
  SQL_CALLED_NAMES = 'SELECT DISTINCT name_text FROM refs WHERE kind = ''call'' AND enclosing_symbol_id = %d';
  SQL_LOOKUPS = 'SELECT DISTINCT value FROM call_literal_args WHERE callee_name COLLATE NOCASE IN (''MethodAddress'', ''GetMethod'', ''GetMethods'', ''GetProcAddress'')';

{ ---------- small readers ---------- }

{ True when nobody takes the value of ANode: it is a statement, or the one statement of a branch or a loop. }
function IsOwnStatement(const ANode: TTSNode): Boolean;
begin
  var LUp: TTSNode:= ANode.Parent;
  if LUp.IsNull then Exit(False);
  if LUp.NodeType = V210_STATEMENT then Exit(True);
  if LUp.NodeType = N_IF_VALUE then Exit(False);
  for var LField: string in BODY_FIELDS do
    if V210Same(LUp.ChildByField(LField), ANode) then Exit(True);
  Result:= False;
end;

function NodeText(const ASource: TBytes; const ANode: TTSNode): string;
begin
  Result:= TEncoding.UTF8.GetString(ASource, ANode.StartByte, ANode.EndByte - ANode.StartByte);
end;

{ One spelling for equal literals: strings as written, everything else in lower case. }
function LiteralSpelling(const AText: string): string;
begin
  Result:= if AText.StartsWith('''') or AText.StartsWith('#') then AText else LowerCase(AText);
end;

function ArgumentOf(const ASource: TBytes; const ANode: TTSNode): TCallArgument;
begin
  Result.Kind:= akOther;
  Result.Text:= '';
  var LNode: TTSNode:= V210Unwrap(ANode);
  var LIsLiteral: Boolean:= MatchStr(LNode.NodeType, LITERALS);
  if (LNode.NodeType = V210_UNARY) and (LNode.NamedChildCount > 0) then
    LIsLiteral:= LNode.NamedChild(Integer(LNode.NamedChildCount) - 1).NodeType = LITERALS[1];
  if LIsLiteral then
  begin
    Result.Kind:= akLiteral;
    Result.Text:= LiteralSpelling(NodeText(ASource, LNode));
  end
  else if LNode.NodeType = V210_IDENT then
  begin
    Result.Kind:= akName;
    Result.Text:= LowerCase(NodeText(ASource, LNode));
  end;
end;

{ Fills what the tree says about the call whose name is AIdent. }
procedure ReadCall(const ASource: TBytes; const AIdent: TTSNode; var ACall: TKnownCall);
begin
  var LNode: TTSNode:= AIdent;
  var LUp: TTSNode:= LNode.Parent;
  if (not LUp.IsNull) and (LUp.NodeType = V210_DOT) and V210Same(LUp.ChildByField(V210_F_RHS), LNode) then
  begin
    LNode:= LUp;
    LUp:= LNode.Parent;
  end;
  if (not LUp.IsNull) and (LUp.NodeType = N_INHERITED) then
  begin
    LNode:= LUp;
    LUp:= LNode.Parent;
  end;
  if (not LUp.IsNull) and (LUp.NodeType = V210_CALL) and V210Same(LUp.ChildByField(V210_F_ENTITY), LNode) then
  begin
    LNode:= LUp;
    for var LArgument: TTSNode in V210Args(LNode) do ACall.Arguments:= ACall.Arguments + [ArgumentOf(ASource, LArgument)];
  end;
  ACall.IsStatement:= IsOwnStatement(LNode);
end;

{ Splits at ADelimiter outside strings, parentheses, brackets and angle brackets. }
function SplitTop(const AText: string; ADelimiter: Char): TArray<string>;
begin
  Result:= nil;
  var LDepth: Integer:= 0;
  var LInString: Boolean:= False;
  var LFrom: Integer:= 1;
  for var I: Integer:= 1 to Length(AText) do
  begin
    if AText[I] = '''' then LInString:= not LInString;
    if LInString then Continue;
    if (AText[I] = ADelimiter) and (LDepth = 0) then
    begin
      Result:= Result + [Copy(AText, LFrom, I - LFrom)];
      LFrom:= I + 1;
    end
    else if CharInSet(AText[I], ['(', '[', '<']) then Inc(LDepth)
    else if CharInSet(AText[I], [')', ']', '>']) then Dec(LDepth);
  end;
  Result:= Result + [Copy(AText, LFrom, MaxInt)];
end;

{ The text between the first parenthesis of a signature and its partner. }
function ParameterText(const ASignature: string): string;
begin
  Result:= '';
  if not TrimLeft(ASignature).StartsWith('(') then Exit;
  var LText: string:= Copy(TrimLeft(ASignature), 2, MaxInt);
  Result:= SplitTop(LText, ')')[0];
end;

{ ---------- TKnownRoutine ---------- }

constructor TKnownRoutine.Create(const ARow: TArray<string>);
const
  C_ID = 0;
  C_NAME = 1;
  C_QNAME = 2;
  C_PATH = 3;
  C_LINE = 4;
  C_COL = 5;
  C_SIGNATURE = 6;
  C_OWNER = 7;
  C_OWNER_KIND = 8;
begin
  inherited Create;
  FId:= StrToInt64(ARow[C_ID]);
  FName:= ARow[C_NAME];
  FPath:= ARow[C_PATH];
  FLine:= StrToInt(ARow[C_LINE]);
  FCol:= StrToInt(ARow[C_COL]);
  FSignature:= ARow[C_SIGNATURE];
  FOwner:= ARow[C_OWNER];
  FOwnerIsClass:= MatchText(ARow[C_OWNER_KIND], OWNER_CLASSES);
  FShown:= if FOwnerIsClass then FOwner + DOT + FName else FName;
end;

function ParametersOf(const ASignature: string): TArray<TKnownParameter>;
begin
  Result:= nil;
  var LText: string:= ParameterText(ASignature);
  if Trim(LText) = '' then Exit;
  for var LGroup: string in SplitTop(LText, ';') do
  begin
    var LParameter: TKnownParameter:= Default(TKnownParameter);
    var LSides: TArray<string>:= SplitTop(LGroup, ':');
    if Length(LSides) > 1 then
    begin
      var LType: TArray<string>:= SplitTop(LSides[1], '=');
      LParameter.TypeName:= Trim(LType[0]);
      if Length(LType) > 1 then LParameter.Default:= LiteralSpelling(Trim(LType[1]));
    end;
    var LNames: string:= Trim(LSides[0]);
    if LNames.StartsWith('[') and LNames.Contains(']') then LNames:= Trim(Copy(LNames, Pos(']', LNames) + 1, MaxInt));
    var LFirst: string:= if LNames.Contains(' ') then Copy(LNames, 1, Pos(' ', LNames) - 1) else '';
    LParameter.IsByRef:= MatchText(LFirst, [WORD_VAR, WORD_OUT]);
    if LParameter.IsByRef or SameText(LFirst, WORD_CONST) then LNames:= Copy(LNames, Length(LFirst) + 1, MaxInt);
    LParameter.IsGrouped:= LNames.Contains(',');
    for var LName: string in LNames.Split([',']) do
    begin
      LParameter.Name:= Trim(LName);
      Result:= Result + [LParameter];
    end;
  end;
end;

function TKnownRoutine.Parameters: TArray<TKnownParameter>;
begin
  Result:= ParametersOf(FSignature);
end;

function TKnownRoutine.ResultType: string;
begin
  var LText: string:= Trim(FSignature).TrimRight([';']);
  var LCut: Integer:= LastDelimiter(':)', LText);
  Result:= if (LCut = 0) or (LText[LCut] <> ':') then '' else Trim(Copy(LText, LCut + 1, MaxInt));
end;

function TKnownRoutine.PlacesText: string;
begin
  var LPlaces: TArray<string>:= nil;
  for var LCall: TKnownCall in Copy(FCalls, 0, SHOWN_PLACES) do LPlaces:= LPlaces + [Format('%s:%d', [ExtractFileName(LCall.Path), LCall.Line])];
  Result:= string.Join(', ', LPlaces);
  if Length(FCalls) > SHOWN_PLACES then Result:= Format('%s and %d more', [Result, Length(FCalls) - SHOWN_PLACES]);
end;

{ ---------- TKnownCalls ---------- }

constructor TKnownCalls.Create(const ACtx: TV151ProjectCtx);
begin
  inherited Create;
  FCtx:= ACtx;
  FById:= TObjectDictionary<Int64, TKnownRoutine>.Create([doOwnsValues]);
  FByName:= TObjectDictionary<string, TList<TKnownRoutine>>.Create([doOwnsValues]);
  FPlaces:= TObjectDictionary<string, TList<TPlace>>.Create([doOwnsValues]);
  FTypes:= TDictionary<string, Boolean>.Create;
  FTests:= TDictionary<string, Boolean>.Create;
  PathQuery(FCtx, SQL_TYPES, procedure(ARow: TArray<string>) begin FTypes.AddOrSetValue(LowerCase(ARow[0]), True); end);
  LoadRoutines;
  if FById.Count = 0 then Exit;
  LoadPlaces;
  DoubtLookups;
  for var LFile: TPair<string, TList<TPlace>> in FPlaces do
  begin
    ReadFile(LFile.Key, LFile.Value);
    TAstParseCache.Clear;  { one tree at a time }
  end;
  PathQuery(FCtx, SQL_SOURCES, procedure(ARow: TArray<string>) begin DoubtInactive(ARow[0]); end);
  TAstParseCache.Clear;
end;

destructor TKnownCalls.Destroy;
begin
  FTests.Free;
  FTypes.Free;
  FPlaces.Free;
  FByName.Free;
  FById.Free;
  inherited Destroy;
end;

procedure TKnownCalls.LoadRoutines;
var
  LIsOpenEnded: Boolean;
  LRoutine: TKnownRoutine;
begin
  LIsOpenEnded:= False;
  PathQuery(FCtx, SQL_OPEN_ENDED, procedure(ARow: TArray<string>) begin LIsOpenEnded:= True; end);
  var LFiles: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    for var LPath: string in FCtx.FilePaths do LFiles.AddOrSetValue(LowerCase(LPath), True);
    PathQuery(FCtx, SQL_ROUTINES + (if LIsOpenEnded then SQL_HIDDEN_ONLY else ''),
      procedure(ARow: TArray<string>)
      begin
        LRoutine:= TKnownRoutine.Create(ARow);
        FById.AddOrSetValue(LRoutine.Id, LRoutine);
        LRoutine.IsDoubtful:= not LFiles.ContainsKey(LowerCase(LRoutine.Path));
      end);
  finally
    LFiles.Free;
  end;
  PathQuery(FCtx, SQL_DIRECTIVES,
    procedure(ARow: TArray<string>)
    begin
      if not FById.TryGetValue(StrToInt64(ARow[0]), LRoutine) then Exit;
      for var LWord: string in ARow[1].Split([' ']) do
        if MatchText(LWord, FOREIGN) then LRoutine.IsDoubtful:= True;
    end);
  for var LEach: TKnownRoutine in FById.Values do
  begin
    var LList: TList<TKnownRoutine>;
    if not FByName.TryGetValue(LowerCase(LEach.Name), LList) then
    begin
      LList:= TList<TKnownRoutine>.Create;
      FByName.Add(LowerCase(LEach.Name), LList);
    end;
    LList.Add(LEach);
  end;
end;

{ A class or record of the project or of the library. }
function TKnownCalls.IsType(const AName: string): Boolean;
begin
  if FTypes.TryGetValue(LowerCase(AName), Result) then Exit;
  Result:= (FCtx.LibStore <> nil) and (FCtx.LibStore.FindSymbolsByNameOfKinds(AName, [skClass, skRecord]) <> nil);
  FTypes.Add(LowerCase(AName), Result);
end;

{ A name with a receiver is no plain routine, unless the receiver is its unit. A name behind inherited or behind another type of the
  project, not bound: the member belongs to an ancestor outside the project. }
procedure TKnownCalls.DoubtName(const AName, AReceiver: string);
begin
  var LList: TList<TKnownRoutine>;
  if not FByName.TryGetValue(LowerCase(AName), LList) then Exit;
  if SameText(AReceiver, N_INHERITED) then Exit;
  var LIsType: Boolean:= IsType(AReceiver);
  for var LRoutine: TKnownRoutine in LList do
    if LRoutine.OwnerIsClass and not LIsType or (AReceiver = '') or SameText(AReceiver, LRoutine.Owner) then LRoutine.IsDoubtful:= True;
end;

{ A call gives one row that is bound and, beside it, rows for the same name that are not: those say nothing. }
procedure TKnownCalls.DoubtRows(const ADoubts: TList<TDoubt>; const ACertain: TDictionary<string, Boolean>);
begin
  for var LDoubt: TDoubt in ADoubts do
  begin
    if ACertain.ContainsKey(LDoubt.Key) then Continue;
    var LRoutine: TKnownRoutine;
    if (LDoubt.Id <> 0) and FById.TryGetValue(LDoubt.Id, LRoutine) then LRoutine.IsDoubtful:= True
    else DoubtName(LDoubt.Name, LDoubt.Receiver);
  end;
end;

{ A bound use of a routine under judgement: a call to read later, or its address, which means calls nobody sees. }
procedure TKnownCalls.AddPlace(const ARow: TArray<string>);
begin
  var LPlace: TPlace;
  if not FById.TryGetValue(StrToInt64(ARow[U_TARGET]), LPlace.Routine) then Exit;
  if ARow[U_EDGE] <> '' then
  begin
    LPlace.Routine.IsDoubtful:= True;
    Exit;
  end;
  LPlace.Line:= StrToInt(ARow[U_LINE]);
  LPlace.Col:= StrToInt(ARow[U_COL]);
  LPlace.Caller:= StrToInt64(ARow[U_CALLER]);
  var LList: TList<TPlace>;
  if not FPlaces.TryGetValue(ARow[U_PATH], LList) then
  begin
    LList:= TList<TPlace>.Create;
    FPlaces.Add(ARow[U_PATH], LList);
  end;
  LList.Add(LPlace);
end;

{ F := 1 inside F sets its result. }
function TKnownCalls.SetsOwnResult(const ARow: TArray<string>): Boolean;
begin
  var LRoutine: TKnownRoutine;
  Result:= (ARow[U_KIND] = KIND_WRITE) and FById.TryGetValue(StrToInt64(ARow[U_CALLER]), LRoutine) and SameText(LRoutine.Name, ARow[U_NAME]);
end;

{ True for a use that may be one of a routine under judgement. AId is that routine when the row names it, else 0. }
function TKnownCalls.IsDoubt(const ARow: TArray<string>; out AId: Int64): Boolean;
begin
  AId:= 0;
  var LIsAmbiguous: Boolean:= ARow[U_CONFIDENCE] = AMBIGUOUS;
  if SetsOwnResult(ARow) or not LIsAmbiguous and (ARow[U_EXTERNAL] <> '') then Exit(False);
  if not LIsAmbiguous then AId:= StrToInt64(ARow[U_SYMBOL]);
  Result:= (AId = 0) or FById.ContainsKey(AId);
end;

procedure TKnownCalls.LoadPlaces;
var
  LCertain: TDictionary<string, Boolean>;
  LDoubts: TList<TDoubt>;
begin
  LCertain:= TDictionary<string, Boolean>.Create;
  LDoubts:= TList<TDoubt>.Create;
  try
    PathQuery(FCtx, SQL_USES,
      procedure(ARow: TArray<string>)
      var
        LDoubt: TDoubt;
      begin
        LDoubt.Key:= LowerCase(ARow[U_PATH]) + '|' + ARow[U_LINE] + '|' + ARow[U_COL];
        if ARow[U_CONFIDENCE] = CERTAIN then
        begin
          LCertain.AddOrSetValue(LDoubt.Key, True);
          AddPlace(ARow);
        end
        else if IsDoubt(ARow, LDoubt.Id) then
        begin
          LDoubt.Name:= ARow[U_NAME];
          LDoubt.Receiver:= ARow[U_RECEIVER];
          LDoubts.Add(LDoubt);
        end;
      end);
    DoubtRows(LDoubts, LCertain);
  finally
    LDoubts.Free;
    LCertain.Free;
  end;
end;
procedure TKnownCalls.DoubtLookups;
begin
  PathQuery(FCtx, SQL_LOOKUPS, procedure(ARow: TArray<string>) begin DoubtName(ARow[0], ''); end);
end;

{ Reads the calls that stand in one file. A place the tree does not have makes its routine doubtful. }
class procedure TKnownCalls.ReadFile(const APath: string; APlaces: TList<TPlace>);
var
  LWanted: TDictionary<Int64, Integer>;
  LSource: TBytes;

  function KeyOf(ALine, ACol: Integer): Int64;
  begin
    Result:= (Int64(ALine) shl 32) or ACol;
  end;

  procedure Walk(const ANode: TTSNode);
  begin
    if ANode.NodeType = V210_IDENT then
    begin
      var LAt: Integer;
      var LKey: Int64:= KeyOf(Integer(ANode.StartPoint.Row) + 1, TAstParseCache.CharCol(APath, ANode.StartPoint));
      if not LWanted.TryGetValue(LKey, LAt) then Exit;
      LWanted.Remove(LKey);
      var LCall: TKnownCall:= Default(TKnownCall);
      LCall.Path:= APath;
      LCall.Line:= APlaces[LAt].Line;
      LCall.CallerId:= APlaces[LAt].Caller;
      ReadCall(LSource, ANode, LCall);
      APlaces[LAt].Routine.Calls:= APlaces[LAt].Routine.Calls + [LCall];
      Exit;
    end;
    for var I: Integer:= 0 to Integer(ANode.NamedChildCount) - 1 do Walk(ANode.NamedChild(I));
  end;

begin
  LWanted:= TDictionary<Int64, Integer>.Create;
  try
    for var I: Integer:= 0 to APlaces.Count - 1 do
      if not APlaces[I].Routine.IsDoubtful then LWanted.AddOrSetValue(KeyOf(APlaces[I].Line, APlaces[I].Col), I);
    if LWanted.Count = 0 then Exit;
    var LParsed: TParsedFile:= TAstParseCache.Get(APath);
    if LParsed.Tree <> nil then
    begin
      LSource:= LParsed.Src;
      Walk(LParsed.Tree.RootNode);
    end;
    for var LAt: Integer in LWanted.Values do APlaces[LAt].Routine.IsDoubtful:= True;
  finally
    LWanted.Free;
  end;
end;

{ Another build may use a routine in a branch that this index did not compile. }
procedure TKnownCalls.DoubtInactive(const APath: string);
begin
  if not TFile.Exists(APath) then Exit;
  var LText: string:= UpperCase(TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(APath)));
  if not (LText.Contains(DIRECTIVE_MARK) or LText.Contains(DIRECTIVE_MARK_OLD)) then Exit;
  for var LWord: string in WordsOf(TAstParseCache.InactiveText(APath, 1, MaxInt)) do DoubtName(LWord, '');
  TAstParseCache.Clear;
end;

{ OrderTests, Test.Orders: a program that tests without a framework names its units so. }
function IsNamedTest(const APath: string): Boolean;
begin
  var LParts: TArray<string>:= LowerCase(TPath.GetFileNameWithoutExtension(APath)).Split([DOT]);
  Result:= LParts[0].StartsWith(TEST) or LParts[High(LParts)].EndsWith(TEST) or LParts[High(LParts)].EndsWith(TESTS);
end;

{ Declared by the RTL or by a Windows unit. }
function IsOfSystem(const ASymbol: TSymbol): Boolean;
begin
  Result:= StartsText(SCOPE_RTL, ASymbol.QualifiedName) or StartsText(SCOPE_WINDOWS, ASymbol.QualifiedName);
end;

{ A plain routine with the name of one of the RTL stands in for it, and keeps its heading. }
function TKnownCalls.IsStandIn(ARoutine: TKnownRoutine): Boolean;
begin
  Result:= False;
  if (FCtx.LibStore = nil) or ARoutine.OwnerIsClass then Exit;
  for var LSymbol: TSymbol in FCtx.LibStore.FindSymbolsByNameOfKinds(ARoutine.Name, [skFunction, skProcedure]) do
    if IsOfSystem(LSymbol) then Exit(True);
end;

function TKnownCalls.IsTest(const APath: string): Boolean;
begin
  if FTests.TryGetValue(LowerCase(APath), Result) then Exit;
  Result:= TFile.Exists(APath) and (IsNamedTest(APath) or IsTestSource(TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(APath))));
  FTests.Add(LowerCase(APath), Result);
end;

function TKnownCalls.OnlyTestsCall(ARoutine: TKnownRoutine): Boolean;
begin
  ARoutine.IsOfTest:= IsTest(ARoutine.Path);
  if ARoutine.IsOfTest then Exit(False);
  for var LCall: TKnownCall in ARoutine.Calls do
    if not IsTest(LCall.Path) then Exit(False);
  Result:= True;
end;

function TKnownCalls.Routines: TArray<TKnownRoutine>;
begin
  var LOut: TList<TKnownRoutine>:= TList<TKnownRoutine>.Create;
  try
    for var LRoutine: TKnownRoutine in FById.Values do
    begin
      if LRoutine.IsDoubtful or (LRoutine.Calls = nil) or OnlyTestsCall(LRoutine) or IsStandIn(LRoutine) then Continue;
      var LCalls: TArray<TKnownCall>:= LRoutine.Calls;
      TArray.Sort<TKnownCall>(LCalls, TComparer<TKnownCall>.Construct(
        function(const ALeft, ARight: TKnownCall): Integer
        begin
          Result:= CompareText(ALeft.Path, ARight.Path);
          if Result = 0 then Result:= ALeft.Line - ARight.Line;
        end));
      LRoutine.Calls:= LCalls;
      LOut.Add(LRoutine);
    end;
    LOut.Sort(TComparer<TKnownRoutine>.Construct(
      function(const ALeft, ARight: TKnownRoutine): Integer
      begin
        Result:= CompareText(ALeft.Path, ARight.Path);
        if Result = 0 then Result:= ALeft.Line - ARight.Line;
      end));
    Result:= LOut.ToArray;
  finally
    LOut.Free;
  end;
end;

function TKnownCalls.RepeatsLibraryParameter(ARoutine: TKnownRoutine; const AParameter: string): Boolean;
var
  LNames: TArray<string>;
begin
  Result:= False;
  if FCtx.LibStore = nil then Exit;
  LNames:= nil;
  PathQuery(FCtx, Format(SQL_CALLED_NAMES, [ARoutine.Id]), procedure(ARow: TArray<string>) begin LNames:= LNames + [ARow[0]]; end);
  for var LName: string in LNames do
  begin
    if not ContainsText(ARoutine.Name, LName) then Continue;
    for var LSymbol: TSymbol in FCtx.LibStore.FindSymbolsByNameOfKinds(LName, [skFunction, skProcedure]) do
      if IsOfSystem(LSymbol) then
        for var LParameter: TKnownParameter in ParametersOf(LSymbol.Signature) do
          if SameText(LParameter.Name, AParameter) then Exit(True);
  end;
end;

function TKnownCalls.SharesParameter(ARoutine: TKnownRoutine; const AParameter: string): Boolean;
var
  LFound: Boolean;
begin
  LFound:= False;
  PathQuery(FCtx, Format(SQL_SAME_PARAMETER, [AParameter, ARoutine.Id]), procedure(ARow: TArray<string>) begin LFound:= True; end);
  Result:= LFound;
end;

function TKnownCalls.WithoutOtherUsers(const ARule: string; const ARoutines: TArray<TKnownRoutine>): TArray<TKnownRoutine>;
begin
  Result:= nil;
  if ARoutines = nil then Exit;
  var LNames: TArray<string>:= nil;
  for var LRoutine: TKnownRoutine in ARoutines do LNames:= LNames + [LowerCase(LRoutine.Name)];
  var LRefs: TSiblingRefsByName:= TSiblingRefsByName.Create(LNames);
  var LShared: TSharedScope:= TSharedScope.Create(FCtx.Store, FCtx.SiblingStore, FCtx.SiblingNames);
  var LOthers: TOtherPrograms:= TOtherPrograms.Create(FCtx.ProjectPath);
  try
    for var LRoutine: TKnownRoutine in ARoutines do
    begin
      var LName: string:= LowerCase(LRoutine.Name);
      var LPath: string:= LRoutine.Path;
      var LPrograms: string;
      { calls inside the shared unit itself are the calls this index knows }
      var LVerdict: TSharedVerdict:= LShared.Judge(LPath,
        function(const ASibling: ISymbolStore): Boolean
        begin
          Result:= False;
          for var LRef in LRefs.RefsNaming(ASibling, LName) do
            if FCtx.Store.FindFileIdByPath(ASibling.GetFilePath(LRef.FileId)) <= 0 then Exit(True);
        end, LPrograms);
      if LVerdict = svUndecided then NoteUndecidedSite(LPath, LRoutine.Line, ARule, LShared.Blocker);
      if (LVerdict = svNotShared) and (LOthers.Lists(LPath) <> '') then Continue;  { a program this run has no index of }
      if LVerdict not in [svUsedElsewhere, svUndecided] then Result:= Result + [LRoutine];
    end;
  finally
    LOthers.Free;
    LShared.Free;
    LRefs.Free;
  end;
end;

end.