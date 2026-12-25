unit DRagLint.Charts.Q.DataModuleMap;

{ drag-lint 1.67 -- lane DATAMOD-2 (data-module tooling, D1 leftover): the chart question `datamodule-map`
  (`ask datamodule-map --target <module>`). One page for ONE data module (or form, or code-built holder): its
  components by role, which connection / transaction / update object / master each dataset uses, the components
  of other modules it links to, the units and .dfm files that use it -- and which component each of them uses --
  with the components nothing is seen to use marked UNUSED.

  Facts: the model of DRagLint.Charts.DataModule (the same reading as `datamodule report`); nothing new is
  extracted.

  Nodes: one per component that is not a persistent field (kind = its role: dataset, datasource, connection,
  transaction, update, other), one per consumer unit (consumer-code) and consumer .dfm (consumer-dfm), one per
  component of another module the module's .dfm names (external).
  Edges (from -> to):
    connection / transaction / update / master / dataset   a component -> the component of THIS module its
                    Connection / Transaction / UpdateObject / MasterSource / DataSet names
    link            a component -> the component of another module its .dfm names (Connection = frmMain.IBD)
    binds           a consumer .dfm -> the component it binds (DataSet = dmMain.qryCust; detail = the sites)
    calls           a consumer unit -> the component its code names through the module (dmMain.qryCust.Open)
  Output: the chart files and datamodule_map.csv (row,kind,name,target,class,detail,path,line): every node and every
  edge, capped or not. The id, its menu caption and its two count labels are a row of V156_QUESTIONS in
  DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  DATAMODULE_MAP_ID = 'datamodule-map';

implementation

uses
  DRagLint.Core.DirWalk,
  System.SysUtils, System.Classes, System.IOUtils, System.Generics.Collections,
  DRagLint.Charts.Question, DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot,
  DRagLint.Charts.FormData, DRagLint.Charts.DataModule;

const
  DEFAULT_CAP = 40;
  BASE_NAME = 'datamodule_map';
  CSV_NAME = 'datamodule_map.csv';
  CSV_HEADER = 'row,kind,name,target,class,detail,path,line';
  ROW_NODE = 'node';
  ROW_EDGE = 'edge';
  NO_LINE = 0;
  UNUSED_MARK = 'unused';

  KIND_CODE = 'consumer-code';
  KIND_DFM = 'consumer-dfm';
  KIND_EXTERNAL = 'external';
  EDGE_CONNECTION = 'connection';
  EDGE_TRANSACTION = 'transaction';
  EDGE_UPDATE = 'update';
  EDGE_MASTER = 'master';
  EDGE_DATASET = 'dataset';
  EDGE_LINK = 'link';
  EDGE_BINDS = 'binds';
  EDGE_CALLS = 'calls';

  DATA_BORDER = '#7C3AED';
  DATA_FILL = '#F3EEFF';
  SOURCE_BORDER = '#0F766E';
  SOURCE_FILL = '#E2F1EF';
  CONN_BORDER = '#B45309';
  CONN_FILL = '#FDF3E7';
  CODE_BORDER = '#2563EB';
  CODE_FILL = '#EAF1FE';
  EXT_BORDER = '#8A94A6';
  EXT_FILL = '#F4F5F7';
  NOTE_BORDER = '#8A94A6';
  NOTE_FILL = '#EEF0F3';
  UNUSED_INK = '#B42318';
  LINK_INK = '#2563EB';
  ROW_INK = '#1F2933';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>One drawn thing of the map.</summary>
  TDmmNode = class
    Kind, Name, Cls, Detail, Path, Port: string;
    Line: Integer;
    Anchored, Unused: Boolean;
  end;

  /// <summary>One link of the map.</summary>
  TDmmEdge = class
    Kind, FromName, ToName, Detail: string;
    Line: Integer;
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

type
  /// <summary>One run of the question.</summary>
  /// <remarks>Owns the index handle, the report and every node and edge; one instance per Emit call.</remarks>
  TDataModuleMap = class  // dl:ok high-response@8dd4 -- REVIEWED 2026-12-05 DATAMOD-2: one chart question end to end (nodes, edges, csv, dot), as TFormDataMap; splitting it would only pass the node and edge lists around
  strict private
    FArgs: TQuestionArgs;
    FOutDir: string;
    FIndex: TChartsIndex;
    FReport: TDataModuleReport;
    FNodes: TObjectList<TDmmNode>;
    FEdges: TObjectList<TDmmEdge>;
    FCap, FHidden, FExpected: Integer;
    function NodeOf(const pKind, pName: string): TDmmNode;
    function NewNode(const pKind, pName, pCls, pDetail, pPath: string; pLine: Integer): TDmmNode;
    procedure NewEdge(const pKind, pFrom, pTo, pDetail: string; pLine: Integer);
    function Count(const pKind: string): Integer;
    procedure LoadNodes;
    procedure LoadEdges;
    procedure WriteCsv;
    procedure AddCluster(pSb: TStringBuilder; const pNodes: TArray<TDmmNode>; const pId, pTitle: string;
      const pStyle: TClusterStyle);
    function BuildDot: string;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

constructor TDataModuleMap.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FIndex:= TChartsIndex.Create(pArgs.GuardedDb);
  FNodes:= TObjectList<TDmmNode>.Create(True);
  FEdges:= TObjectList<TDmmEdge>.Create(True);
end;

destructor TDataModuleMap.Destroy;
begin
  FEdges.Free;
  FNodes.Free;
  FReport.Free;
  FIndex.Free;
  inherited;
end;

function TDataModuleMap.NodeOf(const pKind, pName: string): TDmmNode;
begin
  Result:= nil;
  for var N in FNodes do
    if ((pKind = '') or (N.Kind = pKind)) and SameText(N.Name, pName) then
      Exit(N);
end;

function TDataModuleMap.NewNode(const pKind, pName, pCls, pDetail, pPath: string; pLine: Integer): TDmmNode;
begin
  Result:= TDmmNode.Create;
  Result.Kind:= pKind;
  Result.Name:= pName;
  Result.Cls:= pCls;
  Result.Detail:= pDetail;
  Result.Path:= pPath;
  Result.Line:= pLine;
  Result.Anchored:= pPath <> '';
  FNodes.Add(Result);
end;

procedure TDataModuleMap.NewEdge(const pKind, pFrom, pTo, pDetail: string; pLine: Integer);
begin
  var E:= TDmmEdge.Create;
  E.Kind:= pKind;
  E.FromName:= pFrom;
  E.ToName:= pTo;
  E.Detail:= pDetail;
  E.Line:= pLine;
  FEdges.Add(E);
end;

function TDataModuleMap.Count(const pKind: string): Integer;
begin
  Result:= 0;
  for var N in FNodes do
    if N.Kind = pKind then
      Inc(Result);
end;

procedure TDataModuleMap.LoadNodes;
begin
  for var C in FReport.Components do
  begin
    if C.Role = dmrField then
      Continue;
    var Detail:= string.Join(', ', C.Tables);
    if C.Unused then
      Detail:= Trim(UNUSED_MARK + ' ' + Detail);
    var N:= NewNode(DM_ROLE_NAMES[C.Role], C.Obj.Name, C.Obj.ClsName, Detail, FReport.Dfm.Path, C.Obj.Line);
    N.Unused:= C.Unused;
  end;
  for var C in FReport.CodeConsumers do
    NewNode(KIND_CODE, ExtractFileName(C.FilePath), '', Format('%d line(s)', [C.Sites]), C.FilePath, NO_LINE);
  for var C in FReport.DfmConsumers do
    NewNode(KIND_DFM, ExtractFileName(C.FilePath), '', Format('%d binding(s)', [C.Sites]), C.FilePath, NO_LINE);
  for var B in FReport.LinksOut do
    if NodeOf(KIND_EXTERNAL, B.ValueText) = nil then
      NewNode(KIND_EXTERNAL, B.ValueText, '', B.PropName, '', NO_LINE);
end;

procedure TDataModuleMap.LoadEdges;

  procedure Local(const pKind: string; const pFrom: TDmComponent; const pValue: string);
  begin
    if (pValue <> '') and (not pValue.Contains('.')) and (NodeOf('', pValue) <> nil) then
      NewEdge(pKind, pFrom.Obj.Name, pValue, '', pFrom.Obj.Line);
  end;

begin
  for var C in FReport.Components do
  begin
    if C.Role = dmrField then
      Continue;
    Local(EDGE_CONNECTION, C, C.Connection);
    Local(EDGE_TRANSACTION, C, C.Transaction);
    Local(EDGE_UPDATE, C, C.UpdateObject);
    Local(EDGE_MASTER, C, C.MasterSource);
    if C.Role = dmrDataSource then
      Local(EDGE_DATASET, C, C.Obj.Value('DataSet'));
    { binds: one edge per (consumer .dfm, component), the sites counted }
    var Seen:= TDictionary<string, Integer>.Create;
    try
      for var B in C.InboundBindings do
      begin
        var Leaf:= ExtractFileName(B.FilePath);
        var K: Integer;
        if Seen.TryGetValue(LowerCase(Leaf), K) then
          Seen[LowerCase(Leaf)]:= K + 1
        else
          Seen.Add(LowerCase(Leaf), 1);
      end;
      for var B in C.InboundBindings do
      begin
        var Leaf:= ExtractFileName(B.FilePath);
        var K: Integer;
        if Seen.TryGetValue(LowerCase(Leaf), K) and (K > 0) then
        begin
          NewEdge(EDGE_BINDS, Leaf, C.Obj.Name, Format('%s.%s (%d)', [B.ObjectName, B.PropName, K]), B.Line);
          Seen[LowerCase(Leaf)]:= 0;
        end;
      end;
    finally
      Seen.Free;
    end;
    { calls: the units whose code names the component through the module, with the ops they call }
    var Units:= TStringList.Create(dupIgnore, True, False);
    try
      for var P in C.CodeFiles do
        Units.Add(ExtractFileName(P));
      for var Op in C.CodeOps do
        if not SameText(TPath.ChangeExtension(Op.FilePath, ''), TPath.ChangeExtension(FReport.UnitPath, '')) then
          Units.Add(ExtractFileName(Op.FilePath));
      for var U in Units do
      begin
        var Ops:= TStringList.Create(dupIgnore, True, False);
        try
          for var Op in C.CodeOps do
            if SameText(ExtractFileName(Op.FilePath), U) then
              Ops.Add(Op.Op);
          NewEdge(EDGE_CALLS, U, C.Obj.Name, Ops.CommaText, NO_LINE);
        finally
          Ops.Free;
        end;
      end;
    finally
      Units.Free;
    end;
  end;
  for var B in FReport.LinksOut do
  begin
    var From:= if FReport.Dfm.Find(B.ObjectName) <> nil then B.ObjectName else FReport.Dfm.RootName;
    if NodeOf('', From) <> nil then
      NewEdge(EDGE_LINK, From, B.ValueText, B.PropName, B.Line);
  end;
end;

procedure TDataModuleMap.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    for var N in FNodes do
      Csv.Add(string.Join(',', [ROW_NODE, N.Kind, CsvField(N.Name), '', CsvField(N.Cls), CsvField(N.Detail),
        CsvField(N.Path), IntToStr(N.Line)]));
    for var E in FEdges do
      Csv.Add(string.Join(',', [ROW_EDGE, E.Kind, CsvField(E.FromName), CsvField(E.ToName), '', CsvField(E.Detail),
        CsvField(FReport.Dfm.Path), IntToStr(E.Line)]));
    CreateFolderIfMissing(FOutDir);
    Csv.WriteBOM:= False;
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

procedure TDataModuleMap.AddCluster(pSb: TStringBuilder; const pNodes: TArray<TDmmNode>; const pId, pTitle: string;
  const pStyle: TClusterStyle);
begin
  if pNodes = nil then
    Exit;
  var Rows: TArray<TDotRow>:= [];
  for var N in pNodes do
  begin
    var Note:= Trim(N.Cls + ' ' + N.Detail);
    if N.Unused then
      Note:= Trim('UNUSED ' + N.Cls);
    if N.Anchored then
    begin
      Rows:= Rows + [TDotRow.Anchored(N.Name, N.Line, RowHref(N.Path, if N.Line > 0 then N.Line else 1),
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

function TDataModuleMap.BuildDot: string;

  function OfKinds(const pKinds: array of string): TArray<TDmmNode>;
  begin
    Result:= [];
    for var N in FNodes do
      for var K in pKinds do
        if N.Kind = K then
          Result:= Result + [N];
  end;

  function Capped(const pNodes: TArray<TDmmNode>): TArray<TDmmNode>;
  begin
    Result:= pNodes;
    if Length(Result) > FCap then
    begin
      Inc(FHidden, Length(Result) - FCap);
      SetLength(Result, FCap);
    end;
  end;

begin
  var Sb:= TStringBuilder.Create;
  try
    Sb.AppendLine('digraph datamodule_map {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.3; ranksep=1.2; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s", label="%s (%s) -- %s", labelloc=t];', [FONT_SANS, FReport.Dfm.RootName,
      FReport.Dfm.RootClass, DM_KIND_NAMES[FReport.Kind]]));
    Sb.AppendLine(Format('  node  [shape=plaintext, fontname="%s", fontsize=14];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=11, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, LINE_INK]));
    AddCluster(Sb, Capped(OfKinds([KIND_CODE])), 'code', 'units using it', MakeStyle(CODE_BORDER, CODE_FILL));
    AddCluster(Sb, Capped(OfKinds([KIND_DFM])), 'dfm', '.dfm files binding it', MakeStyle(CODE_BORDER, CODE_FILL));
    AddCluster(Sb, OfKinds([DM_ROLE_NAMES[dmrDataSource]]), 'src', 'data sources', MakeStyle(SOURCE_BORDER, SOURCE_FILL));
    AddCluster(Sb, OfKinds([DM_ROLE_NAMES[dmrDataset], DM_ROLE_NAMES[dmrUpdate]]), 'ds', 'datasets and update objects',
      MakeStyle(DATA_BORDER, DATA_FILL));
    AddCluster(Sb, OfKinds([DM_ROLE_NAMES[dmrConnection], DM_ROLE_NAMES[dmrTransaction]]), 'conn',
      'connections and transactions', MakeStyle(CONN_BORDER, CONN_FILL));
    AddCluster(Sb, OfKinds([DM_ROLE_NAMES[dmrOther]]), 'other', 'other components', MakeStyle(EXT_BORDER, EXT_FILL));
    AddCluster(Sb, OfKinds([KIND_EXTERNAL]), 'ext', 'other modules', MakeStyle(EXT_BORDER, EXT_FILL));
    if FHidden > 0 then
      AddRowCluster(Sb, 'cluster_notes', 'notes', 'not drawn', '',
        [NoteRow(Format('%d more consumer(s) not drawn (--cap %d); all are in %s', [FHidden, FCap, CSV_NAME]))],
        MakeStyle(NOTE_BORDER, NOTE_FILL));
    for var E in FEdges do
    begin
      var A:= NodeOf('', E.FromName);
      var B:= NodeOf('', E.ToName);
      if (A = nil) or (B = nil) or (A.Port = '') or (B.Port = '') then
        Continue;
      var Attr:= '';
      if E.Kind = EDGE_LINK then
        Attr:= Format(', color="%s", style=dashed, label="%s"', [LINK_INK, DotEscape(E.Detail)])
      else if (E.Kind = EDGE_BINDS) or (E.Kind = EDGE_CALLS) then
        Attr:= Format(', label="%s"', [DotEscape(E.Detail)])
      else if E.Kind <> EDGE_CONNECTION then
        Attr:= Format(', style=dotted, label="%s"', [E.Kind]);
      var Ink:= if B.Unused then Format(', color="%s"', [UNUSED_INK]) else '';
      Sb.AppendLine(Format('  %s -> %s [tooltip="%s %s -> %s"%s%s];', [A.Port, B.Port, E.Kind, DotEscape(E.FromName),
        DotEscape(E.ToName), Attr, Ink]));
    end;
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function TDataModuleMap.Run: TChartResult;
begin
  var Target:= FArgs.Target.Trim;
  FReport:= BuildDataModuleReport(FIndex, Target);
  if FReport = nil then
    raise EChartsQuestion.CreateFmt('datamodule-map: no data module, form or class / unit owning a dataset named ''%s'' ' +
      'in this index (give the root object name, the class or the unit name).', [Target]);
  FCap:= if FArgs.Cap > 0 then FArgs.Cap else DEFAULT_CAP;
  LoadNodes;
  LoadEdges;
  WriteCsv;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  var Drawn:= FNodes.Count - Count(KIND_CODE) - Count(KIND_DFM) - Count(KIND_EXTERNAL);
  Result.LeftCount:= Drawn;
  Result.RightCount:= Length(FReport.CodeConsumers) + Length(FReport.DfmConsumers);
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Str('Module', FReport.Dfm.RootName), TMetaField.Str('Kind', DM_KIND_NAMES[FReport.Kind]),
    TMetaField.Int('Components', Length(FReport.Components)),
    TMetaField.Int('Datasets', Length(FReport.OfRole(dmrDataset))),
    TMetaField.Int('DataSources', Length(FReport.OfRole(dmrDataSource))),
    TMetaField.Int('Connections', Length(FReport.OfRole(dmrConnection))),
    TMetaField.Int('Transactions', Length(FReport.OfRole(dmrTransaction))),
    TMetaField.Int('Updates', Length(FReport.OfRole(dmrUpdate))),
    TMetaField.Int('ConsumerUnits', Length(FReport.CodeConsumers)),
    TMetaField.Int('ConsumerDfms', Length(FReport.DfmConsumers)), TMetaField.Int('LinksOut', Length(FReport.LinksOut)),
    TMetaField.Int('Unused', Length(FReport.UnusedComponents)), TMetaField.Int('Hidden', FHidden),
    TMetaField.Int('ClickTargets', Result.Layout.Anchors), TMetaField.Int('Expected', FExpected),
    TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

/// <summary>Answers `datamodule-map`: the components of one data module (or form, or code-built holder) by role,
/// their connection / transaction / update / master links, the components of other modules it names, and the units
/// and .dfm files that use it, with the unused components marked.</summary>
/// <param name="pArgs">The question arguments; Target is the module's root object name, its class or its unit name
/// (case-insensitive); Cap (the ask --cap) bounds the consumer rows drawn per cluster, in path order.</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and datamodule_map.csv are written.</param>
/// <returns>The chart result; LeftCount = components drawn (persistent fields are not), RightCount = consumers.</returns>
/// <exception cref="EChartsQuestion">Neither a .dfm nor a code-built holder of the index matches the target.</exception>
/// <remarks>Read-only. Meta fields: Module, Kind, Components, Datasets, DataSources, Connections, Transactions,
/// Updates, ConsumerUnits, ConsumerDfms, LinksOut, Unused, Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Map:= TDataModuleMap.Create(pArgs, pOutDir);
  try
    Result:= Map.Run;
  finally
    Map.Free;
  end;
end;

initialization
  RegisterChartQuestion(DATAMODULE_MAP_ID, Emit);

end.
