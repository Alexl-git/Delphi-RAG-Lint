unit DLT.T4fs15.ProptreeAncestorClimb;

/// <summary>Twin of run_proptree_ancestor_climb.ps1: the QUERY-TIME ancestor-climb fallback of proptree (ClassChain; design 2026-07-29-proptree-ancestor-scope-design.md section 3.1, criteria 5-7). Sanity: the fixture presents an UNRESOLVED 'TAmb9' edge (type_ancestors read straight from the DB). Case A / B (multi-unit, criterion 7 + 5): TRoot9 / TRootF9 live in one unit with prefix 'Zed' and must reach OPPOSITE frameworks' TAmb9 (Marker typed TMarkVcl9 / TMarkFmx9) because the break is resolved in the INHERITING unit's scope. Case C: a BRANCHING alias cycle terminates within 60 s (exit 0, root_type TCycHub, SelfMark exactly once). Case D: the bridged-climb depth cap (64) on a straight 80-hop alias chain: the marker at hop 40 is reached, the marker at hop 80 is not. Case E: a single-candidate ancestor in another GUI namespace (Vcl class, FMX-only target) is REFUSED, while the same shape with a same-namespace target still bridges.</summary>
/// <remarks>2.8: Mid9A, Mid9B and Zed.Root9 name the units of their base classes, by the short name that fits both frameworks; before they named none and did not compile. Twin of run_proptree_ancestor_climb.ps1, check for check (1 + 2 + 5 + 5 + 4 + 3 + 4 = 24 checks, 1:1). The runner's DlSqlite read is FireDAC SQLite (parameterised) on the scratch DB; every engine call is spawned (TDLProcess) from the scratch folder, proptree stdout only (the runner discards stderr with 2&gt;$null), with --no-write-back. Case C is the spawned engine with a 60 s hard limit (TimedOut = did not terminate). PowerShell -eq / -like are case-insensitive; a missing property or tree is $null, for which -ne 'x' is true (mirrored). Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_ancestor_climb.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ProptreeAncestorClimbTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15AncestorClimbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  DeepNear = 40;
  DeepFar = 80;
  CaseCTimeoutMs = 60000;
  IdIndex = 'index exits 0';
  IdSanMid = 'Mid9A.TMid9''s ''TAmb9'' edge is UNRESOLVED (the fallback is what must fix it)';
  IdSanRoot = 'Zed.Root9.TRoot9''s ''TMid9'' edge IS resolved (so the climb reaches a 2nd unit)';
  IdA1 = 'fixture sanity: TRoot9 resolves as a class';
  IdA2 = 'TRoot9 reaches ''Marker'' at all (the climb crossed the unresolved TAmb9 edge)';
  IdA3 = 'TRoot9.Marker resolves to the Vcl candidate ''TMarkVcl9''';
  IdA4 = 'TRoot9.Marker is NOT the FMX decoy ''TMarkFmx9'' (criterion 5)';
  IdA5 = 'TRoot9 climb reached Vcl.Cand9.TAmb9, not FMX.Cand9.TAmb9';
  IdB1 = 'fixture sanity: TRootF9 resolves as a class';
  IdB2 = 'TRootF9 reaches ''Marker'' at all';
  IdB3 = 'TRootF9.Marker resolves to the FMX candidate ''TMarkFmx9''';
  IdB4 = 'TRootF9.Marker is NOT the Vcl decoy ''TMarkVcl9'' (criterion 5, reverse)';
  IdB5 = 'TRootF9 climb reached FMX.Cand9.TAmb9, not Vcl.Cand9.TAmb9';
  IdC1 = 'branching cycle: terminates within 60 s (RED without the visited set: 2^64 branching)';
  IdC2 = 'branching cycle: exits 0 (no stack overflow)';
  IdC3 = 'branching cycle: root_type=''TCycHub''';
  IdC4 = 'branching cycle: ''SelfMark'' emitted exactly once';
  IdD1 = 'fixture sanity: TDeep9_000 resolves as a class';
  IdD2 = 'depth cap: marker at hop 40 (INSIDE the cap) IS reached';
  IdD3 = 'depth cap: marker at hop 80 (BEYOND the cap) is NOT reached';
  IdE1 = 'fixture sanity: TVclSole9''s alias edge is UNRESOLVED (so the fallback runs)';
  IdE2 = 'fixture sanity: TVclSole9 resolves as a class';
  IdE3 = 'Vcl.Sole9.TVclSole9 does NOT inherit the FMX-only ancestor''s ''SoleMark'' (criterion 5)';
  IdE4 = 'control: the SAME shape with a same-namespace target still bridges (guard is not a blanket refusal)';

  VclCand = 'unit Vcl.Cand9;'#10#10'interface'#10#10'type'#10'  TMarkVcl9 = (mv9None, mv9Full);'#10#10'  // One of the two same-named candidates for the ambiguous ancestor ''TAmb9''.'#10 +
    '  TAmb9 = class(TPersistent)'#10'  private'#10'    FMarker: TMarkVcl9;'#10'  published'#10'    property Marker: TMarkVcl9 read FMarker write FMarker;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  FmxCand = 'unit FMX.Cand9;'#10#10'interface'#10#10'type'#10'  TMarkFmx9 = (mf9None, mf9Full);'#10#10'  // The mirror candidate.'#10 +
    '  TAmb9 = class(TPersistent)'#10'  private'#10'    FMarker: TMarkFmx9;'#10'  published'#10'    property Marker: TMarkFmx9 read FMarker write FMarker;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  VclBase = 'unit Vcl.Base9;'#10#10'interface'#10#10'type'#10'  TVclBase9 = class(TPersistent)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  FmxBase = 'unit FMX.Base9;'#10#10'interface'#10#10'type'#10'  TFmxBase9 = class(TPersistent)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  Mid9A = 'unit Mid9A;'#10#10'interface'#10#10'uses'#10'  Base9, Cand9;'#10#10'type'#10'  TAnchor9A = class(TVclBase9)'#10'  end;'#10#10'  TMid9 = class(TAmb9)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  Mid9B = 'unit Mid9B;'#10#10'interface'#10#10'uses'#10'  Base9, Cand9;'#10#10'type'#10'  TAnchorF9B = class(TFmxBase9)'#10'  end;'#10#10'  TMidF9 = class(TAmb9)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  ZedRoot = 'unit Zed.Root9;'#10#10'interface'#10#10'uses'#10'  Mid9A, Mid9B;'#10#10'type'#10'  TRoot9 = class(TMid9)'#10'  end;'#10#10'  TRootF9 = class(TMidF9)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  Cyc9 = 'unit Cyc9;'#10#10'interface'#10#10'type'#10'  TCycAliasL = TCycLeft;'#10'  TCycAliasR = TCycRight;'#10'  TCycBack   = TCycHub;'#10#10'  TCycHub = class(TCycAliasL, TCycAliasR)'#10'  private'#10'    FSelfMark: Integer;'#10 +
    '  published'#10'    property SelfMark: Integer read FSelfMark write FSelfMark;'#10'  end;'#10#10'  TCycLeft = class(TCycBack)'#10'  end;'#10#10'  TCycRight = class(TCycBack)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  FmxSole = 'unit FMX.Sole9;'#10#10'interface'#10#10'type'#10'  TSoleFmxMark9 = (sf9None, sf9Full);'#10#10'  TSoleOnlyInFmx9 = class(TPersistent)'#10'  private'#10'    FSoleMark: TSoleFmxMark9;'#10 +
    '  published'#10'    property SoleMark: TSoleFmxMark9 read FSoleMark write FSoleMark;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  VclSole = 'unit Vcl.Sole9;'#10#10'interface'#10#10'type'#10'  TSoleAlias9 = TSoleOnlyInFmx9;'#10#10'  TVclSole9 = class(TSoleAlias9)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  VclSoleOkTarget = 'unit Vcl.SoleOkTarget9;'#10#10'interface'#10#10'type'#10'  TSoleOkMark9 = (so9None, so9Full);'#10#10'  TSoleOnlyInVcl9 = class(TPersistent)'#10'  private'#10'    FOkMark: TSoleOkMark9;'#10 +
    '  published'#10'    property OkMark: TSoleOkMark9 read FOkMark write FOkMark;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  VclSoleOk = 'unit Vcl.SoleOk9;'#10#10'interface'#10#10'type'#10'  TSoleOkAlias9 = TSoleOnlyInVcl9;'#10#10'  TVclSoleOk9 = class(TSoleOkAlias9)'#10'  end;'#10#10'implementation'#10#10'end.'#10;

function Deep9Text: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit Deep9;'#10#10'interface'#10#10'type'#10'  TMarkNear9 = (mn9None, mn9Full);'#10'  TMarkFar9  = (mf9None, mf9Full);'#10#10);
    for var I: Integer:= 0 to DeepFar do Sb.Append(Format('  TDeepAlias9_%.3d = TDeep9_%.3d;'#10, [I, I]));
    Sb.Append(#10);
    for var I: Integer:= 0 to DeepFar - 1 do
    begin
      Sb.Append(Format('  TDeep9_%.3d = class(TDeepAlias9_%.3d)'#10, [I, I + 1]));
      if I = DeepNear then Sb.Append('  private'#10'    FMarkNear: TMarkNear9;'#10'  published'#10'    property MarkNear: TMarkNear9 read FMarkNear write FMarkNear;'#10);
      Sb.Append('  end;'#10);
    end;
    Sb.Append(Format('  TDeep9_%.3d = class(TPersistent)'#10, [DeepFar]));
    Sb.Append('  private'#10'    FMarkFar: TMarkFar9;'#10'  published'#10'    property MarkFar: TMarkFar9 read FMarkFar write FMarkFar;'#10'  end;'#10#10'implementation'#10#10'end.'#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

{ Parsed tree of a proptree stdout; nil when the text is blank or not JSON. }
function ParseTree(const pRaw: string): TJSONValue;
begin
  Result:= nil;
  if pRaw.Trim = '' then Exit;
  Result:= TJSONObject.ParseJSONValue(pRaw);
end;

// ForEach-Object unrolls a top-level array: the objects of the tree.
function Roots(pTree: TJSONValue): TArray<TJSONObject>;
begin
  Result:= nil;
  if pTree is TJSONObject then Result:= [TJSONObject(pTree)]
  else if pTree is TJSONArray then
    for var E: TJSONValue in TJSONArray(pTree) do
      if E is TJSONObject then Result:= Result + [TJSONObject(E)];
end;

function Field(pObj: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if (pObj <> nil) and (pObj.GetValue(pKey) <> nil) and (pObj.GetValue(pKey) is not TJSONNull) then Result:= pObj.GetValue(pKey).Value;
end;

function RootTypeIs(pTree: TJSONValue; const pWant: string): Boolean;
begin
  var R: TArray<TJSONObject>:= Roots(pTree);
  Result:= (Length(R) > 0) and SameText(Field(R[0], 'root_type'), pWant);
end;

{ @($t.properties) | Where-Object path -eq pPath: every match, in order. }
function PropsAt(pTree: TJSONValue; const pPath: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var R: TJSONObject in Roots(pTree) do
    if R.GetValue('properties') is TJSONArray then
      for var E: TJSONValue in TJSONArray(R.GetValue('properties')) do
        if (E is TJSONObject) and SameText(Field(TJSONObject(E), 'path'), pPath) then Result:= Result + [TJSONObject(E)];
end;

function FirstProp(pTree: TJSONValue; const pPath: string): TJSONObject;
begin
  var All: TArray<TJSONObject>:= PropsAt(pTree, pPath);
  Result:= if Length(All) > 0 then All[0] else nil;
end;

function AllPaths(pTree: TJSONValue): string;
begin
  Result:= '';
  for var R: TJSONObject in Roots(pTree) do
    if R.GetValue('properties') is TJSONArray then
      for var E: TJSONValue in TJSONArray(R.GetValue('properties')) do Result:= Result + Field(TJSONObject(E), 'path') + ', ';
end;

{ Read-Edge of the runner: NOROW or '<ancestor_kind>|SET|NULL' }
function ReadEdge(const pDb, pCls, pAnc: string): string;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.SQL.Text:= 'SELECT ta.ancestor_kind, ta.ancestor_symbol_id FROM type_ancestors ta JOIN symbols s ON s.id = ta.symbol_id AND s.kind=''class'' AND s.name=:cls WHERE ta.ancestor_name=:anc LIMIT 1';
      Q.ParamByName('cls').AsString:= pCls;
      Q.ParamByName('anc').AsString:= pAnc;
      Q.Open;
      if Q.IsEmpty then Exit('NOROW');
      var Kind: string:= if Q.Fields[0].IsNull then '' else Q.Fields[0].AsString;
      Result:= Kind + '|' + (if Q.Fields[1].IsNull then 'NULL' else 'SET');
      Q.Close;
    finally
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs15ProptreeAncestorClimbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-climb');
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    var Db: string:= TT4fDb.Guard(Fx.P('climb.sqlite'));
    Fx.Put('fixture\Vcl.Cand9.pas', VclCand);
    Fx.Put('fixture\FMX.Cand9.pas', FmxCand);
    Fx.Put('fixture\Vcl.Base9.pas', VclBase);
    Fx.Put('fixture\FMX.Base9.pas', FmxBase);
    Fx.Put('fixture\Mid9A.pas', Mid9A);
    Fx.Put('fixture\Mid9B.pas', Mid9B);
    Fx.Put('fixture\Zed.Root9.pas', ZedRoot);
    Fx.Put('fixture\Cyc9.pas', Cyc9);
    Fx.Put('fixture\Deep9.pas', Deep9Text);
    Fx.Put('fixture\FMX.Sole9.pas', FmxSole);
    Fx.Put('fixture\Vcl.Sole9.pas', VclSole);
    Fx.Put('fixture\Vcl.SoleOkTarget9.pas', VclSoleOkTarget);
    Fx.Put('fixture\Vcl.SoleOk9.pas', VclSoleOk);
    var Idx: TDLProcResult:= TDLProcess.Run(Eng, ['index', Fx.P('fixture'), '--db', Db], Work);
    FRec.Add(IdIndex, Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.StdOut);
    var Tree: TFunc<string, TJSONValue>:= function(pQName: string): TJSONValue
      begin
        Result:= ParseTree(TDLProcess.Run(Eng, ['proptree', '--qname', pQName, '--format', 'json', '--db', Db, '--no-write-back'], Work).StdOut);
      end;

    // sanity: the break really is an UNRESOLVED edge
    var EdgeMid: string:= ReadEdge(Db, 'TMid9', 'TAmb9');
    var EdgeRoot: string:= ReadEdge(Db, 'TRoot9', 'TMid9');
    FRec.Add(IdSanMid, SameText(EdgeMid, '?|NULL'), 'edge=' + EdgeMid);
    FRec.Add(IdSanRoot, SameText(EdgeRoot, 'class|SET'), 'edge=' + EdgeRoot);

    // CASE A: criterion 7
    var TA: TJSONValue:= Tree('Zed.Root9.TRoot9');
    try
      FRec.Add(IdA1, RootTypeIs(TA, 'TRoot9'));
      var MA: TJSONObject:= FirstProp(TA, 'Marker');
      FRec.Add(IdA2, MA <> nil, 'paths=' + AllPaths(TA));
      FRec.Add(IdA3, SameText(Field(MA, 'type'), 'TMarkVcl9'), 'type=' + Field(MA, 'type'));
      FRec.Add(IdA4, not SameText(Field(MA, 'type'), 'TMarkFmx9'), 'type=' + Field(MA, 'type'));
      FRec.Add(IdA5, SameText(Field(MA, 'declared_in'), 'Vcl.Cand9.TAmb9'), 'declared_in=' + Field(MA, 'declared_in'));
    finally
      TA.Free;
    end;

    // CASE B: the mirror
    var TB: TJSONValue:= Tree('Zed.Root9.TRootF9');
    try
      FRec.Add(IdB1, RootTypeIs(TB, 'TRootF9'));
      var MB: TJSONObject:= FirstProp(TB, 'Marker');
      FRec.Add(IdB2, MB <> nil, 'paths=' + AllPaths(TB));
      FRec.Add(IdB3, SameText(Field(MB, 'type'), 'TMarkFmx9'), 'type=' + Field(MB, 'type'));
      FRec.Add(IdB4, not SameText(Field(MB, 'type'), 'TMarkVcl9'), 'type=' + Field(MB, 'type'));
      FRec.Add(IdB5, SameText(Field(MB, 'declared_in'), 'FMX.Cand9.TAmb9'), 'declared_in=' + Field(MB, 'declared_in'));
    finally
      TB.Free;
    end;

    // CASE C: BRANCHING cycle, hard 60 s wall clock
    var RC: TDLProcResult:= TDLProcess.Run(Eng, ['proptree', '--qname', 'Cyc9.TCycHub', '--format', 'json', '--db', Db, '--no-write-back'], Work, CaseCTimeoutMs);
    var FinC: Boolean:= not RC.TimedOut;
    FRec.Add(IdC1, FinC, 'elapsed=' + FormatFloat('0.00', RC.ElapsedMs / 1000) + 's');  // dl:ok magic-literal@7ffe -- REVIEWED 2026-12-09 DTEST4F: 1000 converts ms to s for the elapsed detail text, as the runner does
    FRec.Add(IdC2, FinC and (RC.ExitCode = 0), 'exit=' + (if FinC then IntToStr(RC.ExitCode) else 'TIMEOUT'));
    var TC: TJSONValue:= nil;
    if FinC then TC:= ParseTree(RC.StdOut);
    try
      FRec.Add(IdC3, RootTypeIs(TC, 'TCycHub'));
      FRec.Add(IdC4, Length(PropsAt(TC, 'SelfMark')) = 1, 'count=' + IntToStr(Length(PropsAt(TC, 'SelfMark'))));
    finally
      TC.Free;
    end;

    // CASE D: depth cap
    var TD: TJSONValue:= Tree('Deep9.TDeep9_000');
    try
      FRec.Add(IdD1, RootTypeIs(TD, 'TDeep9_000'));
      FRec.Add(IdD2, FirstProp(TD, 'MarkNear') <> nil);
      FRec.Add(IdD3, FirstProp(TD, 'MarkFar') = nil);
    finally
      TD.Free;
    end;

    // CASE E: single-candidate ancestor in another namespace is refused
    var EdgeSole: string:= ReadEdge(Db, 'TVclSole9', 'TSoleAlias9');
    FRec.Add(IdE1, SameText(EdgeSole, '?|NULL'), 'edge=' + EdgeSole);
    var TE: TJSONValue:= Tree('Vcl.Sole9.TVclSole9');
    try
      FRec.Add(IdE2, RootTypeIs(TE, 'TVclSole9'));
      var SoleE: TJSONObject:= FirstProp(TE, 'SoleMark');
      FRec.Add(IdE3, SoleE = nil, 'type=' + Field(SoleE, 'type') + ' declared_in=' + Field(SoleE, 'declared_in'));
    finally
      TE.Free;
    end;
    var TE2: TJSONValue:= Tree('Vcl.SoleOk9.TVclSoleOk9');
    try
      var OkE: TJSONObject:= FirstProp(TE2, 'OkMark');
      FRec.Add(IdE4, (OkE <> nil) and SameText(Field(OkE, 'type'), 'TSoleOkMark9'), 'type=' + Field(OkE, 'type') + ' declared_in=' + Field(OkE, 'declared_in'));
    finally
      TE2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15ProptreeAncestorClimbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ProptreeAncestorClimbTest.T1S15AncestorClimbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15AncestorClimbCheck', [IdIndex, IdSanMid, IdSanRoot, IdA1, IdA2, IdA3, IdA4, IdA5, IdB1, IdB2, IdB3, IdB4, IdB5, IdC1, IdC2, IdC3, IdC4, IdD1, IdD2, IdD3, IdE1, IdE2, IdE3, IdE4]);
  TDUnitX.RegisterTestFixture(TDLT4fs15ProptreeAncestorClimbTest);

end.
