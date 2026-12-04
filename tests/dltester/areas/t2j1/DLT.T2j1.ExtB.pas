unit DLT.T2j1.ExtB;

/// <summary>Twins of run_v156_EXTB2_exc.ps1 (1.56 lane EXT-B2: data flows through raise and except handlers, read from data_flows through `sql --json` over tests\fixtures\v156-extb2) and run_v156_EXTC2_indirect.ps1 (lane EXT-C2: the indirect_edges table of method-pointer, event, callback-arg and dfm-event edges over tests\fixtures\v156-extc2).</summary>
/// <remarks>Same expectations as the runners. PARTIAL for EXTB2: its optional section O (-BaseExe, a comparison with an older engine) has no twin: the tester links the engine under test. The engine runs in-process; category t2j1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTB2_exc.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1ExtB2Test = class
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
    procedure J1ExtB2Check(const pId: string);
  end;

  /// <summary>run_v156_EXTC2_indirect.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1ExtC2Test = class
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
    procedure J1ExtC2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Engine,
  DLT.TwinKit;

const
  RowSql = 'SELECT s.name AS routine, d.dst_kind, d.dst_line, d.dst_col, d.dst_index, d.dst_name, d.dst_receiver, d.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local, d.cond, d.val_class FROM data_flows d JOIN symbols s ON s.id = d.symbol_id LIMIT 100000';
  EdgeSql = 'SELECT e.kind AS kind, COALESCE(c.qualified_name, '''') AS caller, t.qualified_name AS target, e.via_text AS via, COALESCE(bf.path, '''') AS bind_path, e.bind_line AS bind_line, e.bind_col AS bind_col, e.confidence AS confidence, COALESCE(r.kind, '''') AS ref_kind, COALESCE(r.name_text, '''') AS ref_name, COALESCE(r.start_line, 0) AS ref_line FROM indirect_edges e JOIN symbols t ON t.id = e.target_symbol_id LEFT JOIN symbols c ON c.id = e.caller_symbol_id LEFT JOIN refs r ON r.id = e.ref_id LEFT JOIN files bf ON bf.id = e.bind_file_id ORDER BY e.id';

/// <summary>The rows of pRows among the row numbers pIdx, as a new row set.</summary>
function Pick(const pRows: TTwinRows; const pIdx: TArray<Integer>): TTwinRows;
begin
  Result.Cols:= pRows.Cols;
  Result.Rows:= nil;
  for var I: Integer in pIdx do
    Result.Rows:= Result.Rows + [pRows.Rows[I]];
end;

procedure TDLT2j1ExtB2Test.SetupFixture;  // dl:ok duplicate-code@44c5 -- REVIEWED 2026-12-03 DTEST2j: the near-identical blocks are the twins of the runner Where-Object calls
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jextb2');
  var Mk: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    var Src: string:= Fx.P('src');
    Fx.CopyFixture('tests\fixtures\v156-extb2', 'src');
    var L: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, 'uExtB2.pas'));
    for var I: Integer:= 0 to High(L) do
    begin
      var H: TMatch:= TRegEx.Match(L[I], '\{ (M-[A-Z-]+) \}');
      if H.Success then
        Mk.AddOrSetValue(H.Groups[1].Value, I + 1);
    end;
    var Ln: TFunc<string, string>:= function(pM: string): string
      begin
        Result:= IntToStr(Mk[pM]);
      end;
    FRec.Add('markers', Mk.Count = 23, 'markers=' + IntToStr(Mk.Count));  // dl:ok large-magic-number@971d, magic-literal@971d -- REVIEWED 2026-12-03 DTEST2j: the row limit of the runner sql query; REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    var Db: string:= Fx.P('a.sqlite');
    FRec.Add('index', TTwinKit.Eng(Fx, ['index', Src, '--db', Db]).ExitCode = 0, 'index did not exit 0');
    var All: TTwinRows:= TTwinKit.Sql(Fx, Db, RowSql);
    FRec.Add('rows', All.Count > 0, 'rows=' + IntToStr(All.Count));
    var Rz: TTwinRows:= Pick(All, All.Idx(['dst_kind', 'raise']));
    var Ex: TTwinRows:= Pick(All, All.Idx(['src_kind', 'except']));
    var Of_: TFunc<string, TTwinRows>:= function(pName: string): TTwinRows
      begin
        Result:= Pick(All, All.OfRoutine('routine', pName));
      end;
    // R raise rows
    FRec.Add('R-RaiseArg', Of_('RaiseArg').Has(['dst_kind', 'raise', 'dst_line', Ln('M-RAISE'), 'dst_name', 'EProbe', 'dst_index', '0', 'dst_receiver', '', 'src_kind', 'param', 'src_index', '0', 'val_class', '', 'via_local', '0']), 'RaiseArg raise row');
    var T: TTwinRows:= Pick(Of_('RaiseFmt'), Of_('RaiseFmt').Idx(['dst_kind', 'raise', 'dst_line', Ln('M-FMT'), 'dst_name', 'EProbe', 'dst_index', '1']));
    FRec.Add('R-FmtStr', T.Has(['src_kind', 'param', 'src_index', '0', 'val_class', '']), 'the string param does not reach CreateFmt argument 1');
    FRec.Add('R-FmtInt', T.Has(['src_kind', 'param', 'src_index', '1', 'val_class', 'int']), 'the Integer param does not reach it as a value row');
    FRec.Add('R-Qualified', Of_('RaiseQualified').Has(['dst_kind', 'raise', 'dst_line', Ln('M-QUAL'), 'dst_name', 'EProbe', 'dst_receiver', 'uExtB2', 'dst_index', '0', 'src_kind', 'param']), 'qualified raise row');
    FRec.Add('R-Reraise', Of_('Reraise').Has(['dst_kind', 'raise', 'dst_line', Ln('M-RERAISE'), 'dst_name', '', 'dst_index', '-1', 'src_kind', 'except', 'src_name', 'EProbe', 'src_line', Ln('M-RE-ON')]), 'raise; in on E: EProbe');
    FRec.Add('R-Wrap', Of_('Wrap').Has(['dst_kind', 'raise', 'dst_line', Ln('M-WRAP'), 'dst_name', 'EOther', 'dst_index', '0', 'src_kind', 'except', 'src_name', 'EProbe', 'src_line', Ln('M-WRAP-ON')]), 'E.Message -> raise EOther.Create');
    FRec.Add('R-RaiseVar', Of_('RaiseVar').Has(['dst_kind', 'raise', 'dst_line', Ln('M-VAR'), 'dst_name', 'EProbe', 'dst_index', '-1', 'src_kind', 'except', 'src_name', 'EProbe', 'src_line', Ln('M-VAR-ON')]), 'raise E');
    FRec.Add('R-BareRaise', Of_('BareExcept').Has(['dst_kind', 'raise', 'dst_line', Ln('M-BARE-RAISE'), 'dst_index', '-1', 'src_kind', 'except', 'src_name', '', 'src_line', Ln('M-BARE')]), 'raise; in a bare except');
    // H handle rows
    FRec.Add('H-Log', Of_('HandleLog').Has(['dst_kind', 'arg', 'dst_name', 'Sink', 'dst_line', Ln('M-ON-SINK'), 'dst_index', '0', 'src_kind', 'except', 'src_name', 'EProbe', 'src_line', Ln('M-ON'), 'src_index', '-1', 'val_class', '', 'via_local', '0']), 'Sink(E.Message) arg row');
    FRec.Add('H-Result', Of_('HandleResult').Has(['dst_kind', 'result', 'src_kind', 'except', 'src_name', 'EOther', 'src_line', Ln('M-RES-ON'), 'via_local', '1']), 'Result through a local');
    FRec.Add('H-Bare', Of_('BareExcept').Has(['dst_kind', 'arg', 'dst_name', 'Sink', 'dst_line', Ln('M-BARE-SINK'), 'src_kind', 'except', 'src_name', '', 'src_line', Ln('M-BARE')]), 'ExceptObject in a bare except');
    var Nest: TTwinRows:= Pick(Of_('Nested'), Of_('Nested').Idx(['dst_kind', 'arg', 'src_kind', 'except']));
    FRec.Add('H-NestOuter', Nest.Has(['dst_line', Ln('M-OUTER-SINK'), 'src_name', 'EProbe', 'src_line', Ln('M-OUTER-ON')]), 'outer sink does not read the outer object');
    FRec.Add('H-NestInner', Nest.Has(['dst_line', Ln('M-INNER-SINK'), 'src_name', 'EOther', 'src_line', Ln('M-INNER-ON')]), 'inner sink does not read the inner object');
    // N negatives
    FRec.Add('N-NestShadow', not Nest.Has(['dst_line', Ln('M-INNER-SINK'), 'src_name', 'EProbe']), 'the inner sink reads the outer (shadowed) object');
    FRec.Add('N-NestOuter', not Nest.Has(['dst_line', Ln('M-OUTER-SINK'), 'src_name', 'EOther']), 'the outer sink reads the inner object');
    FRec.Add('N-Literal', not Rz.Has(['dst_line', Ln('M-LIT')]), 'a literal message makes a raise row');
    T:= Pick(Of_('Outside'), Of_('Outside').Idx(['dst_line', Ln('M-OUT')]));
    FRec.Add('N-OutsideCtl', T.Has(['src_kind', 'param', 'src_index', '0']), 'POSITIVE CONTROL: the parameter E does not reach the sink');
    FRec.Add('N-Outside', not T.Has(['src_kind', 'except']), 'a parameter named E outside a handler is an except source');
    T:= Pick(Of_('AfterHandler'), Of_('AfterHandler').Idx(['dst_line', Ln('M-AFTER')]));
    FRec.Add('N-AfterCtl', T.Has(['src_kind', 'param', 'src_index', '0', 'via_local', '1']), 'POSITIVE CONTROL: P does not reach the sink through the local E');
    FRec.Add('N-After', not T.Has(['src_kind', 'except']), 'the local E after the handler is an except source');
    T:= Pick(Of_('MemberNamedE'), Of_('MemberNamedE').Idx(['dst_line', Ln('M-MEMBER')]));
    FRec.Add('N-MemberCtl', T.Has(['src_kind', 'param', 'src_index', '0']), 'POSITIVE CONTROL: P does not reach the sink');
    FRec.Add('N-Member', not T.Has(['src_kind', 'except']), 'P.E in a handler is the handler object');
    // every raise row on a raise marker line; every except source on an on / except marker line
    var BadRz: Integer:= 0;
    for var I: Integer:= 0 to Rz.Count - 1 do
    begin
      var D: Integer:= StrToIntDef(Rz.Cell(I, 'dst_line'), -1);
      if not ((D = Mk['M-RAISE']) or (D = Mk['M-FMT']) or (D = Mk['M-QUAL']) or (D = Mk['M-RERAISE']) or (D = Mk['M-WRAP']) or (D = Mk['M-VAR']) or (D = Mk['M-BARE-RAISE'])) then  // dl:ok boolean-expression-complexity@921b -- REVIEWED 2026-12-03 DTEST2j: the runner check is one conjunction of column equalities; split would hide the 1:1 mapping
        Inc(BadRz);
    end;
    var BadEx: Integer:= 0;  // dl:ok duplicate-code@e3a9 -- REVIEWED 2026-12-03 DTEST2j: the near-identical blocks are the twins of the runner Where-Object calls
    for var I: Integer:= 0 to Ex.Count - 1 do
    begin
      var S: Integer:= StrToIntDef(Ex.Cell(I, 'src_line'), -1);
      if not ((S = Mk['M-ON']) or (S = Mk['M-RES-ON']) or (S = Mk['M-RE-ON']) or (S = Mk['M-WRAP-ON']) or (S = Mk['M-VAR-ON']) or (S = Mk['M-BARE']) or (S = Mk['M-OUTER-ON']) or (S = Mk['M-INNER-ON'])) then  // dl:ok boolean-expression-complexity@5c14 -- REVIEWED 2026-12-03 DTEST2j: the runner check is one conjunction of column equalities; split would hide the 1:1 mapping
        Inc(BadEx);
    end;
    FRec.Add('lines', (BadRz = 0) and (BadEx = 0) and (Rz.Count > 0) and (Ex.Count > 0), 'raise=' + IntToStr(Rz.Count) + ' except=' + IntToStr(Ex.Count) + ' off-marker raise=' + IntToStr(BadRz) + ' except=' + IntToStr(BadEx));
  finally
    Mk.Free;
    Fx.Free;
  end;
end;

procedure TDLT2j1ExtB2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1ExtB2Test.J1ExtB2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2j1ExtC2Test.SetupFixture;  // dl:ok cyclomatic-complexity@4495 -- REVIEWED 2026-12-03 DTEST2j: one linear fixture routine holding the runner checks one after the other, as the .ps1 does
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jextc2');
  try
    Fx.CopyFixture('tests\fixtures\v156-extc2');
    var Db: string:= Fx.Db;
    var Idx: TFunc<string>:=
      function: string
      begin
        SetEnvironmentVariable('DRAGLINT_INDIRECT_LOG', '1');
        try
          var R: TDLRunResult:= TTwinKit.Eng(Fx, ['index', Fx.Work, '--db', Db]);
          Result:= IntToStr(R.ExitCode) + '|' + R.Both;
        finally
          SetEnvironmentVariable('DRAGLINT_INDIRECT_LOG', nil);
        end;
      end;
    var Log1: string:= Idx();
    var Rc1: Integer:= StrToIntDef(Log1.Substring(0, Log1.IndexOf('|')), -1);
    var NFiles: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM files', '1000');
    var E: TTwinRows:= TTwinKit.Sql(Fx, Db, EdgeSql, '1000');
    FRec.Add('VAC-index', (Rc1 = 0) and (NFiles.Count = 1) and (StrToIntDef(NFiles.Cell(0, 'n'), 0) >= 4), 'rc ' + IntToStr(Rc1));  // dl:ok magic-literal@724b -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    FRec.Add('VAC-rows', E.Count > 0, 'rows=' + IntToStr(E.Count));
    FRec.Add('VAC-log', TRegEx.IsMatch(Log1, '(^|\n)indirect: method-pointer=\d+ event=\d+'), 'the pass printed no counters line');
    var Find: TFunc<string, string, string, TArray<Integer>>:=
      function(pKind, pCaller, pTarget: string): TArray<Integer>
      begin
        Result:= E.Idx(['kind', pKind, 'caller', pCaller, 'target', pTarget]);
      end;
    var M1: TArray<Integer>:= Find('method-pointer', 'uIndA.TEmitter.Fire', 'uIndA.TEmitter.HandleChange');
    FRec.Add('M1', Length(M1) = 1, 'n=' + IntToStr(Length(M1)));
    FRec.Add('M1-ref', (Length(M1) = 1) and (E.Cell(M1[0], 'ref_kind') = 'call') and (E.Cell(M1[0], 'ref_name') = 'FOnChange') and (E.Cell(M1[0], 'ref_line') = '69'), 'ref of the M1 edge');
    FRec.Add('M1-bind', (Length(M1) = 1) and E.Cell(M1[0], 'bind_path').EndsWith('uIndA.pas', True) and (E.Cell(M1[0], 'bind_line') = '60') and (E.Cell(M1[0], 'bind_col') = '15') and (E.Cell(M1[0], 'via') = 'FOnChange') and (E.Cell(M1[0], 'confidence') = 'resolved'), 'bind site of the M1 edge');  // dl:ok boolean-expression-complexity@b1c1 -- REVIEWED 2026-12-03 DTEST2j: the runner check is one conjunction of column equalities; split would hide the 1:1 mapping
    FRec.Add('M2', (Length(Find('method-pointer', 'uIndA.TEmitter.FireIdle', 'uIndA.TEmitter.HandleIdleA')) = 1) and (Length(Find('method-pointer', 'uIndA.TEmitter.FireIdle', 'uIndA.TEmitter.HandleIdleB')) = 1), 'two bindings of FOnIdle');
    FRec.Add('M3', Length(Find('method-pointer', 'uIndA.FirePlain', 'uIndA.PlainTarget')) = 1, 'GHook:= @PlainTarget');
    FRec.Add('M4', Length(E.Idx(['kind', 'method-pointer', 'caller', 'uIndA.TEmitter.Fire'])) = 1, 'Fire method-pointer edges: ' + IntToStr(Length(E.Idx(['kind', 'method-pointer', 'caller', 'uIndA.TEmitter.Fire']))));
    var E1: TArray<Integer>:= Find('event', 'uIndA.TEmitter.Fire', 'uIndB.TListener.HandleEvt');
    FRec.Add('E1', Length(E1) = 1, 'n=' + IntToStr(Length(E1)));
    FRec.Add('E1-bind', (Length(E1) = 1) and E.Cell(E1[0], 'bind_path').EndsWith('uIndB.pas', True) and (E.Cell(E1[0], 'bind_line') = '54') and (E.Cell(E1[0], 'via') = 'FEmitter.OnChange'), 'bind site of the E1 edge');
    var E2: TArray<Integer>:= Find('event', '', 'uIndForm.TIndForm.Button1Click');
    FRec.Add('E2', (Length(E2) = 1) and (E.Cell(E2[0], 'ref_kind') = '') and (E.Cell(E2[0], 'via') = 'Button2.OnClick'), 'n=' + IntToStr(Length(E2)));
    FRec.Add('T1', Length(Find('method-pointer', 'uIndA.UseCompare', 'uIndA.CmpAsc')) = 1, 'GCompare:= CmpAsc');
    FRec.Add('T2', Length(E.Idx(['target', 'uIndA.CountItems'])) = 0, 'GCount:= CountItems is a binding');
    FRec.Add('T2-unproven', TRegEx.IsMatch(Log1, '(^|\n)indirect: .* unproven=1 '), 'the paren-less call is not counted unproven');
    var C1: TArray<Integer>:= Find('callback-arg', 'uIndB.RunCb', 'uIndA.PlainOther');
    FRec.Add('C1', Length(C1) = 1, 'n=' + IntToStr(Length(C1)));
    var C2: Integer:= 0;
    for var I: Integer in Find('callback-arg', 'uIndB.RunCb', 'uIndA.PlainTarget') do
      if E.Cell(I, 'bind_line') = '41' then
        Inc(C2);
    FRec.Add('C2', C2 = 1, 'RunCb(@PlainTarget) line 41: n=' + IntToStr(C2));
    FRec.Add('C1-ref', (Length(C1) = 1) and (E.Cell(C1[0], 'ref_name') = 'ACb') and (E.Cell(C1[0], 'ref_line') = '30') and (E.Cell(C1[0], 'via') = 'ACb') and (E.Cell(C1[0], 'bind_line') = '40'), 'ref of the C1 edge');
    FRec.Add('C3', Length(E.Idx(['caller', 'uIndB.RunNoCall'])) = 0, 'RunNoCall is a caller');
    var P1: TArray<Integer>:= Find('callback-arg', 'uIndA.FirePlain', 'uIndA.PlainOther');
    FRec.Add('P1', (Length(P1) = 1) and (E.Cell(P1[0], 'ref_name') = 'GHook') and (E.Cell(P1[0], 'via') = 'ACb') and (E.Cell(P1[0], 'bind_line') = '65') and E.Cell(P1[0], 'bind_path').EndsWith('uIndB.pas', True), 'n=' + IntToStr(Length(P1)));
    var P2: Integer:= 0;
    for var I: Integer in Find('callback-arg', 'uIndB.RunCb', 'uIndA.PlainTarget') do
      if (E.Cell(I, 'bind_line') = '75') and (E.Cell(I, 'ref_name') = 'ACb') and (E.Cell(I, 'ref_line') = '30') then
        Inc(P2);
    FRec.Add('P2', P2 = 1, 'two hops: n=' + IntToStr(P2));
    var P3: Integer:= 0;
    for var I: Integer in E.Idx(['caller', '']) do
      if SameText(E.Cell(I, 'target'), 'uIndA.PlainOther') or SameText(E.Cell(I, 'target'), 'uIndA.PlainTarget') then
        Inc(P3);
    FRec.Add('P3', P3 = 0, 'stray no-call-site rows: ' + IntToStr(P3));
    var P4: Integer:= 0;
    for var I: Integer in E.Idx(['caller', 'uIndA.TEmitter.Fire']) do
      if E.Cell(I, 'target').StartsWith('uIndA.Plain', True) then
        Inc(P4);
    FRec.Add('P4', P4 = 0, 'copies leak into Fire: ' + IntToStr(P4));
    var D1: TArray<Integer>:= Find('dfm-event', '', 'uIndForm.TIndForm.Button1Click');
    FRec.Add('D1', (Length(D1) = 1) and E.Cell(D1[0], 'bind_path').EndsWith('uIndForm.dfm', True) and (E.Cell(D1[0], 'bind_line') = '16') and (E.Cell(D1[0], 'via') = 'Button1.OnClick') and (E.Cell(D1[0], 'confidence') = 'resolved'), 'n=' + IntToStr(Length(D1)));
    var D2: TArray<Integer>:= Find('dfm-event', '', 'uIndForm.TIndForm.FormCreate');
    FRec.Add('D2', (Length(D2) = 1) and (E.Cell(D2[0], 'via') = 'IndForm.OnCreate'), 'n=' + IntToStr(Length(D2)));
    var D3: TArray<Integer>:= Find('dfm-event', 'uIndForm.TIndPanel.Ping', 'uIndForm.TIndForm.PanelPing');
    FRec.Add('D3', (Length(D3) = 1) and (E.Cell(D3[0], 'confidence') = 'by-name') and (E.Cell(D3[0], 'ref_name') = 'FOnPing'), 'n=' + IntToStr(Length(D3)));
    var Never: Integer:= 0;
    for var I: Integer:= 0 to E.Count - 1 do
      if TRegEx.IsMatch(E.Cell(I, 'target'), '\.(NeverBound|NotAHandler|NotWired|Bind|Wire|Unwire)$', [roIgnoreCase]) then
        Inc(Never);
    FRec.Add('N1', Never = 0, 'never-bound targets: ' + IntToStr(Never));
    FRec.Add('N2', Length(E.Idx(['caller', 'uIndA.TEmitter.FireUnbound'])) = 0, 'FUnbound has an edge');
    var BadRef: Integer:= 0;
    var BadKind: Integer:= 0;
    var BadConf: Integer:= 0;
    var Keys: TArray<string>:= nil;
    for var I: Integer:= 0 to E.Count - 1 do
    begin
      if (E.Cell(I, 'ref_kind') <> '') and (E.Cell(I, 'ref_kind') <> 'call') then
        Inc(BadRef);
      if not TTwinKit.Has(['method-pointer', 'event', 'dfm-event', 'callback-arg'], E.Cell(I, 'kind')) then
        Inc(BadKind);
      if not TTwinKit.Has(['resolved', 'by-name'], E.Cell(I, 'confidence')) then
        Inc(BadConf);
      Keys:= Keys + [E.Cell(I, 'kind') + '|' + E.Cell(I, 'caller') + '|' + E.Cell(I, 'target') + '|' + E.Cell(I, 'bind_path') + '|' + E.Cell(I, 'bind_line') + '|' + E.Cell(I, 'bind_col') + '|' + E.Cell(I, 'ref_line')];
    end;
    FRec.Add('N3', BadRef = 0, 'ref_id that is not a call ref: ' + IntToStr(BadRef));
    FRec.Add('N4', (BadKind = 0) and (BadConf = 0), 'bad kind ' + IntToStr(BadKind) + ' bad confidence ' + IntToStr(BadConf));
    FRec.Add('N5', Length(TTwinKit.Dups(Keys)) = 0, 'duplicate rows: ' + TTwinKit.Join(TTwinKit.Dups(Keys)));
    // R1: a second run over a touched unit replaces the table
    var Before: TArray<string>:= nil;
    for var I: Integer:= 0 to E.Count - 1 do
      Before:= Before + [E.Cell(I, 'kind') + '|' + E.Cell(I, 'caller') + '|' + E.Cell(I, 'target') + '|' + E.Cell(I, 'bind_line') + '|' + E.Cell(I, 'ref_line')];
    TArray.Sort<string>(Before);
    var B: string:= Fx.P('uIndB.pas');
    TFile.AppendAllText(B, #13#10 + '{ touched }', TEncoding.ASCII);
    var Log2: string:= Idx();
    var E2b: TTwinRows:= TTwinKit.Sql(Fx, Db, EdgeSql, '1000');  // dl:ok duplicate-code@b8e9 -- REVIEWED 2026-12-03 DTEST2j: the near-identical blocks are the twins of the runner Where-Object calls
    var After: TArray<string>:= nil;
    for var I: Integer:= 0 to E2b.Count - 1 do
      After:= After + [E2b.Cell(I, 'kind') + '|' + E2b.Cell(I, 'caller') + '|' + E2b.Cell(I, 'target') + '|' + E2b.Cell(I, 'bind_line') + '|' + E2b.Cell(I, 'ref_line')];
    TArray.Sort<string>(After);
    FRec.Add('R1', Log2.StartsWith('0|') and (E2b.Count = E.Count) and (E.Count > 0) and (string.Join(';', Before) = string.Join(';', After)), 'rows ' + IntToStr(E.Count) + ' -> ' + IntToStr(E2b.Count));
  finally
    Fx.Free;
  end;
end;
procedure TDLT2j1ExtC2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1ExtC2Test.J1ExtC2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('J1ExtB2Check', ['markers', 'index', 'rows', 'R-RaiseArg', 'R-FmtStr', 'R-FmtInt', 'R-Qualified', 'R-Reraise', 'R-Wrap', 'R-RaiseVar', 'R-BareRaise', 'H-Log', 'H-Result', 'H-Bare', 'H-NestOuter', 'H-NestInner', 'N-NestShadow', 'N-NestOuter', 'N-Literal', 'N-OutsideCtl', 'N-Outside', 'N-AfterCtl', 'N-After', 'N-MemberCtl', 'N-Member', 'lines']);
  TC4Registry.Add('J1ExtC2Check', ['VAC-index', 'VAC-rows', 'VAC-log', 'M1', 'M1-ref', 'M1-bind', 'M2', 'M3', 'M4', 'E1', 'E1-bind', 'E2', 'T1', 'T2', 'T2-unproven', 'C1', 'C2', 'C1-ref', 'C3', 'P1', 'P2', 'P3', 'P4', 'D1', 'D2', 'D3', 'N1', 'N2', 'N3', 'N4', 'N5', 'R1']);
  TDUnitX.RegisterTestFixture(TDLT2j1ExtB2Test);
  TDUnitX.RegisterTestFixture(TDLT2j1ExtC2Test);

end.
