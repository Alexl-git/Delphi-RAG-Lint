unit DLT.V260intorm26.Together;

/// <summary>2.6 INTORM26: what the ORM lanes promise together. A domain set by hand on an imported column stays through
/// repo import-fields, so its saved --domain-bind keeps working; a refresh that does take a bound domain away says so; the
/// 2.5 DATE save form and a binding meet in one save region; a kept region 9 names the option that keeps its calls.</summary>
/// <remarks>Category v260intorm26. The import tests run the in-process engine with the real dl-data-fake.exe (fixture
/// FIELDMETA: UNIT_PRICE_2 is a DOUBLE, STAMP a TIMESTAMP WITH TIME ZONE, NAME a VARCHAR(40)); the others run the engine exe.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260ormbind26.Common;

type
  /// <summary>Bound domains against repo import-fields.</summary>
  [TestFixture]
  [Category('v260intorm26')]
  TDLV260IntOrmImport = class
  strict private
    FWork: string;
    FOldHome: string;
    FConn: string;
    function Run(const pArgs: TArray<string>; const pWhat: string): string;
    function Import(const pRepo: string; const pMore: TArray<string>): string;
    function BoundRepo(const pName, pField, pDomain, pType, pBind: string): string;  // dl:ok primitive-obsession@d781 -- REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter
    function DomainOf(const pRepo, pField: string): string;
    function GeneratedClass(const pRepo: string; const pMore: TArray<string>): string;
  public
    /// <summary>Stages the fake module beside a scratch engine home.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the engine home.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on the merged lanes: a DOUBLE column with a hand-set, bound domain keeps DOMAIN_NAME through a second
    /// import, the import plans no change, and gen-orm without an option still writes the bound type.</summary>
    [Test] procedure BoundDurationSurvivesImport;
    /// <summary>RED on the merged lanes: the same for a TIMESTAMP WITH TIME ZONE column.</summary>
    [Test] procedure BoundInstantSurvivesImport;
    /// <summary>A domain whose type is not the measured type any more is taken away, as before, and the warning
    /// W_DOMAIN_CHANGED names the column, the domain and the binding.</summary>
    [Test] procedure MisfitDomainIsClearedAndNamed;
    /// <summary>Control: an import without a hand-set domain gives no such warning and no DOMAIN_NAME.</summary>
    [Test] procedure ControlNoDomainNoWarning;
  end;

  /// <summary>Bound domains against refresh-schema, the DATE save form and a region 9 without a hash.</summary>
  [TestFixture]
  [Category('v260intorm26')]
  TDLV260IntOrmUnits = class
  strict private
    FRig: TBindRig;
    FSetupError: string;
    procedure Ready;
  public
    /// <summary>Seeds fixture\int.sql and generates the units of table XINT26 with four bindings.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>RED on the merged lanes: refresh-schema from a script in which SPENT no longer uses its bound domain warns
    /// W_DOMAIN_CHANGED with column, domain and binding; control: FREE26 loses a domain without a binding and is not named.
    /// Afterwards update-orm refuses the unit, so the type is never dropped silently.</summary>
    [Test] procedure RefreshWarnsAboutABoundDomain;
    /// <summary>A bound DATE column is saved through .Value (2.5) from its stored property (2.6); control: a DATE column
    /// without a domain is saved through .Value too.</summary>
    [Test] procedure BoundDateKeepsTheValueForm;
    /// <summary>A region 9 without a hash that calls the save routine of a domain nobody declares: its REFUSED line names
    /// --domain-bind with the domain and the routine, not --overwrite-edited; the unit is unchanged.</summary>
    [Test] procedure KeptRegionNamesTheDomainOption;
    /// <summary>RED on the merged lanes: 'fFREE26:= FREE26;' in the region 4 of an older unit (a copy inside a with block) is no
    /// reset function of an undeclared binding, so the unit is regenerated. Control: a unit made with a reset function that was not saved is refused.</summary>
    [Test] procedure CopyInAWithBlockIsNoReset;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Variants, System.RegularExpressions, Winapi.Windows, FireDAC.Comp.Client,
  FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.Phys.SQLite, FireDAC.DApt, DLT.Engine, DLT.Paths, DLT.Process, DLT.Temp;

const
  AREA = 'v260intorm26';
  FAKE_EXE = 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  W_CHANGED = 'W_DOMAIN_CHANGED';
  NO_CHANGES = '"changes":[]';
  F_DOUBLE = 'UNIT_PRICE_2';
  F_INSTANT = 'STAMP';
  F_TEXT = 'NAME';
  D_SPAN = 'D_I_SPAN';
  D_INST = 'D_I_INST';
  D_OLD = 'D_I_OLD';
  T_DOUBLE = '27, 0, 8';
  T_INSTANT = '29, 0, 12';
  SPAN_KEYS = 'type=System.TimeSpan.TTimeSpan;read=uBindFx.DaysToSpan;write=uBindFx.SpanToDays;same=uBindFx.SameSpan';
  DAY_KEYS = 'type=uBindDay.TDayNo;read=uBindDay.DateToDay;write=uBindDay.DayToDate;same=uBindDay.SameDay';
  RESET_KEYS = 'reset=uBindFx.NoInstant';
  S_PAS = '\srv\uXINT26_SERVER.PAS';
  B_SPENT = 'D_I_SPENT:' + SPAN_KEYS;
  B_AMT = 'D_I_AMT:save=uBindFx.SaveDays';

function OpenRepo(const pFile: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  Result.DriverName:= 'SQLite';
  Result.Params.Values['Database']:= pFile;
  Result.LoginPrompt:= False;
  Result.Open;
end;

{ TDLV260IntOrmImport }

procedure TDLV260IntOrmImport.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir(AREA, 'work');
  var Home: string:= TPath.Combine(TDLTemp.NewTestDir(AREA, 'home'), 'drag-lint.exe');
  var Modules: string:= TPath.Combine(ExtractFilePath(Home), 'modules');
  TDirectory.CreateDirectory(Modules);
  TFile.Copy(TDLPaths.Repo(FAKE_EXE), TPath.Combine(Modules, 'dl-data-fake.exe'), True);
  FOldHome:= TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(Home);
  SetEnvironmentVariable(PChar(LAYOUT_ENV), 'v1');
  FConn:= TPath.Combine(FWork, 'fake.json');
  TFile.WriteAllText(FConn, '{"meta_fixture": true}', TEncoding.ASCII);
end;

procedure TDLV260IntOrmImport.TearDownFixture;
begin
  SetEnvironmentVariable(PChar(LAYOUT_ENV), nil);
  TDLEngine.SetEngineHome(FOldHome);
end;

function TDLV260IntOrmImport.Run(const pArgs: TArray<string>; const pWhat: string): string;
begin
  var R: TDLRunResult:= TDLEngine.RunInProc(pArgs, FWork);
  Result:= R.StdOut + R.StdErr + R.Escaped;
  Assert.AreEqual(0, R.ExitCode, pWhat + ': ' + Result);
end;

function TDLV260IntOrmImport.Import(const pRepo: string; const pMore: TArray<string>): string;
begin
  Result:= Run(['repo', 'import-fields', '--kind', 'fake', '--conn-file', FConn, '--table', 'FIELDMETA', '--repo', pRepo] + pMore,
    'import-fields');
end;

{ an imported repository in which pField got the domain pDomain (type / subtype / length pType) by hand, bound with --save }
function TDLV260IntOrmImport.BoundRepo(const pName, pField, pDomain, pType, pBind: string): string;
begin
  Result:= TPath.Combine(FWork, pName + '.sqlite');
  Run(['repo', 'init', '--repo', Result], 'repo init');  // dl:ok function-result-ignored@01f6 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  Import(Result, ['--apply']);  // dl:ok function-result-ignored@d729 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  var Conn: TFDConnection:= OpenRepo(Result);
  try
    Conn.ExecSQL('INSERT INTO DL_DOMAINS (DOMAIN_NAME, FIELD_TYPE, FIELD_SUBTYPE, FIELD_LENGTH, FIELD_SCALE, FIELD_PRECISION, ' +
      'NULL_FLAG) VALUES (:D, ' + pType + ', 0, 0, 0)', [pDomain]);
    Conn.ExecSQL('UPDATE DL_FIELDS_INFO SET DOMAIN_NAME = :D WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = :F', [pDomain, pField]);
  finally
    Conn.Free;
  end;
  GeneratedClass(Result, ['--domain-bind', pDomain + ':' + pBind, '--save']);  // dl:ok function-result-ignored@0077 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
end;

function TDLV260IntOrmImport.DomainOf(const pRepo, pField: string): string;  // dl:ok method-could-be-static@27cc -- REVIEWED 2026-12-24 SELFLZ26: helper of a DUnitX fixture, kept beside the tests that call it
begin
  var Conn: TFDConnection:= OpenRepo(pRepo);
  try
    Result:= VarToStr(Conn.ExecSQLScalar('SELECT COALESCE(DOMAIN_NAME, '''') FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND ' +
      'FIELD_NAME = :F', [pField]));
  finally
    Conn.Free;
  end;
end;

{ 2.11: gen-orm refuses a table with a TIME WITH TIME ZONE column (28); without a FIELD_KIND it leaves the column out }
procedure SetZoneTimeKind(const pRepo, pKind: string);
begin
  var Conn: TFDConnection:= OpenRepo(pRepo);
  try
    Conn.ExecSQL('UPDATE DL_FIELDS_INFO SET FIELD_KIND = ' + pKind + ' WHERE FIELD_TYPE = 28');
  finally
    Conn.Free;
  end;
end;

{ the class unit gen-orm writes into a new folder }
function TDLV260IntOrmImport.GeneratedClass(const pRepo: string; const pMore: TArray<string>): string;
begin
  var Dir: string:= TDLTemp.NewTestDir(AREA, 'orm');
  SetZoneTimeKind(pRepo, 'NULL');
  Run(['repo', 'gen-orm', '--repo', pRepo, '--code-dir', Dir, '--table', 'FIELDMETA', '--apply', '--no-backup', '--no-manifest'] + pMore,  // dl:ok function-result-ignored@1844 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
    'gen-orm');
  SetZoneTimeKind(pRepo, '1');
  Result:= TFile.ReadAllText(TPath.Combine(Dir, 'uFIELDMETA.PAS'));
end;

procedure TDLV260IntOrmImport.BoundDurationSurvivesImport;
const
  PAT_TYPE = '(?i)property UNIT_PRICE_2\s*:\s*TTimeSpan\b';
begin
  var Repo: string:= BoundRepo('span', F_DOUBLE, D_SPAN, T_DOUBLE, SPAN_KEYS);
  Assert.IsTrue(TRegEx.IsMatch(GeneratedClass(Repo, []), PAT_TYPE), 'control: the saved binding works before the import');
  var Plan: string:= Import(Repo, ['--json']);
  Assert.IsTrue(Plan.Replace(' ', '').Contains(NO_CHANGES), 'the import plans nothing: ' + Plan);
  Assert.IsFalse(Plan.Contains(W_CHANGED), Plan);
  Import(Repo, ['--apply']);  // dl:ok function-result-ignored@bd7e -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  Assert.AreEqual(D_SPAN, DomainOf(Repo, F_DOUBLE));
  Assert.IsTrue(TRegEx.IsMatch(GeneratedClass(Repo, []), PAT_TYPE), 'the bound type is gone after the import');
end;

procedure TDLV260IntOrmImport.BoundInstantSurvivesImport;
const
  PAT_RESET = '(?i)fSTAMP\s*:=\s*NoInstant;';
begin
  var Repo: string:= BoundRepo('inst', F_INSTANT, D_INST, T_INSTANT, RESET_KEYS);
  Assert.IsTrue(TRegEx.IsMatch(GeneratedClass(Repo, []), PAT_RESET), 'control: the saved binding works before the import');
  Import(Repo, ['--apply']);  // dl:ok function-result-ignored@bd7e -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  Assert.AreEqual(D_INST, DomainOf(Repo, F_INSTANT));
  Assert.IsTrue(TRegEx.IsMatch(GeneratedClass(Repo, []), PAT_RESET), 'the reset function is gone after the import');
end;

procedure TDLV260IntOrmImport.MisfitDomainIsClearedAndNamed;
begin
  var Repo: string:= BoundRepo('misfit', F_TEXT, D_OLD, T_DOUBLE, RESET_KEYS);
  var Log: string:= Import(Repo, ['--apply']);
  Assert.IsTrue(Log.Contains(W_CHANGED + ' FIELDMETA.' + F_TEXT) and Log.Contains(D_OLD) and Log.Contains(RESET_KEYS), Log);
  Assert.AreEqual('', DomainOf(Repo, F_TEXT));
end;

procedure TDLV260IntOrmImport.ControlNoDomainNoWarning;
begin
  var Repo: string:= TPath.Combine(FWork, 'free.sqlite');
  Run(['repo', 'init', '--repo', Repo], 'repo init');  // dl:ok function-result-ignored@1b35 -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  Import(Repo, ['--apply']);  // dl:ok function-result-ignored@bd7e -- REVIEWED 2026-12-24 SELFLZ26: the result is for the other callers; this check reads the files or the sink afterwards
  Assert.IsFalse(Import(Repo, ['--apply']).Contains(W_CHANGED));
  Assert.AreEqual('', DomainOf(Repo, F_DOUBLE));
end;

{ TDLV260IntOrmUnits }

procedure TDLV260IntOrmUnits.SetupFixture;
begin
  try
    FRig:= TBindRig.Create('v260intorm', AREA, 'int.sql');
    { not saved: the repository knows none of them }
    FRig.Generate('loose', [OPT_BIND, B_SPENT, OPT_BIND, B_AMT, OPT_BIND, 'D_I_DAY:' + DAY_KEYS]);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v260 INTORM26: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV260IntOrmUnits.TearDownFixture;
begin
  FreeAndNil(FRig);
end;

procedure TDLV260IntOrmUnits.Ready;
begin
  Assert.AreEqual('', FSetupError, 'setup');
end;

procedure TDLV260IntOrmUnits.RefreshWarnsAboutABoundDomain;
begin
  Ready;
  { a repository of its own: the other tests need one without a saved binding }
  var Rig: TBindRig:= TBindRig.Create('v260intormr', AREA, 'int.sql');
  try
    Rig.Generate('bound', [OPT_BIND, B_SPENT, '--save']);
    var Same: TDLProcResult:= Rig.Verb('refresh-schema', ['--ddl', Rig.P('int.sql'), '--apply']);
    Assert.IsFalse(Same.Both.Contains(W_CHANGED), 'control: the same script: ' + Copy(Same.Both, 1, MSG_LEN));
    var R: TDLProcResult:= Rig.Verb('refresh-schema', ['--ddl', Rig.P('intplain.sql'), '--apply']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(R.Both.Contains(W_CHANGED + ' XINT26.SPENT') and R.Both.Contains('D_I_SPENT') and R.Both.Contains(SPAN_KEYS),
      Copy(R.Both, 1, MSG_LEN));
    Assert.IsFalse(R.Both.Contains(W_CHANGED + ' XINT26.FREE26'), 'control: a domain without a binding: ' + Copy(R.Both, 1, MSG_LEN));
    var Before: string:= Rig.Text('bound\orm\uXINT26.PAS');
    var U: TDLProcResult:= Rig.Update('bound', ['--apply']);
    Assert.AreEqual(5, U.ExitCode, Copy(U.Both, 1, MSG_LEN));
    Assert.IsTrue(U.Both.Contains('REFUSED, the unit is left unchanged: column SPENT'), Copy(U.Both, 1, MSG_LEN));
    Assert.AreEqual(Before, Rig.Text('bound\orm\uXINT26.PAS'));
  finally
    Rig.Free;
  end;
end;

procedure TDLV260IntOrmUnits.BoundDateKeepsTheValueForm;
begin
  Ready;
  var S: string:= FRig.Text('loose' + S_PAS);
  Assert.IsTrue(TRegEx.IsMatch(S, '(?i)FQrySave\.Params\[\d+\]\.Value:= pObj\.BORN_Stored\s*;'), 'bound DATE');
  Assert.IsTrue(TRegEx.IsMatch(S, '(?i)FQrySave\.Params\[\d+\]\.Value:= pObj\.PLAINDAY\s*;'), 'control: plain DATE');
  Assert.IsFalse(TRegEx.IsMatch(S, '(?i)FQrySave\.Params\[\d+\]\.AsDateTime'), 'the form FireDAC refuses');
end;

procedure TDLV260IntOrmUnits.KeptRegionNamesTheDomainOption;
begin
  Ready;
  { a repository run without any binding over a unit whose region 9 has no hash }
  FRig.Generate('legacy', [OPT_BIND, B_AMT]);
  var Before: string:= TRegEx.Replace(FRig.Text('legacy' + S_PAS), '(DB-RAD 9) hash=[0-9a-f]+', '$1');
  TFile.WriteAllText(FRig.P('legacy' + S_PAS), Before, TEncoding.ASCII);
  var R: TDLProcResult:= FRig.Update('legacy', ['--apply']);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'REFUSED region 9, hand code in a region without a hash[^\r\n]*--domain-bind ' +
    '"D_I_AMT:save=<Unit>\.SaveDays"'), 'the refusal does not name the option: ' + Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Before, FRig.Text('legacy' + S_PAS), 'the refused unit changed');
end;

procedure TDLV260IntOrmUnits.CopyInAWithBlockIsNoReset;
const
  O_PAS = '\orm\uXINT26.PAS';
  MSG_RESET = 'resets column FREE26';
begin
  Ready;
  FRig.Generate('withform', []);
  var Made: string:= FRig.Text('withform' + O_PAS);
  var Old: string:= TRegEx.Replace(TRegEx.Replace(Made, '(DB-RAD 4) hash=[0-9a-f]+', '$1'), '(?i)Self\.(fFREE26\s*:=\s*)LSource\.FREE26\s*;', '$1FREE26;');
  Assert.AreNotEqual(Made, Old, 'the fixture holds the older line');
  TFile.WriteAllText(FRig.P('withform' + O_PAS), Old, TEncoding.ASCII);
  var R: TDLProcResult:= FRig.Update('withform', ['--apply']);
  Assert.IsFalse(R.Both.Contains(MSG_RESET), Copy(R.Both, 1, MSG_LEN));
  Assert.AreEqual(Made, FRig.Text('withform' + O_PAS), 'regenerated: ' + Copy(R.Both, 1, MSG_LEN));
  FRig.Generate('reset', [OPT_BIND, 'D_I_FREE:reset=uIntDays.EmptyDays']);
  R:= FRig.Update('reset', ['--apply']);
  Assert.IsTrue(R.Both.Contains(MSG_RESET), 'control: a reset function: ' + Copy(R.Both, 1, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260IntOrmImport);
  TDUnitX.RegisterTestFixture(TDLV260IntOrmUnits);

end.
