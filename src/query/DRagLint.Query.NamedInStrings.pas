unit DRagLint.Query.NamedInStrings;

{ drag-lint 2.13: a component that only a string names. FindComponent('cxLabel45'), or an array of such names, uses the component, and no reference
  of the index says so. This unit gives the places of such strings to the commands that show or judge the uses of a component. Nothing is written. }

interface

uses
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model;

const
  /// <summary>The key of the places in the JSON of `usages` and `impact`.</summary>
  NAMED_IN_STRINGS_KEY = 'named_in_strings';
  /// <summary>The kind, or the resolution, of such a place among the rows of `query find-callers`.</summary>
  NAMED_IN_STRING_KIND = 'named-in-string';

type
  /// <summary>A string of the code that is the name of a component.</summary>
  TNamedInString = record
    /// <summary>Full path of the source file.</summary>
    FilePath: string;
    /// <summary>1-based place of the string.</summary>
    Line, Col: Integer;
    /// <summary>The string as written.</summary>
    Text: string;
    /// <summary>The routine or declaration that holds the string, qualified; '' when the index does not know it.</summary>
    Holder: string;
    /// <summary>The place as a text row: `file:line:col  'name'`.</summary>
    /// <returns>The row without indent.</returns>
    function ToText: string;
    /// <summary>The place as a JSON row with file, line, col, text and holder.</summary>
    /// <returns>A new object, owned by the caller.</returns>
    function ToJson: TJSONObject;
  end;

/// <summary>The strings of the code that are the name of a component; comments do not count.</summary>
/// <param name="pConn">An open connection to a project index; only read, not owned.</param>
/// <param name="pName">A name; of a qualified name the last part counts. Any case, as for FindComponent.</param>
/// <param name="pScopeFiles">Units or form files that declare the component; empty = every form file.</param>
/// <returns>By file and line; empty when no form file has a component of that name. When several forms have one, the string can mean each of them.</returns>
function NamedInStringsOf(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): TArray<TNamedInString>;

/// <summary>Why a component must not be deleted although no code names it.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pQName">The qualified name of the field of the form.</param>
/// <returns>'' when no string names it, or when it is no component.</returns>
function NamedInStringRefusal(const pStore: ISymbolStore; const pQName: string): string;

/// <summary>Leaves out the components that a string names, and the fields of a form that stand for them.</summary>
/// <param name="pStore">The project index.</param>
/// <param name="pSymbols">Symbols that no code names.</param>
/// <returns>The others, in the same order; every symbol when the store is no SQLite index.</returns>
function WithoutNamedInStrings(const pStore: ISymbolStore; const pSymbols: TArray<TSymbol>): TArray<TSymbol>;

/// <summary>`named in a string: 2` and the places below it.</summary>
/// <param name="pPlaces">The places; none gives no line.</param>
/// <param name="pIndent">Goes in front of each line.</param>
/// <param name="pLimit">The most places to write; 0 = all.</param>
/// <returns>The lines.</returns>
function NamedInStringsText(const pPlaces: TArray<TNamedInString>; const pIndent: string; pLimit: Integer = 0): TArray<string>;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  FireDAC.Stan.Param,
  DRagLint.Sql.WideBind,
  DRagLint.Storage.SQLite;

function TNamedInString.ToText: string;
begin
  Result:= Format('%s:%d:%d  ''%s''', [FilePath, Line, Col, Text]) + (if Holder <> '' then '  in ' + Holder else '');
end;

function TNamedInString.ToJson: TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', FilePath);
  Result.AddPair('line', TJSONNumber.Create(Line));
  Result.AddPair('col', TJSONNumber.Create(Col));
  Result.AddPair('text', Text);
  Result.AddPair('holder', Holder);
end;

function OpenFor(pConn: TFDConnection; const pSql, pName: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  try
    Result.Connection:= pConn;
    Result.SQL.Text:= pSql;
    BindText(Result.ParamByName('n'), pName);
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function IsComponent(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): Boolean;
begin
  Result:= False;
  var Query:= OpenFor(pConn, 'SELECT DISTINCT f.path FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE o.name = :n COLLATE NOCASE', pName);
  try
    while not Query.Eof and not Result do
    begin
      Result:= pScopeFiles = nil;
      for var Path in pScopeFiles do
        Result:= Result or SameText(TPath.ChangeExtension(Path, ''), TPath.ChangeExtension(Query.Fields[0].AsString, ''));
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function HasTables(pConn: TFDConnection): Boolean;
begin
  var Query:= OpenFor(pConn, 'SELECT COUNT(*) FROM sqlite_master WHERE type = :n AND name IN (''dfm_objects'', ''string_literals'')', 'table');
  try
    Result:= Query.Fields[0].AsInteger = 2;
  finally
    Query.Free;
  end;
end;

function NamedInStringsOf(pConn: TFDConnection; const pName: string; const pScopeFiles: TArray<string>): TArray<TNamedInString>;
begin
  Result:= nil;
  var Name:= pName.Trim.Substring(pName.Trim.LastIndexOf('.') + 1);
  if (pConn = nil) or (Name = '') or not HasTables(pConn) or not IsComponent(pConn, Name, pScopeFiles) then
    Exit;
  var Query:= OpenFor(pConn, 'SELECT f.path, l.start_line, l.start_col, l.text, s.qualified_name FROM string_literals l JOIN files f ON f.id = l.file_id ' +
    'LEFT JOIN symbols s ON s.id = l.symbol_id WHERE l.source = ''pas'' AND l.kind NOT IN (''comment'', ''doc'') AND l.text = :n COLLATE NOCASE ' +
    'ORDER BY f.path, l.start_line, l.start_col', Name);
  try
    while not Query.Eof do
    begin
      var Place:= Default(TNamedInString);
      Place.FilePath:= Query.Fields[0].AsString;
      Place.Line:= Query.Fields[1].AsInteger;
      Place.Col:= Query.Fields[2].AsInteger;
      Place.Text:= Query.Fields[3].AsString;
      Place.Holder:= Query.Fields[4].AsString;
      Result:= Result + [Place];
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function NamedInStringRefusal(const pStore: ISymbolStore; const pQName: string): string;
begin
  Result:= '';
  if (pStore = nil) or ((pStore as TObject) is not TSQLiteSymbolStore) then
    Exit;
  var Files: TArray<string>:= nil;
  for var Symbol in pStore.FindSymbolsByQualifiedName(pQName) do
    Files:= Files + [pStore.GetFilePath(Symbol.FileId)];
  if Files = nil then
    Exit;
  var Places:= NamedInStringsOf((pStore as TSQLiteSymbolStore).GetConnection, pQName, Files);
  if Places <> nil then
    Result:= Format('"%s" is a component that %d string(s) name, such as %s:%d (FindComponent) -- refusing to delete', [pQName, Length(Places), Places[0].FilePath, Places[0].Line]);
end;

{ The form file without its extension, and the component. }
function KeyOf(const pPath, pName: string): string;
begin
  Result:= (TPath.ChangeExtension(pPath, '') + '|' + pName).ToLower;
end;

{ Every component that a string names: one statement, where a search per symbol reads the strings each time. }
function LoadNamed(pConn: TFDConnection): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  var Query:= OpenFor(pConn, 'SELECT f.path, o.name FROM dfm_objects o JOIN files f ON f.id = o.file_id WHERE LOWER(o.name) IN (SELECT LOWER(text) FROM string_literals ' +
    'WHERE source = :n AND kind NOT IN (''comment'', ''doc''))', 'pas');
  try
    while not Query.Eof do
    begin
      Result.AddOrSetValue(KeyOf(Query.Fields[0].AsString, Query.Fields[1].AsString), True);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;
function WithoutNamedInStrings(const pStore: ISymbolStore; const pSymbols: TArray<TSymbol>): TArray<TSymbol>;
begin
  Result:= pSymbols;
  if (pStore = nil) or ((pStore as TObject) is not TSQLiteSymbolStore) then
    Exit;
  var Conn:= (pStore as TSQLiteSymbolStore).GetConnection;
  if not HasTables(Conn) then
    Exit;
  var Kept:= TList<TSymbol>.Create;
  var Paths:= TDictionary<Int64, string>.Create;
  var Names:= LoadNamed(Conn);
  try
    for var Symbol in pSymbols do
    begin
      var Path:= '';
      if (Symbol.Kind in [skField, skComponent]) and not Paths.TryGetValue(Symbol.FileId, Path) then
      begin
        Path:= pStore.GetFilePath(Symbol.FileId);
        Paths.Add(Symbol.FileId, Path);
      end;
      if (Path = '') or not Names.ContainsKey(KeyOf(Path, Symbol.Name)) then
        Kept.Add(Symbol);
    end;
    Result:= Kept.ToArray;
  finally
    Names.Free;
    Paths.Free;
    Kept.Free;
  end;
end;

function NamedInStringsText(const pPlaces: TArray<TNamedInString>; const pIndent: string; pLimit: Integer): TArray<string>;
begin
  Result:= nil;
  if pPlaces = nil then
    Exit;
  Result:= [Format('%snamed in a string: %d', [pIndent, Length(pPlaces)])];
  for var I:= 0 to High(pPlaces) do
  begin
    if (pLimit > 0) and (I >= pLimit) then
      Exit(Result + [Format('%s  ... and %d more', [pIndent, Length(pPlaces) - I])]);
    Result:= Result + [pIndent + '  ' + pPlaces[I].ToText];
  end;
end;

end.
