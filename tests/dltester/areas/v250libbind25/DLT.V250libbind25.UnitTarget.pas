unit DLT.V250libbind25.UnitTarget;

/// <summary>2.5 lane LIBBIND25: a `uses` entry binds to the file that IS the unit, never to a non-unit template of the
/// same name (JVCL devtools\JvExVCL\src\JvExControls.pas beside run\JvExControls.pas).</summary>
/// <remarks>The non-unit keeps its files row and stores no symbols (LIBNONUNIT25), so a uses row bound to it lost every
/// binding that goes through the uses graph. Fixtures are written by the tests: LbFoo.pas is a real unit under m_run\ and
/// a macro template under a_tpl\ (its path sorts first) or z_tpl\ (last); LbUser uses LbFoo, LbFoo uses LbDeep.
/// RED on 7741bd374: every case with the template first, the single template, the replaced unit and the readers.
/// Controls: two REAL units of one name keep the first path; the template last; real units with few or no symbols
/// (a failed parse stores none) stay targets, alone and beside a template. Category v250libbind25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The uses target and the calls behind it when a non-unit carries the unit's name.</summary>
  [TestFixture]
  [Category('v250libbind25')]
  TDLV250LibBind25UnitTarget = class
  strict private
    FWork: string;
    FDb  : string;
    procedure Put(const pRelative, pText: string);
    procedure PutUnits(const pTemplateDir: string; pTemplate, pReal: Boolean);
    procedure Index(const pWorkers: string);
    function Engine(const pArgs: array of string): string;
    function Target(const pUnit: string): string;
    function CallTarget(const pName: string): string;
    procedure AssertBoundToReal(const pWhat: string);
  public
    /// <summary>One empty scratch folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One full walk: the uses row and both calls go to the real unit.</summary>
    /// <param name="pTemplateDir">Folder of the template: a_tpl sorts before the real unit, z_tpl after it.</param>
    /// <param name="pWorkers">The --workers value.</param>
    [Test]
    [TestCase('template first, one worker', 'a_tpl,1')]
    [TestCase('template last, one worker (control)', 'z_tpl,1')]
    [TestCase('template first, four workers', 'a_tpl,4')]
    [TestCase('template last, four workers (control)', 'z_tpl,4')]
    procedure FullWalk(const pTemplateDir, pWorkers: string);
    /// <summary>The template is indexed first, the real unit arrives in an incremental run: the unresolved row binds.</summary>
    /// <param name="pTemplateDir">See FullWalk.</param>
    [Test]
    [TestCase('template first', 'a_tpl')]
    [TestCase('template last', 'z_tpl')]
    procedure RealUnitArrivesLater(const pTemplateDir: string);
    /// <summary>The real unit is indexed first, the template arrives in an incremental run: nothing moves.</summary>
    /// <param name="pTemplateDir">See FullWalk.</param>
    [Test]
    [TestCase('template first', 'a_tpl')]
    [TestCase('template last (control)', 'z_tpl')]
    procedure TemplateArrivesLater(const pTemplateDir: string);
    /// <summary>A template alone: the uses row is unresolved and the calls have no edge.</summary>
    [Test] procedure TemplateAloneIsUnresolved;
    /// <summary>A real unit whose file becomes a template: the incremental run unbinds the uses row.</summary>
    [Test] procedure UnitReplacedByTemplateUnbinds;
    /// <summary>Two real units of one name bind to the first path; a third in the folder of the unit that uses it wins (2.10).</summary>
    [Test] procedure TwoRealUnitsKeepFirstPath;
    /// <summary>A real unit that declares little or nothing is the target, alone and with a template whose path sorts first.</summary>
    /// <param name="pShape">The shape of the unit (SparseUnit).</param>
    /// <param name="pNoSymbols">'yes' = the file must store no symbols at all, which is what the case is about.</param>
    [Test]
    [TestCase('uses and initialization only', 'init,no')]
    [TestCase('empty unit', 'empty,no')]
    [TestCase('content behind an inactive IFDEF', 'ifdef,no')]
    [TestCase('failed parse, no symbols stored', 'broken,yes')]
    procedure SparseRealUnitIsTarget(const pShape, pNoSymbols: string);
    /// <summary>A real unit that turns into a template leaves no row behind: not its uses entries, not its literals.</summary>
    [Test]
    procedure TemplateKeepsNoOldRows;
    /// <summary>A skipped .dpk with a .dproj beside it is up to date on the second run, and is parsed once it becomes a
    /// real package; a changed .dproj beside a REAL package parses the package again (control).</summary>
    [Test]
    procedure NonUnitPackageIsUpToDate;
    /// <summary>`call-path --uses` walks through the real unit (the template uses nothing).</summary>
    [Test] procedure UsesPathGoesThroughRealUnit;
    /// <summary>A template alone is no indexed unit: `uses-audit` gives no verdict on it.</summary>
    [Test] procedure UsesAuditSkipsTemplate;
    /// <summary>A template alone is an external unit in `uses-report` and `deps-report`.</summary>
    [Test] procedure ReportsCallTemplateExternal;
    /// <summary>A template cannot prove that the used unit does not declare a name: the undecided call stays undecided.</summary>
    /// <remarks>Fixture tests\fixtures\v250acceptfollow25 (P1) plus a template of its missing unit.</remarks>
    [Test] procedure TemplateProvesNoAbsence;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  REAL_DIR  = 'm_run';
  FOO_FILE  = '\LbFoo.pas';
  REAL_FILE = REAL_DIR + FOO_FILE;
  NONE      = '-';
  MSG_LEN   = 1500;
  TEXT_TEMPLATE = 'unit %s;'#10#10'{$I jvcl.inc}'#10#10'WARNINGHEADER'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10 +
    'type'#10'  CONTROL_DECL_DEFAULT(SpeedButton)'#10#10'implementation'#10#10'CONTROL_IMPL_DEFAULT(SpeedButton)'#10#10'end.'#10;
  TEXT_REAL = 'unit LbFoo;'#10'interface'#10'uses LbDeep;'#10'type'#10'  TLbFoo = class'#10'  public'#10'    procedure Work(pA: Integer);'#10 +
    '  end;'#10'function LbFooMake(pA: Integer): TLbFoo;'#10'implementation'#10'procedure TLbFoo.Work(pA: Integer);'#10'begin'#10'  LbDeepGo;'#10'end;'#10 +
    'function LbFooMake(pA: Integer): TLbFoo;'#10'begin'#10'  Result:= TLbFoo.Create;'#10'end;'#10'end.'#10;
  TEXT_DEEP = 'unit LbDeep;'#10'interface'#10'procedure LbDeepGo;'#10'implementation'#10'procedure LbDeepGo;'#10'begin'#10 +
    'end;'#10'end.'#10;
  TEXT_USER = 'unit LbUser;'#10'interface'#10'uses LbFoo;'#10'procedure LbUserGo;'#10'implementation'#10'procedure LbUserGo;'#10 +
    'var F: TLbFoo;'#10'begin'#10'  F:= LbFooMake(1);'#10'  F.Work(2);'#10'end;'#10'end.'#10;

procedure TDLV250LibBind25UnitTarget.Setup;
begin
  FWork:= TDLWorkDir.New('v250libbind25');
  FDb  := TPath.Combine(FWork, 'lb.sqlite');
end;

procedure TDLV250LibBind25UnitTarget.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV250LibBind25UnitTarget.Put(const pRelative, pText: string);
begin
  var Path: string:= TPath.Combine(FWork, 'src\' + pRelative);
  TDirectory.CreateDirectory(ExtractFilePath(Path));
  TDLWorkDir.WriteAsciiCrlf(Path, pText);
end;

{ The user unit, the unit LbFoo uses, and the two files that carry the name LbFoo as asked. }
procedure TDLV250LibBind25UnitTarget.PutUnits(const pTemplateDir: string; pTemplate, pReal: Boolean);
begin
  Put('m_run\LbUser.pas', TEXT_USER);
  Put('m_run\LbDeep.pas', TEXT_DEEP);
  if pTemplate then Put(pTemplateDir + FOO_FILE, Format(TEXT_TEMPLATE, ['LbFoo']));
  if pReal then Put(REAL_FILE, TEXT_REAL);
end;

function TDLV250LibBind25UnitTarget.Engine(const pArgs: array of string): string;
begin
  var Run: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
  Result:= Run.StdOut + Run.StdErr;
end;

procedure TDLV250LibBind25UnitTarget.Index(const pWorkers: string);
begin
  var Run: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', FDb, '--workers', pWorkers], FWork);
  Assert.AreEqual(0, Run.ExitCode, 'index exit: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
end;

{ The target of the uses entry pUnit, as a path below src\; '-' = unresolved. }
function TDLV250LibBind25UnitTarget.Target(const pUnit: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT COALESCE(t.path, ''-'') AS p FROM unit_uses u ' +
    'LEFT JOIN files t ON t.id = u.target_file_id WHERE u.unit_name = ''' + pUnit + '''');
  Assert.AreEqual(1, R.RowCount, 'uses rows of ' + pUnit);
  Result:= R.Cell(0, 'p').Replace(TPath.Combine(FWork, 'src') + '\', '', [rfIgnoreCase]);
end;

{ `<target qname>|<confidence>` of the one call pName in LbUser, '-|-' without an edge. }
function TDLV250LibBind25UnitTarget.CallTarget(const pName: string): string;
begin
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT COALESCE(s.qualified_name, ''-'') AS q, COALESCE(ce.confidence, ''-'') AS c ' +
    'FROM refs r JOIN symbols e ON e.id = r.enclosing_symbol_id LEFT JOIN call_edges ce ON ce.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = ce.target_symbol_id WHERE r.kind = ''call'' AND e.name = ''LbUserGo'' AND r.name_text = ''' + pName + '''');
  Assert.AreEqual(1, R.RowCount, 'call refs of ' + pName);
  Result:= R.Cell(0, 'q') + '|' + R.Cell(0, 'c');
end;

procedure TDLV250LibBind25UnitTarget.AssertBoundToReal(const pWhat: string);
begin
  Assert.AreEqual(REAL_FILE, Target('LbFoo'), pWhat + ': uses target');
  Assert.AreEqual('LbFoo.LbFooMake|certain', CallTarget('LbFooMake'), pWhat);
  Assert.AreEqual('LbFoo.TLbFoo.Work|certain', CallTarget('Work'), pWhat);
end;

procedure TDLV250LibBind25UnitTarget.FullWalk(const pTemplateDir, pWorkers: string);
begin
  PutUnits(pTemplateDir, True, True);
  Index(pWorkers);
  AssertBoundToReal(pTemplateDir);
end;

procedure TDLV250LibBind25UnitTarget.RealUnitArrivesLater(const pTemplateDir: string);
begin
  PutUnits(pTemplateDir, True, False);
  Index('1');
  Assert.AreEqual(NONE, Target('LbFoo'), 'before the real unit');
  PutUnits(pTemplateDir, False, True);
  Index('1');
  AssertBoundToReal(pTemplateDir);
end;

procedure TDLV250LibBind25UnitTarget.TemplateArrivesLater(const pTemplateDir: string);
begin
  PutUnits(pTemplateDir, False, True);
  Index('1');
  AssertBoundToReal('before the template');
  PutUnits(pTemplateDir, True, False);
  Index('1');
  AssertBoundToReal(pTemplateDir);
end;

procedure TDLV250LibBind25UnitTarget.TemplateAloneIsUnresolved;
begin
  PutUnits('a_tpl', True, False);
  Index('1');
  Assert.AreEqual(NONE, Target('LbFoo'));
  Assert.AreEqual('-|-', CallTarget('LbFooMake'));
end;

procedure TDLV250LibBind25UnitTarget.UnitReplacedByTemplateUnbinds;
begin
  PutUnits('a_tpl', False, True);
  Index('1');
  AssertBoundToReal('the real unit');
  Put(REAL_FILE, Format(TEXT_TEMPLATE, ['LbFoo']));
  Index('1');
  Assert.AreEqual(NONE, Target('LbFoo'));
  Assert.AreEqual('-|-', CallTarget('LbFooMake'));
end;

procedure TDLV250LibBind25UnitTarget.TwoRealUnitsKeepFirstPath;
begin
  PutUnits('a_tpl', False, False);
  Put('a_one' + FOO_FILE, TEXT_REAL);
  Put('b_two' + FOO_FILE, TEXT_REAL);
  Index('1');
  Assert.AreEqual('a_one' + FOO_FILE, Target('LbFoo'), 'both elsewhere');
  Put(REAL_FILE, TEXT_REAL);
  Index('1');
  Assert.AreEqual(REAL_FILE, Target('LbFoo'), 'one beside the user');
end;

{ A real unit LbFoo of the shape pShape. }
function SparseUnit(const pShape: string): string;
begin
  if pShape = 'init' then
    Result:= 'unit LbFoo;'#10'interface'#10'uses LbDeep;'#10'implementation'#10'initialization'#10'  LbDeepGo;'#10'end.'#10
  else if pShape = 'empty' then
    Result:= 'unit LbFoo;'#10'interface'#10'implementation'#10'end.'#10
  else if pShape = 'ifdef' then
    Result:= 'unit LbFoo;'#10'interface'#10'{$IFDEF LB_NEVER}'#10'function LbFooMake(pA: Integer): Integer;'#10'{$ENDIF}'#10 +
      'implementation'#10'{$IFDEF LB_NEVER}'#10'function LbFooMake(pA: Integer): Integer;'#10'begin'#10'  Result:= pA;'#10'end;'#10'{$ENDIF}'#10'end.'#10
  else { as the head of JVCL tests\RxLib\Archive\JvResexp.pas, without its IFNDEF: under one the text is ignored since 2.14 }
    Result:= '{$I LbNone.inc}'#10'unit LbFoo;'#10#10'interface'#10#10 +
      '  ERROR! This unit is intended for Delphi 3.0 or higher only!'#10'  { Resource expert doesn''t work }'#10#10 +
      'uses'#10'  LbDeep;'#10#10'implementation'#10#10'end.'#10;
end;

procedure TDLV250LibBind25UnitTarget.SparseRealUnitIsTarget(const pShape, pNoSymbols: string);
begin
  PutUnits('a_tpl', False, False);
  Put(REAL_FILE, SparseUnit(pShape));
  Index('1');
  Assert.AreEqual(REAL_FILE, Target('LbFoo'), 'alone');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT COUNT(s.id) AS n FROM files f LEFT JOIN symbols s ON s.file_id = f.id ' +
    'WHERE f.path = ''' + TPath.Combine(FWork, 'src\' + REAL_FILE) + ''' COLLATE NOCASE');
  Assert.AreEqual(pNoSymbols = 'yes', R.Cell(0, 'n') = '0', 'symbols stored: ' + R.Cell(0, 'n'));
  PutUnits('a_tpl', True, False);
  Index('1');
  Assert.AreEqual(REAL_FILE, Target('LbFoo'), 'beside a template');
end;

procedure TDLV250LibBind25UnitTarget.TemplateKeepsNoOldRows;
const
  SQL_ROWS = 'SELECT (SELECT COUNT(*) FROM unit_uses u JOIN files f ON f.id = u.file_id WHERE f.path LIKE ''%\LbDeep.pas'') AS u, ' +
    '(SELECT COUNT(*) FROM string_literals l JOIN files f ON f.id = l.file_id WHERE f.path LIKE ''%\LbDeep.pas'') AS l';
begin
  Put('LbDeep.pas', 'unit LbDeep;'#10'interface'#10'uses LbOther;'#10'const LB_TEXT = ''lb deep literal'';'#10'implementation'#10'end.'#10);
  Index('1');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, SQL_ROWS);
  Assert.AreEqual('1|1', R.Cell(0, 'u') + '|' + R.Cell(0, 'l'), 'the real unit (control)');
  Put('LbDeep.pas', Format(TEXT_TEMPLATE, ['LbDeep']));
  Index('1');
  R:= TCR.Sql(FDb, FWork, SQL_ROWS);
  Assert.AreEqual('0|0', R.Cell(0, 'u') + '|' + R.Cell(0, 'l'), 'the template');
end;

{ The stored parse stamps are no proof (a skipped file prints NONUNIT, a parsed one its path): the run's own words are. }
procedure TDLV250LibBind25UnitTarget.NonUnitPackageIsUpToDate;
const
  DPROJ    = '<Project><PropertyGroup><DCC_Namespace>%s</DCC_Namespace></PropertyGroup></Project>'#10;
  REAL_DPK = 'package %s;'#10'requires rtl;'#10'end.'#10;

  function Run: string;
  begin
    Result:= Engine(['index', TPath.Combine(FWork, 'src'), '--db', FDb, '--workers', '1']);
  end;

begin
  Put('tpl\LbTpl.dpk', 'package %NAME%;'#10'<%%% START REQUIRES %%%>'#10'requires %NAME%;'#10'end.'#10);
  Put('tpl\LbTpl.dproj', Format(DPROJ, ['Vcl']));
  Put('pkg\LbPkg.dpk', Format(REAL_DPK, ['LbPkg']));
  Put('pkg\LbPkg.dproj', Format(DPROJ, ['Vcl']));
  Assert.IsTrue(Run.Contains('NONUNIT'), 'the template is a non-unit (control)');
  var Second: string:= Run;
  Assert.IsFalse(Second.Contains('NONUNIT') or Second.Contains('.dpk ->'), 'second run: ' + Copy(Second, 1, MSG_LEN));
  Put('pkg\LbPkg.dproj', Format(DPROJ, ['Vcl;Data']));
  var Third: string:= Run;
  Assert.IsTrue(Third.Contains('LbPkg.dpk ->'), 'changed .dproj of the real package: ' + Copy(Third, 1, MSG_LEN));
  Put('tpl\LbTpl.dpk', Format(REAL_DPK, ['LbTpl']));
  var Fourth: string:= Run;
  Assert.IsTrue(Fourth.Contains('LbTpl.dpk -> 1 symbols'), 'the template became a package: ' + Copy(Fourth, 1, MSG_LEN));
end;

procedure TDLV250LibBind25UnitTarget.UsesPathGoesThroughRealUnit;
begin
  PutUnits('a_tpl', True, True);
  Index('1');
  var Out: string:= Engine(['call-path', '--uses', '--from', 'LbUser', '--to', 'LbDeep', '--db', FDb]);
  Assert.IsTrue(TRegEx.IsMatch(Out, '(?s)LbUser.*LbFoo.*LbDeep') and not Out.Contains('no path'), Copy(Out, 1, MSG_LEN));
end;

procedure TDLV250LibBind25UnitTarget.UsesAuditSkipsTemplate;
begin
  PutUnits('a_tpl', True, False);
  Index('1');
  var UserPas: string:= TPath.Combine(FWork, 'src\m_run\LbUser.pas');
  var Alone: string:= Engine(['uses-audit', UserPas, '--db', FDb, '--format', 'json']);
  Assert.IsFalse(Alone.Contains('LbFoo'), 'template alone: ' + Copy(Alone, 1, MSG_LEN));
  { control: the audit does judge the entry once the real unit is indexed (used in the implementation only) }
  Put(REAL_FILE, TEXT_REAL);
  Index('1');
  var Real: string:= Engine(['uses-audit', UserPas, '--db', FDb, '--format', 'json']);
  Assert.IsTrue(Real.Contains('LbFoo'), 'real unit: ' + Copy(Real, 1, MSG_LEN));
end;

procedure TDLV250LibBind25UnitTarget.ReportsCallTemplateExternal;
begin
  PutUnits('a_tpl', True, False);
  Index('1');
  var Csv: string:= TPath.Combine(FWork, 'uses.csv');
  Engine(['uses-report', '--output', Csv, '--db', FDb, '--include-external', '--all-sources', '--name', 'LbUser']);
  var Rows: string:= TFile.ReadAllText(Csv);
  Assert.IsFalse(Rows.Contains('a_tpl'), 'uses-report: ' + Copy(Rows, 1, MSG_LEN));
  Assert.IsTrue(Rows.Contains('LbFoo'), 'uses-report names the external unit: ' + Copy(Rows, 1, MSG_LEN));
  var Deps: string:= Engine(['deps-report', '--db', FDb, '--all-sources', '--name', 'LbUser', '--format', 'json']);
  Assert.IsTrue(Deps.Contains('LbFoo') or Deps.Contains('lbfoo'), 'deps-report: ' + Copy(Deps, 1, MSG_LEN));
end;

procedure TDLV250LibBind25UnitTarget.TemplateProvesNoAbsence;
begin
  for var Name: string in ['AfMissing.pas', 'AfUsed.pas'] do
    Put(Name, TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\v250acceptfollow25\' + Name)).Replace(#13#10, #10));
  Put('Missing.Kit.pas', Format(TEXT_TEMPLATE, ['Missing.Kit']));
  Index('1');
  var R: TDLSqlResult:= TCR.Sql(FDb, FWork, 'SELECT COUNT(ce.ref_id) AS n, COUNT(r.id) AS c FROM refs r ' +
    'LEFT JOIN call_edges ce ON ce.ref_id = r.id WHERE r.kind = ''call'' AND r.name_text = ''Pick''');
  Assert.AreEqual('1', R.Cell(0, 'c'), 'Pick calls');
  Assert.AreEqual('0', R.Cell(0, 'n'), 'edges of the undecided Pick(1)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250LibBind25UnitTarget);

end.
