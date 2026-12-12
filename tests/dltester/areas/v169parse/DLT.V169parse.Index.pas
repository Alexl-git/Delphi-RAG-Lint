unit DLT.V169parse.Index;

/// <summary>1.69 EXT169-PARSE, index route: the block rows INHERITED-EDGE, PARAMCHAIN-LOCAL, COND-EXT-ENC and
/// FWREC-3 (.fmx files row) read back from a fresh folder index of the prep fixtures (engine in-process).</summary>
/// <remarks>Restates the checks of the prep runners run_v169_EXT_INHERITED_EDGE.ps1 (7 checks),
/// run_v169_EXT_PARAMCHAIN_LOCAL.ps1 (9) and run_v169_EXT_COND_EXT_ENC.ps1 (13) on branch lane/v169-ext-prep
/// (those runners stay there; no PowerShell test is added here). P* = positive controls green on 1.67/1.68,
/// X* = the contract (RED-1.67.txt). Design: C:\TEMP\claude\lanes\v169\EXT169-PARSE\DESIGN.md. Category v169parse.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>INHERITED-EDGE: a bare `inherited;` is a call of the overridden base method.</summary>
  [TestFixture]
  [Category('v169parse')]
  TDLV169ParseInheritedTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FCalls: TTwinRows;
    FSrc: TArray<string>;
    function CallAt(const pMarker: string; out pRow: Integer): Boolean;
    function Show(pRow: Integer): string;
  public
    /// <summary>Indexes tests\fixtures\v169\inherited_edge once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the index ran and call refs read back.</summary>
    [Test] procedure IE_I1_Indexed;
    /// <summary>P1: `inherited Foo;` -- receiver inherited, certain edge to TIeBase.Foo, edge_kind NULL.</summary>
    [Test] procedure IE_P1_NamedInherited;
    /// <summary>P2: a plain `Foo;` is not marked inherited and binds TIeDerived.Foo.</summary>
    [Test] procedure IE_P2_PlainCall;
    /// <summary>X1-X3: bare `inherited;` in TIeDerived.Bar -- call ref Bar, receiver inherited, certain edge to TIeBase.Bar, edge_kind NULL.</summary>
    [Test] procedure IE_X1_BareInherited;
  end;

  /// <summary>PARAMCHAIN-LOCAL: a member chain rooted at a local that aliases a parameter.</summary>
  [TestFixture]
  [Category('v169parse')]
  TDLV169ParseParamChainTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FFlows: TTwinRows;
    FHits: TArray<TTwinFind>;
    FSrc: TArray<string>;
    function RefRowsBad(const pMarker, pRoot: string): string;
    function HitCount(const pMarker: string): Integer;
  public
    /// <summary>Indexes tests\fixtures\v169\paramchain_local once and runs lint-all for taint-html-output.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: data_flows rows read back.</summary>
    [Test] procedure PC_I1_Indexed;
    /// <summary>P1: parameter-rooted ARequestInfo.Params.Values -- one ref Params and one ref Values at the member columns.</summary>
    [Test] procedure PC_P1_ParamRooted;
    /// <summary>P3: taint-html-output fires on the parameter-rooted line.</summary>
    [Test] procedure PC_P3_TaintOnParam;
    /// <summary>X1: LReq := ARequestInfo; LReq.Params.Values -- ref Params + ref Values rows.</summary>
    [Test] procedure PC_X1_LocalAlias;
    /// <summary>X2: var R := ARequestInfo; R.Params.Values -- ref Params + ref Values rows.</summary>
    [Test] procedure PC_X2_InlineAlias;
    /// <summary>X3: taint-html-output fires on the local-alias line.</summary>
    [Test] procedure PC_X3_TaintOnLocalAlias;
    /// <summary>X4: taint-html-output fires on the inline-alias line.</summary>
    /// <remarks>RED in this lane alone: the ref rows are there (X2), but the walker types the receiver from the
    /// local's declared type, and ar R := ARequestInfo has none until EXT169-RES-A's inline-init typing
    /// (TCallResolver.DecideInlineInitType, rows L-OPAQUE (a) + FACTS-REF-3) lands on lane/v169-ext.</remarks>
    [Test] procedure PC_X4_TaintOnInlineAlias;
  end;

  /// <summary>COND-EXT-ENC: a host whose include holds non-UTF-8 bytes is preprocessed, not indexed as raw text.</summary>
  [TestFixture]
  [Category('v169parse')]
  TDLV169ParseEncTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FLog: string;
    FRows: TTwinRows;
    function HostRow(const pLeaf: string): Integer;
  public
    /// <summary>Writes badopts.inc (0x81 / 0x8D) and HostAnsi.pas like the prep runner, then indexes the folder once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: three host units read back.</summary>
    [Test] procedure CE_I1_Indexed;
    /// <summary>P1 / P2: HostGood (ASCII include) and HostAnsi (0x81 in the host) are preprocessed: file_build row, only CA.</summary>
    [Test] procedure CE_P1_GoodHosts;
    /// <summary>X1-X5: HostBad -- file_build row, conditional opt_a, include row badopts.inc, pp_regions as HostGood, only CA.</summary>
    [Test] procedure CE_X1_BadHostPreprocessed;
    /// <summary>X6: the index log names no PREPROCESS FALLBACK.</summary>
    [Test] procedure CE_X6_NoFallback;
  end;

  /// <summary>FWREC-3 (.fmx half): a folder index gives the .fmx a files row and dfm_objects.</summary>
  [TestFixture]
  [Category('v169parse')]
  TDLV169ParseFmxTest = class
  public
    /// <summary>P1: uFwVcl.dfm has dfm_objects; X1: uFwFmx.fmx has a files row and dfm_objects FwFmxForm + Button1.</summary>
    [Test] procedure FW_X3_FmxIndexed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  SQL_LIMIT_ALL = '0';
  CONF_CERTAIN = 'certain';
  RECV_INHERITED = 'inherited';
  MEMBER_GAP = 8;  // `.Params.` -- the Values column is 8 characters after the Params column

function IndexFolder(pFx: TC4Fx; out pLog: string): Integer;
begin
  var R:= TTwinKit.Eng(pFx, ['index', pFx.Work, '--db', pFx.Db, '--library-db', 'none']);
  pLog:= R.StdOut + sLineBreak + R.StdErr;
  Result:= R.ExitCode;
end;

{ TDLV169ParseInheritedTest }

procedure TDLV169ParseInheritedTest.SetupFixture;
var
  Log: string;
begin
  FFx:= TC4Fx.Create('v169parse-inh');
  FFx.CopyFixture('tests\fixtures\v169\inherited_edge');
  FSrc:= TFile.ReadAllLines(FFx.P('uInhEdge.pas'));
  FRc:= IndexFolder(FFx, Log);
  FCalls:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.name_text AS n, COALESCE(r.receiver_text, '''') AS rt, COALESCE(t.qualified_name, '''') AS tgt, ' +
    'COALESCE(ce.confidence, '''') AS conf, COALESCE(ce.edge_kind, '''') AS ek FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = ce.target_symbol_id WHERE r.kind = ''call''', SQL_LIMIT_ALL);
end;

procedure TDLV169ParseInheritedTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ParseInheritedTest.CallAt(const pMarker: string; out pRow: Integer): Boolean;
begin
  var Rows:= FCalls.Idx(['l', IntToStr(TTwinKit.LineOf(FSrc, pMarker))]);
  Result:= Length(Rows) = 1;
  pRow:= if Result then Rows[0] else -1;
end;

function TDLV169ParseInheritedTest.Show(pRow: Integer): string;
begin
  if pRow < 0 then Exit('<no single call ref>');
  Result:= 'name=' + FCalls.Cell(pRow, 'n') + ' receiver=''' + FCalls.Cell(pRow, 'rt') + ''' target=''' + FCalls.Cell(pRow, 'tgt') +
    ''' conf=' + FCalls.Cell(pRow, 'conf') + ' edge_kind=''' + FCalls.Cell(pRow, 'ek') + '''';
end;

procedure TDLV169ParseInheritedTest.IE_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.IsTrue(FCalls.Count >= 2, 'call refs read back: ' + IntToStr(FCalls.Count));
end;

procedure TDLV169ParseInheritedTest.IE_P1_NamedInherited;
var
  R: Integer;
begin
  Assert.IsTrue(CallAt('ie-named', R), Show(-1));
  Assert.IsTrue((FCalls.Cell(R, 'rt') = RECV_INHERITED) and (FCalls.Cell(R, 'tgt') = 'uInhEdge.TIeBase.Foo') and
    (FCalls.Cell(R, 'conf') = CONF_CERTAIN) and (FCalls.Cell(R, 'ek') = ''), Show(R));
end;

procedure TDLV169ParseInheritedTest.IE_P2_PlainCall;
var
  R: Integer;
begin
  Assert.IsTrue(CallAt('ie-plain', R), Show(-1));
  Assert.IsTrue((FCalls.Cell(R, 'rt') <> RECV_INHERITED) and (FCalls.Cell(R, 'tgt') = 'uInhEdge.TIeDerived.Foo'), Show(R));
end;

procedure TDLV169ParseInheritedTest.IE_X1_BareInherited;
var
  R: Integer;
begin
  Assert.IsTrue(CallAt('ie-bare', R), 'X1 no single call ref at the bare inherited: ' + Show(-1));
  Assert.AreEqual('Bar', FCalls.Cell(R, 'n'), 'X1 ref name: ' + Show(R));
  Assert.AreEqual(RECV_INHERITED, FCalls.Cell(R, 'rt'), 'X2 receiver: ' + Show(R));
  Assert.IsTrue((FCalls.Cell(R, 'tgt') = 'uInhEdge.TIeBase.Bar') and (FCalls.Cell(R, 'conf') = CONF_CERTAIN) and
    (FCalls.Cell(R, 'ek') = ''), 'X3 edge: ' + Show(R));
end;

{ TDLV169ParseParamChainTest }

procedure TDLV169ParseParamChainTest.SetupFixture;
var
  Log: string;
begin
  FFx:= TC4Fx.Create('v169parse-pcl');
  FFx.CopyFixture('tests\fixtures\v169\paramchain_local');
  FSrc:= TFile.ReadAllLines(FFx.P('uPcLocal.pas'));
  FRc:= IndexFolder(FFx, Log);
  FFlows:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT dst_line, src_kind, src_line, src_col, src_name, via_local FROM data_flows WHERE val_class = ''''', SQL_LIMIT_ALL);
  FHits:= TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--quiet', '--enable', 'taint-html-output',
    '--rule', 'taint-html-output']);
end;

procedure TDLV169ParseParamChainTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

{ '' when the marker line has exactly one ref Params row and one ref Values row at the member columns of
  `<pRoot>.Params.Values`; else what is missing (the runner's RefRowsOk). }
function TDLV169ParseParamChainTest.RefRowsBad(const pMarker, pRoot: string): string;
begin
  Result:= '';
  var Ln:= TTwinKit.LineOf(FSrc, pMarker);
  if Ln = 0 then Exit('marker ' + pMarker + ' not in the fixture');
  var Base:= FSrc[Ln - 1].IndexOf(pRoot + '.Params.Values') + 1;
  for var M: string in ['Params', 'Values'] do
  begin
    var Want:= if M = 'Params' then Base + pRoot.Length + 1 else Base + pRoot.Length + MEMBER_GAP;
    var Rows:= FFlows.Idx(['dst_line', IntToStr(Ln), 'src_kind', 'ref', 'src_name', M]);
    if not ((Length(Rows) = 1) and (FFlows.Cell(Rows[0], 'src_line') = IntToStr(Ln)) and (FFlows.Cell(Rows[0], 'src_col') = IntToStr(Want))) then
      Result:= Result + M + '@' + IntToStr(Ln) + ':' + IntToStr(Want) + ' rows=' + IntToStr(Length(Rows)) + '; ';
  end;
end;

function TDLV169ParseParamChainTest.HitCount(const pMarker: string): Integer;
begin
  Result:= Length(TTwinKit.At(FHits, 'taint-html-output', TTwinKit.LineOf(FSrc, pMarker)));
end;

procedure TDLV169ParseParamChainTest.PC_I1_Indexed;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.IsTrue(FFlows.Count > 0, 'no data_flows rows');
end;

procedure TDLV169ParseParamChainTest.PC_P1_ParamRooted;
begin
  var Bad:= RefRowsBad('pl-param', 'ARequestInfo');
  Assert.IsTrue(Bad = '', 'missing: ' + Bad);
end;

procedure TDLV169ParseParamChainTest.PC_P3_TaintOnParam;
begin
  Assert.AreEqual(1, HitCount('pl-param'), 'taint-html-output hits on pl-param');
end;

procedure TDLV169ParseParamChainTest.PC_X1_LocalAlias;
begin
  var Bad:= RefRowsBad('pl-local', 'LReq');
  Assert.IsTrue(Bad = '', 'missing: ' + Bad);
end;

procedure TDLV169ParseParamChainTest.PC_X2_InlineAlias;
begin
  var Bad:= RefRowsBad('pl-inline', 'R');
  Assert.IsTrue(Bad = '', 'missing: ' + Bad);
end;

procedure TDLV169ParseParamChainTest.PC_X3_TaintOnLocalAlias;
begin
  Assert.AreEqual(1, HitCount('pl-local'), 'X3 taint-html-output hits on pl-local');
end;

procedure TDLV169ParseParamChainTest.PC_X4_TaintOnInlineAlias;
begin
  Assert.AreEqual(1, HitCount('pl-inline'), 'X4 taint-html-output hits on pl-inline (needs EXT169-RES-A inline-init typing)');
end;

{ TDLV169ParseEncTest }

procedure TDLV169ParseEncTest.SetupFixture;
const
  BAD_1 = $81;
  BAD_2 = $8D;
  MARK = '{ X Y }';
  ANSI_TAG = ') Q';
  BRACE = '{';
begin
  FFx:= TC4Fx.Create('v169parse-enc');
  FFx.CopyFixture('tests\fixtures\v169\cond_ext_enc');
  // badopts.inc = goodopts.inc with the X and the Y of its MARK comment turned into 0x81 / 0x8D
  var Inc:= FFx.Bytes('goodopts.inc');
  var At:= TEncoding.ASCII.GetString(Inc).IndexOf(MARK);
  Inc[At + 2]:= BAD_1;
  Inc[At + 4]:= BAD_2;
  TFile.WriteAllBytes(FFx.P('badopts.inc'), Inc);
  { HostAnsi.pas = HostGood.pas without the include, 0x81 in its first comment }
  { the directive texts are built from BRACE + the rest so no tool reads a directive inside this unit's string literals }
  var Ha:= FFx.Text('HostGood.pas').Replace('unit HostGood;', 'unit HostAnsi;').Replace(BRACE + '$I goodopts.inc}', BRACE + '$DEFINE OPT_A}')
    .Replace('(1.69 block, PARSE)', '(1.69 block, PARSE) Q');
  var Hb:= TEncoding.ASCII.GetBytes(Ha);
  Hb[Ha.IndexOf(ANSI_TAG) + 2]:= BAD_1;
  TFile.WriteAllBytes(FFx.P('HostAnsi.pas'), Hb);
  FRc:= IndexFolder(FFx, FLog);
  FRows:= TTwinKit.Sql(FFx, FFx.Db, 'SELECT lower(f.path) AS p, ' +
    '(SELECT count(*) FROM file_build b WHERE b.file_id = f.id) AS fb, ' +
    '(SELECT COALESCE(group_concat(c.symbol), '''') FROM file_conditionals c WHERE c.file_id = f.id) AS fc, ' +
    '(SELECT count(*) FROM pp_regions r WHERE r.file_id = f.id) AS ppr, ' +
    '(SELECT COALESCE(group_concat(lower(i.inc_path)), '''') FROM file_includes i WHERE i.file_id = f.id) AS inc, ' +
    '(SELECT COALESCE(group_concat(s.name), '''') FROM (SELECT name FROM symbols s WHERE s.file_id = f.id AND s.kind = ''const'' ORDER BY name) s) AS consts ' +
    'FROM files f WHERE lower(f.path) LIKE ''%.pas''', SQL_LIMIT_ALL);
end;

procedure TDLV169ParseEncTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169ParseEncTest.HostRow(const pLeaf: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to FRows.Count - 1 do
    if FRows.Cell(I, 'p').EndsWith('\' + LowerCase(pLeaf)) then Exit(I);
end;

procedure TDLV169ParseEncTest.CE_I1_Indexed;
const
  HOSTS = 3;
begin
  Assert.AreEqual(0, FRc, 'index exit code: ' + FLog);
  Assert.AreEqual(HOSTS, FRows.Count, 'host units read back');
end;

procedure TDLV169ParseEncTest.CE_P1_GoodHosts;
begin
  for var Leaf: string in ['HostGood.pas', 'HostAnsi.pas'] do
  begin
    var R:= HostRow(Leaf);
    Assert.IsTrue(R >= 0, Leaf + ' not indexed');
    Assert.AreEqual('1', FRows.Cell(R, 'fb'), Leaf + ' file_build');
    Assert.AreEqual('CA', FRows.Cell(R, 'consts'), Leaf + ' consts');
  end;
end;

procedure TDLV169ParseEncTest.CE_X1_BadHostPreprocessed;
begin
  var B:= HostRow('HostBad.pas');
  var G:= HostRow('HostGood.pas');
  Assert.IsTrue((B >= 0) and (G >= 0), 'HostBad / HostGood not indexed');
  Assert.AreEqual('1', FRows.Cell(B, 'fb'), 'X1 file_build');
  Assert.AreEqual('opt_a', FRows.Cell(B, 'fc'), 'X2 file_conditionals');
  Assert.IsTrue(FRows.Cell(B, 'inc').EndsWith('\badopts.inc'), 'X3 file_includes: ' + FRows.Cell(B, 'inc'));
  Assert.AreEqual(FRows.Cell(G, 'ppr'), FRows.Cell(B, 'ppr'), 'X4 pp_regions as HostGood');
  Assert.AreEqual('CA', FRows.Cell(B, 'consts'), 'X5 only the active branch (CA), not the raw first branch (CB)');
end;

procedure TDLV169ParseEncTest.CE_X6_NoFallback;
begin
  Assert.IsFalse(FLog.Contains('PREPROCESS FALLBACK'), 'X6 index log names a PREPROCESS FALLBACK');
end;

{ TDLV169ParseFmxTest }

procedure TDLV169ParseFmxTest.FW_X3_FmxIndexed;
var
  Log: string;
begin
  var Fx:= TC4Fx.Create('v169parse-fmx');
  try
    Fx.CopyFixture('tests\fixtures\v169\fwrec_3');
    Assert.AreEqual(0, IndexFolder(Fx, Log), 'index exit code: ' + Log);
    var Rows:= TTwinKit.Sql(Fx, Fx.Db, 'SELECT lower(f.path) AS p, o.name AS n, o.class_name AS c FROM files f ' +
      'LEFT JOIN dfm_objects o ON o.file_id = f.id WHERE lower(f.path) LIKE ''%.dfm'' OR lower(f.path) LIKE ''%.fmx''', SQL_LIMIT_ALL);
    var Vcl:= 0;
    var FmxForm:= False;
    var FmxBtn:= False;
    for var I: Integer:= 0 to Rows.Count - 1 do
    begin
      if Rows.Cell(I, 'p').EndsWith('ufwvcl.dfm') and (Rows.Cell(I, 'n') <> '') then Inc(Vcl);
      if Rows.Cell(I, 'p').EndsWith('ufwfmx.fmx') then
      begin
        if (Rows.Cell(I, 'n') = 'FwFmxForm') and (Rows.Cell(I, 'c') = 'TFwFmxForm') then FmxForm:= True;
        if (Rows.Cell(I, 'n') = 'Button1') and (Rows.Cell(I, 'c') = 'TButton') then FmxBtn:= True;
      end;
    end;
    Assert.IsTrue(Vcl >= 2, 'P1 uFwVcl.dfm dfm_objects: ' + IntToStr(Vcl));
    Assert.IsTrue(FmxForm and FmxBtn, 'X1 uFwFmx.fmx files row + dfm_objects FwFmxForm:TFwFmxForm, Button1:TButton');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ParseInheritedTest);
  TDUnitX.RegisterTestFixture(TDLV169ParseParamChainTest);
  TDUnitX.RegisterTestFixture(TDLV169ParseEncTest);
  TDUnitX.RegisterTestFixture(TDLV169ParseFmxTest);

end.
