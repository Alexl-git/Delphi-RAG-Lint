unit DRagLint.V270.Support;

{ What the 2.7 project rules (field-written-never-read, reset-misses-field, override-changes-default-param) share: read-only
  queries over the index file of a store, and the source text of an indexed file with its comments and strings blanked. }

interface

uses
  System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Where a whole word stands in a source file.</summary>
  TWordAt = record
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based column.</summary>
    Col: Integer;
    /// <summary>True when the word stands in a string literal or a compiler directive, not in code.</summary>
    InText: Boolean;
  end;

  /// <summary>The text of one source file, as read (ANSI) and with comments and string contents blanked.</summary>
  TSourceText = class
  private
    FRaw   : TArray<string>;
    FMasked: TArray<string>;
    FReadable: Boolean;
  public
    /// <summary>Reads the file. A file that cannot be read leaves Readable False and no lines.</summary>
    /// <param name="APath">Full path of the file.</param>
    constructor Create(const APath: string);
    /// <summary>Every whole-word place of AWord outside comments; a place in a string or a directive has InText set.</summary>
    /// <param name="AWord">The identifier, any case.</param>
    /// <returns>The places in reading order.</returns>
    function Places(const AWord: string): TArray<TWordAt>;
    /// <summary>The blanked lines AFrom..ATo (1-based, inclusive) joined with line feeds.</summary>
    /// <param name="AFrom">First line.</param>
    /// <param name="ATo">Last line; past the end it is cut.</param>
    /// <returns>'' when the range holds no line.</returns>
    function CodeOf(AFrom, ATo: Integer): string;
    /// <summary>The same lines as written, comments included.</summary>
    /// <param name="AFrom">First line.</param>
    /// <param name="ATo">Last line; past the end it is cut.</param>
    /// <returns>'' when the range holds no line.</returns>
    function RawOf(AFrom, ATo: Integer): string;
    /// <summary>False when the file could not be read.</summary>
    property Readable: Boolean read FReadable;
  end;

  /// <summary>Queries over one index and a cache of its source texts.</summary>
  /// <remarks>Holds the store it was created with; not thread-safe.</remarks>
  TIndexReader = class
  private
    FStore: ISymbolStore;
    FConn : TFDConnection;
    FTexts: TObjectDictionary<string, TSourceText>;
  public
    /// <summary>Attaches to a store.</summary>
    /// <param name="AStore">The index; nil or a store that is no SQLite file gives a reader with Ready = False.</param>
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>Whether the index can be queried.</summary>
    /// <returns>False without an SQLite store.</returns>
    function Ready: Boolean;
    /// <summary>Opens a SELECT.</summary>
    /// <param name="ASql">The statement; its parameters are named p0, p1 ..</param>
    /// <param name="AArgs">The parameter values in that order.</param>
    /// <returns>An open query, owned by the caller.</returns>
    function Open(const ASql: string; const AArgs: array of Variant): TFDQuery;
    /// <summary>Whether a table of the index has a column.</summary>
    /// <param name="ATable">Table name.</param>
    /// <param name="AColumn">Column name.</param>
    /// <returns>False also when the table does not exist.</returns>
    function HasColumn(const ATable, AColumn: string): Boolean;
    /// <summary>The source text of a file, read once.</summary>
    /// <param name="APath">Full path.</param>
    /// <returns>Owned by the reader; Readable is False for a missing file.</returns>
    function TextOf(const APath: string): TSourceText;
    /// <summary>The store this reader was created with.</summary>
    property Store: ISymbolStore read FStore;
  end;

/// <summary>The one finding a rule reports when the index is too old to answer it, so that its 0 cannot be read as
/// "none found".</summary>
/// <param name="AStore">The index; the finding is placed on line 1 of its program file, or of its first file.</param>
/// <param name="ARule">The rule id.</param>
/// <param name="AMissing">What the index does not hold, e.g. 'access modes (built before 1.65)'.</param>
/// <returns>One 'info' finding whose message starts with 'NOT RUN'; empty for an index without files.</returns>
function NotRunFinding(const AStore: ISymbolStore; const ARule, AMissing: string): TArray<TLintFinding>;

/// <summary>Whether AType names something whose value keeps an object alive or can be called: an interface, a procedural
/// type or a variant, also as a type argument or an element type.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The platform library index, or nil (then a library type is known by its name only).</param>
/// <param name="AType">The type as declared.</param>
/// <param name="AFileId">The file of the project that writes AType: a type it cannot see does not count. 0 = every type counts.</param>
/// <returns>True also for an unknown name spelled like an interface (I + capital letter).</returns>
function HoldsLifetimeOrCode(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64): Boolean;

/// <summary>Whether AType is a class (or a class reference), or a name neither index knows.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ALibStore">The platform library index, or nil.</param>
/// <param name="AType">The type as declared; only its first name is looked up.</param>
/// <param name="AFileId">The file of the project that writes AType: a type it cannot see does not count. 0 = every type counts.</param>
/// <returns>False for a built-in type, a string, an enum, a record, a set, an array and an alias of one of them.</returns>
function IsClassOrUnknown(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64): Boolean;

/// <summary>The bare name of a type: no unit in front, no type arguments.</summary>
/// <param name="AType">The type as declared, e.g. 'System.Classes.TList&lt;T&gt;'.</param>
/// <returns>'' for a text without a name.</returns>
function TypeLeaf(const AType: string): string;

/// <summary>The identifiers of a text, in order.</summary>
/// <param name="AText">Pascal text without strings and comments.</param>
/// <returns>Names as written; a number is not one.</returns>
function WordsOf(const AText: string): TArray<string>;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Lint.InReach,  // dl:unit DRagLint.Lint.InReach accepted -- IN_LIBRARY is an argument of the lookups of that unit
  System.SysUtils
  , System.Classes
  , System.Math
  , System.IOUtils
  , System.StrUtils
  , System.Variants
  , FireDAC.Stan.Param  { expands the inline TFDParam setters (removing it gives H2443) }
  , DRagLint.Core.Encoding { TSourceFile }
  , DRagLint.Storage.SQLite
  , DRagLint.V151.RTLCOLL.Support
  ;

const
  IDENT_START = ['A'..'Z', 'a'..'z', '_'];
  IDENT_PART  = ['A'..'Z', 'a'..'z', '_', '0'..'9'];
  MAX_ALIAS_HOPS = 4;   { type A = B; B = C; ..: a cycle ends here }
  PROC_HEADS: array[0..2] of string = ('procedure', 'function', 'reference');
  { Types the compiler declares, and the RTL names for them. }
  BUILT_IN: array[0..47] of string = ('integer', 'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint', 'byte', 'word', 'smallint',
    'shortint', 'longint', 'longword', 'dword', 'uint', 'boolean', 'bytebool', 'wordbool', 'longbool', 'bool', 'char', 'ansichar',
    'widechar', 'string', 'ansistring', 'widestring', 'unicodestring', 'shortstring', 'rawbytestring', 'utf8string', 'single', 'double',
    'extended', 'real', 'currency', 'comp', 'tdatetime', 'tdate', 'ttime', 'pointer', 'pchar', 'pansichar', 'pwidechar', 'thandle',
    'hwnd', 'array', 'set', 'packed', 'tbytes');
  VARIANT_TYPES: array[0..1] of string = ('Variant', 'OleVariant');

function WordsOf(const AText: string): TArray<string>;
begin
  Result:= nil;
  var I: Integer:= 1;
  while I <= Length(AText) do
  begin
    var From: Integer:= I;
    while (I <= Length(AText)) and CharInSet(AText[I], IDENT_PART) do Inc(I);
    if I = From then Inc(I)
    else if CharInSet(AText[From], IDENT_START) then Result:= Result + [Copy(AText, From, I - From)];
  end;
end;

{ ---- TSourceText -------------------------------------------------------- }

constructor TSourceText.Create(const APath: string);
var
  Text: string;
begin
  inherited Create;
  if not TFile.Exists(APath) then Exit;
  try
    Text:= TSourceFile.ReadAllText(APath, TEncoding.ANSI);
  except  // dl:ok try-except-swallowed@66ef -- REVIEWED 2026-12-24 NEWRULE27-A: a source that cannot be read leaves Readable False, and the rule stays silent
    on EStreamError do Exit;   { locked or gone: Readable stays False, every rule here then stays silent }
    on EInOutError do Exit;
  end;
  Text:= Text.Replace(#13#10, #10).Replace(#13, #10);
  FRaw     := Text.Split([#10]);
  FMasked  := MaskSource(Text).Split([#10]);
  FReadable:= Length(FRaw) = Length(FMasked);
end;

{ The place at ACol of ALine was blanked: whether it is a string or a directive ($IFDEF ..), not a comment. }
function IsStringOrDirective(const ARaw, AMasked: string; ACol: Integer): Boolean;
begin
  var Quotes: Integer:= 0;
  for var I: Integer:= 1 to ACol - 1 do
    if AMasked[I] = '''' then Inc(Quotes);
  if Odd(Quotes) then Exit(True);
  var Brace: Integer:= ARaw.Substring(0, ACol - 1).LastIndexOf('{');
  Result:= (Brace >= 0) and (Brace + 1 < Length(ARaw)) and (ARaw.Chars[Brace + 1] = '$')
    and (ARaw.IndexOf('}', Brace) >= ACol - 1);
end;

function TSourceText.Places(const AWord: string): TArray<TWordAt>;
begin
  Result:= nil;
  if AWord = '' then Exit;
  var Low: string:= LowerCase(AWord);
  for var L: Integer:= 0 to High(FRaw) do
  begin
    var Line: string:= LowerCase(FRaw[L]);
    var P: Integer:= Pos(Low, Line);
    while P > 0 do
    begin
      var After: Integer:= P + Length(Low);
      if ((P = 1) or not CharInSet(Line[P - 1], IDENT_PART)) and ((After > Length(Line)) or not CharInSet(Line[After], IDENT_PART)) then
      begin
        var At: TWordAt:= Default(TWordAt);
        At.Line:= L + 1;
        At.Col := P;
        At.InText:= FMasked[L][P] <> FRaw[L][P];
        if not At.InText or IsStringOrDirective(FRaw[L], FMasked[L], P) then Result:= Result + [At];
      end;
      P:= Pos(Low, Line, After);
    end;
  end;
end;

{ Lines AFrom..ATo (1-based) of ALines, joined with line feeds. }
function JoinLines(const ALines: TArray<string>; AFrom, ATo: Integer): string;
begin
  AFrom:= Max(AFrom, 1);
  if ATo > Length(ALines) then ATo:= Length(ALines);
  Result:= if ATo < AFrom then '' else string.Join(#10, Copy(ALines, AFrom - 1, ATo - AFrom + 1));
end;

function TSourceText.CodeOf(AFrom, ATo: Integer): string;
begin
  Result:= JoinLines(FMasked, AFrom, ATo);
end;

function TSourceText.RawOf(AFrom, ATo: Integer): string;
begin
  Result:= JoinLines(FRaw, AFrom, ATo);
end;

{ ---- TIndexReader ------------------------------------------------------- }

constructor TIndexReader.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  if (AStore <> nil) and (AStore is TSQLiteSymbolStore) then FConn:= (AStore as TSQLiteSymbolStore).GetConnection;
  FTexts:= TObjectDictionary<string, TSourceText>.Create([doOwnsValues]);
end;

destructor TIndexReader.Destroy;
begin
  FTexts.Free;
  inherited Destroy;
end;

function TIndexReader.Ready: Boolean;
begin
  Result:= FConn <> nil;
end;

function TIndexReader.Open(const ASql: string; const AArgs: array of Variant): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= FConn;
    Result.FetchOptions.Unidirectional:= True;
    Result.SQL.Text:= ASql;
    for var I: Integer:= 0 to High(AArgs) do
      if VarIsStr(AArgs[I]) then BindText(Result.ParamByName('p' + IntToStr(I)), AArgs[I]) else Result.ParamByName('p' + IntToStr(I)).AsLargeInt:= AArgs[I];
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TIndexReader.HasColumn(const ATable, AColumn: string): Boolean;
begin
  Result:= False;
  if not Ready then Exit;
  var Q: TFDQuery:= Open('SELECT COUNT(*) FROM pragma_table_info(:p0) WHERE name = :p1', [ATable, AColumn]);
  try
    Result:= Q.Fields[0].AsInteger > 0;
  finally
    Q.Free;
  end;
end;

function TIndexReader.TextOf(const APath: string): TSourceText;
begin
  if FTexts.TryGetValue(LowerCase(APath), Result) then Exit;
  Result:= TSourceText.Create(APath);
  FTexts.Add(LowerCase(APath), Result);
end;

{ ---- free routines ------------------------------------------------------ }

function NotRunFinding(const AStore: ISymbolStore; const ARule, AMissing: string): TArray<TLintFinding>;
begin
  Result:= nil;
  var At: string:= '';
  for var Id: Int64 in AStore.GetAllFileIds do
  begin
    var Path: string:= AStore.GetFilePath(Id);
    if At = '' then At:= Path;
    if SameText(ExtractFileExt(Path), '.dpr') then
    begin
      At:= Path;
      Break;
    end;
  end;
  if At = '' then Exit;
  var F: TLintFinding:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.Severity := 'info';
  F.FilePath := At;
  F.StartLine:= 1;
  F.EndLine  := 1;
  F.StartCol := 1;
  F.EndCol   := 1;
  F.Message  := Format('NOT RUN: this index holds no %s, so %s cannot answer -- index the project again (index --project <x.dproj>). ' +
    'This is not a clean result.', [AMissing, ARule]);
  Result:= [F];
end;

{ The aliases of that name in one store, nil when none; AIsIntf: an interface has that name. }
function Aliases(const AStore: ISymbolStore; AFileId: Int64; const AName: string; out AIsIntf, AKnown: Boolean): TArray<TSymbol>;
begin
  Result := nil;
  AIsIntf:= False;
  AKnown := False;
  if AStore = nil then Exit;
  for var S: TSymbol in NamedInReach(AStore, AFileId, AName) do
    case S.Kind of
      skInterface:
        begin
          AIsIntf:= True;
          AKnown := True;
        end;
      skTypeAlias:
        begin
          AKnown:= True;
          Result:= Result + [S];
        end;
      skClass, skRecord, skEnum: AKnown:= True;
    end;
end;

function Holds(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64; AHops: Integer): Boolean;  // dl:ok too-many-exit-points@1167 -- REVIEWED 2026-12-24 NEWRULE27-A: each exit is one answer of the type climb
const
  MIN_INTF_NAME = 2;
var
  IsIntf, Known, LibKnown: Boolean;
begin
  var Words: TArray<string>:= WordsOf(AType);
  if Words = nil then Exit(False);
  if MatchText(Words[0], PROC_HEADS) then Exit(True);
  if AHops > MAX_ALIAS_HOPS then Exit(False);
  for var W: string in Words do
  begin
    if MatchText(W, VARIANT_TYPES) then Exit(True);
    var Texts: TArray<TSymbol>:= Aliases(AStore, AFileId, W, IsIntf, Known);
    if IsIntf then Exit(True);
    var InProject: Boolean:= Known;
    if not Known then
    begin
      Texts:= Aliases(ALibStore, 0, W, IsIntf, LibKnown);
      if IsIntf then Exit(True);
      Known:= LibKnown;
    end;
    if not Known and (Length(W) >= MIN_INTF_NAME) and (W[1] = 'I') and CharInSet(W[2], ['A'..'Z']) then Exit(True);
    for var T: TSymbol in Texts do
      if Holds(AStore, ALibStore, T.Signature, if InProject then T.FileId else IN_LIBRARY, AHops + 1) then Exit(True);
  end;
  Result:= False;
end;

function HoldsLifetimeOrCode(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64): Boolean;
begin
  Result:= Holds(AStore, ALibStore, AType, AFileId, 0);
end;

function TypeLeaf(const AType: string): string;
begin
  var Words: TArray<string>:= WordsOf(Copy(AType, 1, Pos('<', AType + '<') - 1));
  if Words = nil then Exit('');
  Result:= if AType.Contains('.') then Words[High(Words)] else Words[0];
end;

function ClassOrUnknown(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64; AHops: Integer): Boolean;
begin
  var Words: TArray<string>:= WordsOf(AType);
  if (Words = nil) or MatchText(Words[0], BUILT_IN) then Exit(False);
  if AHops > MAX_ALIAS_HOPS then Exit(True);
  var Leaf: string:= TypeLeaf(AType);
  if MatchText(Leaf, BUILT_IN) then Exit(False);
  var Found: Boolean:= False;
  for var Store: ISymbolStore in TArray<ISymbolStore>.Create(AStore, ALibStore) do
  begin
    if Found or (Store = nil) then Continue;
    for var S: TSymbol in NamedInReach(Store, if Store = AStore then AFileId else 0, Leaf) do
      case S.Kind of
        skClass: Exit(True);
        skRecord, skEnum: Found:= True;
        skTypeAlias:
          begin
            if StartsText('class', TrimLeft(S.Signature)) or
               ((WordsOf(S.Signature) <> nil) and not SameText(WordsOf(S.Signature)[0], Leaf) and not CharInSet(TrimLeft(S.Signature)[1], ['(', '0'..'9', '$', '-', '''', '^'])
                and ClassOrUnknown(AStore, ALibStore, S.Signature, if Store = AStore then S.FileId else IN_LIBRARY, AHops + 1)) then Exit(True);
            Found:= True;
          end;
      end;
  end;
  Result:= not Found;
end;

function IsClassOrUnknown(const AStore, ALibStore: ISymbolStore; const AType: string; AFileId: Int64): Boolean;
begin
  Result:= ClassOrUnknown(AStore, ALibStore, AType, AFileId, 0);
end;

end.
