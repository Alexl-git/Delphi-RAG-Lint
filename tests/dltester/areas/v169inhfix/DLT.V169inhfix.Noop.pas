unit DLT.V169inhfix.Noop;

/// <summary>1.69 INHERIT-FIX (M2022 ACCEPT NO-GO 1): an unbound bare `inherited;` is not a reference to the
/// name it carries -- find-callers, usages and hanging-handler read it as 1.68.3 did (no row at all).</summary>
/// <remarks>INHERITED-EDGE (EXT169-PARSE) gives every bare `inherited;` a call ref named after the enclosing
/// method, receiver inherited, on the keyword, with no call_arg_counts row. When nothing binds it (the ancestor
/// chain has no such method, or the ancestor is not in this DB) the name-only readers took it as a caller of the
/// handler itself and 9 true hanging-handler findings vanished on M2022. The row stays (the resolver re-binds it
/// when an ancestor gains the method); the readers skip it. Fixture tests\fixtures\v169\inherit_noop.
/// Category v169inhfix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>Unbound vs bound bare `inherited;` through the index, find-callers, usages and hanging-handler.</summary>
  [TestFixture]
  [Category('v169inhfix')]
  TDLV169InhFixNoopTest = class
  strict private
    FFx: TC4Fx;
    FRc: Integer;
    FCalls: TTwinRows;
    FSrc: TArray<string>;
    FHits: TArray<TTwinFind>;
    function CallAt(const pMarker: string; out pRow: Integer): Boolean;
    function Show(pRow: Integer): string;
    function CallerListed(const pName, pMarker: string): Boolean;
    function HangingFor(const pQName: string): Boolean;
    function AllHits: string;
  public
    /// <summary>Indexes tests\fixtures\v169\inherit_noop once and runs lint-all for hanging-handler.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Instrument: the index ran and both bare-inherited call refs read back.</summary>
    [Test] procedure I1_Indexed;
    /// <summary>P1 (positive control): the bare inherited in TIhForm.BaseClick binds TIhBase.BaseClick, certain.</summary>
    [Test] procedure P1_BoundBindsAncestor;
    /// <summary>P2 (positive control): find-callers BaseClick lists the bound bare inherited site.</summary>
    [Test] procedure P2_BoundIsACaller;
    /// <summary>P3 (positive control): hanging-handler fires for the empty TIhForm.DeadClick.</summary>
    [Test] procedure P3_RuleFiresOnDeadHandler;
    /// <summary>X1: the bare inherited in TIhForm.HangClick stays unbound (no ancestor declares HangClick).</summary>
    [Test] procedure X1_NoopUnbound;
    /// <summary>X2: find-callers HangClick does not list the unbound bare inherited site.</summary>
    [Test] procedure X2_NoopIsNoCaller;
    /// <summary>X3: usages HangClick counts the declaration and no call.</summary>
    [Test] procedure X3_NoopIsNoUsage;
    /// <summary>X4: hanging-handler fires for TIhForm.HangClick (no .dfm binding, no caller).</summary>
    [Test] procedure X4_HangingHandlerFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  SQL_LIMIT_ALL = '0';
  CONF_CERTAIN = 'certain';
  RULE_HANGING = 'hanging-handler';
  FIXTURE_UNIT = 'uIhNoop.pas';
  MARK_BOUND = 'ih-bound';
  MARK_NOOP = 'ih-noop';

{ TDLV169InhFixNoopTest }

procedure TDLV169InhFixNoopTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169inhfix-noop');
  FFx.CopyFixture('tests\fixtures\v169\inherit_noop');
  FSrc:= TFile.ReadAllLines(FFx.P(FIXTURE_UNIT));
  FRc:= TTwinKit.Eng(FFx, ['index', FFx.Work, '--db', FFx.Db, '--library-db', 'none']).ExitCode;
  FCalls:= TTwinKit.Sql(FFx, FFx.Db,
    'SELECT r.start_line AS l, r.name_text AS n, COALESCE(r.receiver_text, '''') AS rt, COALESCE(t.qualified_name, '''') AS tgt, ' +
    'COALESCE(ce.confidence, '''') AS conf FROM refs r LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols t ON t.id = ce.target_symbol_id WHERE r.kind = ''call''', SQL_LIMIT_ALL);
  FHits:= TTwinKit.Lint(FFx, ['lint-all', '--db', FFx.Db, '--library-db', 'none', '--quiet', '--enable', RULE_HANGING,
    '--rule', RULE_HANGING]);
end;

procedure TDLV169InhFixNoopTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169InhFixNoopTest.CallAt(const pMarker: string; out pRow: Integer): Boolean;
begin
  var Rows:= FCalls.Idx(['l', IntToStr(TTwinKit.LineOf(FSrc, pMarker))]);
  Result:= Length(Rows) = 1;
  pRow:= if Result then Rows[0] else -1;
end;

function TDLV169InhFixNoopTest.Show(pRow: Integer): string;
begin
  if pRow < 0 then Exit('<no single call ref>');
  Result:= 'name=' + FCalls.Cell(pRow, 'n') + ' receiver=''' + FCalls.Cell(pRow, 'rt') + ''' target=''' +
    FCalls.Cell(pRow, 'tgt') + ''' conf=' + FCalls.Cell(pRow, 'conf');
end;

/// True when query find-callers pName names the fixture line that holds pMarker.
function TDLV169InhFixNoopTest.CallerListed(const pName, pMarker: string): Boolean;
begin
  var Out:= TTwinKit.Eng(FFx, ['query', 'find-callers', '--name', pName, '--db', FFx.Db]).StdOut;
  Result:= Out.Contains(FIXTURE_UNIT + ':' + IntToStr(TTwinKit.LineOf(FSrc, pMarker)) + ':');
end;

procedure TDLV169InhFixNoopTest.I1_Indexed;
var
  R: Integer;
begin
  Assert.AreEqual(0, FRc, 'index exit code');
  Assert.IsTrue(CallAt(MARK_BOUND, R) and CallAt(MARK_NOOP, R), 'both bare inherited call refs read back: ' +
    IntToStr(FCalls.Count) + ' call rows');
end;

procedure TDLV169InhFixNoopTest.P1_BoundBindsAncestor;
var
  R: Integer;
begin
  Assert.IsTrue(CallAt(MARK_BOUND, R), Show(-1));
  Assert.IsTrue((FCalls.Cell(R, 'n') = 'BaseClick') and (FCalls.Cell(R, 'rt') = 'inherited') and
    (FCalls.Cell(R, 'tgt') = 'uIhNoop.TIhBase.BaseClick') and (FCalls.Cell(R, 'conf') = CONF_CERTAIN), Show(R));
end;

procedure TDLV169InhFixNoopTest.P2_BoundIsACaller;
begin
  Assert.IsTrue(CallerListed('BaseClick', MARK_BOUND),'find-callers BaseClick misses the bound bare inherited');
end;

procedure TDLV169InhFixNoopTest.X1_NoopUnbound;
var
  R: Integer;
begin
  Assert.IsTrue(CallAt(MARK_NOOP, R), Show(-1));
  Assert.IsTrue((FCalls.Cell(R, 'n') = 'HangClick') and (FCalls.Cell(R, 'tgt') = ''), Show(R));
end;

procedure TDLV169InhFixNoopTest.X2_NoopIsNoCaller;
begin
  Assert.IsFalse(CallerListed('HangClick', MARK_NOOP), 'find-callers HangClick lists the no-op bare inherited');
end;

procedure TDLV169InhFixNoopTest.X3_NoopIsNoUsage;
begin
  var Out:= TTwinKit.Eng(FFx, ['usages', '--name', 'HangClick', '--db', FFx.Db]).StdOut;
  Assert.IsTrue(Out.Contains('declarations: 1') and Out.Contains('calls: 0 '), 'usages HangClick: ' + Out);
end;

function TDLV169InhFixNoopTest.HangingFor(const pQName: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in FHits do
    if (F.Rule = RULE_HANGING) and F.Msg.Contains(pQName + ' ') then Exit(True);
end;

function TDLV169InhFixNoopTest.AllHits: string;
begin
  Result:= '';
  for var F: TTwinFind in FHits do
    Result:= Result + F.Key + '; ';
end;

procedure TDLV169InhFixNoopTest.P3_RuleFiresOnDeadHandler;
begin
  Assert.IsTrue(HangingFor('TIhForm.DeadClick'), 'no hanging-handler finding for TIhForm.DeadClick; findings: ' + AllHits);
end;

procedure TDLV169InhFixNoopTest.X4_HangingHandlerFires;
begin
  Assert.IsTrue(HangingFor('TIhForm.HangClick'), 'no hanging-handler finding for TIhForm.HangClick; findings: ' + AllHits);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169InhFixNoopTest);

end.
