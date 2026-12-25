unit DRagLint.Charts.Q.ContainerMap;

{ drag-lint 1.65 -- lane CH1a: the chart question `container-map` (`ask container-map`).
  The whole Spring4D container of one index on one page: on the left the units that REGISTER
  (one row per registration: implementation -> interface, the lifetime dimmed beside it), in the
  middle one node per interface, on the right the units that RESOLVE it (one row per Resolve /
  TryResolve site, captioned with the routine that holds it). `wiring` answers the same question
  for ONE interface; this map is project-wide (the target is accepted and ignored: use `project`).

  Facts (all present since index schema 8, the ones the 1.64 DI rules B1-B4 read; nothing new is
  extracted):
    di_bindings              one row per fluent RegisterType<T>.Implements<I> chain (interface, impl, lifetime, line)
    refs kind di-resolve     one row per Resolve<I> / TryResolve<I> site, name_text = I as written,
                             enclosing_symbol_id = the routine that holds it
    refs kind di-unresolved  a registration call the extractor could not bind (RegisterInstance<I>,
                             RegisterType<T> with no Implements); its source span is read to see
                             which interface it names
    symbols                  the interface declaration (the middle node's link) and the routine that
                             holds a registration (innermost body around the line)

  Names are matched as the DI rules match them (DiNorm in DRagLint.V164.DI.Project): no blanks,
  lower case, every unit qualifier dropped (`DIIntf.IAlpha` = `IAlpha`).

  Interface states (the middle node's colour; the first that applies wins):
    unregistered    resolved, and nothing in this index registers it (red)
    unbound         resolved, registered only by a call the index could not bind (yellow)
    mixed-lifetime  registered with two or more different lifetimes (orange)
    unused          registered, never resolved in this index (grey)
    ok              registered and resolved, one lifetime (green)
  A resolve of a generic type parameter (`Resolve<I>` inside TFactory<I>; a one-letter name or
  type argument) is not a service: it is counted (GenericResolves) and not drawn.

  Output: the chart files of every question (the ask frame names them graph.dot / svg / png / pdf) and container_map.csv
  (interface,state,registrations,lifetimes,resolve_sites,registered_in,resolved_in) beside it.
  Counts: LeftCount = registrations drawn, RightCount = interfaces resolved but registered nowhere.
  The id, its menu caption and its two count labels are a row of V156_QUESTIONS in
  DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  CONTAINER_MAP_ID = 'container-map';

implementation

uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  System.SysUtils, System.Classes, System.IOUtils, System.Math, System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Charts.Question,
  DRagLint.Charts.Index, DRagLint.Charts.Text, DRagLint.Charts.Dot;

const
  DEFAULT_CAP = 40;
  BASE_NAME = 'container_map';
  CSV_NAME = 'container_map.csv';
  CSV_HEADER = 'interface,state,registrations,lifetimes,resolve_sites,registered_in,resolved_in';
  GENERIC_PARAM_LEN = 1;

  STATE_UNREGISTERED = 'unregistered';
  STATE_UNBOUND = 'unbound';
  STATE_MIXED = 'mixed-lifetime';
  STATE_UNUSED = 'unused';
  STATE_OK = 'ok';

  REG_BORDER = '#0F766E';
  REG_FILL = '#E2F1EF';
  USE_BORDER = '#B45309';
  USE_FILL = '#FEF6EC';
  OK_FILL = '#E2F1EF';
  OK_BORDER = '#0F766E';
  BAD_FILL = '#F4B6BC';
  BAD_BORDER = '#B42318';
  UNBOUND_FILL = '#FFF4CC';
  UNBOUND_BORDER = '#B08900';
  MIXED_FILL = '#FBD9B5';
  MIXED_BORDER = '#B45309';
  UNUSED_FILL = '#EEF0F3';
  UNUSED_BORDER = '#8A94A6';
  ROW_INK = '#1F2933';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>One registration (a di_bindings row).</summary>
  TCmReg = record
    Path, Intf, Impl, Lifetime, Owner: string;
    Line: Integer;
  end;

  /// <summary>One resolve site (a di-resolve ref).</summary>
  TCmSite = record
    Path, Intf, Owner: string;
    Line: Integer;
  end;

  /// <summary>One interface of the map: its registrations and resolve sites by index.</summary>
  TCmIntf = class
    Key, Display, State, DeclPath: string;
    DeclLine: Integer;
    Regs, Sites: TList<Integer>;
    Lifetimes: TStringList;
    Unbound: Boolean;
    constructor Create(const pKey, pDisplay: string);
    destructor Destroy; override;
  end;

constructor TCmIntf.Create(const pKey, pDisplay: string);
begin
  inherited Create;
  Key:= pKey;
  Display:= pDisplay;
  Regs:= TList<Integer>.Create;
  Sites:= TList<Integer>.Create;
  Lifetimes:= TStringList.Create(dupIgnore, True, False);
end;

destructor TCmIntf.Destroy;
begin
  Lifetimes.Free;
  Sites.Free;
  Regs.Free;
  inherited;
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

// the DI rules' canonical type text: no blanks, lower case, every unit qualifier dropped
function DiNorm(const pText: string): string;
begin
  var Sb:= TStringBuilder.Create;
  try
    for var C in pText do
      if C = '.' then
      begin
        while (Sb.Length > 0) and IsIdentChar(Sb.Chars[Sb.Length - 1]) do
          Sb.Length:= Sb.Length - 1;
      end
      else if not CharInSet(C, [#9, #10, #13, ' ']) then
        Sb.Append(LowerCase(C));
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

// a resolve of a generic type parameter: the name, or one of its type arguments, is one letter
function IsGenericParam(const pNorm: string): Boolean;
begin
  Result:= False;
  for var Part in pNorm.Split(['<', '>', ',']) do
    if Part.Length = GENERIC_PARAM_LEN then
      Exit(True);
end;

// the display text of a name: the qualifier dropped, the spelling kept
function DisplayName(const pText: string): string;
begin
  var Base:= pText;
  var Lt:= Base.IndexOf('<');
  var Head:= if Lt >= 0 then Base.Substring(0, Lt) else Base;
  var Tail:= if Lt >= 0 then Base.Substring(Lt) else '';
  var Dot:= Head.LastIndexOf('.');
  if Dot >= 0 then
    Head:= Head.Substring(Dot + 1);
  Result:= Head + Tail;
end;

// a plain (non-HTML) dot label: backslash and quote escaped
function DotQuoted(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

/// <summary>The innermost routine whose body holds a line of a file.</summary>
/// <param name="pIndex">The open index.</param>
/// <param name="pPath">files.path.</param>
/// <param name="pLine">The line.</param>
/// <returns>The qualified name, or '' when the line sits in no routine body (an initialization section).</returns>
function LineOwner(const pIndex: TChartsIndex; const pPath: string; pLine: Integer): string;
begin
  var Rows:= pIndex.Query(
    'SELECT s.qualified_name AS q' + sLineBreak +
    '  FROM symbols s JOIN files f ON f.id = s.file_id' + sLineBreak +
    ' WHERE f.path = ''' + TChartsIndex.SqlText(pPath) + '''' + sLineBreak +
    '   AND s.impl_start_line IS NOT NULL AND s.impl_end_line IS NOT NULL' + sLineBreak +
    '   AND s.impl_start_line <= ' + IntToStr(pLine) + ' AND s.impl_end_line >= ' + IntToStr(pLine) + sLineBreak +
    ' ORDER BY s.impl_start_line DESC' + sLineBreak +
    ' LIMIT 1');
  try
    Result:= if Rows.Count > 0 then Rows[0].S('q') else '';
  finally
    Rows.Free;
  end;
end;

// the source text of lines pFrom..pTo of a file ('' when it cannot be read)
function SourceSpan(const pPath: string; pFrom, pTo: Integer): string;
begin
  Result:= '';
  if not TFile.Exists(pPath) then
    Exit;
  var Lines:= TSourceFile.ReadAllLines(pPath);
  var First:= Max(pFrom, 1);
  var Last:= Min(pTo, Length(Lines));
  if Last >= First then
    Result:= string.Join(' ', Copy(Lines, First - 1, Last - First + 1));
end;

// the short name of a qualified routine name, or the fallback
function ShortOwner(const pOwner, pFallback: string): string;
begin
  if pOwner = '' then
    Exit(pFallback);
  var Parts:= pOwner.Split(['.']);
  Result:= if Length(Parts) >= 2 then Parts[High(Parts) - 1] + '.' + Parts[High(Parts)] else pOwner;
end;

function StateFill(const pState: string; out pBorder: string): string;
begin
  if pState = STATE_UNREGISTERED then
  begin
    pBorder:= BAD_BORDER;
    Exit(BAD_FILL);
  end;
  if pState = STATE_UNBOUND then
  begin
    pBorder:= UNBOUND_BORDER;
    Exit(UNBOUND_FILL);
  end;
  if pState = STATE_MIXED then
  begin
    pBorder:= MIXED_BORDER;
    Exit(MIXED_FILL);
  end;
  if pState = STATE_UNUSED then
  begin
    pBorder:= UNUSED_BORDER;
    Exit(UNUSED_FILL);
  end;
  pBorder:= OK_BORDER;
  Result:= OK_FILL;
end;

function StateText(const pState: string): string;
begin
  if pState = STATE_UNREGISTERED then
    Exit('resolved, registered nowhere');
  if pState = STATE_UNBOUND then
    Exit('registered only by a call the index could not bind');
  if pState = STATE_MIXED then
    Exit('registered with different lifetimes');
  if pState = STATE_UNUSED then
    Exit('registered, never resolved here');
  Result:= 'registered and resolved';
end;

function MakeStyle(const pBorder, pFill: string): TClusterStyle;
begin
  Result:= TClusterStyle.Make(pBorder, pFill, pBorder);
  Result.RowInk:= ROW_INK;
  Result.LineInk:= LINE_INK;
  Result.FontSans:= FONT_SANS;
end;

function CsvField(const pText: string): string;
begin
  Result:= if pText.IndexOfAny([',', '"']) >= 0 then '"' + pText.Replace('"', '""') + '"' else pText;
end;

type
  /// <summary>One run of the question: the facts read from the index and the chart built from them.</summary>
  /// <remarks>Owns the index handle and every list; one instance per Emit call.</remarks>
  TContainerMap = class  // dl:ok high-response@5ed0 -- REVIEWED 2026-12-03 CH1a: one chart question end to end (read, classify, csv, dot); the response set is the charts helpers it draws with
  strict private
    FArgs: TQuestionArgs;
    FOutDir: string;
    FIndex: TChartsIndex;
    FMap: TObjectDictionary<string, TCmIntf>;
    FRegs: TList<TCmReg>;
    FSites: TList<TCmSite>;
    FUnboundSpans: TArray<string>;
    FGenericResolves: Integer;
    FAll, FShown: TArray<TCmIntf>;
    FCap, FHidden, FExpected, FRegsDrawn: Integer;
    FUnregistered, FUnbound, FMixed, FUnused: Integer;
    function InterfaceOf(const pName: string): TCmIntf;
    procedure LoadRegistrations;
    procedure LoadSites;
    procedure LoadUnbound;
    procedure BuildInterfaces;
    procedure Classify(pIt: TCmIntf);
    procedure FindDeclaration(pIt: TCmIntf);
    procedure OrderAndCap;
    procedure WriteCsv;
    procedure AddInterfaceNodes(pSb: TStringBuilder);
    function FactPath(K: Integer; pSites: Boolean): string;
    function FactIntf(K: Integer; pSites: Boolean): string;
    function FactRow(K: Integer; pSites: Boolean): TDotRow;
    procedure AddClusters(pSb: TStringBuilder; pEdges: TStrings; var pCid: Integer; pSites: Boolean);
    procedure AddNotes(pSb: TStringBuilder);
    function BuildDot: string;
    function DistinctPaths(pSites: Boolean): Integer;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

constructor TContainerMap.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FIndex:= TChartsIndex.Create(pArgs.GuardedDb);
  FMap:= TObjectDictionary<string, TCmIntf>.Create([doOwnsValues]);
  FRegs:= TList<TCmReg>.Create;
  FSites:= TList<TCmSite>.Create;
end;

destructor TContainerMap.Destroy;
begin
  FSites.Free;
  FRegs.Free;
  FMap.Free;
  FIndex.Free;
  inherited;
end;

function TContainerMap.InterfaceOf(const pName: string): TCmIntf;
begin
  var Key:= DiNorm(pName);
  if not FMap.TryGetValue(Key, Result) then
  begin
    Result:= TCmIntf.Create(Key, DisplayName(pName));
    FMap.Add(Key, Result);
  end;
end;

procedure TContainerMap.LoadRegistrations;
begin
  var Rows:= FIndex.Query(
    'SELECT f.path AS p, d.interface_name AS i, d.impl_name AS m, d.lifetime AS l, d.start_line AS n' + sLineBreak +
    '  FROM di_bindings d JOIN files f ON f.id = d.file_id' + sLineBreak +
    ' ORDER BY f.path, d.start_line, d.start_col');
  try
    for var R in Rows do
    begin
      var Reg:= Default(TCmReg);
      Reg.Path:= R.S('p');
      Reg.Intf:= R.S('i');
      Reg.Impl:= R.S('m');
      Reg.Lifetime:= R.S('l');
      Reg.Line:= R.I('n');
      Reg.Owner:= LineOwner(FIndex, Reg.Path, Reg.Line);
      FRegs.Add(Reg);
    end;
  finally
    Rows.Free;
  end;
end;

procedure TContainerMap.LoadSites;
begin
  var Rows:= FIndex.Query(
    'SELECT f.path AS p, r.name_text AS i, r.start_line AS n, COALESCE(s.qualified_name, '''') AS o' + sLineBreak +
    '  FROM refs r JOIN files f ON f.id = r.file_id' + sLineBreak +
    '  LEFT JOIN symbols s ON s.id = r.enclosing_symbol_id' + sLineBreak +
    ' WHERE r.kind = ''di-resolve''' + sLineBreak +
    ' ORDER BY f.path, r.start_line, r.start_col');
  try
    for var R in Rows do
      if IsGenericParam(DiNorm(R.S('i'))) then
        Inc(FGenericResolves)
      else
      begin
        var Site:= Default(TCmSite);
        Site.Path:= R.S('p');
        Site.Intf:= R.S('i');
        Site.Line:= R.I('n');
        Site.Owner:= R.S('o');
        FSites.Add(Site);
      end;
  finally
    Rows.Free;
  end;
end;

procedure TContainerMap.LoadUnbound;
begin
  var Rows:= FIndex.Query(
    'SELECT f.path AS p, r.start_line AS a, r.end_line AS b' + sLineBreak +
    '  FROM refs r JOIN files f ON f.id = r.file_id' + sLineBreak +
    ' WHERE r.kind = ''di-unresolved''' + sLineBreak +
    ' ORDER BY f.path, r.start_line');
  try
    for var R in Rows do
      FUnboundSpans:= FUnboundSpans + [DiNorm(SourceSpan(R.S('p'), R.I('a'), R.I('b')))];
  finally
    Rows.Free;
  end;
end;

procedure TContainerMap.Classify(pIt: TCmIntf);
begin
  if pIt.Regs.Count = 0 then
    for var Span in FUnboundSpans do
      if Span.Contains('<' + pIt.Key + '>') or Span.Contains('<' + pIt.Key + ',') then
        pIt.Unbound:= True;
  if pIt.Regs.Count = 0 then
    pIt.State:= if pIt.Unbound then STATE_UNBOUND else STATE_UNREGISTERED
  else if pIt.Lifetimes.Count > 1 then
    pIt.State:= STATE_MIXED
  else if pIt.Sites.Count = 0 then
    pIt.State:= STATE_UNUSED
  else
    pIt.State:= STATE_OK;
  if pIt.State = STATE_UNREGISTERED then
    Inc(FUnregistered)
  else if pIt.State = STATE_UNBOUND then
    Inc(FUnbound)
  else if pIt.State = STATE_MIXED then
    Inc(FMixed)
  else if pIt.State = STATE_UNUSED then
    Inc(FUnused);
end;

// the declaration: exactly one interface of that bare name, else no link
procedure TContainerMap.FindDeclaration(pIt: TCmIntf);
begin
  var Base:= pIt.Display;
  var Lt:= Base.IndexOf('<');
  if Lt >= 0 then
    Base:= Base.Substring(0, Lt);
  var Decl:= FIndex.Query(
    'SELECT f.path AS p, s.start_line AS n FROM symbols s JOIN files f ON f.id = s.file_id' + sLineBreak +  // dl:ok sql-injection-concat@0d12 -- REVIEWED 2026-12-03 CH1a: Base is an identifier from the index, quoted by TChartsIndex.SqlText on a read-only handle (the Wiring pattern)
    ' WHERE s.kind = ''interface'' AND s.name = ''' + TChartsIndex.SqlText(Base) + ''' COLLATE NOCASE');
  try
    if Decl.Count = 1 then
    begin
      pIt.DeclPath:= Decl[0].S('p');
      pIt.DeclLine:= Decl[0].I('n');
    end;
  finally
    Decl.Free;
  end;
end;

procedure TContainerMap.BuildInterfaces;
begin
  for var K:= 0 to FRegs.Count - 1 do
  begin
    var It:= InterfaceOf(FRegs[K].Intf);
    It.Regs.Add(K);
    It.Lifetimes.Add(FRegs[K].Lifetime);
  end;
  for var K:= 0 to FSites.Count - 1 do
    InterfaceOf(FSites[K].Intf).Sites.Add(K);
  for var It in FMap.Values do
  begin
    Classify(It);
    FindDeclaration(It);
  end;
end;

procedure TContainerMap.OrderAndCap;
begin
  var ByName:= TComparer<TCmIntf>.Construct(
    function(const A, B: TCmIntf): Integer
    begin
      Result:= CompareText(A.Display, B.Display);
    end);
  FAll:= FMap.Values.ToArray;
  TArray.Sort<TCmIntf>(FAll, TComparer<TCmIntf>.Construct(
    function(const A, B: TCmIntf): Integer
    begin
      Result:= (B.Regs.Count + B.Sites.Count) - (A.Regs.Count + A.Sites.Count);
      if Result = 0 then
        Result:= CompareText(A.Display, B.Display);
    end));
  FCap:= if FArgs.Cap > 0 then FArgs.Cap else DEFAULT_CAP;
  FShown:= Copy(FAll);
  if Length(FShown) > FCap then
    SetLength(FShown, FCap);
  FHidden:= Length(FAll) - Length(FShown);
  TArray.Sort<TCmIntf>(FShown, ByName);
  TArray.Sort<TCmIntf>(FAll, ByName);
end;

// every interface, drawn or not, by name
procedure TContainerMap.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    for var It in FAll do
    begin
      var RegUnits:= TStringList.Create(dupIgnore, True, False);
      var ResUnits:= TStringList.Create(dupIgnore, True, False);
      try
        for var K in It.Regs do
          RegUnits.Add(UnitNameOf(FRegs[K].Path));
        for var K in It.Sites do
          ResUnits.Add(UnitNameOf(FSites[K].Path));
        Csv.Add(string.Join(',', [CsvField(It.Display), It.State, IntToStr(It.Regs.Count),
          CsvField(string.Join(';', It.Lifetimes.ToStringArray)), IntToStr(It.Sites.Count),
          CsvField(string.Join(';', RegUnits.ToStringArray)), CsvField(string.Join(';', ResUnits.ToStringArray))]));
      finally
        ResUnits.Free;
        RegUnits.Free;
      end;
    end;
    CreateFolderIfMissing(FOutDir);
    Csv.WriteBOM:= False;
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

// one box per drawn interface; node id 'i<n>' in name order
procedure TContainerMap.AddInterfaceNodes(pSb: TStringBuilder);
begin
  for var N:= 0 to High(FShown) do
  begin
    var It:= FShown[N];
    var Border: string;
    var Fill:= StateFill(It.State, Border);
    var Lbl:= Format('%s\n%d registration%s  %d resolve%s\n%s', [DotQuoted(It.Display), It.Regs.Count,
      if It.Regs.Count <> 1 then 's' else '', It.Sites.Count, if It.Sites.Count <> 1 then 's' else '',
      StateText(It.State)]);
    var Link:= '';
    if It.DeclPath <> '' then
    begin
      Inc(FExpected);
      Link:= Format(', href="%s", tooltip="%s"', [RowHref(It.DeclPath, It.DeclLine),
        DotQuoted(Format('%s -- %s -- %s:%d', [It.Display, StateText(It.State), FileNameOf(It.DeclPath), It.DeclLine]))]);
    end;
    pSb.AppendLine(Format('  i%d [shape=box, style="rounded,filled", fillcolor="%s", color="%s", penwidth=2, fontname="%s", label="%s"%s];',
      [N + 1, Fill, Border, FONT_SANS, Lbl, Link]));
  end;
  pSb.AppendLine('');
end;

// the drawn node of an interface name
function NodeIdOf(const pShown: TArray<TCmIntf>; const pName: string): string;
begin
  Result:= '';
  var Key:= DiNorm(pName);
  for var N:= 0 to High(pShown) do
    if pShown[N].Key = Key then
      Exit('i' + IntToStr(N + 1));
end;

// the path, the interface name and the chart row of registration (pSites False) or resolve site K
function TContainerMap.FactPath(K: Integer; pSites: Boolean): string;
begin
  Result:= if pSites then FSites[K].Path else FRegs[K].Path;
end;

function TContainerMap.FactIntf(K: Integer; pSites: Boolean): string;
begin
  Result:= if pSites then FSites[K].Intf else FRegs[K].Intf;
end;

function TContainerMap.FactRow(K: Integer; pSites: Boolean): TDotRow;
begin
  if pSites then
  begin
    var St:= FSites[K];
    Exit(TDotRow.Anchored(ShortOwner(St.Owner, UnitNameOf(St.Path)), St.Line, RowHref(St.Path, St.Line),
      Format('resolves %s -- %s:%d', [St.Intf, FileNameOf(St.Path), St.Line]), DisplayName(St.Intf)));
  end;
  var Rg:= FRegs[K];
  Inc(FRegsDrawn);
  Result:= TDotRow.Anchored(Format('%s -> %s', [DisplayName(Rg.Impl), DisplayName(Rg.Intf)]), Rg.Line,
    RowHref(Rg.Path, Rg.Line), Format('%s registered as %s, lifetime %s, in %s -- %s:%d', [Rg.Impl, Rg.Intf,
    Rg.Lifetime, ShortOwner(Rg.Owner, 'the unit body'), FileNameOf(Rg.Path), Rg.Line]), Rg.Lifetime);
end;

// LEFT (pSites False): one cluster per registering unit, one row per registration of a drawn interface;
// RIGHT (pSites True): one cluster per resolving unit, one row per resolve site of a drawn interface
procedure TContainerMap.AddClusters(pSb: TStringBuilder; pEdges: TStrings; var pCid: Integer; pSites: Boolean);
begin
  var Drawn: TArray<Integer>:= [];
  var Paths:= TStringList.Create(dupIgnore, True, False);
  try
    for var It in FShown do
      for var K in (if pSites then It.Sites else It.Regs) do
      begin
        Drawn:= Drawn + [K];
        Paths.Add(FactPath(K, pSites));
      end;
    TArray.Sort<Integer>(Drawn);
    for var P in Paths do
    begin
      var Ks: TArray<Integer>:= [];
      var RowsOut: TArray<TDotRow>:= [];
      for var K in Drawn do
        if SameText(FactPath(K, pSites), P) then
        begin
          Ks:= Ks + [K];
          RowsOut:= RowsOut + [FactRow(K, pSites)];
          Inc(FExpected);
        end;
      Inc(pCid);
      var Noun:= if pSites then 'resolve site' else 'registration';
      var Ports:= AddRowCluster(pSb, Format('cluster_%s_%d', [if pSites then 'use' else 'reg', pCid]),
        Format('%s%d', [if pSites then 'u' else 'r', pCid]), UnitNameOf(P),
        Format('%d %s%s', [Length(Ks), Noun, if Length(Ks) <> 1 then 's' else '']), RowsOut,
        if pSites then MakeStyle(USE_BORDER, USE_FILL) else MakeStyle(REG_BORDER, REG_FILL));
      for var J:= 0 to High(Ks) do
      begin
        var Node:= NodeIdOf(FShown, FactIntf(Ks[J], pSites));
        if pSites then
          pEdges.Add(Format('  %s -> %s [color="%s"];', [Node, Ports[J], USE_BORDER]))
        else
          pEdges.Add(Format('  %s -> %s [color="%s"];', [Ports[J], Node, REG_BORDER]));
      end;
    end;
  finally
    Paths.Free;
  end;
end;

// what is not drawn, said as numbers
procedure TContainerMap.AddNotes(pSb: TStringBuilder);
begin
  var Notes: TArray<TDotRow>:= [];
  if FHidden > 0 then
    Notes:= Notes + [NoteRow(Format('%d more interface(s) not drawn (--cap %d); all are in %s', [FHidden, FCap, CSV_NAME]))];
  if Length(FUnboundSpans) > 0 then
    Notes:= Notes + [NoteRow(Format('%d registration call(s) the index could not bind (RegisterInstance, RegisterType without Implements)',
      [Length(FUnboundSpans)]))];
  if FGenericResolves > 0 then
    Notes:= Notes + [NoteRow(Format('%d resolve(s) of a generic type parameter not drawn', [FGenericResolves]))];
  if Notes <> nil then
    AddRowCluster(pSb, 'cluster_notes', 'notes', 'not drawn', '', Notes, MakeStyle(UNUSED_BORDER, UNUSED_FILL));
end;

function TContainerMap.BuildDot: string;
begin
  var Sb:= TStringBuilder.Create;
  var Edges:= TStringList.Create;
  try
    Sb.AppendLine('digraph container_map {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.3; ranksep=1.6; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s"];', [FONT_SANS]));
    Sb.AppendLine(Format('  node  [shape=plaintext, fontname="%s", fontsize=14];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=11, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, LINE_INK]));
    Sb.AppendLine('');
    AddInterfaceNodes(Sb);
    var Cid:= 0;
    AddClusters(Sb, Edges, Cid, False);
    AddClusters(Sb, Edges, Cid, True);
    AddNotes(Sb);
    Sb.AppendLine('');
    for var E in Edges do
      Sb.AppendLine(E);
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Edges.Free;
    Sb.Free;
  end;
end;

function TContainerMap.DistinctPaths(pSites: Boolean): Integer;
begin
  var Seen:= TStringList.Create(dupIgnore, True, False);
  try
    if pSites then
      for var St in FSites do
        Seen.Add(St.Path)
    else
      for var Rg in FRegs do
        Seen.Add(Rg.Path);
    Result:= Seen.Count;
  finally
    Seen.Free;
  end;
end;

function TContainerMap.Run: TChartResult;
begin
  LoadRegistrations;
  LoadSites;
  LoadUnbound;
  if (FRegs.Count = 0) and (FSites.Count = 0) and (Length(FUnboundSpans) = 0) then
    raise EChartsQuestion.Create('container-map: this index has NO DI registrations and no Resolve site ' +
      '(di_bindings is empty, no di-resolve / di-unresolved refs). Ask the index that holds the container configuration.');
  BuildInterfaces;
  OrderAndCap;
  WriteCsv;
  var Msgs: TArray<string>;
  Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
  Result.LeftCount:= FRegsDrawn;
  Result.RightCount:= FUnregistered;
  Result.ClickTargets:= Result.Layout.Anchors;
  Result.AllClickable:= Result.Layout.Anchors >= FExpected;
  Result.Fields:= [TMetaField.Int('Interfaces', Length(FAll)), TMetaField.Int('Registrations', FRegs.Count),
    TMetaField.Int('ResolveSites', FSites.Count), TMetaField.Int('RegisteringUnits', DistinctPaths(False)),
    TMetaField.Int('ResolvingUnits', DistinctPaths(True)), TMetaField.Int('Unregistered', FUnregistered),
    TMetaField.Int('Unbound', FUnbound), TMetaField.Int('MixedLifetimes', FMixed), TMetaField.Int('Unused', FUnused),
    TMetaField.Int('UnboundRegistrations', Length(FUnboundSpans)), TMetaField.Int('GenericResolves', FGenericResolves),
    TMetaField.Int('Hidden', FHidden), TMetaField.Int('ClickTargets', Result.Layout.Anchors),
    TMetaField.Int('Expected', FExpected), TMetaField.Bool('AllClickable', Result.AllClickable)];
end;

/// <summary>Answers `container-map`: every registration, interface and resolve site of the index's Spring4D container.</summary>
/// <param name="pArgs">The question arguments; Target is ignored (project-wide); Cap bounds the interfaces drawn
/// (default 40; the interfaces with the most registrations and resolve sites win, ties by name).</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and container_map.csv are written.</param>
/// <returns>The chart result; LeftCount = registrations drawn, RightCount = interfaces resolved but registered nowhere.</returns>
/// <exception cref="EChartsQuestion">The index holds no registration, no unbound registration call and no resolve site.</exception>
/// <remarks>Read-only. Meta fields: Interfaces, Registrations, ResolveSites, RegisteringUnits, ResolvingUnits,
/// Unregistered, Unbound, MixedLifetimes, Unused, UnboundRegistrations, GenericResolves, Hidden, ClickTargets,
/// Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Map:= TContainerMap.Create(pArgs, pOutDir);
  try
    Result:= Map.Run;
  finally
    Map.Free;
  end;
end;

initialization
  RegisterChartQuestion(CONTAINER_MAP_ID, Emit);

end.
