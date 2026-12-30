unit DRagLint.Report.ChangePreview.Index;

{ drag-lint 2.15 -- lane PREVIEW315: the places in the forms and in the code that use one column, read from the project index.

  Forms and dataset accesses come from the field-journey question (DRagLint.Charts.Q.FieldJourney), so both answers agree. New here
  are the SQL texts, the lookups, the ORM property with its uses, and the values a form keeps for itself (caption, width, format).
  Only SELECTs. }

interface

uses
  DRagLint.Report.ChangePreview;

/// <summary>Reads the places from the index.</summary>
/// <param name="pDbPath">The project index; only read.</param>
/// <param name="pChange">The change: its table and field, and which own values matter.</param>
/// <param name="pLimits">Receives what the index does not show, one sentence each.</param>
/// <returns>The places, not judged. A place whose dataset or SQL does not say the table is not Sure.</returns>
function ReadIndexPlaces(const pDbPath: string; const pChange: TFieldChange; out pLimits: TArray<string>): TArray<TPreviewPlace>;

implementation

uses
  System.SysUtils, System.StrUtils, System.Classes, System.DateUtils, System.Generics.Collections, System.RegularExpressions,
  DRagLint.Charts.Index, DRagLint.Charts.Q.FieldJourney, DRagLint.FieldRepo.OrmNames, DRagLint.V200.SqlShape,
  DRagLint.Report.ChangePreview.Sql;

type
  { One reader per question. }
  TIndexPlaces = class
  strict private
    FIndex: TChartsIndex;
    FChange: TFieldChange;
    FJourney: TFieldJourneyFacts;
    FPlaces: TList<TPreviewPlace>;
    FLimits: TArray<string>;
    FNames: TRegEx;
    { file:line of every access the journey knows by the name of the field }
    FAccessLines: TDictionary<string, Boolean>;
    procedure AddPlace(pGroup: TPreviewGroup; pRole: TPreviewRole; pSure: Boolean; const pName, pDetail, pFile: string; pLine: Integer);
    procedure AddJourney;
    procedure AddJourneyPlace(const pPlace: TFieldJourneyPlace);
    procedure AddOwnValues(const pObjects: TArray<TPair<Integer, string>>);
    procedure AddLookups;
    procedure AddSqlText(const pSql, pName, pFile: string; pLine: Integer);
    procedure AddFormSql;
    procedure AddCodeSql;
    procedure AddOrm;
    procedure AddServices;
    procedure AddLimits;
    function DatasetIs(const pName: string; const pList: TArray<string>): Boolean;
    function CodeTextsSql: string;
    function Number(const pSql: string): Integer;
  public
    constructor Create(const pDbPath: string; const pChange: TFieldChange);
    destructor Destroy; override;
    function Read(out pLimits: TArray<string>): TArray<TPreviewPlace>;
  end;

const
  LF = #10;
  { the DFM property that holds the own value: per change, of a persistent field and of a grid column }
  FIELD_PROPS: array[fcCaption..fcFormat] of string = ('DisplayLabel', 'DisplayWidth', 'DisplayFormat');
  COLUMN_PROPS: array[fcCaption..fcFormat] of string = ('Caption', 'Width', 'Properties.DisplayFormat');
  TEXT_EVENTS: array[0..2] of string = ('OnGetText', 'OnGetDisplayText', 'OnGetDataText');
  VALUE_EVENTS: array[0..6] of string = ('OnGetDisplayText', 'OnGetDataText', 'OnValidate', 'OnCustomDrawCell', 'Properties.OnValidate',
    'Properties.OnChange', 'Properties.OnEditValueChanged');
  LOOKUP_PROPS: array[0..7] of string = ('LookupKeyFields', 'LookupResultField', 'KeyFields', 'MasterFields', 'DetailFields', 'IndexFieldNames',
    'Properties.KeyFieldNames', 'KeyFieldNames');
  { the ones that name a field of the other dataset }
  FAR_PROPS: array[0..1] of string = ('LookupKeyFields', 'LookupResultField');
  JOINED = 'sql-joined';
  ORM_CLASSES: array[0..1] of string = ('Tmc', 'Imc');
  SERVICE_UNITS: array[0..1] of string = ('_SERVER.pas', '_CLIENT.pas');
  USE_ROLES: array[TSqlColumnUse] of TPreviewRole = (prSqlReads, prSqlWrites, prSqlInsertWithout, prSqlAll);
  USE_TEXTS: array[TSqlColumnUse] of string = ('reads it', 'writes it', 'adds a row without it', 'takes every column');

function InListSql(const pItems: array of string): string;
var
  Items: TArray<string>;
begin
  SetLength(Items, Length(pItems));
  for var I: Integer:= 0 to High(pItems) do Items[I]:= pItems[I];
  Result:= TChartsIndex.SqlInList(Items);
end;

function LastName(const pText: string): string;
begin
  Result:= pText.Substring(pText.LastIndexOf('.') + 1).Trim;
end;

{ The first words of a SQL text, for the reader. }
function Excerpt(const pSql: string): string;
const
  MAX_CHARS = 90;
begin
  Result:= TRegEx.Replace(pSql.Replace(SQL_HOLE, '?'), '\s+', ' ').Trim;
  if Length(Result) > MAX_CHARS then Result:= Copy(Result, 1, MAX_CHARS) + '...';
end;

constructor TIndexPlaces.Create(const pDbPath: string; const pChange: TFieldChange);
begin
  inherited Create;
  FChange:= pChange;
  FPlaces:= TList<TPreviewPlace>.Create;
  FAccessLines:= TDictionary<string, Boolean>.Create;
  FNames:= TRegEx.Create('(?<![\w$])(' + TRegEx.Escape(pChange.Table) + '|' + TRegEx.Escape(pChange.Field) + ')(?![\w$])', [roIgnoreCase]);
  FJourney:= ReadFieldJourney(pDbPath, pChange.Table, pChange.Field);
  FIndex:= TChartsIndex.Create(pDbPath);
end;

destructor TIndexPlaces.Destroy;
begin
  FIndex.Free;
  FAccessLines.Free;
  FPlaces.Free;
  inherited Destroy;
end;

procedure TIndexPlaces.AddPlace(pGroup: TPreviewGroup; pRole: TPreviewRole; pSure: Boolean; const pName, pDetail, pFile: string; pLine: Integer);
begin
  var Place: TPreviewPlace:= TPreviewPlace.Make(pGroup, pRole, pName, pDetail, pFile, pLine);
  Place.Sure:= pSure;
  FPlaces.Add(Place);
end;

function TIndexPlaces.Number(const pSql: string): Integer;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query(pSql);
  try
    Result:= if Rows.Count = 0 then 0 else Rows[0].I('n');
  finally
    Rows.Free;
  end;
end;

procedure TIndexPlaces.AddJourneyPlace(const pPlace: TFieldJourneyPlace);
var
  Group: TPreviewGroup;
  Role: TPreviewRole;
begin
  var Sure: Boolean:= (pPlace.Doubt = '') and not (pPlace.Stage in [fjsUnclearControl, fjsUnclearAccess]);
  var Detail: string:= pPlace.Kind + ', ' + pPlace.Detail.Split(['; ask round-trip'])[0] + (if pPlace.Doubt = '' then '' else '; ' + pPlace.Doubt);
  case pPlace.Stage of
    fjsField: AddPlace(pgField, prFieldObject, Sure, pPlace.Name, Detail, pPlace.Path, pPlace.Line);
    fjsControl, fjsUnclearControl:
      begin
        var InGrid: Boolean:= pPlace.Kind.StartsWith('TcxGrid', True) or pPlace.Kind.EndsWith('Column', True);
        Group:= if InGrid then pgGrid else pgControl;
        Role:= if InGrid then prColumn else prControl;
        AddPlace(Group, Role, Sure, pPlace.Name, Detail, pPlace.Path, pPlace.Line);
      end;
    fjsReader, fjsWriter, fjsUnclearAccess:
      begin
        { a routine that does both is there twice: a change can touch one side only }
        if pPlace.IsRead then
          AddPlace(pgCode, if pPlace.ViaField then prReadsByField else prReadsByName, Sure, pPlace.Name, pPlace.Detail, pPlace.Path, pPlace.Line);
        if pPlace.IsWrite then
          AddPlace(pgCode, if pPlace.ViaField then prWritesByField else prWritesByName, Sure, pPlace.Name, pPlace.Detail, pPlace.Path, pPlace.Line);
      end;
    fjsFieldEvent:
      AddPlace(pgEvent, if MatchText(pPlace.Kind, TEXT_EVENTS) then prTextEvent else prEvent, Sure, pPlace.Name, pPlace.Detail, pPlace.Path, pPlace.Line);
    fjsSave:
      begin
        { the SQL of an update object is read as SQL }
        if pPlace.Kind <> 'update-object' then
          AddPlace(if pPlace.Kind = 'call' then pgCode else pgEvent, prSaves, Sure, pPlace.Name, 'saves: ' + pPlace.Detail, pPlace.Path, pPlace.Line);
      end;
  end;
end;

procedure TIndexPlaces.AddJourney;
var
  Objects: TArray<TPair<Integer, string>>;
begin
  Objects:= nil;
  for var Place: TFieldJourneyPlace in FJourney.Places do
  begin
    var Before: Integer:= FPlaces.Count;
    AddJourneyPlace(Place);
    if not (Place.Stage in [fjsField, fjsControl, fjsUnclearControl]) or (Before = FPlaces.Count) then Continue;
    { the index of the place of each object, for its own values }
    SetLength(Objects, FPlaces.Count);
    Objects[FPlaces.Count - 1]:= TPair<Integer, string>.Create(Place.FileId, UpperCase(Place.Name));
  end;
  AddOwnValues(Objects);
end;

{ pObjects[i] is the form object of place i; Key 0 = the place is none. }
procedure TIndexPlaces.AddOwnValues(const pObjects: TArray<TPair<Integer, string>>);
var
  Files: TDictionary<Integer, Boolean>;
begin
  Files:= TDictionary<Integer, Boolean>.Create;
  try
    var FileList: string:= '';
    for var Item: TPair<Integer, string> in pObjects do
      if (Item.Key > 0) and Files.TryAdd(Item.Key, True) then FileList:= FileList + (if FileList = '' then '' else ',') + Item.Key.ToString;  // dl:ok concat-in-loop@0000 -- REVIEWED 2026-12-30 PREVIEW315: one number per form
    if FileList = '' then Exit;
    var Wanted: string:= InListSql(VALUE_EVENTS);
    if FChange.IsLook then Wanted:= Wanted + ',' + InListSql([FIELD_PROPS[FChange.Kind], COLUMN_PROPS[FChange.Kind]]);
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.file_id AS fid, UPPER(o.name) AS obj, o.name AS shown, p.name AS prop, p.value_text AS v, p.start_line AS line, f.path AS path' + LF +
      '  FROM dfm_objects o JOIN files f ON f.id = o.file_id' + LF +
      '  JOIN dfm_properties p ON p.file_id = o.file_id AND p.object_ordinal = o.ordinal' + LF +
      ' WHERE o.file_id IN (' + FileList + ') AND p.name IN (' + Wanted + ') ORDER BY f.path, p.start_line');
    try
      for var Row: TIndexRow in Rows do
        for var I: Integer:= 0 to High(pObjects) do
        begin
          if (pObjects[I].Key <> Row.I('fid')) or (pObjects[I].Value <> Row.S('obj')) then Continue;
          var Place: TPreviewPlace:= FPlaces[I];
          if MatchText(Row.S('prop'), VALUE_EVENTS) then
          begin
            { a persistent field has its events from the journey }
            if Place.Role <> prFieldObject then
              AddPlace(pgEvent, if MatchText(LastName(Row.S('prop')), TEXT_EVENTS) then prTextEvent else prEvent, Place.Sure, Row.S('v'),
                Format('%s of %s', [Row.S('prop'), Row.S('shown')]), Row.S('path'), Row.I('line'));
            Continue;
          end;
          if not SameText(Row.S('prop'), if Place.Role = prFieldObject then FIELD_PROPS[FChange.Kind] else COLUMN_PROPS[FChange.Kind]) then Continue;
          if Place.Role = prControl then Continue; { the width and the caption of an edit are its own }
          Place.HasOwn:= True;
          Place.OwnValue:= Row.S('v');
          Place.Line:= Row.I('line');
          FPlaces[I]:= Place;
        end;
    finally
      Rows.Free;
    end;
  finally
    Files.Free;
  end;
end;

function TIndexPlaces.DatasetIs(const pName: string; const pList: TArray<string>): Boolean;
begin
  Result:= (pName <> '') and MatchText(LastName(pName), pList);
end;

{ Lookup fields, master-detail links and index names of the forms: lists of names, separated by a semicolon. }
procedure TIndexPlaces.AddLookups;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT o.name AS obj, o.parent_name AS up, o.class_name AS cls, p.name AS prop, p.value_text AS v, p.start_line AS line, f.path AS path,' + LF +
    '       COALESCE((SELECT d.value_text FROM dfm_properties d WHERE d.file_id = o.file_id AND d.object_ordinal = o.ordinal AND d.name = ''LookupDataSet''), '''') AS far' + LF +
    '  FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal JOIN files f ON f.id = p.file_id' + LF +
    ' WHERE p.name IN (' + InListSql(LOOKUP_PROPS) + ') AND p.value_text LIKE ''%' + TChartsIndex.SqlText(FChange.Field) + '%'' ORDER BY f.path, p.start_line');
  try
    for var Row: TIndexRow in Rows do
    begin
      var Named: Boolean:= False;
      for var Item: string in Row.S('v').Split([';', ',']) do
        Named:= Named or SameText(Item.Trim, FChange.Field);
      if not Named then Continue;
      var Dataset: string:= if MatchText(Row.S('prop'), FAR_PROPS) then Row.S('far')
        else if Row.S('cls').EndsWith('Field', True) then Row.S('up') else Row.S('obj');
      var Ours: Boolean:= DatasetIs(Dataset, FJourney.Datasets);
      var Others: Boolean:= DatasetIs(Dataset, FJourney.OtherDatasets);
      if Others and not Ours then Continue;
      AddPlace(pgLookup, prLookup, Ours and not Others, Row.S('obj'), Format('%s = %s', [Row.S('prop'), Row.S('v')]), Row.S('path'), Row.I('line'));
    end;
  finally
    Rows.Free;
  end;
end;

procedure TIndexPlaces.AddSqlText(const pSql, pName, pFile: string; pLine: Integer);
begin
  for var Hit: TSqlColumnHit in SqlColumnHits(pSql, FChange.Table, FChange.Field) do
    AddPlace(pgSql, if Hit.IsInsert then prSqlWrites else USE_ROLES[Hit.Use], Hit.Sure, pName,
      (if Hit.IsInsert then 'INSERT without a list of columns' else USE_TEXTS[Hit.Use]) + ': ' + Excerpt(pSql), pFile, pLine);
end;

{ The SQL of the datasets, update objects, commands: one DFM string per line. }
procedure TIndexPlaces.AddFormSql;
var
  Text: TStringBuilder;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT p.file_id AS fid, p.ordinal AS ord, o.name AS obj, p.name AS prop, c.value_text AS v, p.start_line AS line, f.path AS path' + LF +
    '  FROM dfm_properties p JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal JOIN files f ON f.id = p.file_id' + LF +
    '  JOIN dfm_properties c ON c.file_id = p.file_id AND (c.parent = p.ordinal OR (c.ordinal = p.ordinal AND p.value_kind = ''string''))' + LF +
    ' WHERE p.name LIKE ''%SQL%'' OR p.name LIKE ''%CommandText%'' ORDER BY p.file_id, p.ordinal, c.ordinal');
  Text:= TStringBuilder.Create;
  try
    var I: Integer:= 0;
    while I < Rows.Count do
    begin
      var First: TIndexRow:= Rows[I];
      Text.Clear;
      while (I < Rows.Count) and (Rows[I].S('fid') = First.S('fid')) and (Rows[I].S('ord') = First.S('ord')) do
      begin
        Text.Append(Rows[I].S('v')).Append(LF);
        Inc(I);
      end;
      var Sql: string:= Text.ToString;
      if FNames.IsMatch(Sql) and LooksLikeSql(Sql) then
        AddSqlText(Sql, First.S('obj') + '.' + First.S('prop').Split(['.'])[0], First.S('path'), First.I('line'));
    end;
  finally
    Text.Free;
    Rows.Free;
  end;
end;

{ The texts of the code that may name the table or the field; the full text index finds them, where the index has one. }
function TIndexPlaces.CodeTextsSql: string;
const
  KINDS = ' l.kind IN (''literal'', ''const'', ''format'', ''sql-joined'', ''resourcestring'')';
begin
  Result:= 'SELECT l.id AS id, l.file_id AS fid, l.kind AS kind, l.text AS text, l.start_line AS line, l.end_line AS last, f.path AS path,' + LF +
    '       COALESCE(s.qualified_name, '''') AS q' + LF + '  FROM string_literals l JOIN files f ON f.id = l.file_id LEFT JOIN symbols s ON s.id = l.symbol_id' + LF + ' WHERE';
  var Table: string:= TChartsIndex.SqlText(FChange.Table);
  var Field: string:= TChartsIndex.SqlText(FChange.Field);
  if Number('SELECT COUNT(*) AS n FROM sqlite_master WHERE name = ''string_fts''') > 0 then
    Result:= Result + Format(' l.id IN (SELECT rowid FROM string_fts WHERE string_fts MATCH ''"%s" OR "%s"'') AND', [Table, Field])
  else
    Result:= Result + Format(' (l.text LIKE ''%%%s%%'' OR l.text LIKE ''%%%s%%'') AND', [Table, Field]);
  Result:= Result + KINDS + ' ORDER BY l.file_id, CASE WHEN l.kind = ''' + JOINED + ''' THEN 0 ELSE 1 END, l.start_line';
end;

procedure TIndexPlaces.AddCodeSql;
var
  JoinedTexts: TList<TPair<Integer, Integer>>;
begin
  var Loose: Integer:= 0;
  var LastFile: Integer:= -1;
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT f.path AS path, a.line AS line FROM ds_field_accesses a JOIN files f ON f.id = a.file_id WHERE UPPER(a.field_name) = ''' +
    TChartsIndex.SqlText(FChange.Field) + '''');
  try
    for var Row: TIndexRow in Rows do FAccessLines.AddOrSetValue(Row.S('path') + ':' + Row.S('line'), True);
  finally
    Rows.Free;
  end;
  JoinedTexts:= TList<TPair<Integer, Integer>>.Create;
  try
    Rows:= FIndex.Query(CodeTextsSql);
    try
      for var Row: TIndexRow in Rows do
      begin
        if Row.I('fid') <> LastFile then JoinedTexts.Clear;
        LastFile:= Row.I('fid');
        if Row.S('kind') = JOINED then
          JoinedTexts.Add(TPair<Integer, Integer>.Create(Row.I('line'), Row.I('last')))
        else
        begin
          { a part of a text that was read as a whole }
          var IsPart: Boolean:= False;
          for var Range: TPair<Integer, Integer> in JoinedTexts do
            IsPart:= IsPart or ((Row.I('line') >= Range.Key) and (Row.I('last') <= Range.Value));
          if IsPart then Continue;
        end;
        if not FNames.IsMatch(Row.S('text')) then Continue;
        if LooksLikeSql(Row.S('text')) then
          AddSqlText(Row.S('text'), if Row.S('q') = '' then ExtractFileName(Row.S('path')) else Row.S('q'), Row.S('path'), Row.I('line'))
        else if not FAccessLines.ContainsKey(Row.S('path') + ':' + Row.S('line')) and
          TRegEx.IsMatch(Row.S('text'), '(?<![\w$])' + TRegEx.Escape(FChange.Field) + '(?![\w$])', [roIgnoreCase]) then
          Inc(Loose);
      end;
    finally
      Rows.Free;
    end;
  finally
    JoinedTexts.Free;
  end;
  if Loose > 0 then
    FLimits:= FLimits + [Format('%d more text(s) in the code hold the word %s and are no SQL and no known access (a Locate, an IndexFieldNames, a filter, a message): ' +
      'list them with query --text "%s" --source pas', [Loose, FChange.Field, FChange.Field])];
end;

{ The property of the generated class and of its interface, and what uses them. }
procedure TIndexPlaces.AddOrm;
var
  Units: TDictionary<Integer, Boolean>;
begin
  var Table: string:= TChartsIndex.SqlText(OrmIdentifier(FChange.Table));
  var Field: string:= TChartsIndex.SqlText(OrmIdentifier(FChange.Field));
  var Ids: string:= '';
  Units:= TDictionary<Integer, Boolean>.Create;
  try
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT s.id AS id, s.qualified_name AS q, s.file_id AS fid, s.start_line AS line, f.path AS path' + LF +
      '  FROM symbols s JOIN files f ON f.id = s.file_id WHERE s.name = ''' + Field + ''' COLLATE NOCASE AND s.kind = ''property''' + LF +
      '   AND (UPPER(s.qualified_name) LIKE UPPER(''%.' + ORM_CLASSES[0] + Table + '.' + Field + ''') OR UPPER(s.qualified_name) LIKE UPPER(''%.' + ORM_CLASSES[1] + Table + '.' + Field + '''))' + LF +
      ' ORDER BY f.path, s.start_line');
    try
      for var Row: TIndexRow in Rows do
      begin
        Ids:= Ids + (if Ids = '' then '' else ',') + Row.S('id');  // dl:ok concat-in-loop@0000 -- REVIEWED 2026-12-30 PREVIEW315: a class and its interface
        Units.AddOrSetValue(Row.I('fid'), True);
        AddPlace(pgOrm, prOrmProperty, True, Row.S('q'), 'property of the generated class', Row.S('path'), Row.I('line'));
      end;
    finally
      Rows.Free;
    end;
    if Ids = '' then Exit;
    Rows:= FIndex.Query('SELECT r.file_id AS fid, f.path AS path, COALESCE(s.qualified_name, '''') AS q, MIN(r.start_line) AS line, COUNT(*) AS n' + LF +
      '  FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id' + LF +
      ' WHERE r.symbol_id IN (' + Ids + ') GROUP BY r.file_id, r.enclosing_symbol_id ORDER BY f.path, line');
    try
      for var Row: TIndexRow in Rows do
      begin
        if Units.ContainsKey(Row.I('fid')) or EndsText(SERVICE_UNITS[0], Row.S('path')) or EndsText(SERVICE_UNITS[1], Row.S('path')) then Continue;
        AddPlace(pgCode, prOrmUse, True, if Row.S('q') = '' then ExtractFileName(Row.S('path')) else Row.S('q'),
          Format('uses the ORM property (%d time(s))', [Row.I('n')]), Row.S('path'), Row.I('line'));
      end;
    finally
      Rows.Free;
    end;
  finally
    Units.Free;
  end;
end;

procedure TIndexPlaces.AddServices;
begin
  for var Tail: string in SERVICE_UNITS do
  begin
    var UnitName: string:= 'u' + OrmIdentifier(FChange.Table) + Tail;
    var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT path FROM files WHERE path LIKE ''%' + TChartsIndex.SqlText(UnitName) + ''' ORDER BY path');
    try
      for var Row: TIndexRow in Rows do
        if SameText(ExtractFileName(Row.S('path')), UnitName) then
          AddPlace(pgService, prService, True, ChangeFileExt(UnitName, ''), 'data service of the table', Row.S('path'), 1);
    finally
      Rows.Free;
    end;
  end;
end;

procedure TIndexPlaces.AddLimits;
begin
  if not FJourney.Applies then
    FLimits:= FLimits + ['The index holds no form and no access to a field of a dataset: nothing is said about forms.'];
  var Computed: Integer:= Number('SELECT COUNT(*) AS n FROM ds_field_accesses WHERE name_kind = ''expr''');
  if Computed > 0 then
    FLimits:= FLimits + [Format('%d access(es) of the project compute the name of the field at run time (FieldByName with a variable): any of them can mean this one.', [Computed])];
  var ByNumber: Integer:= Number('SELECT COUNT(*) AS n FROM ds_field_accesses WHERE name_kind = ''index''');
  if ByNumber > 0 then
    FLimits:= FLimits + [Format('%d access(es) of the project take a field by its number: they are not looked at.', [ByNumber])];
  FLimits:= FLimits + ['Fields, columns and SQL texts that the program puts together at run time are seen only as far as their text stands in the source.',
    'Other programs, reports and scripts that use the database are not in this index.'];
  if FJourney.OtherTables > 0 then
    FLimits:= FLimits + [Format('%d place(s) name a field %s of another table and are left out.', [FJourney.OtherTables, FChange.Field])];
  var Read: Integer:= Number('SELECT MAX(parsed_at) AS n FROM files');
  if Read > 0 then
    FLimits:= FLimits + ['The index was last brought up to date on ' + FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(Read, False)) + '; later changes of the source are not seen.'];
end;

function TIndexPlaces.Read(out pLimits: TArray<string>): TArray<TPreviewPlace>;
begin
  AddJourney;
  AddLookups;
  AddFormSql;
  AddCodeSql;
  AddOrm;
  AddServices;
  AddLimits;
  pLimits:= FLimits;
  Result:= FPlaces.ToArray;
end;

function ReadIndexPlaces(const pDbPath: string; const pChange: TFieldChange; out pLimits: TArray<string>): TArray<TPreviewPlace>;
begin
  var Reader: TIndexPlaces:= TIndexPlaces.Create(pDbPath, pChange);
  try
    Result:= Reader.Read(pLimits);
  finally
    Reader.Free;
  end;
end;

end.
