unit DRagLint.Charts.Q.TableRelations;

{ drag-lint 1.66 -- lane CH2a: the chart question `table-relations` (`ask table-relations --target <x>`).
  An entity-relation page of the project's field repository: tables as nodes, the N:1 relations of the
  cross-table design as edges (FK constraints, and stored FORM / HAND relations) and the lookup fields
  (DL_FIELDS_INFO.DESTTABLE) as dotted edges; a lookup on a cache (1.71: DESTTABLE is a dataset home) goes to the tables the cache
  is filled from, or to the cache itself when they are not known.

  No second relation reader: the edges are exactly DRagLint.FieldRepo.RelationRepo.LoadRelationGraph's (the
  graph `repo paths` walks), read-only; the lookups are one SELECT on DL_FIELDS_INFO. The repository is the one
  the project names (DRagLint.FieldRepo.Locate.LocateFieldRepository): the project is --project of the ask
  command line, else <dir>\<base>.dproj for an index at <dir>\_D-RAG\<base>.sqlite.

  Target:
    project (or empty, *, or the index's own base name, as the IDE passes it)
                              every table with at least one relation or lookup
    TABLE                     that table and its neighbours within --depth steps (default 1), either direction
    a form or data module     (root object name, form class or .dfm base name, DRagLint.Charts.FormData) the
                              tables its datasets read are the seeds; its datasets are drawn as clickable rows,
                              each linked to its table
  A target that is both a related table and a form is read as the table.

  Output: the chart files and table_relations.csv (row,kind,name,target,detail): one row per selected table
  (kind table / seed / neighbour) and one per edge between selected tables (kind fk / form / hand / lookup,
  name = child table, target = parent table), capped or not. The id, its menu caption and its two count
  labels are a row of V156_QUESTIONS in DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  TABLE_RELATIONS_ID = 'table-relations';

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, System.Generics.Collections, System.Generics.Defaults,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  DRagLint.Charts.Question, DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot,
  DRagLint.Charts.FormData,
  DRagLint.FieldRepo.Schema, DRagLint.FieldRepo.Locate, DRagLint.FieldRepo.RelationGraph,
  DRagLint.FieldRepo.RelationRepo, DRagLint.FieldRepo.Kinds, DRagLint.FieldRepo.CacheOrigin;

const
  DEFAULT_CAP = 40;
  DEFAULT_DEPTH = 1;
  BASE_NAME = 'table_relations';
  CSV_NAME = 'table_relations.csv';
  CSV_HEADER = 'row,kind,name,target,detail';
  ROW_TABLE = 'table';
  ROW_EDGE = 'edge';
  KIND_SEED = 'seed';
  KIND_NEIGHBOUR = 'neighbour';
  KIND_LOOKUP = 'lookup';
  SOURCE_FK = 'FK';
  ALL_TARGETS: array[0..2] of string = ('', 'project', '*');
  DRAG_DIR = '_D-RAG';
  DPROJ_EXT = '.dproj';
  ARG_PROJECT = 'project';
  ARG_DEPTH = 'depth';
  SQL_LOOKUPS = 'SELECT * FROM "DL_FIELDS_INFO" WHERE "DESTTABLE" IS NOT NULL AND TRIM("DESTTABLE") <> ''''';
  SQL_TABLE = 'SELECT COUNT(*) AS N FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = :T';

  SEED_BORDER = '#0F766E';
  SEED_FILL = '#E2F1EF';
  TABLE_BORDER = '#475467';
  TABLE_FILL = '#FFFFFF';
  FORM_BORDER = '#2563EB';
  FORM_FILL = '#EAF1FE';
  NOTE_BORDER = '#8A94A6';
  NOTE_FILL = '#EEF0F3';
  FK_INK = '#475467';
  REL_INK = '#7C3AED';
  LOOKUP_INK = '#2563EB';
  ROW_INK = '#1F2933';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>One edge of the page: a relation (child -> parent) or a lookup (table -> DESTTABLE).</summary>
  TTrEdge = record
    Kind, Child, Parent, Name, Detail: string;
  end;

  /// <summary>One dataset of the target form and the tables it reads.</summary>
  TTrDataset = record
    Name, Cls: string;
    Line: Integer;
    Tables: TArray<string>;
    Port: string;
  end;

function CsvField(const pText: string): string;
begin
  Result:= if pText.IndexOfAny([',', '"']) >= 0 then '"' + pText.Replace('"', '""') + '"' else pText;
end;

function MakeStyle(const pBorder, pFill: string): TClusterStyle;
begin
  Result:= TClusterStyle.Make(pBorder, pFill, pBorder);
  Result.RowInk:= ROW_INK;
  Result.LineInk:= LINE_INK;
  Result.FontSans:= FONT_SANS;
end;

function ColumnsText(const pChild, pParent: TArray<string>): string;
begin
  Result:= Format('(%s) -> (%s)', [string.Join(', ', pChild), string.Join(', ', pParent)]);
end;

type
  /// <summary>One run of the question.</summary>
  /// <remarks>Owns the index handle and the table sets; the repository is opened and closed in LoadRepository.</remarks>
  TTableRelations = class  // dl:ok high-response@e70d -- REVIEWED 2026-12-03 CH2a: one chart question end to end (repository read, selection, csv, dot); splitting it would only pass the edge list around
  strict private
    FArgs: TQuestionArgs;
    FOutDir, FTarget, FRepoFile, FFormPath: string;
    FIndex: TChartsIndex;
    FEdges: TList<TTrEdge>;
    FSelected, FSeeds: TStringList;
    FDatasets: TList<TTrDataset>;
    FCap, FDepth, FHidden, FExpected, FNotEdges, FNoTable: Integer;
    FKnownTable, FAll: Boolean;
    procedure LocateRepository;
    procedure LoadRepository;
    function IsRelated(const pTable: string): Boolean;
    procedure LoadForm(pFileId: Integer);
    procedure Expand;
    function Selected(const pEdge: TTrEdge): Boolean;
    function Degree(const pTable: string): Integer;
    function DrawnTables: TArray<string>;
    function EdgeCount(const pKind: string): Integer;
    procedure WriteCsv;
    function BuildDot: string;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

constructor TTableRelations.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FTarget:= pArgs.Target.Trim;
  FIndex:= TChartsIndex.Create(pArgs.GuardedDb);
  FEdges:= TList<TTrEdge>.Create;
  FSelected:= TStringList.Create(dupIgnore, True, False);
  FSeeds:= TStringList.Create(dupIgnore, True, False);
  FDatasets:= TList<TTrDataset>.Create;
end;

destructor TTableRelations.Destroy;
begin
  FDatasets.Free;
  FSeeds.Free;
  FSelected.Free;
  FEdges.Free;
  FIndex.Free;
  inherited;
end;

// --project of the ask command line, else the _D-RAG convention of the index path
procedure TTableRelations.LocateRepository;
begin
  var Project:= FArgs.Command.Get(ARG_PROJECT);
  if Project = '' then
  begin
    var Dir:= ExtractFileDir(ExpandFileName(FArgs.DbPath));
    if SameText(ExtractFileName(Dir), DRAG_DIR) then
      Project:= TPath.Combine(ExtractFileDir(Dir), ChangeFileExt(ExtractFileName(FArgs.DbPath), DPROJ_EXT));
  end;
  if Project <> '' then
    FRepoFile:= LocateFieldRepository(ExpandFileName(Project), '');
  if FRepoFile = '' then
    raise EChartsQuestion.CreateFmt('table-relations: this index names no field repository (the project''s ' +
      '_D-RAG\drag-lint-project.json "fieldRepository", or its manifest section; project looked at: ''%s''). ' +
      'Give --project <x.dproj> of a project that has one.', [Project]);
  if not TFile.Exists(FRepoFile) then
    raise EChartsQuestion.CreateFmt('table-relations: the field repository %s does not exist.', [FRepoFile]);
end;

procedure TTableRelations.LoadRepository;
begin
  var Conn:= OpenRepository(FRepoFile, True);
  try
    var Skipped: TArray<string>;
    var Graph: TFrRelationGraph:= LoadRelationGraph(Conn, Skipped);
    try
      FNotEdges:= Length(Skipped);
      for var R in Graph.Relations do
      begin
        var E: TTrEdge;
        E.Kind:= LowerCase(R.Source);
        E.Child:= UpperCase(R.ChildTable);
        E.Parent:= UpperCase(R.ParentTable);
        E.Name:= if R.ConstraintName <> '' then R.ConstraintName else R.Name;
        E.Detail:= ColumnsText(R.ChildColumns, R.ParentColumns) + (if R.IsDefault then ' default' else '');
        FEdges.Add(E);
      end;
    finally
      Graph.Free;
    end;
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= Conn;
      Q.SQL.Text:= SQL_LOOKUPS;
      Q.Open;
      var TableFld:= Q.FieldByName('TABLE_NAME');
      var DestFld:= Q.FieldByName('DESTTABLE');
      var NameFld:= Q.FieldByName('FIELD_NAME');
      var Src:= Q.FindField('SOURCEKEY');
      var Dst:= Q.FindField('DESTKEY');
      while not Q.Eof do
      begin
        var E: TTrEdge;
        E.Kind:= KIND_LOOKUP;
        E.Child:= UpperCase(TableFld.AsString.Trim);
        E.Name:= NameFld.AsString.Trim;
        var Dest:= DestFld.AsString.Trim;
        E.Detail:= '';
        if (Src <> nil) and (Dst <> nil) then
          E.Detail:= Format('(%s) -> (%s)', [Src.AsString.Trim, Dst.AsString.Trim]);
        var Tables: TArray<string>:= [UpperCase(Dest)];
        if IsDatasetHome(Dest) then
        begin
          var Filled:= CacheSourceTables(LoadCacheOrigins(Conn, Dest));
          if Filled <> nil then
          begin
            Tables:= Filled;
            E.Detail:= Trim(E.Detail + ' through ' + Dest);
          end;
        end;
        for var T in Tables do
        begin
          E.Parent:= T;
          FEdges.Add(E);
        end;
        Q.Next;
      end;
      Q.Close;
      if (not FAll) and (FTarget <> '') then
      begin
        Q.SQL.Text:= SQL_TABLE;
        Q.ParamByName('T').AsString:= UpperCase(FTarget);
        Q.Open;
        FKnownTable:= Q.FieldByName('N').AsInteger > 0;
      end;
    finally
      Q.Free;
    end;
  finally
    Conn.Free;
  end;
end;

function TTableRelations.IsRelated(const pTable: string): Boolean;
begin
  Result:= False;
  for var E in FEdges do
    if SameText(E.Child, pTable) or SameText(E.Parent, pTable) then
      Exit(True);
end;

procedure TTableRelations.LoadForm(pFileId: Integer);
begin
  var Form:= LoadFormDfm(FIndex, pFileId);
  try
    if Form = nil then
      Exit;
    FTarget:= Form.RootName;
    FFormPath:= Form.Path;
    for var O in Form.Objects do
      if Form.IsDataset(O) then
      begin
        var D: TTrDataset;
        D.Name:= O.Name;
        D.Cls:= O.ClsName;
        D.Line:= O.Line;
        D.Tables:= Form.TablesOf(O);
        D.Port:= '';
        if D.Tables = nil then
        begin
          Inc(FNoTable);
          Continue;
        end;
        FDatasets.Add(D);
        for var T in D.Tables do
          FSeeds.Add(T);
      end;
  finally
    Form.Free;
  end;
end;

// the seeds and every table within FDepth undirected steps of them
procedure TTableRelations.Expand;
begin
  FSelected.AddStrings(FSeeds);
  var Frontier:= TStringList.Create(dupIgnore, True, False);
  var Next:= TStringList.Create(dupIgnore, True, False);
  try
    Frontier.AddStrings(FSeeds);
    for var Step:= 1 to FDepth do
    begin
      Next.Clear;
      for var E in FEdges do
        if (Frontier.IndexOf(E.Child) >= 0) and (FSelected.IndexOf(E.Parent) < 0) then
          Next.Add(E.Parent)
        else if (Frontier.IndexOf(E.Parent) >= 0) and (FSelected.IndexOf(E.Child) < 0) then
          Next.Add(E.Child);
      if Next.Count = 0 then
        Break;
      FSelected.AddStrings(Next);
      Frontier.Assign(Next);
    end;
  finally
    Next.Free;
    Frontier.Free;
  end;
end;

function TTableRelations.Selected(const pEdge: TTrEdge): Boolean;
begin
  Result:= (FSelected.IndexOf(pEdge.Child) >= 0) and (FSelected.IndexOf(pEdge.Parent) >= 0);
end;

function TTableRelations.Degree(const pTable: string): Integer;
begin
  Result:= 0;
  for var E in FEdges do
    if Selected(E) and (SameText(E.Child, pTable) or SameText(E.Parent, pTable)) then
      Inc(Result);
end;

// seeds first by name, then by degree (most related first) and name; at most FCap
function TTableRelations.DrawnTables: TArray<string>;
begin
  var Rest:= TList<string>.Create;
  try
    for var T in FSelected do
      if FSeeds.IndexOf(T) < 0 then
        Rest.Add(T);
    Rest.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= Degree(pB) - Degree(pA);
        if Result = 0 then
          Result:= CompareText(pA, pB);
      end));
    Result:= FSeeds.ToStringArray + Rest.ToArray;
  finally
    Rest.Free;
  end;
  if Length(Result) > FCap then
  begin
    FHidden:= Length(Result) - FCap;
    SetLength(Result, FCap);
  end;
end;

function TTableRelations.EdgeCount(const pKind: string): Integer;
begin
  Result:= 0;
  for var E in FEdges do
    if Selected(E) and (E.Kind = pKind) then
      Inc(Result);
end;

procedure TTableRelations.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    for var T in FSelected do
    begin
      var Kind:= if FAll then ROW_TABLE else if FSeeds.IndexOf(T) >= 0 then KIND_SEED else KIND_NEIGHBOUR;
      Csv.Add(string.Join(',', [ROW_TABLE, Kind, CsvField(T), '', '']));
    end;
    for var E in FEdges do
      if Selected(E) then
        Csv.Add(string.Join(',', [ROW_EDGE, E.Kind, CsvField(E.Child), CsvField(E.Parent),
          CsvField(Trim(E.Name + ' ' + E.Detail))]));
    CreateFolderIfMissing(FOutDir);
    Csv.WriteBOM:= False;
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

function TTableRelations.BuildDot: string;
begin
  var Drawn:= TStringList.Create(dupIgnore, True, False);
  var Sb:= TStringBuilder.Create;
  try
    Drawn.AddStrings(DrawnTables);
    Sb.AppendLine('digraph table_relations {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.35; ranksep=1.1; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s"];', [FONT_SANS]));
    Sb.AppendLine(Format('  node  [shape=box, style="rounded,filled", fontname="%s", fontsize=14, penwidth=1.6];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=11, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, FK_INK]));
    for var T in Drawn do
    begin
      var Seed:= (not FAll) and (FSeeds.IndexOf(T) >= 0);
      Sb.AppendLine(Format('  "%s" [fillcolor="%s", color="%s", tooltip="%s: %d relation(s) on this page"];',
        [DotEscape(T), if Seed then SEED_FILL else TABLE_FILL, if Seed then SEED_BORDER else TABLE_BORDER,
         DotEscape(T), Degree(T)]));
    end;
    if FDatasets.Count > 0 then
    begin
      var Rows: TArray<TDotRow>:= [];
      for var D in FDatasets do
      begin
        Rows:= Rows + [TDotRow.Anchored(D.Name, D.Line, RowHref(FFormPath, D.Line),
          Format('%s (%s) reads %s', [D.Name, D.Cls, string.Join(', ', D.Tables)]), D.Cls)];
        Inc(FExpected);
      end;
      var Ports:= AddRowCluster(Sb, 'cluster_form', 'form', FTarget, Format('%d dataset(s)', [FDatasets.Count]), Rows,
        MakeStyle(FORM_BORDER, FORM_FILL));
      for var K:= 0 to FDatasets.Count - 1 do
        for var T in FDatasets[K].Tables do
          if Drawn.IndexOf(T) >= 0 then
            Sb.AppendLine(Format('  %s -> "%s" [style=dashed, color="%s", arrowhead=none];', [Ports[K], DotEscape(T), FORM_BORDER]));
    end;
    if FHidden > 0 then
      AddRowCluster(Sb, 'cluster_notes', 'notes', 'not drawn', '',
        [NoteRow(Format('%d more table(s) not drawn (--cap %d); all are in %s', [FHidden, FCap, CSV_NAME]))],
        MakeStyle(NOTE_BORDER, NOTE_FILL));
    for var E in FEdges do
    begin
      if (Drawn.IndexOf(E.Child) < 0) or (Drawn.IndexOf(E.Parent) < 0) then
        Continue;
      var Attr: string;
      if E.Kind = KIND_LOOKUP then
        Attr:= Format('color="%s", fontcolor="%s", style=dotted, label="lookup %s"', [LOOKUP_INK, LOOKUP_INK, DotEscape(E.Name)])
      else if SameText(E.Kind, SOURCE_FK) then
        Attr:= Format('label="%s"', [DotEscape(E.Name)])
      else
        Attr:= Format('color="%s", fontcolor="%s", style=dashed, label="%s %s"', [REL_INK, REL_INK, E.Kind, DotEscape(E.Name)]);
      Sb.AppendLine(Format('  "%s" -> "%s" [%s, tooltip="%s %s"];', [DotEscape(E.Child), DotEscape(E.Parent), Attr,
        DotEscape(E.Name), DotEscape(E.Detail)]));
    end;
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
    Drawn.Free;
  end;
end;

function TTableRelations.Run: TChartResult;
begin
  LocateRepository;
  for var A in ALL_TARGETS do
    if SameText(FTarget, A) then
      FAll:= True;
  { the IDE's project-wide questions pass the project name }
  if SameText(FTarget, ChangeFileExt(ExtractFileName(FArgs.DbPath), '')) then
    FAll:= True;
  LoadRepository;
  if FEdges.Count = 0 then
    raise EChartsQuestion.CreateFmt('table-relations: the field repository %s holds no relation and no lookup ' +
      '(seed its schema facts with repo seed-fb or refresh-schema).', [FRepoFile]);
  FCap:= if FArgs.Cap > 0 then FArgs.Cap else DEFAULT_CAP;
  FDepth:= if FArgs.Command.Has(ARG_DEPTH) and (FArgs.Depth > 0) then FArgs.Depth else DEFAULT_DEPTH;
  if FAll then
  begin
    for var E in FEdges do
    begin
      FSelected.Add(E.Child);
      FSelected.Add(E.Parent);
    end;
  end
  else if IsRelated(TableKeyOf(FTarget)) then
  begin
    FSeeds.Add(TableKeyOf(FTarget));
    Expand;
  end
  else
  begin
    var Fid:= FindFormFile(FIndex, FTarget);
    if Fid < 0 then
    begin
      if FKnownTable then
        raise EChartsQuestion.CreateFmt('table-relations: table %s has no foreign key, stored relation or lookup in ' +
          'the field repository %s.', [UpperCase(FTarget), FRepoFile]);
      raise EChartsQuestion.CreateFmt('table-relations: ''%s'' is neither a related table of the field repository ' +
        '%s nor a form or data module of this index (give project, a TABLE, or a form name / class / .dfm base name).',
        [FTarget, FRepoFile]);
    end;
    LoadForm(Fid);
    if FSeeds.Count = 0 then
      raise EChartsQuestion.CreateFmt('table-relations: no dataset of %s names a table (TableName, UpdateTableName ' +
        'or FROM / JOIN in its SQL).', [FTarget]);
    Expand;
  end;
  WriteCsv;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  var Relations:= 0;
  for var E in FEdges do
    if Selected(E) then
      Inc(Relations);
  Result.LeftCount:= FSelected.Count;
  Result.RightCount:= Relations;
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Str('Repository', FRepoFile), TMetaField.Int('Tables', FSelected.Count),
    TMetaField.Int('Seeds', FSeeds.Count), TMetaField.Int('Depth', if FAll then 0 else FDepth),
    TMetaField.Int('ForeignKeys', EdgeCount('fk')), TMetaField.Int('FormRelations', EdgeCount('form') + EdgeCount('hand')),
    TMetaField.Int('Lookups', EdgeCount(KIND_LOOKUP)), TMetaField.Int('NotEdges', FNotEdges),
    TMetaField.Int('FormDatasets', FDatasets.Count), TMetaField.Int('DatasetsWithoutTable', FNoTable),
    TMetaField.Int('Hidden', FHidden), TMetaField.Int('ClickTargets', Result.Layout.Anchors),
    TMetaField.Int('Expected', FExpected), TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

/// <summary>Answers `table-relations`: the tables of the project's field repository with their foreign keys,
/// stored form / hand relations and lookup fields, for the whole project, one table's neighbourhood or the tables
/// of one form.</summary>
/// <param name="pArgs">The question arguments; Target is project (or empty, *, or the index's base name), a TABLE, or a form (root object
/// name, class or .dfm base name); Depth (only when given) is the neighbourhood radius, default 1; Cap (the ask --cap)
/// bounds the tables drawn: seeds first, then the most related.</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and table_relations.csv are written.</param>
/// <returns>The chart result; LeftCount = tables selected, RightCount = relations and lookups between them.</returns>
/// <exception cref="EChartsQuestion">No field repository is configured or it is missing; it holds no relation or
/// lookup; the target is neither a related table nor a form of the index; or no dataset of the form names a
/// table.</exception>
/// <remarks>Read-only: the repository is opened read-only and closed before the layout. Meta fields: Repository,
/// Tables, Seeds, Depth, ForeignKeys, FormRelations, Lookups, NotEdges, FormDatasets, DatasetsWithoutTable, Hidden,
/// ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Chart:= TTableRelations.Create(pArgs, pOutDir);
  try
    Result:= Chart.Run;
  finally
    Chart.Free;
  end;
end;

initialization
  RegisterChartQuestion(TABLE_RELATIONS_ID, Emit);

end.