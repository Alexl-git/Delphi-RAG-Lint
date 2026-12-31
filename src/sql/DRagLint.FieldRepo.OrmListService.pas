unit DRagLint.FieldRepo.OrmListService;

{ 2.14 lane DATASVC314: List and Delete of the generated server data services (repo gen-dataservice --list-delete). They stand in a class
  between the shared base and the class of the table, and in an interface of their own: the base unit and IuMicObject of a project are its
  own files, which the generator never changes, and a class of the project that implements IDataService<I> goes on compiling. }

interface

uses
  System.Classes;

const
  /// <summary>Unit (and file stem) of the class and the interface.</summary>
  ORM_LIST_UNIT = 'uMicServerListService';
  /// <summary>Class a _SERVER unit with List and Delete derives from (followed by &lt;Imc&lt;T&gt;&gt;).</summary>
  ORM_LIST_CLASS = 'TMicServerListService';
  /// <summary>The interface with List and Delete (followed by &lt;Imc&lt;T&gt;&gt;).</summary>
  ORM_LIST_INTERFACE = 'IListDataService';

/// <summary>Appends the unit uMicServerListService.</summary>
/// <param name="pOut">Receives the lines; not cleared.</param>
/// <remarks>The generator recomputes the uses clauses, as for every unit it writes.</remarks>
procedure GenerateListServiceUnit(pOut: TStrings);

/// <summary>Whether a unit has the class of a table with List and Delete.</summary>
/// <param name="pText">The text of a _SERVER unit.</param>
/// <returns>True when a class in it derives from TMicServerListService, or from TMicServerLockService, which has both too (2.17); the word in a comment
/// does not count.</returns>
function OrmHasListService(const pText: string): Boolean;

/// <summary>Gives an existing server data service List and Delete (2.15, repo update-orm --list-delete): the class derives from
/// TMicServerListService, names IListDataService where it names IDataService, gets NewRow, and the unit uses
/// uMicServerListService. Every other line stays.</summary>
/// <param name="pText">The unit u(TABLE)_SERVER, CRLF lines.</param>
/// <param name="pIdent">The table as the unit names it (TDataService_(pIdent)_SERVER).</param>
/// <param name="pNew">The new text; pText when the result is not ''.</param>
/// <returns>'' = done; else why the unit cannot be changed.</returns>
function OrmAddListService(const pText, pIdent: string; out pNew: string): string;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.FieldRepo.OrmUses,
  DRagLint.FieldRepo.OrmLockService,
  DRagLint.FieldRepo.OrmBase;

const
  LIST_SERVICE: TArray<string> = [    'unit uMicServerListService;',
    '',
    '{ Written once by drag-lint (repo gen-dataservice --list-delete) and kept when it exists: change it freely.',
    '  List and Delete of the server data services. Both take their statement from the SELECT the unit of the table prepares for Load',
    '  (region 8A), so they follow each column and key that update-orm brings into it. }',
    '',
    'interface',
    '',
    'uses',
    '  uMicServerDataService;',
    '',
    'type',
    '  /// <summary>A data service that also lists and deletes the rows of its table.</summary>',
    '  /// <remarks>Without a GUID, as the interface it extends: it would be the same one for every table. Take it from the class.</remarks>',
    '  IListDataService<I: IMicObject> = interface(IDataService<I>)',
    '    /// <summary>Reads the rows of the table.</summary>',
    '    /// <param name="pFilter">What stands behind FROM: ''WHERE CITY = :CITY ORDER BY NAME''; '''' = every row, in any order. It becomes a part of the',
    '    /// statement: write a parameter for each value, never the value itself.</param>',
    '    /// <param name="pValues">The values of the parameters, in the order they stand in pFilter.</param>',
    '    /// <param name="pRows">The rows, each an object of its own; nil when no row fits or the call failed.</param>',
    '    /// <returns>True when the table was read, also without a row; False on a failure (logged).</returns>',
    '    /// <remarks>All rows are in memory at once: limit a large table in pFilter, for example with ROWS 1 TO 200.</remarks>',
    '    function List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;',
    '    /// <summary>Deletes the row whose key columns pObj has.</summary>',
    '    /// <param name="pObj">An object with the key; its other columns do not count, and it keeps its values.</param>',
    '    /// <returns>True when the row was deleted; False when there is none, or on a failure (logged): a key column is not set, or another row refers',
    '    /// to this one.</returns>',
    '    function Delete(const pObj: I): Boolean;',
    '  end;',
    '',
    '  /// <summary>Server-side data service of one table with List and Delete, one transaction per call.</summary>',
    '  /// <remarks>Not thread-safe: one instance per thread storage. A descendant implements NewRow and the methods of',
    '  /// TMicServerDataService.</remarks>',
    '  TMicServerListService<I: IMicObject> = class(TMicServerDataService<I>, IListDataService<I>)',
    '  strict private',
    '    FListLog: IABZLoggingSys;',
    '    FListContext: TLogContext;',
    '    FListTable: string;',
    '    FSelect: string;',
    '    FDelete: string;',
    '    procedure SplitLoadSql;',
    '    procedure UseSql(const pSql: string);',
    '    procedure OnOwnQuery(pTransaction: TFDCustomTransaction; const pWork: TFunc<Boolean>; out pDone: Boolean);',
    '    procedure CallFailed(pError: Exception; pTransaction: TFDCustomTransaction; const pWhat: string);',
    '    procedure InTransaction(pTransaction: TFDCustomTransaction; const pWhat: string; const pWork: TFunc<Boolean>; out pDone: Boolean);',
    '  protected',
    '    /// <summary>A new, empty object of the table.</summary>',
    '    /// <returns>The object; the reference owns it.</returns>',
    '    function NewRow: I; virtual; abstract;',
    '  public',
    '    /// <summary>A service of one table; nothing is prepared until the first call.</summary>',
    '    /// <param name="pThreadStorage">Connection and transactions of the calling thread.</param>',
    '    /// <param name="pLog">The log; must not be nil.</param>',
    '    /// <param name="pTableName">The table as the repository names it.</param>',
    '    /// <param name="pTableId">The table as an identifier: log context and query names.</param>',
    '    /// <param name="pGenName">Its Firebird generator; '''' when the key has none.</param>',
    '    constructor Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;',
    '      const pTableName, pTableId, pGenName: string);',
    '    /// <summary>Reads the rows of the table.</summary>',
    '    /// <param name="pFilter">What stands behind FROM; '''' = every row.</param>',
    '    /// <param name="pValues">The values of the parameters of pFilter.</param>',
    '    /// <param name="pRows">The rows; nil when no row fits or the call failed.</param>',
    '    /// <returns>True when the table was read; False on a failure (logged).</returns>',
    '    function List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;',
    '    /// <summary>Deletes the row whose key columns pObj has.</summary>',
    '    /// <param name="pObj">An object with the key.</param>',
    '    /// <returns>True when the row was deleted; False when there is none, or on a failure (logged).</returns>',
    '    function Delete(const pObj: I): Boolean;',
    '  end;',
    '',
    'implementation',
    '',
    '{ takes the SELECT of the unit of the table apart: what stands before its WHERE line, and FROM with that line for the DELETE }',
    'procedure TMicServerListService<I>.SplitLoadSql;',
    'const',
    '  WORD_WHERE = ''WHERE '';',
    '  WORD_FROM = ''FROM '';',
    'var',
    '  Lines: TStrings;',
    '  Last: Integer;',
    'begin',
    '  if FSelect <> '''' then',
    '    Exit;',
    '  PrepareLoadSql;',
    '  Lines:= FQryLoad.SQL;',
    '  Last:= Lines.Count - 1;',
    '  while (Last > 0) and (Lines[Last].Trim = '''') do',
    '    Dec(Last);',
    '  if (Last > 0) and Lines[Last].TrimLeft.StartsWith(WORD_WHERE, {IgnoreCase=}True) and',
    '    Lines[Last - 1].TrimLeft.StartsWith(WORD_FROM, {IgnoreCase=}True) then',
    '  begin',
    '    FDelete:= ''DELETE '' + Lines[Last - 1].Trim + sLineBreak + Lines[Last].Trim;',
    '    Dec(Last);',
    '  end',
    '  else if FQryLoad.Params.Count > 0 then',
    '    raise EDatabaseError.CreateFmt(''%s: List and Delete need FROM and WHERE of region 8A on the last two lines of the statement'', [FListTable]);',
    '  while Lines.Count > Last + 1 do',
    '    Lines.Delete(Last + 1);',
    '  { the text of the query can end without a line break }',
    '  FSelect:= Lines.Text.TrimRight + sLineBreak;',
    'end;',
    '',
    'procedure TMicServerListService<I>.UseSql(const pSql: string);',
    'begin',
    '  FListContext:= TLogContext.ForDB(FListTable, pSql);',
    '  FQryLoad.SQL.Text:= pSql;',
    '  FQryLoad.Prepare;',
    'end;',
    '',
    '{ PrepareLoadSql, LoadKeys and ReadRow work on FQryLoad: while pWork runs it is a query of its own, and the one of Load stays prepared }',
    'procedure TMicServerListService<I>.OnOwnQuery(pTransaction: TFDCustomTransaction; const pWork: TFunc<Boolean>; out pDone: Boolean);',
    'var',
    '  LoadQuery: TFDQuery;',
    'begin',
    '  LoadQuery:= FQryLoad;',
    '  FQryLoad:= TFDQuery.Create(nil);',
    '  try',
    '    FQryLoad.Connection:= ThreadStorage.DataBase;',
    '    FQryLoad.Transaction:= pTransaction;',
    '    { as in the base class: a letter outside the BMP takes two characters }',
    '    FQryLoad.FormatOptions.OwnMapRules:= True;',
    '    FQryLoad.FormatOptions.MapRules.Add(dtWideString, dtWideMemo);',
    '    SplitLoadSql;',
    '    pDone:= pWork();',
    '  finally',
    '    FQryLoad.Free;',
    '    FQryLoad:= LoadQuery;',
    '  end;',
    'end;',
    '',
    '{ rolls back and logs, as Load and Save do; nothing is raised }',
    'procedure TMicServerListService<I>.CallFailed(pError: Exception; pTransaction: TFDCustomTransaction; const pWhat: string);',
    'begin',
    '  ClearClientError(ThreadStorage.DataBase);',
    '  try',
    '    if pTransaction.Active then',
    '      pTransaction.Rollback;',
    '  except',
    '    on ERollback: Exception do',
    '      FListLog.LogException(ERollback, ''Rollback failed after '' + pWhat + '' error'', FListContext);',
    '  end;',
    '  if pError is EFDException then',
    '  begin',
    '    FListContext.ErrorCode:= EFDException(pError).FDCode;',
    '    FListLog.LogFireDACError(pError, FListContext);',
    '  end',
    '  else',
    '    FListLog.LogException(pError, Format(''Unexpected error in %s %s'', [FListTable, pWhat]), FListContext);',
    'end;',
    '',
    '{ pDone: the answer of pWork; False when it failed. No row to delete is an answer too: nothing was changed, and nothing is an error }',
    'procedure TMicServerListService<I>.InTransaction(pTransaction: TFDCustomTransaction; const pWhat: string; const pWork: TFunc<Boolean>; out pDone: Boolean);',
    'begin',
    '  FListContext:= TLogContext.ForDB(FListTable, pWhat);',
    '  FListLog.Trace(pWhat + '' Start'', FListContext);',
    '  try',
    '    if not ThreadStorage.DataBase.Connected then',
    '      ThreadStorage.DataBase.Open;',
    '    pTransaction.StartTransaction;  // dl:ok begin-end-pair-not-in-finally@edcb -- REVIEWED 2026-12-30 drag-lint: CallFailed in the handler below rolls back',
    '    OnOwnQuery(pTransaction, pWork, pDone);',
    '    pTransaction.Commit;',
    '    FListLog.LogTransactionCommit(FListContext);',
    '  except',
    '    on E: Exception do',
    '    begin',
    '      CallFailed(E, pTransaction, pWhat);',
    '      pDone:= False;',
    '    end;',
    '  end;',
    'end;',
    '',
    'constructor TMicServerListService<I>.Create(const pThreadStorage: IThreadStorage; const pLog: IABZLoggingSys;',
    '  const pTableName, pTableId, pGenName: string);',
    'begin',
    '  inherited Create(pThreadStorage, pLog, pTableName, pTableId, pGenName);',
    '  FListLog:= pLog;',
    '  FListTable:= pTableName;',
    'end;',
    '',
    'function TMicServerListService<I>.List(const pFilter: string; const pValues: TArray<Variant>; out pRows: TArray<I>): Boolean;',
    'var',
    '  Found: TArray<I>;',
    'begin',
    '  Found:= nil;',
    '  InTransaction(ThreadStorage.Transaction, ''List'', function: Boolean',
    '    var',
    '      Rows: TList<I>;',
    '      Row: I;',
    '      Number: Integer;',
    '    begin',
    '      UseSql(FSelect + pFilter);',
    '      if FQryLoad.Params.Count <> Length(pValues) then',
    '        raise EDatabaseError.CreateFmt(''%s: the filter has %d parameters, and %d values were given'', [FListTable, FQryLoad.Params.Count, Length(pValues)]);',
    '      for Number:= 0 to High(pValues) do',
    '        FQryLoad.Params[Number].Value:= pValues[Number];',
    '      FQryLoad.Open;',
    '      Rows:= TList<I>.Create;',
    '      try',
    '        while not FQryLoad.Eof do',
    '        begin',
    '          Row:= NewRow;',
    '          ReadRow(Row);',
    '          Row.Modified:= False;',
    '          Rows.Add(Row);',
    '          FQryLoad.Next;',
    '        end;',
    '        Found:= Rows.ToArray;',
    '      finally',
    '        Rows.Free;',
    '      end;',
    '      Result:= True;',
    '    end, Result);',
    '  pRows:= if Result then Found else nil;',
    'end;',
    '',
    'function TMicServerListService<I>.Delete(const pObj: I): Boolean;',
    'begin',
    '  InTransaction(ThreadStorage.UpdateTransaction, ''Delete'', function: Boolean',
    '    begin',
    '      if FDelete = '''' then',
    '        raise EDatabaseError.CreateFmt(''%s has no key, so Delete cannot tell which row is meant'', [FListTable]);',
    '      UseSql(FDelete);',
    '      LoadKeys(pObj);',
    '      FQryLoad.ExecSQL;',
    '      if FQryLoad.RowsAffected > 1 then',
    '        raise EDatabaseError.CreateFmt(''%s: %d rows have this key, none was deleted'', [FListTable, FQryLoad.RowsAffected]);',
    '      Result:= FQryLoad.RowsAffected = 1;',
    '    end, Result);',
    'end;',
    '',
    'end.'];

procedure GenerateListServiceUnit(pOut: TStrings);
begin
  for var Line: string in LIST_SERVICE do
    pOut.Add(Line);
end;

function OrmHasListService(const pText: string): Boolean;
begin
  Result:= TRegEx.IsMatch(CodeOnly(pText), '(?i)\bclass\s*\(\s*' + ORM_LIST_CLASS + '\s*<') or OrmHasLockService(pText);
end;

function OrmAddListService(const pText, pIdent: string; out pNew: string): string;  // dl:ok too-many-exit-points@2faf -- REVIEWED 2026-12-30 REPOREST315: guard clauses, each returns why the unit is refused
const
  ROW_PREFIX = 'Imc';
  CLASS_PREFIX = 'Tmc';
var
  VCode, VRow, VClass, VBase, VNames: string;
  VHead, VUses, VEnd, VAt: TMatch;
  VEdits: TArray<TPair<Integer, string>>; // position in pText, text to insert there; ascending
begin
  pNew := pText;
  VCode := CodeOnly(pText);
  VClass := 'TDataService_' + pIdent + '_SERVER';
  VHead := TRegEx.Match(VCode, '(?i)\b' + VClass + '\s*=\s*class\s*\(\s*(' + ORM_SERVER_BASE_CLASS + ')\s*<\s*(\w+)\s*>([^)]*)\)');
  if not VHead.Success then
    Exit(VClass + ' does not derive from ' + ORM_SERVER_BASE_CLASS);
  VRow := VHead.Groups[2].Value;
  if not VRow.StartsWith(ROW_PREFIX, True) then
    Exit('the row interface ' + VRow + ' is not named ' + ROW_PREFIX + '<table>');
  if TRegEx.IsMatch(VCode, '(?i)\bNewRow\b') then
    Exit('the unit has a NewRow already');
  VUses := TRegEx.Match(Copy(VCode, 1, VHead.Index - 1), '(?is)\binterface\b.*?\buses\b[^;]*?\b(' + ORM_SERVER_BASE_UNIT + ')\b');
  if not VUses.Success then
    Exit('the uses clause of the interface does not name ' + ORM_SERVER_BASE_UNIT);
  VEnd := TRegEx.Create('(?i)\bend\s*;').Match(VCode, VHead.Index);
  if not VEnd.Success then
    Exit('the end of ' + VClass + ' was not found');
  VAt := TRegEx.Create('(?im)^[ \t]*(?:public|published)\b').Match(VCode, VHead.Index);
  if not VAt.Success or (VAt.Index > VEnd.Index) then
    VAt := TRegEx.Create('(?im)^[ \t]*end\s*;').Match(VCode, VHead.Index);
  VBase := if TRegEx.IsMatch(Copy(VCode, VHead.Index, VAt.Index - VHead.Index), '(?im)^\s*protected\b') then '' else '  protected'#13#10;
  VNames := if TRegEx.IsMatch(VHead.Groups[3].Value, '(?i)\bIDataService\b') then ', ' + ORM_LIST_INTERFACE + '<' + VRow + '>' else '';
  { NewRow makes the row class: its unit, which a service without List does not use }
  var VMore: string := ','#13#10'  ' + ORM_LIST_UNIT;
  if not TRegEx.IsMatch(VCode, '(?i)(?<![\w.])u' + pIdent + '(?![\w.])') then
    VMore := VMore + ','#13#10'  u' + pIdent;
  VEdits := [TPair<Integer, string>.Create(VUses.Groups[1].Index + VUses.Groups[1].Length, VMore)];
  VEdits := VEdits + [TPair<Integer, string>.Create(VHead.Groups[3].Index + VHead.Groups[3].Length, VNames)];
  VEdits := VEdits + [TPair<Integer, string>.Create(VAt.Index, VBase + '    function NewRow: ' + VRow + '; override;'#13#10)];
  var VBody: TMatch := TRegEx.Match(VCode, '(?im)^constructor\s+' + VClass + '\.');
  if not VBody.Success then
    VBody := TRegEx.Match(VCode, '(?im)^end\.');
  if not VBody.Success then
    Exit('the end of the unit was not found');
  VEdits := VEdits + [TPair<Integer, string>.Create(VBody.Index, 'function ' + VClass + '.NewRow: ' + VRow + ';'#13#10'begin'#13#10 +
    '  Result:= ' + CLASS_PREFIX + VRow.Substring(Length(ROW_PREFIX)) + '.Create(nil);'#13#10'end;'#13#10#13#10)];
  for var VI: Integer := High(VEdits) downto 0 do
    Insert(VEdits[VI].Value, pNew, VEdits[VI].Key);
  { the base class last: it stands before the interface list, so no position above moves }
  Delete(pNew, VHead.Groups[1].Index + Length(VMore), VHead.Groups[1].Length);
  Insert(ORM_LIST_CLASS, pNew, VHead.Groups[1].Index + Length(VMore));
  Result := '';
end;

end.
