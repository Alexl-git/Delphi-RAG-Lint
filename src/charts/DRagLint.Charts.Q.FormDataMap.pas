unit DRagLint.Charts.Q.FormDataMap;

{ drag-lint 1.66 -- lane CH2a: the chart question `form-data-map` (`ask form-data-map --target <Form>`).
  One page for ONE form or data module: its datasets, data sources, the master-detail links between them,
  the data-bound controls and grid views, the lookup datasets and list sources, and the components of other
  modules it binds to. A loop of DataSet / MasterSource / DataSource / DataSetField links (the shape of the
  lint rule dfm-circular-datasource) is drawn red.

  Facts: dfm_objects / dfm_properties of the .dfm (read through DRagLint.Charts.FormData); a link to another
  module (`DM.dsOrders`) is followed into that module's .dfm when the index holds it, to name its dataset.
  Nothing new is extracted.

  Edges (from -> to):
    dataset  data source -> its DataSet
    master   dataset -> its MasterSource            params  dataset -> its DataSource (parameters of a detail query)
    nested   dataset -> the dataset of its DataSetField
    lookup   dataset -> the LookupDataSet of one of its persistent fields (the field names on the edge)
    bind     control or grid view -> its DataSource / DataController.DataSource / DataBinding.DataSource
    list     control -> its ListSource / Properties.ListSource / LookupSource
  A control is any other object that names a data or list source and is not a persistent field; a grid
  column is counted on its view, not drawn.

  Output: the chart files and form_data_map.csv (row,kind,name,target,class,detail,path,line): one node row
  per dataset / datasource / control / external, one edge row per link, capped or not. The id, its menu
  caption and its two count labels are a row of V156_QUESTIONS in DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  FORM_DATA_MAP_ID = 'form-data-map';

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, System.Generics.Collections,
  DRagLint.Charts.Question, DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot,
  DRagLint.Charts.FormData;

const
  DEFAULT_CAP = 40;
  BASE_NAME = 'form_data_map';
  CSV_NAME = 'form_data_map.csv';
  CSV_HEADER = 'row,kind,name,target,class,detail,path,line';
  ROW_NODE = 'node';
  ROW_EDGE = 'edge';
  NO_LINE = 0;

  KIND_DATASET = 'dataset';
  KIND_SOURCE = 'datasource';
  KIND_CONTROL = 'control';
  KIND_EXTERNAL = 'external';
  EDGE_DATASET = 'dataset';
  EDGE_MASTER = 'master';
  EDGE_PARAMS = 'params';
  EDGE_NESTED = 'nested';
  EDGE_LOOKUP = 'lookup';
  EDGE_BIND = 'bind';
  EDGE_LIST = 'list';

  PROP_DATASET = 'DataSet';
  PROP_MASTER = 'MasterSource';
  PROP_SOURCE = 'DataSource';
  PROP_NESTED = 'DataSetField';
  PROP_LOOKUP = 'LookupDataSet';
  PROP_FIELD_NAME = 'FieldName';
  BIND_PROPS: array[0..2] of string = ('DataSource', 'DataController.DataSource', 'DataBinding.DataSource');
  LIST_PROPS: array[0..2] of string = ('ListSource', 'Properties.ListSource', 'LookupSource');
  COLUMN_PROPS: array[0..1] of string = ('DataBinding.FieldName', 'FieldName');
  FIELD_PROPS: array[0..1] of string = ('DataField', 'DataBinding.FieldName');

  DATA_BORDER = '#7C3AED';
  DATA_FILL = '#F3EEFF';
  SOURCE_BORDER = '#0F766E';
  SOURCE_FILL = '#E2F1EF';
  FORM_BORDER = '#2563EB';
  FORM_FILL = '#EAF1FE';
  EXT_BORDER = '#8A94A6';
  EXT_FILL = '#F4F5F7';
  NOTE_BORDER = '#8A94A6';
  NOTE_FILL = '#EEF0F3';
  CYCLE_INK = '#B42318';
  MASTER_INK = '#7C3AED';
  LOOKUP_INK = '#2563EB';
  ROW_INK = '#1F2933';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>One drawn thing of the map: a dataset, data source, control or a component of another module.</summary>
  TFdmNode = class
    Kind, Name, Cls, Detail, Path, Port: string;
    Line: Integer;
    Anchored: Boolean;
  end;

  /// <summary>One link of the map.</summary>
  TFdmEdge = class
    Kind, FromName, ToName, Detail: string;
    Line: Integer;
    InCycle: Boolean;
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

function IsCycleKind(const pKind: string): Boolean;
begin
  Result:= (pKind = EDGE_DATASET) or (pKind = EDGE_MASTER) or (pKind = EDGE_PARAMS) or (pKind = EDGE_NESTED);
end;

type
  /// <summary>One run of the question.</summary>
  /// <remarks>Owns the index handle, the form and every node and edge; one instance per Emit call.</remarks>
  TFormDataMap = class  // dl:ok high-response@c142 -- REVIEWED 2026-12-03 CH2a: one chart question end to end (nodes, edges, loop test, csv, dot); splitting it would only pass the node and edge lists around
  strict private
    FArgs: TQuestionArgs;
    FOutDir: string;
    FIndex: TChartsIndex;
    FForm: TFormDfm;
    FNodes: TObjectList<TFdmNode>;
    FEdges: TObjectList<TFdmEdge>;
    FCap, FHidden, FExpected, FCycles: Integer;
    function NodeOf(const pName: string): TFdmNode;
    function NewNode(const pKind, pName, pCls, pDetail: string; pLine: Integer): TFdmNode;
    procedure NewEdge(const pKind, pFrom, pTo, pDetail: string; pLine: Integer);
    function Count(const pKind: string): Integer;
    function EdgeCount(const pKinds: array of string): Integer;
    function TargetNode(const pRef: string): string;
    function ExternalDetail(const pRef: string; out pPath: string; out pLine: Integer): string;
    procedure LoadNodes;
    procedure LoadEdges;
    procedure MarkCycles;
    procedure WriteCsv;
    procedure AddCluster(pSb: TStringBuilder; const pNodes: TArray<TFdmNode>; const pId, pTitle: string;
      const pStyle: TClusterStyle);
    function BuildDot: string;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

constructor TFormDataMap.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FIndex:= TChartsIndex.Create(pArgs.GuardedDb);
  FNodes:= TObjectList<TFdmNode>.Create(True);
  FEdges:= TObjectList<TFdmEdge>.Create(True);
end;

destructor TFormDataMap.Destroy;
begin
  FEdges.Free;
  FNodes.Free;
  FForm.Free;
  FIndex.Free;
  inherited;
end;

function TFormDataMap.NodeOf(const pName: string): TFdmNode;
begin
  Result:= nil;
  for var N in FNodes do
    if SameText(N.Name, pName) then
      Exit(N);
end;

function TFormDataMap.NewNode(const pKind, pName, pCls, pDetail: string; pLine: Integer): TFdmNode;
begin
  Result:= TFdmNode.Create;
  Result.Kind:= pKind;
  Result.Name:= pName;
  Result.Cls:= pCls;
  Result.Detail:= pDetail;
  Result.Path:= FForm.Path;
  Result.Line:= pLine;
  Result.Anchored:= True;
  FNodes.Add(Result);
end;

procedure TFormDataMap.NewEdge(const pKind, pFrom, pTo, pDetail: string; pLine: Integer);
begin
  var E:= TFdmEdge.Create;
  E.Kind:= pKind;
  E.FromName:= pFrom;
  E.ToName:= pTo;
  E.Detail:= pDetail;
  E.Line:= pLine;
  FEdges.Add(E);
end;

function TFormDataMap.Count(const pKind: string): Integer;
begin
  Result:= 0;
  for var N in FNodes do
    if N.Kind = pKind then
      Inc(Result);
end;

function TFormDataMap.EdgeCount(const pKinds: array of string): Integer;
begin
  Result:= 0;
  for var E in FEdges do
    for var K in pKinds do
      if E.Kind = K then
        Inc(Result);
end;

// what a module.component reference names in the other module's .dfm, when the index holds it
function TFormDataMap.ExternalDetail(const pRef: string; out pPath: string; out pLine: Integer): string;
begin
  Result:= 'not in this index';
  pPath:= '';
  pLine:= NO_LINE;
  var Dot:= pRef.LastIndexOf('.');
  if Dot <= 0 then
    Exit('not a component of this form');
  var Fid:= FindFormFile(FIndex, pRef.Substring(0, Dot));
  if Fid < 0 then
    Exit;
  var Other:= LoadFormDfm(FIndex, Fid);
  try
    var Obj:= if Other <> nil then Other.Find(pRef.Substring(Dot + 1)) else nil;
    if Obj = nil then
      Exit;
    pPath:= Other.Path;
    pLine:= Obj.Line;
    Result:= Obj.ClsName;
    var Ds:= Other.Find(Obj.Value(PROP_DATASET));
    if Other.IsDataSource(Obj) and (Ds <> nil) then
    begin
      Result:= Format('%s -> %s (%s)', [Obj.ClsName, Ds.Name, Ds.ClsName]);
      var Tables:= Other.TablesOf(Ds);
      if Tables <> nil then
        Result:= Result + ' ' + string.Join(', ', Tables);
    end;
  finally
    Other.Free;
  end;
end;

// the node a link value names: a component of this form, else an external node (created once)
function TFormDataMap.TargetNode(const pRef: string): string;
begin
  Result:= pRef.Trim;
  if Result = '' then
    Exit;
  var Local:= FForm.Find(Result);
  if Local <> nil then
    Exit(Local.Name);
  if NodeOf(Result) <> nil then
    Exit;
  var Path: string;
  var Line: Integer;
  var Detail:= ExternalDetail(Result, Path, Line);
  var N:= NewNode(KIND_EXTERNAL, Result, '', Detail, Line);
  N.Path:= Path;
  N.Anchored:= Path <> '';
end;

procedure TFormDataMap.LoadNodes;
begin
  for var O in FForm.Objects do
    if FForm.IsDataset(O) then
      NewNode(KIND_DATASET, O.Name, O.ClsName, string.Join(', ', FForm.TablesOf(O)), O.Line)
    else if FForm.IsDataSource(O) then
      NewNode(KIND_SOURCE, O.Name, O.ClsName, '', O.Line)
    else if (not FForm.IsField(O)) and ((O.FirstValue(BIND_PROPS) <> '') or (O.FirstValue(LIST_PROPS) <> '')) then
    begin
      var Columns:= 0;
      for var C in FForm.Objects do
        if SameText(C.ParentName, O.Name) and (C.FirstValue(COLUMN_PROPS) <> '') then
          Inc(Columns);
      var Detail:= if Columns > 0 then Format('%d column(s)', [Columns]) else O.FirstValue(FIELD_PROPS);
      NewNode(KIND_CONTROL, O.Name, O.ClsName, Detail, O.Line);
    end;
end;

procedure TFormDataMap.LoadEdges;
begin
  var Lookups:= TDictionary<string, string>.Create;
  try
    for var O in FForm.Objects do
    begin
      if FForm.IsDataSource(O) then
      begin
        var T:= TargetNode(O.Value(PROP_DATASET));
        if T <> '' then
          NewEdge(EDGE_DATASET, O.Name, T, '', O.Line);
      end
      else if FForm.IsDataset(O) then
      begin
        var T:= TargetNode(O.Value(PROP_MASTER));
        if T <> '' then
          NewEdge(EDGE_MASTER, O.Name, T, O.Value('MasterFields'), O.Line);
        T:= TargetNode(O.Value(PROP_SOURCE));
        if T <> '' then
          NewEdge(EDGE_PARAMS, O.Name, T, '', O.Line);
        var Nested:= FForm.Find(O.Value(PROP_NESTED));
        if (Nested <> nil) and (FForm.Find(Nested.ParentName) <> nil) then
          NewEdge(EDGE_NESTED, O.Name, Nested.ParentName, Nested.Name, O.Line);
      end
      else if FForm.IsField(O) then
      begin
        var Owner:= FForm.Find(O.ParentName);
        var T:= O.Value(PROP_LOOKUP).Trim;
        if (Owner <> nil) and (T <> '') then
        begin
          T:= TargetNode(T);
          var Key:= Owner.Name + '>' + T;
          var Fields: string;
          var Name:= O.Value(PROP_FIELD_NAME);
          if Name = '' then
            Name:= O.Name;
          if Lookups.TryGetValue(Key, Fields) then
            Lookups[Key]:= Fields + ', ' + Name
          else
            Lookups.Add(Key, Name);
        end;
      end
      else if NodeOf(O.Name) <> nil then
      begin
        var T:= TargetNode(O.FirstValue(BIND_PROPS));
        if T <> '' then
          NewEdge(EDGE_BIND, O.Name, T, O.FirstValue(FIELD_PROPS), O.Line);
        T:= TargetNode(O.FirstValue(LIST_PROPS));
        if T <> '' then
          NewEdge(EDGE_LIST, O.Name, T, O.Value('ListField'), O.Line);
      end;
    end;
    for var P in Lookups do
    begin
      var Parts:= P.Key.Split(['>']);
      var From:= FForm.Find(Parts[0]);
      NewEdge(EDGE_LOOKUP, Parts[0], Parts[1], P.Value, if From <> nil then From.Line else NO_LINE);
    end;
  finally
    Lookups.Free;
  end;
end;

{ An edge of the DataSet / MasterSource / DataSource / DataSetField kinds is in a cycle when its target reaches
  its source over those kinds; one cycle per strongly connected set of such nodes. }
procedure TFormDataMap.MarkCycles;

  function Reaches(const pFrom, pTo: string): Boolean;
  begin
    var Seen:= TStringList.Create(dupIgnore, True, False);
    var Todo:= TStringList.Create;
    try
      Todo.Add(pFrom);
      while Todo.Count > 0 do
      begin
        var Cur:= Todo[Todo.Count - 1];
        Todo.Delete(Todo.Count - 1);
        if SameText(Cur, pTo) then
          Exit(True);
        if Seen.IndexOf(Cur) >= 0 then
          Continue;
        Seen.Add(Cur);
        for var E in FEdges do
          if IsCycleKind(E.Kind) and SameText(E.FromName, Cur) then
            Todo.Add(E.ToName);
      end;
      Result:= False;
    finally
      Todo.Free;
      Seen.Free;
    end;
  end;

begin
  var Sets:= TStringList.Create(dupIgnore, True, False);
  try
    for var E in FEdges do
      if IsCycleKind(E.Kind) and Reaches(E.ToName, E.FromName) then
      begin
        E.InCycle:= True;
        var Members:= TStringList.Create(dupIgnore, True, False);
        try
          for var N in FNodes do
            if Reaches(N.Name, E.FromName) and Reaches(E.FromName, N.Name) then
              Members.Add(LowerCase(N.Name));
          Sets.Add(Members.CommaText);
        finally
          Members.Free;
        end;
      end;
    FCycles:= Sets.Count;
  finally
    Sets.Free;
  end;
end;

procedure TFormDataMap.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    for var N in FNodes do
      Csv.Add(string.Join(',', [ROW_NODE, N.Kind, CsvField(N.Name), '', CsvField(N.Cls), CsvField(N.Detail),
        CsvField(N.Path), IntToStr(N.Line)]));
    for var E in FEdges do
      Csv.Add(string.Join(',', [ROW_EDGE, E.Kind, CsvField(E.FromName), CsvField(E.ToName), '',
        CsvField(if E.InCycle then Trim(E.Detail + ' cycle') else E.Detail), CsvField(FForm.Path), IntToStr(E.Line)]));
    CreateFolderIfMissing(FOutDir);
    Csv.WriteBOM:= False;
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

procedure TFormDataMap.AddCluster(pSb: TStringBuilder; const pNodes: TArray<TFdmNode>; const pId, pTitle: string;
  const pStyle: TClusterStyle);
begin
  if pNodes = nil then
    Exit;
  var Rows: TArray<TDotRow>:= [];
  for var N in pNodes do
  begin
    var Note:= Trim(N.Cls + ' ' + N.Detail);
    if N.Anchored then
    begin
      Rows:= Rows + [TDotRow.Anchored(N.Name, N.Line, RowHref(N.Path, N.Line),
        Format('%s -- %s -- %s:%d', [N.Name, Note, ExtractFileName(N.Path), N.Line]), Note)];
      Inc(FExpected);
    end
    else
    begin
      var R:= NoteRow(N.Name);
      R.Note:= Note;
      Rows:= Rows + [R];
    end;
  end;
  var Ports:= AddRowCluster(pSb, 'cluster_' + pId, pId, pTitle, Format('%d', [Length(pNodes)]), Rows, pStyle);
  for var K:= 0 to High(pNodes) do
    pNodes[K].Port:= Ports[K];
end;

function TFormDataMap.BuildDot: string;

  function OfKind(const pKind: string): TArray<TFdmNode>;
  begin
    Result:= [];
    for var N in FNodes do
      if N.Kind = pKind then
        Result:= Result + [N];
  end;

begin
  var Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('digraph form_data_map {');
    Sb.AppendLine('  rankdir=RL; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.3; ranksep=1.2; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s", label="%s (%s)", labelloc=t];', [FONT_SANS, FForm.RootName, FForm.RootClass]));
    Sb.AppendLine(Format('  node  [shape=plaintext, fontname="%s", fontsize=14];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=11, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, LINE_INK]));
    var Controls:= OfKind(KIND_CONTROL);
    if Length(Controls) > FCap then
    begin
      FHidden:= Length(Controls) - FCap;
      SetLength(Controls, FCap);
    end;
    AddCluster(Sb, Controls, 'ctl', 'bound controls', MakeStyle(FORM_BORDER, FORM_FILL));
    AddCluster(Sb, OfKind(KIND_SOURCE), 'src', 'data sources', MakeStyle(SOURCE_BORDER, SOURCE_FILL));
    AddCluster(Sb, OfKind(KIND_DATASET), 'ds', 'datasets', MakeStyle(DATA_BORDER, DATA_FILL));
    AddCluster(Sb, OfKind(KIND_EXTERNAL), 'ext', 'other modules', MakeStyle(EXT_BORDER, EXT_FILL));
    if FHidden > 0 then
      AddRowCluster(Sb, 'cluster_notes', 'notes', 'not drawn', '',
        [NoteRow(Format('%d more control(s) not drawn (--cap %d); all are in %s', [FHidden, FCap, CSV_NAME]))],
        MakeStyle(NOTE_BORDER, NOTE_FILL));
    for var E in FEdges do
    begin
      var A:= NodeOf(E.FromName);
      var B:= NodeOf(E.ToName);
      if (A = nil) or (B = nil) or (A.Port = '') or (B.Port = '') then
        Continue;
      var Attr:= '';
      if E.Kind = EDGE_MASTER then
        Attr:= Format(', color="%s", label="master %s"', [MASTER_INK, DotEscape(E.Detail)])
      else if E.Kind = EDGE_PARAMS then
        Attr:= Format(', color="%s", style=dashed, label="params"', [MASTER_INK])
      else if E.Kind = EDGE_NESTED then
        Attr:= Format(', color="%s", label="nested"', [MASTER_INK])
      else if E.Kind = EDGE_LOOKUP then
        Attr:= Format(', color="%s", style=dotted, label="lookup %s"', [LOOKUP_INK, DotEscape(E.Detail)])
      else if E.Kind = EDGE_LIST then
        Attr:= Format(', color="%s", style=dashed, label="list"', [LOOKUP_INK]);
      var Cycle:= if E.InCycle then Format(', color="%s", penwidth=2.4, fontcolor="%s"', [CYCLE_INK, CYCLE_INK]) else '';
      Sb.AppendLine(Format('  %s -> %s [tooltip="%s %s -> %s"%s%s];', [A.Port, B.Port, E.Kind, DotEscape(E.FromName),
        DotEscape(E.ToName), Attr, Cycle]));
    end;
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TFormDataMap.Run: TChartResult;
begin
  var Target:= FArgs.Target.Trim;
  var Fid:= FindFormFile(FIndex, Target);
  if Fid >= 0 then
    FForm:= LoadFormDfm(FIndex, Fid);
  if FForm = nil then
    raise EChartsQuestion.CreateFmt('form-data-map: no form or data module named ''%s'' in this index (give the ' +
      'root object name, the form class or the .dfm base name).', [Target]);
  FCap:= if FArgs.Cap > 0 then FArgs.Cap else DEFAULT_CAP;
  LoadNodes;
  if FNodes.Count = 0 then
    raise EChartsQuestion.CreateFmt('form-data-map: %s (%s) holds no dataset, data source or data-bound control.',
      [FForm.RootName, FForm.Path]);
  LoadEdges;
  MarkCycles;
  WriteCsv;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  var CycleEdges:= 0;
  for var E in FEdges do
    if E.InCycle then
      Inc(CycleEdges);
  Result.LeftCount:= Count(KIND_DATASET);
  Result.RightCount:= Count(KIND_CONTROL);
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Str('Form', FForm.RootName), TMetaField.Int('Datasets', Count(KIND_DATASET)),
    TMetaField.Int('DataSources', Count(KIND_SOURCE)), TMetaField.Int('Controls', Count(KIND_CONTROL)),
    TMetaField.Int('External', Count(KIND_EXTERNAL)),
    TMetaField.Int('MasterDetail', EdgeCount([EDGE_MASTER, EDGE_PARAMS, EDGE_NESTED])),
    TMetaField.Int('Lookups', EdgeCount([EDGE_LOOKUP, EDGE_LIST])), TMetaField.Int('Cycles', FCycles),
    TMetaField.Int('CycleEdges', CycleEdges), TMetaField.Int('Hidden', FHidden),
    TMetaField.Int('ClickTargets', Result.Layout.Anchors), TMetaField.Int('Expected', FExpected),
    TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

/// <summary>Answers `form-data-map`: the datasets, data sources, master-detail links, bound controls and lookups
/// of one form or data module, with DataSet / MasterSource loops drawn red.</summary>
/// <param name="pArgs">The question arguments; Target is the form's root object name, its class or its .dfm base
/// name (case-insensitive); Cap (the ask --cap) bounds the control rows drawn, in DFM order.</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and form_data_map.csv are written.</param>
/// <returns>The chart result; LeftCount = datasets, RightCount = data-bound controls.</returns>
/// <exception cref="EChartsQuestion">No .dfm of the index matches the target, or it holds no dataset, data source
/// or data-bound control.</exception>
/// <remarks>Read-only. Meta fields: Form, Datasets, DataSources, Controls, External, MasterDetail, Lookups, Cycles,
/// CycleEdges, Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Map:= TFormDataMap.Create(pArgs, pOutDir);
  try
    Result:= Map.Run;
  finally
    Map.Free;
  end;
end;

initialization
  RegisterChartQuestion(FORM_DATA_MAP_ID, Emit);

end.