unit DRagLint.Index.CallSites;

/// <summary>2.8 CTORCALL28: which rows of the index are calls. A call without parentheses that stands in an expression
/// (`X := TFoo.Create;`, `N := FreeFn;`) has no row of kind 'call': its `member-access` or `read` row carries the call edge
/// (a project routine) or external_kind 'parenless-call' (a library routine). A reader that means "calls" asks here
/// instead of testing for kind 'call' alone.</summary>

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  ;

/// <summary>The SQL condition "this refs row is a call", with or without parentheses.</summary>
/// <param name="ARefAlias">Alias of refs.</param>
/// <param name="AHasEdgeKind">True when call_edges has the edge_kind column (HasCallEdgeKind of the store).</param>
/// <returns>A condition in parentheses. A property read or write counts when a method runs for it. A routine taken as a
/// value (an 'address' or 'callback' edge) does not.</returns>
/// <remarks>One site gives one row: a call with a `call` row has no edge and no mark on the row beside it.</remarks>
function CallSiteSql(const ARefAlias: string; AHasEdgeKind: Boolean): string;

/// <summary>The library calls of a routine that are written without parentheses inside an expression.</summary>
/// <param name="AStore">The project index; any other store than a SQLite index gives nil.</param>
/// <param name="ASymbolId">The calling routine.</param>
/// <returns>The rows in source order, ExternalTarget filled. They are not in GetUnresolvedCallsFromSymbol, which gives
/// the rows of kind 'call'. Empty for an index without a library, or one written before the mark existed.</returns>
function LibraryCallsWithoutParentheses(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TReference>;

/// <summary>The calls of one file that are written without parentheses inside an expression, of project and of library
/// routines.</summary>
/// <param name="AStore">The project index; any other store than a SQLite index gives nil.</param>
/// <param name="AFileId">files.id.</param>
/// <returns>The refs.id of each, ascending: ask HoldsRef. A read of a property is not among them, also when a getter
/// runs for it: the source names the property. A routine taken as a value is not either.</returns>
function CallsWithoutParenthesesInFile(const AStore: ISymbolStore; AFileId: Int64): TArray<Int64>;

/// <summary>Is the row one of the calls CallsWithoutParenthesesInFile gave?</summary>
/// <param name="ACalls">Its result.</param>
/// <param name="ARefId">refs.id.</param>
/// <returns>True when the list has it.</returns>
function HoldsRef(const ACalls: TArray<Int64>; ARefId: Int64): Boolean;

/// <summary>The SQL condition "this row is a call, or a library call without parentheses": for a reader of the calls that
/// have no call edge.</summary>
/// <param name="ARefAlias">Alias of refs.</param>
/// <returns>A condition in parentheses. A project routine called without parentheses has an edge and is not in it.</returns>
/// <remarks>refs must have external_kind.</remarks>
function UnlinkedCallSql(const ARefAlias: string): string;

implementation

uses
  System.SysUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , DRagLint.Index.LibraryOracle  // dl:unit DRagLint.Index.LibraryOracle accepted -- the values of refs.external_kind belong to the unit that decides them
  , DRagLint.Storage.SQLite
  ;

const
  P_ROUTINE = 'e';
  SQL_LIBRARY_CALLS =
    'SELECT id, file_id, kind, name_text, start_line, start_col, end_line, end_col, COALESCE(receiver_text, ''''), ' +
    'external_target, COALESCE(receiver_type_text, '''') FROM refs WHERE enclosing_symbol_id = :' + P_ROUTINE +
    ' AND kind IN (''member-access'', ''read'') AND external_kind = ''' + EXTERNAL_KIND_PARENLESS_CALL +
    ''' ORDER BY start_line, start_col';
  { a row bound to a property carries the edge of its getter }
  SQL_FILE_CALLS =
    'SELECT r.id FROM refs r LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.file_id = %d AND r.kind <> ''' + REF_KIND_CALL +
    ''' AND %s AND COALESCE(s.kind, '''') <> ''property'' ORDER BY r.id';
  SQL_HAS_KIND = 'SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''external_kind''';
  C_ID = 0;
  C_FILE = 1;
  C_KIND = 2;
  C_NAME = 3;
  C_LINE = 4;
  C_COL = 5;
  C_END_LINE = 6;
  C_END_COL = 7;
  C_RECEIVER = 8;
  C_TARGET = 9;
  C_RECEIVER_TYPE = 10;

function CallSiteSql(const ARefAlias: string; AHasEdgeKind: Boolean): string;
begin
  Result:= Format('(%0:s.kind = ''%2:s'' OR (%0:s.kind IN (''member-access'', ''read'') AND (%0:s.external_kind = ''%3:s'' OR EXISTS ' +
    '(SELECT 1 FROM call_edges cs WHERE cs.ref_id = %0:s.id AND cs.confidence <> ''callback'' AND %1:s))))',
    [ARefAlias, CallsOnlyEdgeSql('cs', AHasEdgeKind), REF_KIND_CALL, EXTERNAL_KIND_PARENLESS_CALL]);
end;

{ The connection of an index whose refs have external_kind, else nil. }
function ConnectionWithMark(const AStore: ISymbolStore): TFDConnection;
begin
  Result:= nil;
  if (AStore as TObject) is not TSQLiteSymbolStore then Exit;
  Result:= (AStore as TSQLiteSymbolStore).GetConnection;
  if Assigned(Result) and (Result.ExecSQLScalar(SQL_HAS_KIND) = 0) then
    Result:= nil;
end;

function UnlinkedCallSql(const ARefAlias: string): string;
begin
  Result:= Format('(%0:s.kind = ''%1:s'' OR %0:s.external_kind = ''%2:s'')', [ARefAlias, REF_KIND_CALL, EXTERNAL_KIND_PARENLESS_CALL]);
end;

function HoldsRef(const ACalls: TArray<Int64>; ARefId: Int64): Boolean;
begin
  var LAt: NativeInt;
  Result:= TArray.BinarySearch<Int64>(ACalls, ARefId, LAt);
end;

function CallsWithoutParenthesesInFile(const AStore: ISymbolStore; AFileId: Int64): TArray<Int64>;
begin
  Result:= nil;
  var LConnection: TFDConnection:= ConnectionWithMark(AStore);
  if not Assigned(LConnection) then Exit;
  var LFound: TList<Int64>:= TList<Int64>.Create;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= LConnection;
    LQuery.FetchOptions.Unidirectional:= True;
    LQuery.Open(Format(SQL_FILE_CALLS, [AFileId, CallSiteSql('r', (AStore as TSQLiteSymbolStore).HasCallEdgeKind)]));
    while not LQuery.Eof do
    begin
      LFound.Add(LQuery.Fields[C_ID].AsLargeInt);
      LQuery.Next;
    end;
    Result:= LFound.ToArray;
  finally
    LQuery.Free;
    LFound.Free;
  end;
end;

function LibraryCallsWithoutParentheses(const AStore: ISymbolStore; ASymbolId: Int64): TArray<TReference>;
begin
  Result:= nil;
  var LConnection: TFDConnection:= ConnectionWithMark(AStore);
  if not Assigned(LConnection) then Exit;
  var LQuery: TFDQuery:= TFDQuery.Create(nil);
  try
    LQuery.Connection:= LConnection;
    LQuery.SQL.Text:= SQL_LIBRARY_CALLS;
    LQuery.ParamByName(P_ROUTINE).AsLargeInt:= ASymbolId;
    LQuery.Open;
    while not LQuery.Eof do
    begin
      var LRef: TReference:= Default(TReference);
      LRef.Id:= LQuery.Fields[C_ID].AsLargeInt;
      LRef.FileId:= LQuery.Fields[C_FILE].AsLargeInt;
      LRef.Kind:= LQuery.Fields[C_KIND].AsString;
      LRef.NameText:= LQuery.Fields[C_NAME].AsString;
      LRef.StartLine:= LQuery.Fields[C_LINE].AsInteger;
      LRef.StartCol:= LQuery.Fields[C_COL].AsInteger;
      LRef.EndLine:= LQuery.Fields[C_END_LINE].AsInteger;
      LRef.EndCol:= LQuery.Fields[C_END_COL].AsInteger;
      LRef.EnclosingSymbolId:= ASymbolId;
      LRef.ReceiverText:= LQuery.Fields[C_RECEIVER].AsString;
      LRef.ExternalTarget:= LQuery.Fields[C_TARGET].AsString;
      LRef.ExternalKind:= EXTERNAL_KIND_PARENLESS_CALL;
      LRef.ReceiverTypeText:= LQuery.Fields[C_RECEIVER_TYPE].AsString;
      Result:= Result + [LRef];
      LQuery.Next;
    end;
  finally
    LQuery.Free;
  end;
end;

end.