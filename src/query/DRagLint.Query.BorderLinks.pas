unit DRagLint.Query.BorderLinks;

/// <summary>Links over a process border: one program sends a constant, another acts on it.</summary>
/// <remarks>No call leads from one program to the other. The link is the constant: the same declaration in the same source file, passed on in
/// one program and tested in the other. That the two programs are connected is declared in the manifest (indexes.protocols), the source does
/// not say it. A link does not prove that a message arrives.</remarks>

interface

uses
  System.JSON,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Query.GroupCallers;

type
  /// <summary>One place that sends a value or acts on it.</summary>
  TBorderPlace = record
    /// <summary>The routine around the place; the unit's name outside a routine.</summary>
    Routine: string;
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>Sending: argument, assigned. Handling: case, range, compared, registered, attribute, table.</summary>
    How: string;
    /// <summary>Sending: the routine that takes the value, or the variable that keeps it. Handling: the registered routine, or what carries the
    /// attribute; ''.</summary>
    Through: string;
    /// <summary>Names of the indexes that compile this place.</summary>
    Indexes: TArray<string>;
  end;

  /// <summary>What is known of a value.</summary>
  TBorderState = (
    /// <summary>Neither sent nor handled in the group.</summary>
    bsUnused,
    /// <summary>One program sends it and another one handles it.</summary>
    bsLinked,
    /// <summary>Sent, and no program of the group handles it.</summary>
    bsNoHandler,
    /// <summary>Handled, and no program of the group sends it.</summary>
    bsNoSender,
    /// <summary>Sent and handled, but every program that sends it compiles the handling code as well: which side acts is not proved.</summary>
    bsSameSide);

  /// <summary>One constant of a protocol.</summary>
  TBorderValue = record
    Name: string;
    /// <summary>Its declaration.</summary>
    FilePath: string;
    Line: Integer;
    State: TBorderState;
    /// <summary>By file and line.</summary>
    Sent: TArray<TBorderPlace>;
    /// <summary>By file and line.</summary>
    Handled: TArray<TBorderPlace>;
  end;

  /// <summary>The answer for one protocol.</summary>
  TBorderProtocol = record
    /// <summary>The declaration of the manifest, or the one the question makes.</summary>
    Protocol: TIndexProtocol;
    /// <summary>In the order of the declaration.</summary>
    Values: TArray<TBorderValue>;
    /// <summary>An index declares what the protocol names, also when Values is empty because of the names asked for.</summary>
    IsFound: Boolean;
    /// <summary>Values with a state.</summary>
    /// <param name="pState">The state.</param>
    /// <returns>Their number.</returns>
    function CountOf(pState: TBorderState): Integer;
  end;

  /// <summary>The answer over a group.</summary>
  TBorderReport = record
    Group: string;
    Protocols: TArray<TBorderProtocol>;
    /// <summary>The indexes of the group, asked or not.</summary>
    Indexes: TArray<TGroupIndexRow>;
    /// <summary>Names of the indexes that hold no value uses: built before 2.8, or by a scan that is not deep.</summary>
    WithoutUses: TArray<string>;
    /// <summary>True when every index answered in full.</summary>
    /// <returns>False makes "no handler" and "nobody sends it" doubtful.</returns>
    function IsComplete: Boolean;
  end;

  /// <summary>States to show.</summary>
  TBorderStates = set of TBorderState;

const
  /// <summary>How of a place that passes the value to a call.</summary>
  BORDER_HOW_ARGUMENT = 'argument';
  /// <summary>How the constants of a protocol can be named.</summary>
  BORDER_VALUE_FORMS = 'an enum (Unit.TEnum), one of its values (Unit.TEnum.Value), a constant (Unit.CONSTANT) or constants that begin alike (Unit.PREFIX*)';
  /// <summary>Everything but values nobody uses.</summary>
  BORDER_STATES_DEFAULT = [bsLinked, bsNoHandler, bsNoSender, bsSameSide];
  /// <summary>The words of the states, for JSON and --only.</summary>
  BORDER_STATE_NAMES: array[TBorderState] of string = ('unused', 'linked', 'no-handler', 'no-sender', 'same-side');

/// <summary>The protocols a question is about.</summary>
/// <param name="pManifest">Its Protocols are the declared ones.</param>
/// <param name="pAsked">Name of a declared one, or constants that are not declared (BORDER_VALUE_FORMS); '' = all declared.</param>
/// <returns>nil when nothing is asked and nothing is declared.</returns>
function BorderProtocolsFor(const pManifest: TIndexManifest; const pAsked: string): TArray<TIndexProtocol>;

/// <summary>Looks for the senders and handlers of each value of the protocols.</summary>
/// <param name="pGroup">A group without Error.</param>
/// <param name="pProtocols">What to look for.</param>
/// <param name="pNames">Only the values of these names; nil = all.</param>
/// <param name="pOpen">Opens an index; nil = a new read-only store for each.</param>
/// <returns>One entry for each protocol. A function that only turns a value into a text does not count as a handler.</returns>
function BuildBorderReport(const pGroup: TProjectGroup; const pProtocols: TArray<TIndexProtocol>; const pNames: TArray<string>;
  const pOpen: TGroupStoreOpener): TBorderReport;

/// <summary>Opens the indexes of a group for a question about value uses.</summary>
/// <param name="pGroup">A group without Error.</param>
/// <param name="pOpen">Opens an index; nil = a new read-only store for each.</param>
/// <returns>A report without protocols: Group, Indexes and WithoutUses are filled; the libraries are left out.</returns>
function OpenBorderIndexes(const pGroup: TProjectGroup; const pOpen: TGroupStoreOpener): TBorderReport;

/// <summary>Fills the protocols of a report whose indexes are open.</summary>
/// <param name="pReport">From OpenBorderIndexes; its Protocols are replaced.</param>
/// <param name="pProtocols">What to look for.</param>
/// <param name="pNames">Only the values of these names; nil = all.</param>
procedure ReadBorderProtocols(var pReport: TBorderReport; const pProtocols: TArray<TIndexProtocol>; const pNames: TArray<string>);

/// <summary>What a symbol has to do with the protocols, from one index.</summary>
/// <param name="pStore">The index that declares it.</param>
/// <param name="pProtocols">The declared protocols.</param>
/// <param name="pSymbol">A constant, or a routine.</param>
/// <returns>For each protocol the values concerned: the constant itself, without places; or the values the routine sends or handles, with its
/// own places. A routine registered as a handler, or with an attribute, handles too. Empty when it has nothing to do with them, and for an
/// index without value uses.</returns>
function BorderValuesOf(const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>; const pSymbol: TSymbol): TArray<TBorderProtocol>;

/// <summary>What a place does with the value, in words.</summary>
/// <param name="pPlace">The place.</param>
/// <param name="pIsSent">It is one of the senders.</param>
/// <returns>'passed to X', 'stored in X', 'case', 'registered: X' ...</returns>
function BorderHowText(const pPlace: TBorderPlace; pIsSent: Boolean): string;

/// <summary>One line about a place: routine, file, line, what it does, indexes.</summary>
/// <param name="pPlace">The place.</param>
/// <param name="pIsSent">It is one of the senders.</param>
/// <returns>One line without a line end.</returns>
function BorderPlaceText(const pPlace: TBorderPlace; pIsSent: Boolean): string;

/// <summary>True when a program that sends does not compile the handling place: the handler is on the other side.</summary>
/// <param name="pSent">A sender.</param>
/// <param name="pHandled">A handler.</param>
/// <returns>False when every program that sends compiles the handler as well.</returns>
function IsOtherSide(const pSent, pHandled: TBorderPlace): Boolean;

/// <summary>What the index could not say.</summary>
/// <param name="pReport">The answer.</param>
/// <param name="pRow">One of its Indexes.</param>
/// <returns>'' when it answered in full.</returns>
function BorderGapText(const pReport: TBorderReport; const pRow: TGroupIndexRow): string;

/// <summary>The indexes of the group, and what each could not say.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>Lines ending in CRLF.</returns>
function BorderIndexesToText(const pReport: TBorderReport): string;

/// <summary>Places as JSON.</summary>
/// <param name="pPlaces">Senders or handlers.</param>
/// <returns>[{routine, file, line, how, through, indexes}]; the caller frees it.</returns>
function BorderPlacesJson(const pPlaces: TArray<TBorderPlace>): TJSONArray;

/// <summary>The indexes of the group as JSON.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>[{name, gap, repair}]; the caller frees it.</returns>
function BorderIndexesJson(const pReport: TBorderReport): TJSONArray;

/// <summary>The answer as text.</summary>
/// <param name="pReport">The answer.</param>
/// <param name="pStates">Values with other states are counted only.</param>
/// <returns>Lines ending in CRLF.</returns>
function BorderReportToText(const pReport: TBorderReport; pStates: TBorderStates): string;

/// <summary>The answer as JSON.</summary>
/// <param name="pReport">The answer.</param>
/// <param name="pStates">Values with other states are counted only.</param>
/// <returns>A new object the caller owns: group, complete, protocols [{name, values, transport, counts {linked, no-handler, no-sender, same-side,
/// unused}, rows [{name, state, transport, file, line, sent [{routine, file, line, how, through, indexes}], handled [...]}]}], indexes [{name, gap, repair}].</returns>
function BorderReportToJson(const pReport: TBorderReport; pStates: TBorderStates): TJSONObject;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Query.CallerSites;

const
  HOW_REGISTERED = 'registered';
  HOW_ATTRIBUTE = 'attribute';
  HOW_USES: array[TValueUse] of string = ('', BORDER_HOW_ARGUMENT, HOW_REGISTERED, 'assigned', 'case', 'range', 'range', 'compared', 'index', HOW_ATTRIBUTE, 'table');
  { a handler stands in the same call or record as its value: at most so many lines below the start }
  SITE_LINES = '40';
  STATE_HEADINGS: array[TBorderState] of string = ('used by nobody', 'linked', 'sent, no handler in the group', 'handled, nobody in the group sends it',
    'sent and handled by the same programs: which side acts is not proved');
  { the statements are run for each place, on one prepared query each }
  SQL_VALUES = 'SELECT v.id, v.name, v.signature, f.path, v.start_line FROM symbols v JOIN files f ON f.id = v.file_id ';
  SQL_ENUM = 'JOIN symbols t ON t.id = v.parent_id WHERE v.kind = ''enum_value'' AND t.qualified_name = :q COLLATE NOCASE ORDER BY v.start_line, v.start_col';
  { a range over the index of the names; LIKE would read every symbol }
  SQL_CONSTANTS = 'WHERE v.kind = ''const'' AND v.qualified_name >= :q COLLATE NOCASE AND v.qualified_name < :e COLLATE NOCASE ORDER BY v.start_line, v.start_col';
  SQL_ONE_CONSTANT = 'WHERE v.kind = ''const'' AND v.qualified_name = :q COLLATE NOCASE ORDER BY v.start_line, v.start_col';
  SQL_ENUM_OF_VALUE = 'SELECT t.qualified_name, v.name FROM symbols v JOIN symbols t ON t.id = v.parent_id WHERE v.kind = ''enum_value'' ' +
    'AND v.qualified_name = :q COLLATE NOCASE LIMIT 1';
  { sorts behind every character of a name }
  AFTER_NAMES = #$FFFD;
  SQL_PLACES = 'SELECT r.symbol_id, r.file_id, f.path, u.line, u.use_kind, u.site_line, u.site_col, COALESCE(r.enclosing_symbol_id, 0), ' +
    'COALESCE(e.qualified_name, ''''), COALESCE(e.signature, '''') FROM refs r JOIN files f ON f.id = r.file_id ' +
    'JOIN value_uses u ON u.file_id = r.file_id AND u.line = r.start_line AND u.col = r.start_col LEFT JOIN symbols e ON e.id = r.enclosing_symbol_id ' +
    'WHERE r.symbol_id IN (%s) GROUP BY r.file_id, u.line, u.col ORDER BY f.path, u.line, u.col';
  SQL_SITE = 'SELECT COALESCE(s.qualified_name, r.external_target, r.name_text) FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id) WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c ' +
    'ORDER BY s.id IS NULL, r.external_target IS NULL LIMIT 1';
  SQL_HANDLER = 'SELECT s.qualified_name FROM value_uses u JOIN refs r ON r.file_id = u.file_id AND r.start_line = u.line AND r.start_col = u.col ' +
    'JOIN call_edges c ON c.ref_id = r.id JOIN symbols s ON s.id = c.target_symbol_id WHERE u.file_id = :f AND u.line BETWEEN :l AND :l + ' + SITE_LINES + ' ' +
    'AND u.site_line = :l AND u.site_col = :c AND c.edge_kind = ''address'' LIMIT 1';
  SQL_CARRIER = 'SELECT qualified_name FROM symbols WHERE file_id = :f AND start_line <= :l AND end_line >= :l AND kind IN (''method'', ''procedure'', ' +
    '''function'', ''constructor'', ''class'', ''record'', ''interface'') ORDER BY start_line DESC, end_line LIMIT 1';
  SQL_ADDRESSED = 'SELECT DISTINCT r.file_id FROM call_edges c JOIN refs r ON r.id = c.ref_id WHERE c.target_symbol_id = :s AND c.edge_kind = ''address''';

type
  TPlaceRow = record
    ValueId: Int64;
    FileId: Int64;
    FilePath: string;
    Line: Integer;
    Use: TValueUse;
    SiteLine: Integer;
    SiteCol: Integer;
    EnclosingId: Int64;
    Routine: string;
    Signature: string;
  end;

  TValueKey = record
    Position: Integer;
    Ordinal: Integer;
  end;

  { Reads one protocol out of the open indexes. }
  TBorderReader = class  // dl:ok high-response@a255 -- REVIEWED 2026-12-25 INT28: one reader of one question; the calls are its queries
  strict private
    FProtocol: TIndexProtocol;
    FNames: TArray<string>;
    { the protocol is one value of an enum: its name; '' = all values }
    FOnlyValue: string;
    FSubject: TSymbol;
    FAddressedIn: TDictionary<Int64, Boolean>;
    FValues: TList<TBorderValue>;
    FPositions: TDictionary<string, Integer>;
    FStore: ISymbolStore;
    FIndexName: string;
    FIds: TDictionary<Int64, TValueKey>;
    FNaming: TDictionary<Int64, Boolean>;
    FSite: TFDQuery;
    FHandler: TFDQuery;
    FCarrier: TFDQuery;
    procedure AddValues(const pWhere, pName: string);
    procedure LoadEnumOfValue;
    procedure LoadValues;
    function LoadPlaces: TArray<TPlaceRow>;
    function IsNamingOnly(const pRow: TPlaceRow): Boolean;
    function IsSending(const pThrough: string; pUse: TValueUse): Boolean;
    procedure AddPlace(pPosition: Integer; const pRow: TPlaceRow; pIsSent: Boolean; const pHow, pThrough: string);
    procedure AddRange(const pFirst, pLast: TPlaceRow);
    procedure AddRow(const pRow: TPlaceRow);
    function IsWanted(pPosition: Integer): Boolean;
    function IsOfSubject(const pRow: TPlaceRow): Boolean;
    procedure LoadAddressed;
  public
    constructor Create(const pProtocol: TIndexProtocol; const pNames: TArray<string>);
    destructor Destroy; override;
    procedure ReadIndex(const pStore: ISymbolStore; const pIndexName: string);
    { only what one symbol of the index has to do with the values }
    procedure ReadSubject(const pStore: ISymbolStore; const pSymbol: TSymbol);
    function Answer: TBorderProtocol;
  end;

function NewQuery(const pStore: ISymbolStore; const pSql: string): TFDQuery;
begin
  Result:= TFDQuery.Create(nil);
  Result.Connection:= ConnectionOf(pStore);
  Result.SQL.Text:= pSql;
end;

constructor TBorderReader.Create(const pProtocol: TIndexProtocol; const pNames: TArray<string>);
begin
  inherited Create;
  FProtocol:= pProtocol;
  FNames:= pNames;
  FAddressedIn:= TDictionary<Int64, Boolean>.Create;
  FValues:= TList<TBorderValue>.Create;
  FPositions:= TDictionary<string, Integer>.Create;
  FIds:= TDictionary<Int64, TValueKey>.Create;
  FNaming:= TDictionary<Int64, Boolean>.Create;
end;

destructor TBorderReader.Destroy;
begin
  FAddressedIn.Free;
  FNaming.Free;
  FIds.Free;
  FPositions.Free;
  FValues.Free;
  inherited;
end;

procedure TBorderReader.AddValues(const pWhere, pName: string);
begin
  var Q: TFDQuery:= NewQuery(FStore, SQL_VALUES + pWhere);
  try
    Q.ParamByName('q').AsWideString:= pName;
    if Assigned(Q.FindParam('e')) then
      Q.ParamByName('e').AsWideString:= pName + AFTER_NAMES;
    Q.Open;
    while not Q.Eof do
    begin
      var Value:= Default(TBorderValue);
      Value.Name:= Q.Fields[1].AsString;
      Value.FilePath:= ExpandFileName(Q.Fields[3].AsString);
      Value.Line:= Q.Fields[4].AsInteger;
      var Name:= (Value.FilePath + '|' + Value.Name).ToLower;
      var Key: TValueKey;
      if not FPositions.TryGetValue(Name, Key.Position) then
      begin
        Key.Position:= FValues.Add(Value);
        FPositions.Add(Name, Key.Position);
      end;
      Key.Ordinal:= StrToIntDef(Q.Fields[2].AsString, FIds.Count);
      FIds.Add(Q.Fields[0].AsLargeInt, Key);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ All values of the enum are read, so that a range around the one asked for is seen. }
procedure TBorderReader.LoadEnumOfValue;
begin
  var Q: TFDQuery:= NewQuery(FStore, SQL_ENUM_OF_VALUE);
  try
    Q.ParamByName('q').AsWideString:= FProtocol.Values;
    Q.Open;
    if Q.Eof then
      Exit;
    FOnlyValue:= Q.Fields[1].AsString;
    AddValues(SQL_ENUM, Q.Fields[0].AsString);
  finally
    Q.Free;
  end;
end;

procedure TBorderReader.LoadValues;
begin
  FIds.Clear;
  if FProtocol.Values.EndsWith('*') then
  begin
    AddValues(SQL_CONSTANTS, FProtocol.Values.TrimRight(['*']));
    Exit;
  end;
  AddValues(SQL_ENUM, FProtocol.Values);
  if FIds.Count = 0 then
    AddValues(SQL_ONE_CONSTANT, FProtocol.Values);
  if FIds.Count = 0 then
    LoadEnumOfValue;
end;

function TBorderReader.LoadPlaces: TArray<TPlaceRow>;
begin
  var Ids: TArray<string>:= nil;
  for var Id in FIds.Keys do
    Ids:= Ids + [Id.ToString];
  var Rows:= TList<TPlaceRow>.Create;
  var Q:= NewQuery(FStore, Format(SQL_PLACES, [string.Join(',', Ids)]));
  try
    Q.Open;
    while not Q.Eof do
    begin
      var Row: TPlaceRow;
      Row.ValueId:= Q.Fields[0].AsLargeInt;
      Row.FileId:= Q.Fields[1].AsLargeInt;
      Row.FilePath:= ExpandFileName(Q.Fields[2].AsString);
      Row.Line:= Q.Fields[3].AsInteger;
      Row.Use:= TValueUse(Q.Fields[4].AsInteger);
      Row.SiteLine:= Q.Fields[5].AsInteger;
      Row.SiteCol:= Q.Fields[6].AsInteger;
      Row.EnclosingId:= Q.Fields[7].AsLargeInt;
      Row.Routine:= Q.Fields[8].AsString;
      Row.Signature:= Q.Fields[9].AsString;
      Rows.Add(Row);
      Q.Next;
    end;
    Result:= Rows.ToArray;
  finally
    Q.Free;
    Rows.Free;
  end;
end;

{ True for a function that returns a text and calls nothing: it gives the value a name. }
function TBorderReader.IsNamingOnly(const pRow: TPlaceRow): Boolean;
begin
  if (pRow.EnclosingId = 0) or not EndsText(': string', pRow.Signature) then
    Exit(False);
  if not FNaming.TryGetValue(pRow.EnclosingId, Result) then
  begin
    Result:= FStore.GetCallEdgesFromSymbol(pRow.EnclosingId) = nil;
    FNaming.Add(pRow.EnclosingId, Result);
  end;
end;

{ The answer of one of the prepared queries for the site of a place; ''. }
function TextAt(pQuery: TFDQuery; const pRow: TPlaceRow): string;
begin
  if pRow.SiteLine = 0 then
    Exit('');
  pQuery.ParamByName('f').AsLargeInt:= pRow.FileId;
  pQuery.ParamByName('l').AsInteger:= pRow.SiteLine;
  if pQuery.FindParam('c') <> nil then
    pQuery.ParamByName('c').AsInteger:= pRow.SiteCol;
  pQuery.Open;
  try
    Result:= if pQuery.Eof then '' else pQuery.Fields[0].AsString;
  finally
    pQuery.Close;
  end;
end;

function TBorderReader.IsSending(const pThrough: string; pUse: TValueUse): Boolean;
begin
  if FProtocol.Send = nil then
    Exit(pUse in [vuArgument, vuAssigned]);
  Result:= False;
  if pUse = vuArgument then
    for var Name in FProtocol.Send do
      Result:= Result or SameText(Name, pThrough) or EndsText('.' + Name, pThrough);
end;

procedure TBorderReader.AddPlace(pPosition: Integer; const pRow: TPlaceRow; pIsSent: Boolean; const pHow, pThrough: string);
begin
  var Value:= FValues[pPosition];
  var Places:= if pIsSent then Value.Sent else Value.Handled;
  for var I:= 0 to High(Places) do
    if (Places[I].Line = pRow.Line) and (Places[I].How = pHow) and SameText(Places[I].FilePath, pRow.FilePath) and (Places[I].Through = pThrough) then
    begin
      if not MatchText(FIndexName, Places[I].Indexes) then
        Places[I].Indexes:= Places[I].Indexes + [FIndexName];
      Exit;
    end;
  var Place: TBorderPlace;
  Place.Routine:= if pRow.Routine <> '' then pRow.Routine else TPath.GetFileNameWithoutExtension(pRow.FilePath);
  Place.FilePath:= pRow.FilePath;
  Place.Line:= pRow.Line;
  Place.How:= pHow;
  Place.Through:= pThrough;
  Place.Indexes:= [FIndexName];
  if pIsSent then
    Value.Sent:= Value.Sent + [Place]
  else
    Value.Handled:= Value.Handled + [Place];
  FValues[pPosition]:= Value;
end;

{ The values of a range: its ends and all between them. }
procedure TBorderReader.AddRange(const pFirst, pLast: TPlaceRow);
begin
  if IsNamingOnly(pFirst) then
    Exit;
  var First:= FIds[pFirst.ValueId];
  var Last:= FIds[pLast.ValueId];
  for var Key in FIds.Values do
    if InRange(Key.Ordinal, First.Ordinal, Last.Ordinal) and IsWanted(Key.Position) then
      AddPlace(Key.Position, pFirst, False, HOW_USES[vuRangeFirst], '');
end;

function TBorderReader.IsWanted(pPosition: Integer): Boolean;
begin
  var Name: string:= FValues[pPosition].Name;
  Result:= ((FNames = nil) or MatchText(Name, FNames)) and ((FOnlyValue = '') or SameText(Name, FOnlyValue));
end;

{ The files that take the address of the subject: only a place there can register it. }
procedure TBorderReader.LoadAddressed;
begin
  FAddressedIn.Clear;
  var Q:= NewQuery(FStore, SQL_ADDRESSED);
  try
    Q.ParamByName('s').AsLargeInt:= FSubject.Id;
    Q.Open;
    while not Q.Eof do
    begin
      FAddressedIn.Add(Q.Fields[0].AsLargeInt, True);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

{ True without a subject; else when the place lies in it, registers it, or is an attribute on it. }
function TBorderReader.IsOfSubject(const pRow: TPlaceRow): Boolean;
begin
  if (FSubject.Id = 0) or (pRow.EnclosingId = FSubject.Id) then
    Exit(True);
  if pRow.Use = vuAttribute then
    Exit(SameText(TextAt(FCarrier, pRow), FSubject.QualifiedName));
  Result:= (pRow.Use in [vuArgument, vuAssigned, vuTable, vuIndex]) and FAddressedIn.ContainsKey(pRow.FileId)
    and SameText(TextAt(FHandler, pRow), FSubject.QualifiedName);
end;

procedure TBorderReader.AddRow(const pRow: TPlaceRow);
begin
  var Position:= FIds[pRow.ValueId].Position;
  if not IsWanted(Position) or not IsOfSubject(pRow) then
    Exit;
  if pRow.Use in [vuArgument, vuAssigned, vuTable, vuIndex] then
  begin
    var Handler:= TextAt(FHandler, pRow);
    if Handler <> '' then
    begin
      AddPlace(Position, pRow, False, HOW_REGISTERED, Handler);
      Exit;
    end;
    var Through:= if pRow.Use in [vuArgument, vuAssigned] then TextAt(FSite, pRow) else '';
    if IsSending(Through, pRow.Use) then
      AddPlace(Position, pRow, True, HOW_USES[pRow.Use], Through);
  end
  else if pRow.Use = vuHandlerArgument then
    AddPlace(Position, pRow, False, HOW_REGISTERED, 'an anonymous method')
  else if pRow.Use = vuAttribute then
    AddPlace(Position, pRow, False, HOW_ATTRIBUTE, TextAt(FCarrier, pRow))
  else if (pRow.Use in [vuCaseLabel, vuCompared]) and not IsNamingOnly(pRow) then
    AddPlace(Position, pRow, False, HOW_USES[pRow.Use], '');
end;

procedure TBorderReader.ReadIndex(const pStore: ISymbolStore; const pIndexName: string);
begin
  FStore:= pStore;
  FIndexName:= pIndexName;
  FNaming.Clear;
  LoadValues;
  if FIds.Count = 0 then
    Exit;
  FSite:= NewQuery(pStore, SQL_SITE);
  FHandler:= NewQuery(pStore, SQL_HANDLER);
  FCarrier:= NewQuery(pStore, SQL_CARRIER);
  try
    var Rows:= LoadPlaces;
    for var I:= 0 to High(Rows) do
      if Rows[I].Use = vuRangeFirst then
      begin
        { the other end is the next name of the source; an end that is no value of this protocol proves nothing }
        if (I < High(Rows)) and (Rows[I + 1].Use = vuRangeLast) and (Rows[I + 1].FileId = Rows[I].FileId) and IsOfSubject(Rows[I]) then
          AddRange(Rows[I], Rows[I + 1]);
      end
      else
        AddRow(Rows[I]);
  finally
    FreeAndNil(FCarrier);
    FreeAndNil(FHandler);
    FreeAndNil(FSite);
  end;
end;

procedure TBorderReader.ReadSubject(const pStore: ISymbolStore; const pSymbol: TSymbol);
begin
  FStore:= pStore;
  if pSymbol.Kind not in [skEnumValue, skConstDecl] then
  begin
    FSubject:= pSymbol;
    LoadAddressed;
    ReadIndex(pStore, '');
    Exit;
  end;
  LoadValues;
  var Key: TValueKey;
  FNames:= [if FIds.TryGetValue(pSymbol.Id, Key) then FValues[Key.Position].Name else ''];
end;

function IsOtherSide(const pSent, pHandled: TBorderPlace): Boolean;
begin
  for var Name in pSent.Indexes do
    if not MatchText(Name, pHandled.Indexes) then
      Exit(True);
  Result:= False;
end;

function StateOf(const pValue: TBorderValue): TBorderState;
begin
  if (pValue.Sent = nil) and (pValue.Handled = nil) then
    Exit(bsUnused);
  if pValue.Handled = nil then
    Exit(bsNoHandler);
  if pValue.Sent = nil then
    Exit(bsNoSender);
  for var Sent in pValue.Sent do
    for var Handled in pValue.Handled do
      if IsOtherSide(Sent, Handled) then
        Exit(bsLinked);
  Result:= bsSameSide;
end;

function SortedPlaces(const pPlaces: TArray<TBorderPlace>): TArray<TBorderPlace>;
begin
  Result:= Copy(pPlaces);
  TArray.Sort<TBorderPlace>(Result, TComparer<TBorderPlace>.Construct(
    function(const pLeft, pRight: TBorderPlace): Integer
    begin
      Result:= CompareText(pLeft.FilePath, pRight.FilePath);
      if Result = 0 then
        Result:= pLeft.Line - pRight.Line;
      if Result = 0 then
        Result:= CompareText(pLeft.How + pLeft.Through, pRight.How + pRight.Through);
    end));
end;

function TBorderReader.Answer: TBorderProtocol;
begin
  Result.Protocol:= FProtocol;
  Result.IsFound:= FValues.Count > 0;
  Result.Values:= nil;
  for var I:= 0 to FValues.Count - 1 do
    if IsWanted(I) then
    begin
      var Value:= FValues[I];
      var Row:= Value;
      Row.State:= StateOf(Value);
      Row.Sent:= SortedPlaces(Value.Sent);
      Row.Handled:= SortedPlaces(Value.Handled);
      Result.Values:= Result.Values + [Row];
    end;
end;

{ An index without the table, or with an empty one: a new engine creates the table before the files are read again. }
function HasValueUses(const pStore: ISymbolStore): Boolean;
begin
  var Q:= NewQuery(pStore, 'SELECT 1 FROM sqlite_master WHERE type = ''table'' AND name = ''value_uses''');
  try
    Q.Open;
    Result:= not Q.Eof;
    if not Result then
      Exit;
    Q.Close;
    Q.SQL.Text:= 'SELECT 1 FROM value_uses LIMIT 1';
    Q.Open;
    Result:= not Q.Eof;
  finally
    Q.Free;
  end;
end;

function BorderProtocolsFor(const pManifest: TIndexManifest; const pAsked: string): TArray<TIndexProtocol>;
begin
  if pAsked = '' then
    Exit(pManifest.Protocols);
  for var Protocol in pManifest.Protocols do
    if SameText(Protocol.Name, pAsked) then
    begin
      Result:= [Protocol];
      Exit;
    end;
  var Asked:= Default(TIndexProtocol);
  Asked.Name:= pAsked;
  Asked.Values:= pAsked;
  Result:= [Asked];
end;

function OpenBorderIndexes(const pGroup: TProjectGroup; const pOpen: TGroupStoreOpener): TBorderReport;
begin
  Result:= Default(TBorderReport);
  Result.Group:= pGroup.Name;
  for var Member in pGroup.Members do
    if not Member.IsLibrary then
    begin
      var Row:= Default(TGroupIndexRow);
      Row.Member:= Member;
      OpenGroupIndex(Row, pOpen);
      if (Row.Store <> nil) and ((ConnectionOf(Row.Store) = nil) or not HasValueUses(Row.Store)) then
        Result.WithoutUses:= Result.WithoutUses + [Member.Name];
      if not Row.IsComplete or MatchText(Member.Name, Result.WithoutUses) then
        Row.Repair:= Member.Repair;
      Result.Indexes:= Result.Indexes + [Row];
    end;
end;

procedure ReadBorderProtocols(var pReport: TBorderReport; const pProtocols: TArray<TIndexProtocol>; const pNames: TArray<string>);
begin
  pReport.Protocols:= nil;
  for var Protocol in pProtocols do
  begin
    var Reader:= TBorderReader.Create(Protocol, pNames);
    try
      for var Row in pReport.Indexes do
        if (Row.Store <> nil) and not MatchText(Row.Member.Name, pReport.WithoutUses) then
          Reader.ReadIndex(Row.Store, Row.Member.Name);
      pReport.Protocols:= pReport.Protocols + [Reader.Answer];
    finally
      Reader.Free;
    end;
  end;
end;

function BuildBorderReport(const pGroup: TProjectGroup; const pProtocols: TArray<TIndexProtocol>; const pNames: TArray<string>;
  const pOpen: TGroupStoreOpener): TBorderReport;
begin
  Result:= OpenBorderIndexes(pGroup, pOpen);
  ReadBorderProtocols(Result, pProtocols, pNames);
end;

function BorderValuesOf(const pStore: ISymbolStore; const pProtocols: TArray<TIndexProtocol>; const pSymbol: TSymbol): TArray<TBorderProtocol>;
begin
  Result:= nil;
  if (pStore = nil) or (pSymbol.Id <= 0) or (pSymbol.Kind not in ROUTINE_KINDS + [skEnumValue, skConstDecl]) or (ConnectionOf(pStore) = nil)
    or not HasValueUses(pStore) then
    Exit;
  for var Protocol in pProtocols do
  begin
    var Reader:= TBorderReader.Create(Protocol, nil);
    try
      Reader.ReadSubject(pStore, pSymbol);
      var Found:= Reader.Answer;
      var Concerned: TArray<TBorderValue>:= nil;
      for var Value in Found.Values do
        if (pSymbol.Kind not in ROUTINE_KINDS) or (Value.State <> bsUnused) then
          Concerned:= Concerned + [Value];
      Found.Values:= Concerned;
      if Concerned <> nil then
        Result:= Result + [Found];
    finally
      Reader.Free;
    end;
  end;
end;
function TBorderProtocol.CountOf(pState: TBorderState): Integer;
begin
  Result:= 0;
  for var Value in Values do
    if Value.State = pState then
      Inc(Result);
end;

function TBorderReport.IsComplete: Boolean;
begin
  if WithoutUses <> nil then
    Exit(False);
  for var Row in Indexes do
    if not Row.IsComplete then
      Exit(False);
  Result:= True;
end;

function BorderGapText(const pReport: TBorderReport; const pRow: TGroupIndexRow): string;
begin
  Result:= GapOf(pRow);
  if MatchText(pRow.Member.Name, pReport.WithoutUses) then
    Result:= 'BUILT WITHOUT VALUE USES: it cannot say what a constant is used for, no answer from it' + (if Result = '' then '' else '; ' + Result);
end;

function BorderHowText(const pPlace: TBorderPlace; pIsSent: Boolean): string;
begin
  Result:= if pIsSent then (if pPlace.How = 'assigned' then 'stored in ' else 'passed to ') + pPlace.Through
    else if pPlace.Through = '' then pPlace.How else pPlace.How + ': ' + pPlace.Through;
end;

function BorderPlaceText(const pPlace: TBorderPlace; pIsSent: Boolean): string;
begin
  Result:= Format('%s  (%s:%d)  [%s]  in %s', [pPlace.Routine, pPlace.FilePath, pPlace.Line, BorderHowText(pPlace, pIsSent), string.Join(', ', pPlace.Indexes)]);
end;

procedure AddProtocolText(pText: TStringBuilder; const pProtocol: TBorderProtocol; pStates: TBorderStates);
begin
  var Declared:= pProtocol.Protocol;
  pText.AppendLine(Format('%s%s%s', [if Declared.Name = Declared.Values then '' else Declared.Name + ' = ', Declared.Values, if Declared.Transport = '' then '' else ', over ' + Declared.Transport]));
  if pProtocol.Values = nil then
    pText.AppendLine(if pProtocol.IsFound then '  no constant of it has the name that was asked for'
      else Format('  no index of the group that answered declares %s as %s', [Declared.Values, BORDER_VALUE_FORMS]));
  for var State in [bsLinked, bsNoHandler, bsNoSender, bsSameSide, bsUnused] do
  begin
    if pProtocol.CountOf(State) = 0 then
      Continue;
    pText.AppendLine(Format('  %d %s%s', [pProtocol.CountOf(State), STATE_HEADINGS[State], if State in pStates then ':' else '']));
    if State not in pStates then
      Continue;
    for var Value in pProtocol.Values do
      if Value.State = State then
      begin
        pText.AppendLine('    ' + Value.Name + (if (State = bsLinked) and (Declared.Transport <> '') then '  over ' + Declared.Transport else ''));
        for var Place in Value.Sent do
          pText.AppendLine('      sent by     ' + BorderPlaceText(Place, True));
        for var Place in Value.Handled do
          pText.AppendLine('      handled by  ' + BorderPlaceText(Place, False));
      end;
  end;
end;

function BorderIndexesToText(const pReport: TBorderReport): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendLine(Format('Indexes of group %s:', [pReport.Group]));
    for var Row in pReport.Indexes do
    begin
      var Gap:= BorderGapText(pReport, Row);
      if Row.Member.Remark <> '' then
        Text.AppendLine(Format('  %s: %s', [Row.Member.Name, Row.Member.Remark]));
      Text.AppendLine(Format('  %s: %s', [Row.Member.Name, if Gap = '' then 'answered' else Gap]));
      if Row.Repair <> '' then
        Text.AppendLine('    repair: ' + Row.Repair);
    end;
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function BorderReportToText(const pReport: TBorderReport; pStates: TBorderStates): string;
begin
  var Text:= TStringBuilder.Create;
  try
    for var Protocol in pReport.Protocols do
      AddProtocolText(Text, Protocol, pStates);
    Text.Append(BorderIndexesToText(pReport));
    Text.AppendLine('A link means: one program passes the constant on and another one acts on it. It does not prove that a message arrives.' +
      (if pReport.IsComplete then '' else ' INCOMPLETE: repair the indexes marked above before you trust a missing side.'));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function BorderPlacesJson(const pPlaces: TArray<TBorderPlace>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Place in pPlaces do
  begin
    var Row:= TJSONObject.Create;
    Result.AddElement(Row);
    Row.AddPair('routine', Place.Routine);
    Row.AddPair('file', Place.FilePath);
    Row.AddPair('line', TJSONNumber.Create(Place.Line));
    Row.AddPair('how', Place.How);
    Row.AddPair('through', Place.Through);
    var Names:= TJSONArray.Create;
    Row.AddPair('indexes', Names);
    for var Name in Place.Indexes do
      Names.Add(Name);
  end;
end;

function ProtocolJson(const pProtocol: TBorderProtocol; pStates: TBorderStates): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', pProtocol.Protocol.Name);
  Result.AddPair('values', pProtocol.Protocol.Values);
  Result.AddPair('transport', pProtocol.Protocol.Transport);
  var Counts:= TJSONObject.Create;
  Result.AddPair('counts', Counts);
  for var State:= Low(TBorderState) to High(TBorderState) do
    Counts.AddPair(BORDER_STATE_NAMES[State], TJSONNumber.Create(pProtocol.CountOf(State)));
  var Rows:= TJSONArray.Create;
  Result.AddPair('rows', Rows);
  for var Value in pProtocol.Values do
    if Value.State in pStates then
    begin
      var Row:= TJSONObject.Create;
      Rows.AddElement(Row);
      Row.AddPair('name', Value.Name);
      Row.AddPair('state', BORDER_STATE_NAMES[Value.State]);
      Row.AddPair('transport', pProtocol.Protocol.Transport);
      Row.AddPair('file', Value.FilePath);
      Row.AddPair('line', TJSONNumber.Create(Value.Line));
      Row.AddPair('sent', BorderPlacesJson(Value.Sent));
      Row.AddPair('handled', BorderPlacesJson(Value.Handled));
    end;
end;

function BorderIndexesJson(const pReport: TBorderReport): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Row in pReport.Indexes do
  begin
    var Index:= TJSONObject.Create;
    Result.AddElement(Index);
    Index.AddPair('name', Row.Member.Name);
    Index.AddPair('gap', BorderGapText(pReport, Row));
    Index.AddPair('repair', Row.Repair);
  end;
end;

function BorderReportToJson(const pReport: TBorderReport; pStates: TBorderStates): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('group', pReport.Group);
  Result.AddPair('complete', TJSONBool.Create(pReport.IsComplete));
  var Protocols:= TJSONArray.Create;
  Result.AddPair('protocols', Protocols);
  for var Protocol in pReport.Protocols do
    Protocols.AddElement(ProtocolJson(Protocol, pStates));
  Result.AddPair('indexes', BorderIndexesJson(pReport));
end;

end.