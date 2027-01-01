unit DRagLint.FieldRepo.EventSide;

{ drag-lint 2.9 -- lane FEV29-A: which side runs a stored field event, client, server or both. One DL_EVENT_SIDES row
  (schema 13) per event whose code the repository holds. The side is derived by rule D1 (below) or set by hand. No event is
  refused for the server: that can be an application server with functions of its own.

  Rule D1. Events that calculate or check (OnCalcFields, OnValidate, OnChange of a field) and dataset events (BeforePost,
  OnNewRecord, ...) run on both sides. Display, grid and editor events, and an event the rule does not know, run in the client.
  Code marked for the server that uses a user interface name (rules\event-side-ui-names.json) gets a warning, no other side.
  A reader never trusts a stored derived row: the code may have changed since. It derives again; only a hand-set row wins.
  The rows are stored for readers that have SQL and not this unit. }

interface

uses
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- the side rows are a table of that schema

const
  /// <summary>Values of DL_EVENT_SIDES.SIDE.</summary>
  EVENT_SIDE_CLIENT = 'client';
  EVENT_SIDE_SERVER = 'server';
  EVENT_SIDE_BOTH = 'both';
  /// <summary>Values of DL_EVENT_SIDES.SIDE_SOURCE: found by the rule, or set by hand (never overwritten by the rule).</summary>
  EVENT_SIDE_DERIVED = 'derived';
  EVENT_SIDE_SET = 'set';
  /// <summary>EVENT_NAME of a calculation body (DL_FIELDS_INFO.CALC_BODY).</summary>
  EVENT_CALC = 'OnCalcFields';
  /// <summary>SCOPE of a grid view event (DL_GRID_VIEW_EVENTS); OWNER_NAME is the form then and ITEM_NAME the view.</summary>
  EVENT_SCOPE_VIEW = 'View';
  /// <summary>SCOPE of a dataset event (DL_DATASET_EVENTS, schema 14); ITEM_NAME is '' then.</summary>
  EVENT_SCOPE_DATASET = 'Dataset';
  /// <summary>Start of a warning about user interface in code for the server.</summary>
  EVENT_WARNING_UI = 'the code uses ';
  /// <summary>The list of user interface names, relative to the folder of the program.</summary>
  EVENT_UI_NAMES_FILE = 'event-side-ui-names.json';

type
  /// <summary>One stored event and the side that runs it.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrEventSide = record
    /// <summary>The table; for scope View the form; for scope Dataset `@form.dataset` when the dataset has no single table.</summary>
    Owner: string;
    /// <summary>The field; for scope View the grid view; '' for scope Dataset.</summary>
    Item: string;
    /// <summary>Field, the layout type of a DL_LAYOUT_EVENTS row, View, or Dataset.</summary>
    Scope: string;
    /// <summary>The event, e.g. OnValidate; OnCalcFields for a calculation body.</summary>
    Event: string;
    /// <summary>client, server or both.</summary>
    Side: string;
    /// <summary>derived or set.</summary>
    Source: string;
    /// <summary>Why the rule gave this side; '' for a hand-set side.</summary>
    Reason: string;
    /// <summary>Why code marked server or both may not run on a server: the user interface name it uses, or that the list of
    /// names cannot be read; '' = nothing found. Never stored.</summary>
    Warning: string;
    /// <summary>The stored code; '' for a row that was read from DL_EVENT_SIDES.</summary>
    Code: string;
    /// <summary>Scope Dataset only: the fields the code touches, `QTY, CODE`.</summary>
    Fields: string;
    /// <summary>Scope Dataset only: why the owner is no table; '' = it is one.</summary>
    Note: string;
    /// <summary>The address `repo event-side --set` takes.</summary>
    /// <returns>Owner.Item.Event; Owner.Event for a dataset event.</returns>
    function Path: string;
    /// <summary>True for an event of the dataset itself: Item is '' then.</summary>
    function IsOfDataset: Boolean;
  end;

  /// <summary>What a stored row has to become to agree with the rule.</summary>
  TFrEventSideChangeKind = (esAdd, esUpdate, esRemove);

  /// <summary>One change DeriveEventSides finds.</summary>
  TFrEventSideChange = record
    Kind: TFrEventSideChangeKind;
    /// <summary>The event as it will be stored; for esRemove the stored row that goes.</summary>
    Event: TFrEventSide;
    /// <summary>The stored side before the change; '' for esAdd.</summary>
    OldSide: string;
  end;

  /// <summary>Number of events per side.</summary>
  TFrEventSideCounts = record
    Client, Server, Both: Integer;
    /// <summary>How many events have a Warning.</summary>
    Warnings: Integer;
    /// <summary>How many of them were set by hand.</summary>
    ByHand: Integer;
    /// <summary>All events.</summary>
    /// <returns>The sum of the three sides.</returns>
    function Total: Integer;
  end;

  /// <summary>A side that cannot be set: a wrong form, an unknown side, or no such event.</summary>
  EFrEventSideError = class(ERepoError);

  /// <summary>The user interface names, as the JSON list gives them.</summary>
  /// <remarks>A value type; no ownership.</remarks>
  TFrUiNames = record
    Routines, Objects, Types, TypePrefixes, Members, Units: TArray<string>;
    /// <summary>Reads the list.</summary>
    /// <param name="pFileName">The JSON file.</param>
    /// <returns>The names.</returns>
    /// <exception cref="ERepoError">The file is missing, is no JSON object, or lacks one of the lists.</exception>
    class function Load(const pFileName: string): TFrUiNames; static;
    /// <summary>The first user interface name some event code uses.</summary>
    /// <param name="pBody">The stored code. Strings, comments and `{{FIELD}}` macros do not count.</param>
    /// <returns>The name as the code writes it, '' when there is none.</returns>
    /// <remarks>Reads the code alone: a component of a form (edtQty.Text) is not recognised by its name, and a name in a
    /// conditional branch counts whatever the define is.</remarks>
    function FirstUse(const pBody: string): string;
  end;

/// <summary>The names some code takes from outside: what it declares itself and the member of something else (Log.Add gives
/// Log) are left out, a member of Self counts.</summary>
/// <param name="pCode">Event code or a whole routine; strings, comments and {{FIELD}} macros are no names.</param>
/// <returns>Each name once, as the code writes it first; keywords are among them.</returns>
function EventOuterNames(const pCode: string): TArray<string>;

/// <summary>The list of user interface names of this installation.</summary>
/// <returns>The full path of EVENT_UI_NAMES_FILE beside the program; the file may be missing.</returns>
function EventUiNamesFile: string;

/// <summary>The side rule D1 gives an event.</summary>
/// <param name="pScope">Field, a layout type, View, or Dataset.</param>
/// <param name="pEvent">The event; case does not matter.</param>
/// <param name="pReason">Receives why.</param>
/// <returns>client or both; server alone is only set by hand.</returns>
function DeriveEventSide(const pScope, pEvent: string; out pReason: string): string;

/// <summary>Every event with stored code and the side that runs it: the hand-set side, else the one rule D1 gives now.</summary>
/// <param name="pRepo">An open repository of any schema.</param>
/// <param name="pOwner">Only this table (or form, for scope View); '' = all.</param>
/// <returns>Events in the order fields, layout events, grid view events; each by name.</returns>
/// <remarks>Reads only. When the list of names cannot be read, every event marked server or both has the cause as Warning.</remarks>
function LoadEventSides(pRepo: TFDConnection; const pOwner: string = ''): TArray<TFrEventSide>;

/// <summary>LoadEventSides with the stored code of each event.</summary>
/// <param name="pRepo">An open repository of any schema.</param>
/// <param name="pOwner">Only this table (or form, for scope View); '' = all.</param>
/// <param name="pBodies">Receives the code; the same index as the result.</param>
/// <returns>The events, as LoadEventSides.</returns>
function LoadEventCode(pRepo: TFDConnection; const pOwner: string; out pBodies: TArray<string>): TArray<TFrEventSide>;

/// <summary>The names some event code takes from outside: no member of something, not declared in the code.</summary>
/// <param name="pBody">The stored code. Strings, comments and `{{FIELD}}` macros do not count.</param>
/// <returns>Each name once, as the code first writes it, with reserved words and routines of the language too. A name behind a
/// name (`uShared.GCount`) is there as both words, because the first one can be a unit.</returns>
function OuterNames(const pBody: string): TArray<string>;

/// <summary>Counts events per side.</summary>
/// <param name="pEvents">The events of LoadEventSides.</param>
/// <returns>The counts.</returns>
function CountEventSides(const pEvents: TArray<TFrEventSide>): TFrEventSideCounts;

/// <summary>One line for the counts.</summary>
/// <param name="pCounts">The counts.</param>
/// <returns>e.g. `3 events: 1 client, 0 server, 2 both (1 set by hand)`; with warnings also `; 1 with a warning`.</returns>
function EventSideCountsText(const pCounts: TFrEventSideCounts): string;

/// <summary>The events as a JSON array of objects table, field, scope, event, side, source, reason, warning; a dataset event
/// also has fields and note.</summary>
/// <param name="pEvents">The events.</param>
/// <returns>A new array; the caller owns it.</returns>
function EventSidesJson(const pEvents: TArray<TFrEventSide>): TJSONArray;

/// <summary>What the stored rows need to agree with rule D1.</summary>
/// <param name="pRepo">An open repository of any schema (below 13 every event is an esAdd).</param>
/// <param name="pOwner">Only this table (or form); '' = all.</param>
/// <returns>The changes; a hand-set row is never among them, also when its event is gone.</returns>
function DeriveEventSides(pRepo: TFDConnection; const pOwner: string = ''): TArray<TFrEventSideChange>;

/// <summary>Writes changes of DeriveEventSides.</summary>
/// <param name="pRepo">An open repository of schema 13 or later; the caller owns the transaction.</param>
/// <param name="pChanges">The changes.</param>
procedure StoreEventSides(pRepo: TFDConnection; const pChanges: TArray<TFrEventSideChange>);

/// <summary>Sets the side of an event by hand, or gives it back to the rule.</summary>
/// <param name="pRepo">An open repository of schema 13 or later; the caller owns the transaction.</param>
/// <param name="pAssignment">TABLE.FIELD.Event=client | server | both | derived, TABLE.Event=... for a dataset event. The table may be a dataset home with a
/// dot in it: the last two parts are field and event.</param>
/// <returns>The events it changed: more than one when the same event is stored for several layouts.</returns>
/// <exception cref="EFrEventSideError">The text has another form, the side is unknown, or no such event has code.</exception>
function SetEventSide(pRepo: TFDConnection; const pAssignment: string): TArray<TFrEventSide>;

/// <summary>What to do before sides can be stored in an older repository.</summary>
/// <param name="pRepo">An open repository.</param>
/// <param name="pPath">Its file, for the command.</param>
/// <returns>'' at schema 13 or later; else the schema it has, the one it needs and the migrate command.</returns>
function EventSideSchemaNote(pRepo: TFDConnection; const pPath: string): string;

implementation

uses
  System.SysUtils,
  DRagLint.Sql.WideBind,
  DRagLint.Core.Encoding,
  DRagLint.Core.RuleFiles, { RuleDataFile }
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.Kinds; // dl:unit DRagLint.FieldRepo.Kinds accepted -- its event columns are the events this unit lists

const
  HARD_SPACE = #$00A0; // a blank to the compiler
  REASON_CLIENT_EVENT = 'display, grid and editor events run in the client';
  REASON_UNKNOWN_EVENT = 'the rule does not know this event';
  REASON_SHARED = 'events that calculate or check run on both sides';
  REASON_DATASET = 'dataset events run on both sides';

  EVENT_VALIDATE = 'OnValidate';
  EVENT_CHANGE = 'OnChange';
  { TDataSet events without the display and error ones }
  DATASET_EVENTS: array [0..20] of string = ('BeforeOpen', 'AfterOpen', 'BeforeClose', 'AfterClose', 'BeforeInsert', 'AfterInsert',
    'BeforeEdit', 'AfterEdit', 'BeforePost', 'AfterPost', 'BeforeCancel', 'AfterCancel', 'BeforeDelete', 'AfterDelete',
    'BeforeScroll', 'AfterScroll', 'BeforeRefresh', 'AfterRefresh', 'OnNewRecord', 'OnFilterRecord', 'OnUpdateRecord');
  KEY_SEPARATOR = #9;
  NAME_SELF = 'Self';
  KIND_AGGREGATE = 5; // FIELD_KIND whose CALC_BODY is an expression, no code
  VERSION_LAYOUT_EVENTS = 2; // also of CALC_BODY
  VERSION_EVENT_COLUMNS = 3;
  PATH_PARTS_MIN = 2; // table and event of a dataset; a field event has the field between them
  { field positions of the queries below: the key first, then what the row holds }
  ROW_OWNER = 0;
  ROW_ITEM = 1;
  ROW_SCOPE = 2;
  ROW_EVENT = 3;
  ROW_VALUE = 4; // the code, or the side
  ROW_SOURCE = 5;
  ROW_REASON = 6;
  { DL_DATASET_EVENTS: OWNER_NAME, the two below, EVENT_NAME, EVENT_CODE }
  DATASET_ROW_FIELDS = 1;
  DATASET_ROW_NOTE = 2;
  { DL_FIELDS_INFO: table, field, FIELD_KIND, CALC_BODY, then the columns of FR_EVENT_COLUMNS in their order }
  FIELD_ROW_KIND = 2;
  FIELD_ROW_CALC = 3;
  FIELD_ROW_EVENTS = 4;
  SQL_DELETE = 'DELETE FROM "DL_EVENT_SIDES" WHERE UPPER("OWNER_NAME") = UPPER(:O) AND UPPER("ITEM_NAME") = UPPER(:I) AND ' +
    'UPPER("SCOPE") = UPPER(:S) AND UPPER("EVENT_NAME") = UPPER(:E)';
  SQL_INSERT = 'INSERT INTO "DL_EVENT_SIDES" ("OWNER_NAME", "ITEM_NAME", "SCOPE", "EVENT_NAME", "SIDE", "SIDE_SOURCE", "REASON") ' +
    'VALUES (:O, :I, :S, :E, :D, :R, :T)';

type
  { One event as the repository holds it. }
  TStoredEvent = record
    Side: TFrEventSide; // Owner, Item, Scope and Event are filled
    Body: string;
  end;

{ TFrEventSide }

function TFrEventSide.Path: string;
begin
  Result := Owner + (if IsOfDataset then '' else '.' + Item) + '.' + Event;
end;

function TFrEventSide.IsOfDataset: Boolean;
begin
  Result := SameText(Scope, EVENT_SCOPE_DATASET);
end;

{ TFrEventSideCounts }

function TFrEventSideCounts.Total: Integer;
begin
  Result := Client + Server + Both;
end;

{ TFrUiNames }

class function TFrUiNames.Load(const pFileName: string): TFrUiNames;
var
  VRoot: TJSONValue;

  function Names(const pKey: string): TArray<string>;
  var
    VList, VItem: TJSONValue;
  begin
    Result := nil;
    VList := TJSONObject(VRoot).GetValue(pKey);
    if VList is not TJSONArray then
      raise ERepoError.CreateFmt('%s: the list "%s" is missing', [pFileName, pKey]);
    for VItem in TJSONArray(VList) do
      Result := Result + [VItem.Value];
  end;

begin
  if not TFile.Exists(pFileName) then
    raise ERepoError.CreateFmt('the list of user interface names is missing: %s', [pFileName]);
  VRoot := TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(pFileName));
  try
    if VRoot is not TJSONObject then
      raise ERepoError.CreateFmt('the list of user interface names is no JSON object: %s', [pFileName]);
    Result.Routines := Names('routines');
    Result.Objects := Names('objects');
    Result.Types := Names('types');
    Result.TypePrefixes := Names('typePrefixes');
    Result.Members := Names('members');
    Result.Units := Names('units');
  finally
    VRoot.Free;
  end;
end;

{ The words of some code and what stands between two of them. }
type
  TCodeWord = record
    Text: string;
    Before: string; // the text since the word before, without blanks
  end;

{ A character of a name or of a number. }
function IsWordPart(pChar: Char): Boolean;
begin
  Result := IsNameChar(pChar) or CharInSet(pChar, ['$', '#']);
end;

{ Whether a name is in the list; capital and small letters are the same, outside ASCII too. }
function HasName(const pName: string; const pNames: TArray<string>): Boolean;
begin
  Result := False;
  for var VName: string in pNames do
    if IsSameName(VName, pName) then
      Exit(True);
end;

function CodeWords(const pBody: string): TArray<TCodeWord>;
var
  VCode, VGap: string;
  VWords: TList<TCodeWord>;
  VWord: TCodeWord;
  VPos, VStart, VClose: Integer;
begin
  VCode := BlankStringsAndComments(pBody);
  VWords := TList<TCodeWord>.Create;
  try
    VGap := '';
    VPos := 1;
    while VPos <= Length(VCode) do
    begin
      if (VCode[VPos] = '{') and (Copy(VCode, VPos, 2) = '{{') then
      begin
        VClose := Pos('}}', VCode, VPos);
        if VClose = 0 then
          Break;
        VGap := VGap + '0'; // a macro is a value
        VPos := VClose + 2;
        Continue;
      end;
      if not IsWordPart(VCode[VPos]) then
      begin
        if (VCode[VPos] > ' ') and (VCode[VPos] <> HARD_SPACE) then
          VGap := VGap + VCode[VPos];
        Inc(VPos);
        Continue;
      end;
      VStart := VPos;
      while (VPos <= Length(VCode)) and IsWordPart(VCode[VPos]) do
        Inc(VPos);
      VWord.Text := Copy(VCode, VStart, VPos - VStart);
      if CharInSet(VWord.Text[1], ['0'..'9', '$', '#']) then
      begin
        VGap := VGap + '0'; // a number or a character
        Continue;
      end;
      VWord.Before := VGap;
      VWords.Add(VWord);
      VGap := '';
    end;
    VWord.Text := '';
    VWord.Before := VGap;
    VWords.Add(VWord); // the end: what follows the last word
    Result := VWords.ToArray;
  finally
    VWords.Free;
  end;
end;

{ Names the code declares itself: `X: T`, `X, Y: T`, `var X := ...`, `procedure X`. }
function DeclaredNames(const pWords: TArray<TCodeWord>): TArray<string>;
var
  VI, VK: Integer;
begin
  Result := nil;
  for VI := 0 to High(pWords) - 1 do
  begin
    if (VI > 0) and (pWords[VI].Before = '') and MatchText(pWords[VI - 1].Text, ['var', 'const', 'procedure', 'function']) then
      Result := Result + [pWords[VI].Text];
    if not StartsStr(':', pWords[VI + 1].Before) or StartsStr(':=', pWords[VI + 1].Before) then
      Continue;
    VK := VI;
    Result := Result + [pWords[VK].Text];
    while (VK > 0) and (pWords[VK].Before = ',') do
    begin
      Dec(VK);
      Result := Result + [pWords[VK].Text];
    end;
  end;
end;

function TFrUiNames.FirstUse(const pBody: string): string;
var
  VWords: TArray<TCodeWord>;
  VDeclared: TArray<string>;
  VPrefix, VText: string;
  VI: Integer;
  VKnown: Boolean;
begin
  VWords := CodeWords(pBody);
  VDeclared := DeclaredNames(VWords);
  for VI := 0 to High(VWords) - 1 do
  begin
    VText := VWords[VI].Text;
    if MatchText(VText, Members) and not HasName(VText, VDeclared) then
      Exit(VText);
    VKnown := MatchText(VText, Routines) or MatchText(VText, Objects) or MatchText(VText, Types);
    for VPrefix in TypePrefixes do
      VKnown := VKnown or StartsText(VPrefix, VText);
    if not VKnown then
      Continue;
    if EndsStr('.', VWords[VI].Before) then
    begin
      { a member of something: only a unit in front of it makes it the known name }
      if (VWords[VI].Before = '.') and (VI > 0) and MatchText(VWords[VI - 1].Text, Units) then
        Exit(VText);
    end
    else if not HasName(VText, VDeclared) then
      Exit(VText);
  end;
  Result := '';
end;

function OuterNames(const pBody: string): TArray<string>;
var
  VWords: TArray<TCodeWord>;
  VDeclared: TArray<string>;
  VName: string;
  VI: Integer;
begin
  Result := nil;
  VWords := CodeWords(pBody);
  VDeclared := DeclaredNames(VWords);
  for VI := 0 to High(VWords) - 1 do
  begin
    VName := VWords[VI].Text;
    if EndsStr('.', VWords[VI].Before) then
    begin
      if (VWords[VI].Before <> '.') or (VI = 0) or EndsStr('.', VWords[VI - 1].Before) or HasName(VWords[VI - 1].Text, VDeclared) then
        Continue; // a member of a call, a macro, a longer path or something the code declares
      VName := VWords[VI - 1].Text + '.' + VName;
    end
    else if HasName(VName, VDeclared) then
      Continue;
    if not HasName(VName, Result) then
      Result := Result + [VName];
  end;
end;

function EventOuterNames(const pCode: string): TArray<string>;
var
  VWords: TArray<TCodeWord>;
  VDeclared: TArray<string>;
  VI: Integer;
begin
  Result := nil;
  VWords := CodeWords(pCode);
  VDeclared := DeclaredNames(VWords);
  for VI := 0 to High(VWords) - 1 do
    if EndsStr('.', VWords[VI].Before) then
    begin
      if (VI > 0) and SameStr('.', VWords[VI].Before) and SameText(VWords[VI - 1].Text, NAME_SELF) and not HasName(VWords[VI].Text, Result) then
        Result := Result + [VWords[VI].Text];
    end
    else if not HasName(VWords[VI].Text, VDeclared) and not HasName(VWords[VI].Text, Result) then
      Result := Result + [VWords[VI].Text];
end;

function EventUiNamesFile: string;
begin
  Result := RuleDataFile(EVENT_UI_NAMES_FILE);
end;

function DeriveEventSide(const pScope, pEvent: string; out pReason: string): string;
var
  VEvent: TFrEventColumn;
begin
  if SameText(pScope, REPO_LAYOUT_FIELD) and MatchText(pEvent, [EVENT_VALIDATE, EVENT_CHANGE, EVENT_CALC]) then
  begin
    pReason := REASON_SHARED;
    Exit(EVENT_SIDE_BOTH);
  end;
  if SameText(pScope, EVENT_SCOPE_DATASET) and SameText(pEvent, EVENT_CALC) then
  begin
    pReason := REASON_SHARED;
    Exit(EVENT_SIDE_BOTH);
  end;
  if not SameText(pScope, EVENT_SCOPE_VIEW) and MatchText(pEvent, DATASET_EVENTS) then
  begin
    pReason := REASON_DATASET;
    Exit(EVENT_SIDE_BOTH);
  end;
  Result := EVENT_SIDE_CLIENT;
  pReason := REASON_CLIENT_EVENT;
  if not SameText(pScope, REPO_LAYOUT_FIELD) then
    Exit;
  for VEvent in FR_EVENT_COLUMNS do
    if SameText(VEvent.Event, pEvent) then
      Exit;
  pReason := REASON_UNKNOWN_EVENT;
end;
function EventKey(const pEvent: TFrEventSide): string;
begin
  Result := UpperCase(string.Join(KEY_SEPARATOR, [pEvent.Owner, pEvent.Item, pEvent.Scope, pEvent.Event]));
end;

{ Every event with code, in a repository of any schema. }
function StoredEvents(pRepo: TFDConnection; const pOwner: string): TArray<TStoredEvent>;
var
  VEvents: TList<TStoredEvent>;
  VSeen: TDictionary<string, Boolean>;

  procedure Add(const pOwnerName, pItem, pScope, pEvent, pBody: string);
  var
    VEvent: TStoredEvent;
  begin
    if (Trim(pBody) = '') or ((pOwner <> '') and not SameText(pOwner, pOwnerName)) then
      Exit;
    VEvent := Default(TStoredEvent);
    VEvent.Side.Owner := pOwnerName;
    VEvent.Side.Item := pItem;
    VEvent.Side.Scope := pScope;
    VEvent.Side.Event := pEvent;
    VEvent.Body := pBody;
    if VSeen.TryAdd(EventKey(VEvent.Side), True) then // a Field event of DL_LAYOUT_EVENTS beside its column
      VEvents.Add(VEvent);
  end;

  { Rows of a table with one body each: owner, item, scope, event, code. }
  procedure AddRows(const pSql: string);
  var
    VQuery: TFDQuery;
  begin
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := pRepo;
      VQuery.Open(pSql);
      while not VQuery.Eof do
      begin
        Add(VQuery.Fields[ROW_OWNER].AsString, VQuery.Fields[ROW_ITEM].AsString, VQuery.Fields[ROW_SCOPE].AsString,
          VQuery.Fields[ROW_EVENT].AsString, VQuery.Fields[ROW_VALUE].AsString);
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
  end;

  procedure AddFieldRows(pVersion: Integer);
  var
    VQuery: TFDQuery;
    VEvent: TFrEventColumn;
    VColumns: TArray<string>;
    VI: Integer;
  begin
    if pVersion < VERSION_LAYOUT_EVENTS then
      Exit; // schema 1 holds no code
    VColumns := ['"TABLE_NAME"', '"FIELD_NAME"', '"FIELD_KIND"', '"CALC_BODY"'];
    if pVersion >= VERSION_EVENT_COLUMNS then
      for VEvent in FR_EVENT_COLUMNS do
        VColumns := VColumns + ['"' + VEvent.Column + '"'];
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := pRepo;
      VQuery.Open('SELECT ' + string.Join(', ', VColumns) +
        ' FROM "DL_FIELDS_INFO" ORDER BY "TABLE_NAME", "FIELD_NAME"');
      while not VQuery.Eof do
      begin
        if VQuery.Fields[FIELD_ROW_KIND].AsInteger <> KIND_AGGREGATE then
          Add(VQuery.Fields[ROW_OWNER].AsString, VQuery.Fields[ROW_ITEM].AsString, REPO_LAYOUT_FIELD, EVENT_CALC,
            VQuery.Fields[FIELD_ROW_CALC].AsString);
        for VI := FIELD_ROW_EVENTS to VQuery.FieldCount - 1 do
          Add(VQuery.Fields[ROW_OWNER].AsString, VQuery.Fields[ROW_ITEM].AsString, REPO_LAYOUT_FIELD,
            FR_EVENT_COLUMNS[VI - FIELD_ROW_EVENTS].Event, VQuery.Fields[VI].AsString);
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
    AddRows('SELECT "TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE" ' +
        'FROM "DL_LAYOUT_EVENTS" ORDER BY 1, 2, 3, 4');
    if pVersion >= REPO_SCHEMA_VERSION_VIEW_EVENTS then
      AddRows('SELECT "FORM_NAME", "VIEW_NAME", ''' + EVENT_SCOPE_VIEW + ''', "EVENT_NAME", "EVENT_CODE" ' +
        'FROM "DL_GRID_VIEW_EVENTS" ORDER BY 1, 2, 4');
  end;

  { The rows of DL_DATASET_EVENTS: no item, but the fields and the note. }
  procedure AddDatasetRows;
  var
    VQuery: TFDQuery;
    VEvent: TStoredEvent;
  begin
    if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_DATASET_EVENTS then
      Exit;
    VQuery := TFDQuery.Create(nil);
    try
      VQuery.Connection := pRepo;
      VQuery.Open('SELECT "OWNER_NAME", "FIELD_NAMES", "NOTE", "EVENT_NAME", "EVENT_CODE" FROM "DL_DATASET_EVENTS" ORDER BY 1, 4');
      VEvent := Default(TStoredEvent);
      VEvent.Side.Scope := EVENT_SCOPE_DATASET;
      while not VQuery.Eof do
      begin
        VEvent.Side.Owner := VQuery.Fields[ROW_OWNER].AsString;
        VEvent.Side.Fields := VQuery.Fields[DATASET_ROW_FIELDS].AsString;
        VEvent.Side.Note := VQuery.Fields[DATASET_ROW_NOTE].AsString;
        VEvent.Side.Event := VQuery.Fields[ROW_EVENT].AsString;
        VEvent.Body := VQuery.Fields[ROW_VALUE].AsString;
        if (Trim(VEvent.Body) <> '') and ((pOwner = '') or SameText(pOwner, VEvent.Side.Owner)) then
          VEvents.Add(VEvent);
        VQuery.Next;
      end;
    finally
      VQuery.Free;
    end;
  end;

begin
  VEvents := TList<TStoredEvent>.Create;
  VSeen := TDictionary<string, Boolean>.Create;
  try
    AddFieldRows(RepoSchemaVersion(pRepo));
    AddDatasetRows;
    Result := VEvents.ToArray;
  finally
    VSeen.Free;
    VEvents.Free;
  end;
end;

{ The DL_EVENT_SIDES rows; none below schema 13. }
function StoredSides(pRepo: TFDConnection; const pOwner: string): TArray<TFrEventSide>;
var
  VQuery: TFDQuery;
  VSide: TFrEventSide;
begin
  Result := nil;
  VSide := Default(TFrEventSide);
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_EVENT_SIDES then
    Exit;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    VQuery.Open('SELECT "OWNER_NAME", "ITEM_NAME", "SCOPE", "EVENT_NAME", "SIDE", "SIDE_SOURCE", "REASON" ' +
      'FROM "DL_EVENT_SIDES" ORDER BY "OWNER_NAME", "ITEM_NAME", "SCOPE", "EVENT_NAME"');
    while not VQuery.Eof do
    begin
      VSide.Owner := VQuery.Fields[ROW_OWNER].AsString;
      VSide.Item := VQuery.Fields[ROW_ITEM].AsString;
      VSide.Scope := VQuery.Fields[ROW_SCOPE].AsString;
      VSide.Event := VQuery.Fields[ROW_EVENT].AsString;
      VSide.Side := VQuery.Fields[ROW_VALUE].AsString;
      VSide.Source := VQuery.Fields[ROW_SOURCE].AsString;
      VSide.Reason := VQuery.Fields[ROW_REASON].AsString;
      if (pOwner = '') or SameText(pOwner, VSide.Owner) then
        Result := Result + [VSide];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
end;

function SidesByKey(const pSides: TArray<TFrEventSide>): TDictionary<string, TFrEventSide>;
var
  VSide: TFrEventSide;
begin
  Result := TDictionary<string, TFrEventSide>.Create;
  for VSide in pSides do
    Result.AddOrSetValue(EventKey(VSide), VSide);
end;

function LoadEventSides(pRepo: TFDConnection; const pOwner: string): TArray<TFrEventSide>;
var
  VBodies: TArray<string>;
begin
  Result := LoadEventCode(pRepo, pOwner, VBodies);
end;

function LoadEventCode(pRepo: TFDConnection; const pOwner: string; out pBodies: TArray<string>): TArray<TFrEventSide>;
var
  VEvents: TArray<TStoredEvent>;
  VStored: TDictionary<string, TFrEventSide>;
  VRow: TFrEventSide;
  VNames: TFrUiNames;
  VNamesError, VName: string;
  VI: Integer;
begin
  pBodies := nil;
  VEvents := StoredEvents(pRepo, pOwner);
  if VEvents = nil then
    Exit(nil);
  SetLength(pBodies, Length(VEvents));
  VNamesError := '';
  try
    VNames := TFrUiNames.Load(EventUiNamesFile);
  except
    on E: ERepoError do
      VNamesError := E.Message;
  end;
  SetLength(Result, Length(VEvents));
  VStored := SidesByKey(StoredSides(pRepo, pOwner));
  try
    for VI := 0 to High(VEvents) do
    begin
      Result[VI] := VEvents[VI].Side;
      pBodies[VI] := VEvents[VI].Body;
      Result[VI].Code := VEvents[VI].Body;
      if VStored.TryGetValue(EventKey(Result[VI]), VRow) and SameText(VRow.Source, EVENT_SIDE_SET) then
      begin
        Result[VI].Side := VRow.Side;
        Result[VI].Source := EVENT_SIDE_SET;
      end
      else
      begin
        Result[VI].Source := EVENT_SIDE_DERIVED;
        Result[VI].Side := DeriveEventSide(Result[VI].Scope, Result[VI].Event, Result[VI].Reason);
      end;
      if Result[VI].Side = EVENT_SIDE_CLIENT then
        Continue;
      Result[VI].Warning := VNamesError;
      if VNamesError <> '' then
        Continue;
      VName := VNames.FirstUse(VEvents[VI].Body);
      if VName <> '' then
        Result[VI].Warning := EVENT_WARNING_UI + VName;
    end;
  finally
    VStored.Free;
  end;
end;

function CountEventSides(const pEvents: TArray<TFrEventSide>): TFrEventSideCounts;
var
  VEvent: TFrEventSide;
begin
  Result := Default(TFrEventSideCounts);
  for VEvent in pEvents do
  begin
    if VEvent.Side = EVENT_SIDE_CLIENT then
      Inc(Result.Client)
    else if VEvent.Side = EVENT_SIDE_SERVER then
      Inc(Result.Server)
    else
      Inc(Result.Both);
    if VEvent.Warning <> '' then
      Inc(Result.Warnings);
    if VEvent.Source = EVENT_SIDE_SET then
      Inc(Result.ByHand);
  end;
end;

function EventSideCountsText(const pCounts: TFrEventSideCounts): string;
begin
  Result := Format('%d events: %d client, %d server, %d both (%d set by hand)%s', [pCounts.Total, pCounts.Client, pCounts.Server,
    pCounts.Both, pCounts.ByHand, if pCounts.Warnings = 0 then '' else Format('; %d with a warning', [pCounts.Warnings])]);
end;

function EventSidesJson(const pEvents: TArray<TFrEventSide>): TJSONArray;
var
  VEvent: TFrEventSide;
  VRow: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VEvent in pEvents do
  begin
    VRow := TJSONObject.Create;
    Result.AddElement(VRow);
    VRow.AddPair('table', VEvent.Owner);
    VRow.AddPair('field', VEvent.Item);
    VRow.AddPair('scope', VEvent.Scope);
    VRow.AddPair('event', VEvent.Event);
    VRow.AddPair('side', VEvent.Side);
    VRow.AddPair('source', VEvent.Source);
    VRow.AddPair('reason', VEvent.Reason);
    VRow.AddPair('warning', VEvent.Warning);
    if VEvent.IsOfDataset then
    begin
      VRow.AddPair('fields', VEvent.Fields);
      VRow.AddPair('note', VEvent.Note);
    end;
  end;
end;

function DeriveEventSides(pRepo: TFDConnection; const pOwner: string): TArray<TFrEventSideChange>;
var
  VRows: TArray<TFrEventSide>;
  VStored: TDictionary<string, TFrEventSide>;
  VEvent, VRow: TFrEventSide;
  VChange: TFrEventSideChange;
  VLive: TDictionary<string, TFrEventSide>;
  VEvents: TArray<TFrEventSide>;
begin
  Result := nil;
  VEvents := LoadEventSides(pRepo, pOwner);
  VRows := StoredSides(pRepo, pOwner);
  VStored := nil;
  VLive := SidesByKey(VEvents);
  try
    VStored := SidesByKey(VRows);
    for VEvent in VEvents do
    begin
      if VEvent.Source = EVENT_SIDE_SET then
        Continue;
      VChange.Event := VEvent;
      VChange.OldSide := '';
      VChange.Kind := esAdd;
      if VStored.TryGetValue(EventKey(VEvent), VRow) then
      begin
        if (VRow.Side = VEvent.Side) and (VRow.Reason = VEvent.Reason) then
          Continue;
        VChange.Kind := esUpdate;
        VChange.OldSide := VRow.Side;
      end;
      Result := Result + [VChange];
    end;
    for VRow in VRows do
      if not SameText(VRow.Source, EVENT_SIDE_SET) and not VLive.ContainsKey(EventKey(VRow)) then
      begin
        VChange.Kind := esRemove;
        VChange.Event := VRow;
        VChange.OldSide := VRow.Side;
        Result := Result + [VChange];
      end;
  finally
    VStored.Free;
    VLive.Free;
  end;
end;

procedure DeleteSide(pRepo: TFDConnection; const pEvent: TFrEventSide);
begin
  ExecWide(pRepo, SQL_DELETE, [pEvent.Owner, pEvent.Item, pEvent.Scope, pEvent.Event]);
end;

procedure InsertSide(pRepo: TFDConnection; const pEvent: TFrEventSide);
begin
  ExecWide(pRepo, SQL_INSERT, [pEvent.Owner, pEvent.Item, pEvent.Scope, pEvent.Event, pEvent.Side, pEvent.Source, pEvent.Reason]);
end;

procedure StoreEventSides(pRepo: TFDConnection; const pChanges: TArray<TFrEventSideChange>);
var
  VChange: TFrEventSideChange;
begin
  for VChange in pChanges do
  begin
    DeleteSide(pRepo, VChange.Event);
    if VChange.Kind <> esRemove then
      InsertSide(pRepo, VChange.Event);
  end;
end;

function SetEventSide(pRepo: TFDConnection; const pAssignment: string): TArray<TFrEventSide>;
var
  VPath, VSide: string;
  VEquals: Integer;
  VEvent, VRow: TFrEventSide;
begin
  VEquals := Pos('=', pAssignment);
  VPath := Trim(Copy(pAssignment, 1, VEquals - 1));
  VSide := LowerCase(Trim(Copy(pAssignment, VEquals + 1)));
  if (VEquals = 0) or (Length(VPath.Split(['.'])) < PATH_PARTS_MIN) then
    raise EFrEventSideError.CreateFmt('"%s": write TABLE.FIELD.Event (TABLE.Event for a dataset)=client, server, both or derived', [pAssignment]);
  if not MatchStr(VSide, [EVENT_SIDE_CLIENT, EVENT_SIDE_SERVER, EVENT_SIDE_BOTH, EVENT_SIDE_DERIVED]) then
    raise EFrEventSideError.CreateFmt('"%s" is no side: use client, server, both, or derived to go back to the rule', [VSide]);
  Result := nil;
  for VEvent in LoadEventSides(pRepo) do
    if SameText(VEvent.Path, VPath) then
    begin
      DeleteSide(pRepo, VEvent);
      VRow := VEvent;
      VRow.Side := VSide;
      VRow.Source := EVENT_SIDE_SET;
      VRow.Reason := '';
      if VSide = EVENT_SIDE_DERIVED then
      begin
        VRow.Source := EVENT_SIDE_DERIVED;
        VRow.Side := DeriveEventSide(VRow.Scope, VRow.Event, VRow.Reason);
      end;
      InsertSide(pRepo, VRow);
      Result := Result + [VRow];
    end;
  if Result = nil then
    raise EFrEventSideError.CreateFmt('no stored code for %s (see repo event-side --list)', [VPath]);
  { read again: the warning belongs to the new side }
  Result := nil;
  for VEvent in LoadEventSides(pRepo) do
    if SameText(VEvent.Path, VPath) then
      Result := Result + [VEvent];
end;
function EventSideSchemaNote(pRepo: TFDConnection; const pPath: string): string;
begin
  Result := '';
  if RepoSchemaVersion(pRepo) < REPO_SCHEMA_VERSION_EVENT_SIDES then
    Result := Format('the repository has schema %d, event sides are stored from schema %d on: run drag-lint repo migrate --apply ' +
      '--repo "%s"', [RepoSchemaVersion(pRepo), REPO_SCHEMA_VERSION_EVENT_SIDES, pPath]);
end;

end.