unit DRagLint.Charts.Q.FieldJourney;

{ drag-lint 1.65 -- lane CH1b: the chart question `field-journey` (`ask field-journey --target TABLE.FIELD`).
  One page for one database column: the column -> the datasets that read its table -> their persistent
  fields of that column -> the DFM controls and grid columns bound to it -> the routines that read or
  write it -> the save / post path of those datasets. This is the round-trip chart the charts wiki
  deferred ("round-trip as a chart"); `round-trip --target <Form>.<Control>` stays the text trace of
  ONE control across the client/server boundary, and every control row of this page names that command.

  Facts (all already in the index; nothing new is extracted):
    dfm_objects / dfm_properties  datasets (TableName, UpdateTableName, the SQL / SelectSQL lists), their
                                  persistent fields (FieldName), the bound controls (DataField,
                                  DataBinding.FieldName, FieldName), data sources (DataSet), the dataset
                                  and field events (BeforePost, OnValidate ...) and UpdateObject
    ds_field_accesses             code reads and writes: through a persistent field component
                                  (qryOrdersSTATUS.AsString) or by name (FieldByName('STATUS') on a dataset)
    refs kind call                Post / ApplyUpdates / CommitUpdates on a journey dataset
    symbols                       the handler routine of a DFM event (the link of its row)
    fb_relations / fb_columns     the column's schema attributes, when the index holds a Firebird snapshot
  2.9: facts.json also lists the events of the column with their side (DRagLint.Charts.FieldEvents; read from the field
  repository of the project when it has one). The chart, the csv and meta.json do not show them.

  Matching (case-insensitive):
    dataset    TableName (quotes, schema and a Paradox .db suffix dropped) equals TABLE, or its SQL list
               names TABLE right after FROM / JOIN / UPDATE / INTO
    field      a persistent field under a journey dataset (same DFM) whose FieldName is FIELD
    control    an object that binds FIELD and is not itself a TField (class name not ending in Field);
               its data source is read from the object or the nearest ancestor that names one, and
               the data source's DataSet must be a journey dataset. A binding whose data source this
               index cannot resolve is drawn dashed from the column (dataset not resolved); a binding
               through another table's dataset is counted (OtherBindings) and not drawn.
    code       an access through a journey persistent field, or by name FIELD on a journey dataset;
               a by-name access of FIELD on any other dataset is counted (OtherAccesses) and not drawn.
    save       BeforePost / AfterPost / OnUpdateRecord / OnUpdateError / OnPostError /
               BeforeApplyUpdates / AfterApplyUpdates handlers and the UpdateObject of a journey
               dataset, and every routine that calls Post / ApplyUpdates / CommitUpdates on one.
  Datasets are linked by NAME (the last identifier of a DataSet / receiver text), as shown-where does.

  Output: the chart files of every question and field_journey.csv (stage,name,kind,detail,path,line),
  every row, capped or not. Counts: LeftCount = controls drawn on the journey, RightCount = writer routines.
  The id, its menu caption and its two count labels are a row of V156_QUESTIONS in
  DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  FIELD_JOURNEY_ID = 'field-journey';

type
  /// <summary>What a place of the journey is.</summary>
  /// <remarks>The last two are places the chart only counts: a control or an access that names the field on a dataset of which the
  /// index does not know the table.</remarks>
  TFieldJourneyStage = (fjsDataset, fjsField, fjsControl, fjsReader, fjsWriter, fjsFieldEvent, fjsSave, fjsUnclearControl,
    fjsUnclearAccess);

  /// <summary>One place of the journey (2.15).</summary>
  TFieldJourneyPlace = record
    /// <summary>What it is.</summary>
    Stage: TFieldJourneyStage;
    /// <summary>The component, the handler, or the qualified name of the routine.</summary>
    Name: string;
    /// <summary>The class of a component, the name of an event, `call`, `update-object`, or `routine`.</summary>
    Kind: string;
    /// <summary>What it does with the column, for a reader.</summary>
    Detail: string;
    /// <summary>File and 1-based line.</summary>
    Path: string;
    Line: Integer;
    /// <summary>The id of the file in the index; 0 when the place is no object of a form.</summary>
    FileId: Integer;
    /// <summary>The access goes through a persistent field only, never by the name of the column.</summary>
    ViaField: Boolean;
    /// <summary>Why the place may belong to a column of another table; '' = nothing speaks against it.</summary>
    Doubt: string;
    /// <summary>Reads / writes, for an access.</summary>
    IsRead: Boolean;
    IsWrite: Boolean;
  end;

  /// <summary>All places of one column (2.15).</summary>
  TFieldJourneyFacts = record
    /// <summary>False = the index holds no form and no dataset access at all, so the answer says nothing.</summary>
    Applies: Boolean;
    /// <summary>In the order of the chart.</summary>
    Places: TArray<TFieldJourneyPlace>;
    /// <summary>Controls and accesses that name a field like this one on a dataset of another table.</summary>
    OtherTables: Integer;
    /// <summary>The names of the datasets of the table, upper case.</summary>
    Datasets: TArray<string>;
    /// <summary>The names of the datasets a form states another table for, upper case; a name can be in both lists.</summary>
    OtherDatasets: TArray<string>;
  end;

/// <summary>The places of the chart as records, without a chart (2.15).</summary>
/// <param name="pDbPath">The project index; only read.</param>
/// <param name="pTable">The table, any case.</param>
/// <param name="pField">The column, any case.</param>
/// <returns>The same places `ask field-journey` draws, and the ones it only counts because the table of the dataset is not known.</returns>
/// <remarks>No place is no error here.</remarks>
function ReadFieldJourney(const pDbPath, pTable, pField: string): TFieldJourneyFacts;

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, System.Generics.Collections, System.RegularExpressions,
  DRagLint.Charts.Question,
  DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot,
  DRagLint.Charts.FieldEvents, DRagLint.FieldRepo.Kinds, DRagLint.FieldRepo.Locate;

const
  DEFAULT_CAP = 40;
  BASE_NAME = 'field_journey';
  CSV_NAME = 'field_journey.csv';
  CSV_HEADER = 'stage,name,kind,detail,path,line';
  MAX_ANCESTORS = 12;
  NO_LINE = 0;

  STAGE_COLUMN = 'column';
  STAGE_DATASET = 'dataset';
  STAGE_FIELD = 'field';
  STAGE_CONTROL = 'control';
  STAGE_UNRESOLVED = 'unresolved-control';
  STAGE_READER = 'reader';
  STAGE_WRITER = 'writer';
  STAGE_EVENT = 'field-event';
  STAGE_SAVE = 'save';
  { never drawn, not in the csv: only ReadFieldJourney gives them }
  STAGE_UNCLEAR_ACCESS = 'unclear-access';
  NODE_COLUMN = 'col';
  ARG_PROJECT = 'project';

  TABLE_PROPS: array[0..2] of string = ('TableName', 'UpdateTableName', 'UpdateOptions.UpdateTableName');
  SQL_PROPS: array[0..3] of string = ('SQL.Strings', 'SelectSQL.Strings', 'SQL', 'SelectSQL');
  BIND_PROPS: array[0..3] of string = ('DataField', 'DataBinding.FieldName', 'DataBinding.DataField', 'FieldName');
  SOURCE_PROPS: array[0..2] of string = ('DataSource', 'DataController.DataSource', 'DataBinding.DataSource');
  SAVE_EVENTS: array[0..6] of string = ('BeforePost', 'AfterPost', 'OnUpdateRecord', 'OnUpdateError', 'OnPostError',
    'BeforeApplyUpdates', 'AfterApplyUpdates');
  SAVE_CALLS: array[0..2] of string = ('Post', 'ApplyUpdates', 'CommitUpdates');
  PROP_FIELD_NAME = 'FieldName';
  PROP_DATASET = 'DataSet';
  PROP_UPDATE_OBJECT = 'UpdateObject';
  FIELD_CLASS_SUFFIX = 'FIELD';
  PARADOX_SUFFIX = '.DB';
  { FROM / JOIN / UPDATE / INTO, an optional "schema". prefix, then the table, quoted or not, maybe Paradox .db }
  SQL_TABLE_RX = '(?i)\b(FROM|JOIN|UPDATE|INTO)\s+(["\[]?[\w$]+["\]]?\.)?["\[]?%s(\.DB)?["\]]?(?![\w$])';

  COL_BORDER = '#0F766E';
  COL_FILL = '#E2F1EF';
  DATA_BORDER = '#7C3AED';
  DATA_FILL = '#F3EEFF';
  FORM_BORDER = '#2563EB';
  FORM_FILL = '#EAF1FE';
  CODE_BORDER = '#B45309';
  CODE_FILL = '#FEF6EC';
  SAVE_BORDER = '#B42318';
  SAVE_FILL = '#FDECEC';
  NOTE_BORDER = '#8A94A6';
  NOTE_FILL = '#EEF0F3';
  WRITE_INK = '#B45309';
  READ_INK = '#2563EB';
  ROW_INK = '#1F2933';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>One row of the journey: a dataset, field, control, routine, event or save step.</summary>
  TFjRow = class
    Stage, Name, Kind, Detail, Path, Via, Port: string;
    Home: string; // of an event row: its dataset as `@form.dataset`
    Line, FileId: Integer;
    ViaField, IsRead, IsWrite: Boolean;
    ByName: Boolean; // an access that names the column, also when another one of the routine goes through the field
  end;

// an open array as a dynamic one (TChartsIndex.SqlInList takes TArray<string>)
function Arr(const pItems: array of string): TArray<string>;
begin
  SetLength(Result, Length(pItems));
  for var K:= 0 to High(pItems) do
    Result[K]:= pItems[K];
end;

// the last identifier of a dotted text ('FJData.dsOrders' -> 'dsOrders'), trimmed
function LastIdent(const pText: string): string;
begin
  Result:= pText.Trim;
  var Dot:= Result.LastIndexOf('.');
  if Dot >= 0 then
    Result:= Result.Substring(Dot + 1);
end;

// a TableName value as a bare upper-case table name: quotes, a Paradox .db suffix and the schema dropped
function TableKey(const pValue: string): string;
begin
  Result:= UpperCase(pValue.Trim).Replace('"', '').Replace('[', '').Replace(']', '').Replace('`', '');
  if Result.EndsWith(PARADOX_SUFFIX) then
    Result:= Result.Substring(0, Result.Length - PARADOX_SUFFIX.Length);
  Result:= LastIdent(Result);
end;

function IsFieldClass(const pClass: string): Boolean;
begin
  Result:= UpperCase(pClass).EndsWith(FIELD_CLASS_SUFFIX);
end;

function CsvField(const pText: string): string;
begin
  Result:= if pText.IndexOfAny([',', '"']) >= 0 then '"' + pText.Replace('"', '""') + '"' else pText;
end;

function DotQuoted(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

function MakeStyle(const pBorder, pFill: string): TClusterStyle;
begin
  Result:= TClusterStyle.Make(pBorder, pFill, pBorder);
  Result.RowInk:= ROW_INK;
  Result.LineInk:= LINE_INK;
  Result.FontSans:= FONT_SANS;
end;

// the short name of a qualified routine name ('U.TForm.Click' -> 'TForm.Click')
function ShortRoutine(const pQName: string): string;
begin
  var Parts:= pQName.Split(['.']);
  Result:= if Length(Parts) >= 2 then Parts[High(Parts) - 1] + '.' + Parts[High(Parts)] else pQName;
end;

type
  /// <summary>One run of the question: the facts read from the index and the chart built from them.</summary>
  /// <remarks>Owns the index handle and every row; one instance per Emit call.</remarks>
  TFieldJourney = class  // dl:ok god-class@ecf6, high-response@ecf6 -- REVIEWED 2026-12-03 CH1b: one chart question end to end (seven fact readers, csv, dot); splitting it would only pass the row list around
  strict private
    FArgs: TQuestionArgs;
    FOutDir, FTable, FField, FTarget, FSchema: string;
    FIndex: TChartsIndex;
    FRows: TObjectList<TFjRow>;
    { the places that are only counted because nothing says the table of their dataset }
    FUnclear: TObjectList<TFjRow>;
    FDsNames, FFieldNames: TStringList;
    { every dataset whose table or SQL a form states, whatever table it is }
    FStatedNames: TStringList;
    { the names of datasets with another table, and of persistent fields of another column }
    FOtherNames: TStringList;
    { datasets of the table whose SQL joins other tables and does not say whose the column is }
    FMixedNames: TStringList;
    FCap, FHidden, FExpected: Integer;
    FOtherBindings, FOtherAccesses: Integer;
    FHasSchema: Boolean;
    function NewRow(const pStage, pName, pKind, pDetail, pPath: string; pLine: Integer): TFjRow;
    function RowsOf(const pStages: array of string): TArray<TFjRow>;
    function Count(const pStage: string): Integer;
    function HandlerAt(const pDfmPath, pHandler: string; pFallback: Integer; out pPath: string): Integer;
    function DataSourceOf(pFileId: Integer; const pObject: string): string;
    procedure LoadSchema;
    procedure AddDataset(const pR: TIndexRow; const pDetail: string; pSeen: TStrings);
    procedure LoadDatasets;
    procedure LoadFields;
    procedure LoadControls;
    procedure LoadAccesses;
    procedure LoadEvents;
    procedure LoadSaveCalls;
    function EventHandlers: TArray<TFieldEventHandler>;
    procedure WriteCsv;
    function PortOf(const pStage, pName: string): string;
    function Capped(const pRows: TArray<TFjRow>): TArray<TFjRow>;
    procedure AddClusters(pSb: TStringBuilder; const pRows: TArray<TFjRow>; const pPrefix, pNoun: string;
      const pStyle: TClusterStyle; var pCid: Integer; pByPath: Boolean);
    procedure AddEdges(pSb: TStringBuilder);
    procedure AddNotes(pSb: TStringBuilder);
    function BuildDot: string;
    function HasFacts: Boolean;
    function IsMixedSql(const pSql: string): Boolean;
    function DoubtOf(const pRow: TFjRow): string;
    procedure LoadOtherFields;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    constructor CreateFor(const pDbPath, pTable, pField: string);
    destructor Destroy; override;
    function Facts: TFieldJourneyFacts;
    function Run: TChartResult;
  end;

constructor TFieldJourney.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FTarget:= pArgs.Target.Trim;
  var Dot:= FTarget.LastIndexOf('.');
  if (Dot <= 0) or (Dot = FTarget.Length - 1) then
    raise EChartsQuestion.CreateFmt('field-journey: --target must name a database column as TABLE.FIELD ' +
      '(e.g. ORDERS.STATUS); got ''%s''.', [FTarget]);
  CreateFor(pArgs.GuardedDb, FTarget.Substring(0, Dot), FTarget.Substring(Dot + 1));
end;

constructor TFieldJourney.CreateFor(const pDbPath, pTable, pField: string);
begin
  inherited Create;
  FTable:= TableKey(pTable);
  FField:= UpperCase(pField);
  FIndex:= TChartsIndex.Create(pDbPath);
  FRows:= TObjectList<TFjRow>.Create(True);
  FUnclear:= TObjectList<TFjRow>.Create(True);
  FDsNames:= TStringList.Create(dupIgnore, True, False);
  FFieldNames:= TStringList.Create(dupIgnore, True, False);
  FStatedNames:= TStringList.Create(dupIgnore, True, False);
  FOtherNames:= TStringList.Create(dupIgnore, True, False);
  FMixedNames:= TStringList.Create(dupIgnore, True, False);
end;

destructor TFieldJourney.Destroy;
begin
  FMixedNames.Free;
  FOtherNames.Free;
  FStatedNames.Free;
  FFieldNames.Free;
  FDsNames.Free;
  FUnclear.Free;
  FRows.Free;
  FIndex.Free;
  inherited;
end;

function TFieldJourney.NewRow(const pStage, pName, pKind, pDetail, pPath: string; pLine: Integer): TFjRow;
begin
  Result:= TFjRow.Create;
  Result.Stage:= pStage;
  Result.Name:= pName;
  Result.Kind:= pKind;
  Result.Detail:= pDetail;
  Result.Path:= pPath;
  Result.Line:= pLine;
  FRows.Add(Result);
end;

function TFieldJourney.RowsOf(const pStages: array of string): TArray<TFjRow>;
begin
  Result:= [];
  for var R in FRows do
    for var S in pStages do
      if R.Stage = S then
        Result:= Result + [R];
end;

function TFieldJourney.Count(const pStage: string): Integer;
begin
  Result:= Length(RowsOf([pStage]));
end;

// the implementation line of a DFM event handler in the unit beside the .dfm; the .dfm line when not found
function TFieldJourney.HandlerAt(const pDfmPath, pHandler: string; pFallback: Integer; out pPath: string): Integer;
begin
  pPath:= pDfmPath;
  Result:= pFallback;
  var Pas:= TPath.ChangeExtension(pDfmPath, '.pas');
  var Rows:= FIndex.Query(
    'SELECT s.impl_start_line AS n, f.path AS p' + sLineBreak +
    '  FROM symbols s JOIN files f ON f.id = s.file_id' + sLineBreak +
    ' WHERE UPPER(f.path) = UPPER(''' + TChartsIndex.SqlText(Pas) + ''')' + sLineBreak +
    '   AND UPPER(s.name) = UPPER(''' + TChartsIndex.SqlText(pHandler) + ''')' + sLineBreak +
    '   AND s.impl_start_line > 0' + sLineBreak +
    ' LIMIT 1');
  try
    if Rows.Count > 0 then
    begin
      pPath:= Rows[0].S('p');
      Result:= Rows[0].I('n');
    end;
  finally
    Rows.Free;
  end;
end;

// the data source an object binds through: its own, or the nearest ancestor's (a grid column's view); '' when none
function TFieldJourney.DataSourceOf(pFileId: Integer; const pObject: string): string;
begin
  Result:= '';
  var Name:= pObject;
  for var Hop:= 1 to MAX_ANCESTORS do
  begin
    if Name = '' then
      Exit;
    var Rows:= FIndex.Query(
      'SELECT o.parent_name AS up, p.value_text AS v' + sLineBreak +
      '  FROM dfm_objects o' + sLineBreak +
      '  LEFT JOIN dfm_properties p ON p.file_id = o.file_id AND p.object_ordinal = o.ordinal' + sLineBreak +
      '        AND p.name IN (' + TChartsIndex.SqlInList(Arr(SOURCE_PROPS)) + ')' + sLineBreak +
      ' WHERE o.file_id = ' + IntToStr(pFileId) + ' AND o.name = ''' + TChartsIndex.SqlText(Name) + '''' + sLineBreak +
      ' ORDER BY o.ordinal LIMIT 1');
    try
      if Rows.Count = 0 then
        Exit;
      if Rows[0].S('v') <> '' then
        Exit(LastIdent(Rows[0].S('v')));
      Name:= Rows[0].S('up');
    finally
      Rows.Free;
    end;
  end;
end;

procedure TFieldJourney.LoadSchema;
begin
  FSchema:= 'no Firebird schema snapshot in this index';
  var Rows:= FIndex.Query(
    'SELECT c.field_source AS src, c.field_length AS len, c.nullable AS nul, c.default_value AS def,' + sLineBreak +
    '       (SELECT i.display_label FROM fb_field_info i' + sLineBreak +
    '         WHERE UPPER(TRIM(i.field_name)) = UPPER(TRIM(c.name))' + sLineBreak +
    '           AND UPPER(TRIM(COALESCE(i.table_name, ''''))) = UPPER(TRIM(r.name)) LIMIT 1) AS lbl' + sLineBreak +
    '  FROM fb_columns c JOIN fb_relations r ON r.id = c.relation_id' + sLineBreak +
    ' WHERE UPPER(TRIM(r.name)) = ''' + TChartsIndex.SqlText(FTable) + '''' + sLineBreak +
    '   AND UPPER(TRIM(c.name)) = ''' + TChartsIndex.SqlText(FField) + '''' + sLineBreak +
    ' LIMIT 1');
  try
    if Rows.Count = 0 then
      Exit;
    FHasSchema:= True;
    var R:= Rows[0];
    FSchema:= Format('%s(%d) %s', [R.S('src'), R.I('len'), if R.I('nul') <> 0 then 'null' else 'not null']);
    if R.S('def') <> '' then
      FSchema:= FSchema + ' ' + R.S('def').Trim;
    if R.S('lbl') <> '' then
      FSchema:= FSchema + ' -- label ' + R.S('lbl');
  finally
    Rows.Free;
  end;
end;

procedure TFieldJourney.AddDataset(const pR: TIndexRow; const pDetail: string; pSeen: TStrings);
begin
  var Key:= pR.S('fid') + ':' + pR.S('ord');
  if pSeen.IndexOf(Key) >= 0 then
    Exit;
  pSeen.Add(Key);
  var Row:= NewRow(STAGE_DATASET, pR.S('name'), pR.S('cls'), pDetail, pR.S('path'), pR.I('line'));
  Row.FileId:= pR.I('fid');
  FDsNames.Add(UpperCase(Row.Name));
end;

{ A SELECT over several tables that does not name the column with the table in front. }
function TFieldJourney.IsMixedSql(const pSql: string): Boolean;
begin
  if not TRegEx.IsMatch(pSql, '\bJOIN\b|\bFROM\s+"?[\w$]+"?(\s+(AS\s+)?\w+)?\s*,', [roIgnoreCase]) then
    Exit(False);
  var Names: TArray<string>:= [TRegEx.Escape(FTable)];
  for var M in TRegEx.Matches(pSql, '\b' + TRegEx.Escape(FTable) + '\b"?\s+(?:AS\s+)?(\w+)', [roIgnoreCase]) do
    Names:= Names + [TRegEx.Escape(M.Groups[1].Value)];
  Result:= not TRegEx.IsMatch(pSql, '\b(' + string.Join('|', Names) + ')"?\s*\.\s*"?' + TRegEx.Escape(FField) + '\b', [roIgnoreCase]);
end;

procedure TFieldJourney.LoadDatasets;
const
  OBJ_COLS = 'SELECT o.file_id AS fid, o.ordinal AS ord, o.name AS name, o.class_name AS cls, o.start_line AS line, f.path AS path';
  OBJ_JOIN = '  JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal' + sLineBreak +
    '  JOIN files f ON f.id = o.file_id';
begin
  var Seen:= TStringList.Create;
  try
    var Rows:= FIndex.Query(OBJ_COLS + ', p.name AS prop, p.value_text AS v' + sLineBreak +
      '  FROM dfm_properties p' + sLineBreak + OBJ_JOIN + sLineBreak +
      ' WHERE p.name IN (' + TChartsIndex.SqlInList(Arr(TABLE_PROPS)) + ')' + sLineBreak +
      ' ORDER BY f.path, o.start_line');
    try
      for var R in Rows do
      begin
        if TableKey(R.S('v')) <> '' then
          FStatedNames.Add(UpperCase(R.S('name')));
        if TableKey(R.S('v')) = FTable then
          AddDataset(R, Format('%s %s', [R.S('prop'), R.S('v')]), Seen)
        else if TableKey(R.S('v')) <> '' then
          FOtherNames.Add(UpperCase(R.S('name')));
      end;
    finally
      Rows.Free;
    end;
    { the SQL lists: one item per line, children of the list property; joined per object }
    var Rx:= TRegEx.Create(Format(SQL_TABLE_RX, [TRegEx.Escape(FTable)]));
    Rows:= FIndex.Query(OBJ_COLS + ', c.value_text AS v' + sLineBreak +
      '  FROM dfm_properties p' + sLineBreak +
      '  JOIN dfm_properties c ON c.file_id = p.file_id AND c.parent = p.ordinal' + sLineBreak + OBJ_JOIN + sLineBreak +
      ' WHERE p.name IN (' + TChartsIndex.SqlInList(Arr(SQL_PROPS)) + ')' + sLineBreak +
      ' ORDER BY f.path, o.start_line, c.ordinal');
    try
      var K:= 0;
      while K < Rows.Count do
      begin
        var First:= K;
        var Sql:= '';
        while (K < Rows.Count) and (Rows[K].S('fid') = Rows[First].S('fid')) and (Rows[K].S('ord') = Rows[First].S('ord')) do
        begin
          Sql:= Sql + ' ' + Rows[K].S('v');
          Inc(K);
        end;
        if Sql.Trim <> '' then
          FStatedNames.Add(UpperCase(Rows[First].S('name')));
        var M:= Rx.Match(Sql);
        if M.Success then
        begin
          AddDataset(Rows[First], 'SQL: ' + M.Value.Trim, Seen);
          if IsMixedSql(Sql) then
            FMixedNames.Add(UpperCase(Rows[First].S('name')));
        end
        else if Sql.Trim <> '' then
          FOtherNames.Add(UpperCase(Rows[First].S('name')));
      end;
    finally
      Rows.Free;
    end;
  finally
    Seen.Free;
  end;
end;

procedure TFieldJourney.LoadFields;
begin
  if FDsNames.Count = 0 then
    Exit;
  var Rows:= FIndex.Query(
    'SELECT o.file_id AS fid, o.name AS name, o.class_name AS cls, o.parent_name AS up, o.start_line AS line, f.path AS path' + sLineBreak +
    '  FROM dfm_properties p' + sLineBreak +
    '  JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal' + sLineBreak +
    '  JOIN files f ON f.id = o.file_id' + sLineBreak +
    ' WHERE p.name = ''' + PROP_FIELD_NAME + ''' AND UPPER(p.value_text) = ''' + TChartsIndex.SqlText(FField) + '''' + sLineBreak +
    ' ORDER BY f.path, o.start_line');
  try
    for var R in Rows do
    begin
      if not IsFieldClass(R.S('cls')) then
        Continue;
      var Parent: TFjRow:= nil;
      for var D in RowsOf([STAGE_DATASET]) do
        if (D.FileId = R.I('fid')) and SameText(D.Name, R.S('up')) then
          Parent:= D;
      if Parent = nil then
        Continue;
      var Row:= NewRow(STAGE_FIELD, R.S('name'), R.S('cls'), 'FieldName ' + FField + ' of ' + Parent.Name, R.S('path'), R.I('line'));
      Row.FileId:= R.I('fid');
      Row.Via:= Parent.Name;
      FFieldNames.Add(UpperCase(Row.Name));
    end;
  finally
    Rows.Free;
  end;
end;

procedure TFieldJourney.LoadControls;
begin
  { data source name -> the datasets it serves (upper case, last identifier) }
  var Serves:= TStringList.Create;
  try
    var Ds:= FIndex.Query(
      'SELECT o.name AS name, p.value_text AS v' + sLineBreak +
      '  FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal' + sLineBreak +
      ' WHERE p.name = ''' + PROP_DATASET + '''');
    try
      for var R in Ds do
        Serves.Add(UpperCase(R.S('name')) + '=' + UpperCase(LastIdent(R.S('v'))));
    finally
      Ds.Free;
    end;
    var Rows:= FIndex.Query(
      'SELECT o.file_id AS fid, o.name AS name, o.class_name AS cls, o.start_line AS line, f.path AS path, p.name AS prop,' + sLineBreak +
      '       (SELECT r.name FROM dfm_objects r WHERE r.file_id = o.file_id AND r.depth = 0 ORDER BY r.ordinal LIMIT 1) AS form' + sLineBreak +
      '  FROM dfm_properties p' + sLineBreak +
      '  JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal' + sLineBreak +
      '  JOIN files f ON f.id = o.file_id' + sLineBreak +
      ' WHERE p.name IN (' + TChartsIndex.SqlInList(Arr(BIND_PROPS)) + ') AND UPPER(p.value_text) = ''' +
      TChartsIndex.SqlText(FField) + '''' + sLineBreak +
      ' ORDER BY f.path, o.start_line');
    try
      for var R in Rows do
      begin
        if IsFieldClass(R.S('cls')) then
          Continue;
        var Source:= DataSourceOf(R.I('fid'), R.S('name'));
        var Linked:= '';
        var Known:= False;
        var Stated:= False;
        for var K:= 0 to Serves.Count - 1 do
          if SameText(Serves.Names[K], Source) then
          begin
            Known:= True;
            if FDsNames.IndexOf(Serves.ValueFromIndex[K]) >= 0 then
              Linked:= Serves.ValueFromIndex[K];
            if FStatedNames.IndexOf(Serves.ValueFromIndex[K]) >= 0 then
              Stated:= True;
          end;
        if Known and (Linked = '') then
        begin
          Inc(FOtherBindings);
          if not Stated then
            FUnclear.Add(FRows.Extract(NewRow(STAGE_UNRESOLVED, R.S('name'), R.S('cls'),
              Format('%s via %s; no form says the table of its dataset', [R.S('prop'), Source]), R.S('path'), R.I('line'))));
          Continue;
        end;
        var Stage:= if Linked <> '' then STAGE_CONTROL else STAGE_UNRESOLVED;
        var Detail:= Format('%s via %s; ask round-trip --target %s.%s', [R.S('prop'),
          if Source <> '' then Source else '(no data source)', R.S('form'), R.S('name')]);
        var Row:= NewRow(Stage, R.S('name'), R.S('cls'), Detail, R.S('path'), R.I('line'));
        Row.Via:= Linked;
        Row.FileId:= R.I('fid');
      end;
    finally
      Rows.Free;
    end;
  finally
    Serves.Free;
  end;
end;

procedure TFieldJourney.LoadAccesses;
begin
  var ByRoutine:= TDictionary<string, TFjRow>.Create;
  try
    var Rows:= FIndex.Query(
      'SELECT a.mode AS mode, a.dataset_text AS ds, a.field_text AS ft, a.field_name AS fn, a.line AS line,' + sLineBreak +
      '       s.qualified_name AS q, f.path AS path' + sLineBreak +
      '  FROM ds_field_accesses a' + sLineBreak +
      '  JOIN symbols s ON s.id = a.symbol_id' + sLineBreak +
      '  JOIN files f ON f.id = a.file_id' + sLineBreak +
      ' WHERE UPPER(a.field_name) = ''' + TChartsIndex.SqlText(FField) + ''' OR a.field_text <> ''''' + sLineBreak +
      ' ORDER BY f.path, a.line, a.col');
    try
      for var R in Rows do
      begin
        var Via: string;
        var ViaField:= False;
        if (R.S('ft') <> '') and (FFieldNames.IndexOf(UpperCase(LastIdent(R.S('ft')))) >= 0) then
        begin
          Via:= LastIdent(R.S('ft'));
          ViaField:= True;
        end
        else if SameText(R.S('fn'), FField) then
        begin
          if FDsNames.IndexOf(UpperCase(LastIdent(R.S('ds')))) < 0 then
          begin
            Inc(FOtherAccesses);
            if FStatedNames.IndexOf(UpperCase(LastIdent(R.S('ds')))) < 0 then
            begin
              var Unclear:= FRows.Extract(NewRow(STAGE_UNCLEAR_ACCESS, R.S('q'), 'routine',
                Format('%s by name on %s; no form says the table of it', [R.S('mode'), if R.S('ds') = '' then 'a dataset' else R.S('ds')]),
                R.S('path'), R.I('line')));
              Unclear.IsWrite:= SameText(R.S('mode'), 'write');
              Unclear.IsRead:= not Unclear.IsWrite;
              FUnclear.Add(Unclear);
            end;
            Continue;
          end;
          Via:= LastIdent(R.S('ds'));
        end
        else
          Continue;
        var Row: TFjRow;
        if not ByRoutine.TryGetValue(R.S('q'), Row) then
        begin
          Row:= NewRow(STAGE_READER, R.S('q'), 'routine', '', R.S('path'), R.I('line'));
          Row.Via:= Via;
          Row.ViaField:= ViaField;
          ByRoutine.Add(R.S('q'), Row);
        end;
        if not ViaField then
          Row.ByName:= True;
        if SameText(R.S('mode'), 'write') then
          Row.IsWrite:= True
        else
          Row.IsRead:= True;
      end;
    finally
      Rows.Free;
    end;
    for var Row in ByRoutine.Values do
    begin
      if Row.IsWrite then
        Row.Stage:= STAGE_WRITER;
      Row.Detail:= if Row.IsRead and Row.IsWrite then 'read+write' else if Row.IsWrite then 'write' else 'read';
      Row.Detail:= Row.Detail + ' via ' + Row.Via;
    end;
  finally
    ByRoutine.Free;
  end;
end;

procedure TFieldJourney.LoadEvents;
begin
  var Names: TArray<string>:= FFieldNames.ToStringArray + FDsNames.ToStringArray;
  if Names = nil then
    Exit;
  var Rows:= FIndex.Query(
    'SELECT o.file_id AS fid, o.name AS obj, p.name AS ev, p.value_text AS h, p.start_line AS line, f.path AS path,' + sLineBreak +
    '       (SELECT r.name FROM dfm_objects r WHERE r.file_id = o.file_id AND r.depth = 0 ORDER BY r.ordinal LIMIT 1) AS form' + sLineBreak +
    '  FROM dfm_properties p' + sLineBreak +
    '  JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal' + sLineBreak +
    '  JOIN files f ON f.id = o.file_id' + sLineBreak +
    ' WHERE p.value_kind = ''ident'' AND UPPER(o.name) IN (' + TChartsIndex.SqlInList(Names) + ')' + sLineBreak +
    '   AND (p.name LIKE ''On%'' OR p.name IN (' + TChartsIndex.SqlInList(Arr(SAVE_EVENTS)) + ', ''' + PROP_UPDATE_OBJECT + '''))' + sLineBreak +
    ' ORDER BY f.path, p.start_line');
  try
    for var R in Rows do
    begin
      var Obj:= R.S('obj');
      var IsField:= False;
      var Dataset:= Obj;
      for var F in RowsOf([STAGE_FIELD]) do
        if (F.FileId = R.I('fid')) and SameText(F.Name, Obj) then
        begin
          IsField:= True;
          Dataset:= F.Via;
        end;
      var IsDataset:= False;
      for var D in RowsOf([STAGE_DATASET]) do
        if (D.FileId = R.I('fid')) and SameText(D.Name, Obj) then
          IsDataset:= True;
      var Ev:= R.S('ev');
      var Path: string;
      if SameText(Ev, PROP_UPDATE_OBJECT) then
      begin
        if IsDataset then
          NewRow(STAGE_SAVE, R.S('h'), 'update-object', 'UpdateObject of ' + Obj, R.S('path'), R.I('line')).Via:= Obj;
        Continue;
      end;
      var IsSaveEvent:= False;
      for var S in SAVE_EVENTS do
        if SameText(S, Ev) then
          IsSaveEvent:= True;
      if IsField or (IsDataset and IsSaveEvent) then
      begin
        var Line:= HandlerAt(R.S('path'), R.S('h'), R.I('line'), Path);
        var Row:= NewRow(if IsField then STAGE_EVENT else STAGE_SAVE, R.S('h'), Ev, Format('%s of %s', [Ev, Obj]), Path, Line);
        Row.Via:= Obj;
        Row.Home:= DatasetHomeName(R.S('form'), Dataset);
      end;
    end;
  finally
    Rows.Free;
  end;
end;

procedure TFieldJourney.LoadSaveCalls;
begin
  if FDsNames.Count = 0 then
    Exit;
  var ByRoutine:= TDictionary<string, TFjRow>.Create;
  try
    var Rows:= FIndex.Query(
      'SELECT r.name_text AS call, r.receiver_text AS rcv, r.start_line AS line, f.path AS path,' + sLineBreak +
      '       COALESCE(s.qualified_name, '''') AS q' + sLineBreak +
      '  FROM refs r JOIN files f ON f.id = r.file_id' + sLineBreak +
      '  LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id' + sLineBreak +
      ' WHERE ' + TChartsIndex.CallRefSql('r') + ' AND r.name_text IN (' + TChartsIndex.SqlInList(Arr(SAVE_CALLS)) + ')' + sLineBreak +
      ' ORDER BY f.path, r.start_line');
    try
      for var R in Rows do
      begin
        var Ds:= LastIdent(R.S('rcv'));
        if FDsNames.IndexOf(UpperCase(Ds)) < 0 then
          Continue;
        var Key:= if R.S('q') <> '' then R.S('q') else ExtractFileName(R.S('path'));
        var What:= Format('%s.%s', [Ds, R.S('call')]);
        var Row: TFjRow;
        if ByRoutine.TryGetValue(Key, Row) then
        begin
          if not Row.Detail.Contains(What) then
            Row.Detail:= Row.Detail + ', ' + What;
          Continue;
        end;
        Row:= NewRow(STAGE_SAVE, Key, 'call', What, R.S('path'), R.I('line'));
        Row.Via:= Ds;
        ByRoutine.Add(Key, Row);
      end;
    finally
      Rows.Free;
    end;
  finally
    ByRoutine.Free;
  end;
end;

function TFieldJourney.EventHandlers: TArray<TFieldEventHandler>;
begin
  Result:= [];
  for var R in FRows do
    if R.Home <> '' then
    begin
      var Handler:= Default(TFieldEventHandler);
      Handler.IsOfDataset:= R.Stage = STAGE_SAVE;
      Handler.Event:= R.Kind;
      Handler.DatasetHome:= R.Home;
      Handler.Name:= R.Name;
      Handler.Spot.Path:= R.Path;
      Handler.Spot.Line:= R.Line;
      Result:= Result + [Handler];
    end;
end;

// every row, capped or not, column first
procedure TFieldJourney.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    Csv.Add(string.Join(',', [STAGE_COLUMN, CsvField(FTarget), 'column', CsvField(FSchema), '', IntToStr(NO_LINE)]));
    for var R in FRows do
      Csv.Add(string.Join(',', [R.Stage, CsvField(R.Name), CsvField(R.Kind), CsvField(R.Detail), CsvField(R.Path),
        IntToStr(R.Line)]));
    CreateFolderIfMissing(FOutDir);
    Csv.WriteBOM:= False;
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

// the port of the first drawn row of a stage with that name ('' when not drawn)
function TFieldJourney.PortOf(const pStage, pName: string): string;
begin
  Result:= '';
  for var R in FRows do
    if (R.Stage = pStage) and SameText(R.Name, pName) and (R.Port <> '') then
      Exit(R.Port);
end;

// the first FCap rows; the rest counted as hidden
function TFieldJourney.Capped(const pRows: TArray<TFjRow>): TArray<TFjRow>;
begin
  Result:= Copy(pRows);
  if Length(Result) > FCap then
  begin
    Inc(FHidden, Length(Result) - FCap);
    SetLength(Result, FCap);
  end;
end;

// one cluster per file (pByPath) or one cluster for all rows; every row anchored, its port kept on the row
procedure TFieldJourney.AddClusters(pSb: TStringBuilder; const pRows: TArray<TFjRow>; const pPrefix, pNoun: string;
  const pStyle: TClusterStyle; var pCid: Integer; pByPath: Boolean);
begin
  var Paths:= TStringList.Create(dupIgnore, True, False);
  try
    for var R in pRows do
      Paths.Add(if pByPath then R.Path else '');
    for var P in Paths do
    begin
      var Mine: TArray<TFjRow>:= [];
      var Out_: TArray<TDotRow>:= [];
      for var R in pRows do
        if (not pByPath) or SameText(R.Path, P) then
        begin
          Mine:= Mine + [R];
          var Caption:= if (R.Stage = STAGE_READER) or (R.Stage = STAGE_WRITER) or (R.Kind = 'call') then
            ShortRoutine(R.Name) else R.Name;
          Out_:= Out_ + [TDotRow.Anchored(Caption, R.Line, RowHref(R.Path, R.Line),
            Format('%s -- %s -- %s:%d', [R.Name, R.Detail, ExtractFileName(R.Path), R.Line]),
            if R.Stage = STAGE_SAVE then R.Detail else R.Kind)];
          Inc(FExpected);
        end;
      Inc(pCid);
      var Title:= if pByPath then ExtractFileName(P) else pNoun;
      var Ports:= AddRowCluster(pSb, Format('cluster_%s_%d', [pPrefix, pCid]), Format('%s%d', [pPrefix, pCid]), Title,
        Format('%d %s', [Length(Mine), pNoun]), Out_, pStyle);
      for var J:= 0 to High(Mine) do
        Mine[J].Port:= Ports[J];
    end;
  finally
    Paths.Free;
  end;
end;

procedure TFieldJourney.AddEdges(pSb: TStringBuilder);
begin
  for var R in FRows do
  begin
    if R.Port = '' then
      Continue;
    var From:= '';
    var Attr:= '';
    if R.Stage = STAGE_DATASET then
      From:= 'col'
    else if R.Stage = STAGE_FIELD then
      From:= PortOf(STAGE_DATASET, R.Via)
    else if R.Stage = STAGE_CONTROL then
      From:= PortOf(STAGE_DATASET, R.Via)
    else if R.Stage = STAGE_UNRESOLVED then
    begin
      From:= 'col';
      Attr:= ', style=dashed';
    end
    else if (R.Stage = STAGE_READER) or (R.Stage = STAGE_WRITER) then
    begin
      From:= if R.ViaField then PortOf(STAGE_FIELD, R.Via) else PortOf(STAGE_DATASET, R.Via);
      Attr:= if R.IsWrite then Format(', color="%s", fontcolor="%s", label="write"', [WRITE_INK, WRITE_INK])
        else Format(', color="%s", fontcolor="%s", label="read"', [READ_INK, READ_INK]);
    end
    else if R.Stage = STAGE_EVENT then
      From:= PortOf(STAGE_FIELD, R.Via)
    else if R.Stage = STAGE_SAVE then
    begin
      From:= PortOf(STAGE_DATASET, R.Via);
      Attr:= Format(', color="%s"', [SAVE_BORDER]);
    end;
    { out of the right side of a row, into the left side of the next: an arrow without a side runs over the text }
    if From <> '' then
      pSb.AppendLine(Format('  %s:e -> %s:w [penwidth=1.4%s];', [From, R.Port, Attr]));
  end;
end;

// what is not drawn, said as numbers
procedure TFieldJourney.AddNotes(pSb: TStringBuilder);
begin
  var Notes: TArray<TDotRow>:= [];
  if FHidden > 0 then
    Notes:= Notes + [NoteRow(Format('%d more control(s) / routine(s) not drawn (--cap %d); all are in %s', [FHidden, FCap, CSV_NAME]))];
  if FOtherBindings > 0 then
    Notes:= Notes + [NoteRow(Format('%d binding(s) of a %s column through another table''s dataset', [FOtherBindings, FField]))];
  if FOtherAccesses > 0 then
    Notes:= Notes + [NoteRow(Format('%d by-name access(es) of %s on another dataset', [FOtherAccesses, FField]))];
  Notes:= Notes + [NoteRow('code-driven display (Label.Caption := Field.AsString) is seen only as a read')];
  AddRowCluster(pSb, 'cluster_notes', 'notes', 'not drawn', '', Notes, MakeStyle(NOTE_BORDER, NOTE_FILL));
end;

function TFieldJourney.BuildDot: string;
begin
  var Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('digraph field_journey {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.3; ranksep=1.4; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s"];', [FONT_SANS]));
    Sb.AppendLine(Format('  node  [shape=plaintext, fontname="%s", fontsize=14];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=11, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, LINE_INK]));
    Sb.AppendLine('');
    Sb.AppendLine(Format('  ' + NODE_COLUMN + ' [shape=box, style="rounded,filled", fillcolor="%s", color="%s", penwidth=2, fontname="%s", label="%s\n%s"];',
      [COL_FILL, COL_BORDER, FONT_SANS, DotQuoted(FTarget), DotQuoted(FSchema)]));
    var Cid:= 0;
    AddClusters(Sb, RowsOf([STAGE_DATASET, STAGE_FIELD]), 'd', 'dataset / field', MakeStyle(DATA_BORDER, DATA_FILL), Cid, True);
    AddClusters(Sb, Capped(RowsOf([STAGE_CONTROL, STAGE_UNRESOLVED])), 'c', 'bound control(s)',
      MakeStyle(FORM_BORDER, FORM_FILL), Cid, True);
    AddClusters(Sb, Capped(RowsOf([STAGE_READER, STAGE_WRITER])), 'r', 'reader / writer routine(s)',
      MakeStyle(CODE_BORDER, CODE_FILL), Cid, True);
    var Events:= RowsOf([STAGE_EVENT]);
    if Events <> nil then
      AddClusters(Sb, Events, 'e', 'field event(s)', MakeStyle(CODE_BORDER, CODE_FILL), Cid, False);
    var Saves:= RowsOf([STAGE_SAVE]);
    if Saves <> nil then
      AddClusters(Sb, Saves, 's', 'save / post step(s)', MakeStyle(SAVE_BORDER, SAVE_FILL), Cid, False);
    AddNotes(Sb);
    Sb.AppendLine('');
    AddEdges(Sb);
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ A form or a dataset access anywhere in the index. }
function TFieldJourney.HasFacts: Boolean;
begin
  var Pre:= FIndex.Query('SELECT EXISTS(SELECT 1 FROM dfm_objects) + EXISTS(SELECT 1 FROM ds_field_accesses) AS n');
  try
    Result:= (Pre.Count > 0) and (Pre[0].I('n') > 0);
  finally
    Pre.Free;
  end;
end;

function TFieldJourney.Run: TChartResult;
begin
  Result:= Default(TChartResult);
  if not HasFacts then
    raise EChartsQuestion.Create('field-journey: this index holds NO DFM objects and no dataset field access, so the ' +
      'question is not applicable to it. Ask the index that holds the forms and data modules.');
  FCap:= if FArgs.Cap > 0 then FArgs.Cap else DEFAULT_CAP;
  LoadSchema;
  LoadDatasets;
  LoadFields;
  LoadControls;
  LoadAccesses;
  LoadEvents;
  LoadSaveCalls;
  if Length(RowsOf([STAGE_FIELD, STAGE_CONTROL, STAGE_UNRESOLVED, STAGE_READER, STAGE_WRITER])) = 0 then
    raise EChartsQuestion.CreateFmt('field-journey: nothing in this index reaches %s -- %d dataset(s) read table %s ' +
      '(TableName or FROM/JOIN/UPDATE/INTO in its SQL), but no persistent field, no binding and no code read or write ' +
      'of %s goes through one (%d binding(s) and %d by-name access(es) of a %s column belong to other tables).',
      [FTarget, Count(STAGE_DATASET), FTable, FField, FOtherBindings, FOtherAccesses, FField]);
  WriteCsv;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  Result.ListsEvents:= True;
  Result.EventsAnchor:= NODE_COLUMN;
  var Project:= ProjectOfIndex(FArgs.Command.Get(ARG_PROJECT), FArgs.DbPath);
  Result.Events:= ReadFieldEvents(FIndex, if Project = '' then '' else LocateFieldRepository(Project, ''), FTable, FField, EventHandlers,
    Result.EventsNote);
  Result.LeftCount:= Count(STAGE_CONTROL);
  Result.RightCount:= Count(STAGE_WRITER);
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Int('Datasets', Count(STAGE_DATASET)), TMetaField.Int('PersistentFields', Count(STAGE_FIELD)),
    TMetaField.Int('Controls', Count(STAGE_CONTROL)), TMetaField.Int('UnresolvedBindings', Count(STAGE_UNRESOLVED)),
    TMetaField.Int('OtherBindings', FOtherBindings), TMetaField.Int('Readers', Count(STAGE_READER)),
    TMetaField.Int('Writers', Count(STAGE_WRITER)), TMetaField.Int('OtherAccesses', FOtherAccesses),
    TMetaField.Int('FieldEvents', Count(STAGE_EVENT)), TMetaField.Int('SaveSteps', Count(STAGE_SAVE)),
    TMetaField.Bool('SchemaColumn', FHasSchema), TMetaField.Int('Hidden', FHidden),
    TMetaField.Int('ClickTargets', Result.Layout.Anchors), TMetaField.Int('Expected', FExpected),
    TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

function StageOf(const pRow: TFjRow): TFieldJourneyStage;
const
  STAGES: array[TFieldJourneyStage] of string = (STAGE_DATASET, STAGE_FIELD, STAGE_CONTROL, STAGE_READER, STAGE_WRITER, STAGE_EVENT,
    STAGE_SAVE, STAGE_UNRESOLVED, STAGE_UNCLEAR_ACCESS);
begin
  Result:= fjsUnclearAccess;
  for var Stage:= Low(TFieldJourneyStage) to High(TFieldJourneyStage) do
    if STAGES[Stage] = pRow.Stage then
      Exit(Stage);
end;

function PlaceOf(const pRow: TFjRow): TFieldJourneyPlace;
begin
  Result:= Default(TFieldJourneyPlace);
  Result.Stage:= StageOf(pRow);
  Result.Name:= pRow.Name;
  Result.Kind:= pRow.Kind;
  Result.Detail:= pRow.Detail;
  Result.Path:= pRow.Path;
  Result.Line:= pRow.Line;
  Result.FileId:= pRow.FileId;
  Result.ViaField:= pRow.ViaField and not pRow.ByName;
  Result.IsRead:= pRow.IsRead;
  Result.IsWrite:= pRow.IsWrite;
end;

{ Persistent fields with a name of this column's fields that stand for something else. }
procedure TFieldJourney.LoadOtherFields;
begin
  if FFieldNames.Count = 0 then
    Exit;
  var Rows:= FIndex.Query('SELECT o.file_id AS fid, o.name AS name FROM dfm_objects o WHERE UPPER(o.name) IN (' +
    TChartsIndex.SqlInList(FFieldNames.ToStringArray) + ')');
  try
    for var R in Rows do
    begin
      var Ours:= False;
      for var F in RowsOf([STAGE_FIELD]) do
        if (F.FileId = R.I('fid')) and SameText(F.Name, R.S('name')) then
          Ours:= True;
      if not Ours then
        FOtherNames.Add(UpperCase(R.S('name')));
    end;
  finally
    Rows.Free;
  end;
end;

{ Names are matched without their form: a name that also stands for another table is sure only beside its own form. }
function TFieldJourney.DoubtOf(const pRow: TFjRow): string;
begin
  Result:= '';
  var Name:= UpperCase(pRow.Via);
  if Name = '' then
    Exit;
  if FMixedNames.IndexOf(Name) >= 0 then
    Exit(Format('the SQL of %s joins several tables and does not say whose the column is', [pRow.Via]));
  if FOtherNames.IndexOf(Name) < 0 then
    Exit;
  for var R in RowsOf([STAGE_DATASET, STAGE_FIELD]) do
    if SameText(R.Name, Name) and SameText(ChangeFileExt(R.Path, ''), ChangeFileExt(pRow.Path, '')) then
      Exit;
  Result:= Format('there is more than one %s, and not all of them mean this column', [pRow.Via]);
end;

function TFieldJourney.Facts: TFieldJourneyFacts;
begin
  Result:= Default(TFieldJourneyFacts);
  Result.Applies:= HasFacts;
  if not Result.Applies then
    Exit;
  LoadDatasets;
  LoadFields;
  LoadControls;
  LoadAccesses;
  LoadEvents;
  LoadSaveCalls;
  SetLength(Result.Places, FRows.Count + FUnclear.Count);
  LoadOtherFields;
  Result.Datasets:= FDsNames.ToStringArray;
  Result.OtherDatasets:= FOtherNames.ToStringArray;
  for var K:= 0 to FRows.Count - 1 do
  begin
    Result.Places[K]:= PlaceOf(FRows[K]);
    Result.Places[K].Doubt:= DoubtOf(FRows[K]);
  end;
  for var K:= 0 to FUnclear.Count - 1 do
    Result.Places[FRows.Count + K]:= PlaceOf(FUnclear[K]);
  Result.OtherTables:= FOtherBindings + FOtherAccesses - FUnclear.Count;
end;

function ReadFieldJourney(const pDbPath, pTable, pField: string): TFieldJourneyFacts;
begin
  var Journey:= TFieldJourney.CreateFor(pDbPath, pTable, pField);
  try
    Result:= Journey.Facts;
  finally
    Journey.Free;
  end;
end;

/// <summary>Answers `field-journey`: one database column from its datasets through the bound controls and the
/// code that reads or writes it to the save / post path.</summary>
/// <param name="pArgs">The question arguments; Target is TABLE.FIELD (case-insensitive); Cap bounds the control
/// rows and, separately, the routine rows drawn (default 40, in file and line order).</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and field_journey.csv are written.</param>
/// <returns>The chart result; LeftCount = controls bound through a journey dataset, RightCount = writer routines.</returns>
/// <exception cref="EChartsQuestion">The target is not TABLE.FIELD; the index holds no DFM object and no dataset
/// field access; or no persistent field, binding or code read / write of the column goes through a dataset of its table (a dataset alone does not reach the column).</exception>
/// <remarks>Read-only. Meta fields: Datasets, PersistentFields, Controls, UnresolvedBindings, OtherBindings, Readers,
/// Writers, OtherAccesses, FieldEvents, SaveSteps, SchemaColumn, Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Journey:= TFieldJourney.Create(pArgs, pOutDir);
  try
    Result:= Journey.Run;
  finally
    Journey.Free;
  end;
end;

initialization
  RegisterChartQuestion(FIELD_JOURNEY_ID, Emit, DEFAULT_CAP);

end.
