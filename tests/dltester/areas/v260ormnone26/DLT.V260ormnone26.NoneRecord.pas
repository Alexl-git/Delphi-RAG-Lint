unit DLT.V260ormnone26.NoneRecord;

/// <summary>2.6 ORMNONE26: a none record per parent table (key 0 or 'N/A') is repository data; repo ddl writes its INSERT into
/// phase 2, before the foreign keys of phase 3, and seed-fb --ddl reads it back.</summary>
/// <remarks>Category v260ormnone26. Runs the spawned engine. The database checks use a PRIVATE embedded Firebird 4 (copied from an
/// installed one into the scratch folder); without Firebird 4 they pass with a SKIP.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.T2c4.Common;

type
  /// <summary>None records: option, saved data, INSERT, refusals, seed-fb, live database.</summary>
  [TestFixture]
  [Category('v260ormnone26')]
  TDLV260OrmNone26 = class
  strict private
    FFx: TC4Fx;
    function P(const pName: string): string;
    function Ddl(const pRepo, pOut: string; const pExtra: TArray<string>): TDLProcResult;
    function Phase(const pOut: string; pPhase: Integer): string;
    procedure NewRepo(const pRepo, pScripts: string);
    procedure CheckRefused(const pRecord: string; const pNames: TArray<string>);
    function LiveRun(const pOut, pDb: string): string;
  public
    /// <summary>A scratch repository from fixture\none.sql per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>RED before: --none-record writes one INSERT per record into phase 2 only, with every NOT NULL column filled
    /// (given value, else the default; a number default of a one-byte column as x'00').</summary>
    [Test] procedure InsertIsInPhaseTwo;
    /// <summary>RED before: --save keeps the record; the next run without the option writes the same INSERT, also with
    /// --constraints-late, and repo info shows it.</summary>
    [Test] procedure SavedRecordIsUsed;
    /// <summary>RED before: phase 1, phase 2, a child row with ID 0 and 'N/A', phase 3 on a new Firebird 4 database: the child is
    /// accepted and the parent row reads back, in both modes.</summary>
    [Test] procedure ChildRowIsAccepted;
    /// <summary>Control: without none records the same child row stops phase 3, naming the foreign key.</summary>
    [Test] procedure ControlChildRowNeedsTheRecord;
    /// <summary>Control: a table without a none record gets no INSERT.</summary>
    [Test] procedure ControlNoRecordNoInsert;
    /// <summary>Control: a none record that misses a NOT NULL column without a default is refused naming table and column; no file
    /// is written and nothing is saved.</summary>
    [Test] procedure ControlMissingColumnIsRefused;
    /// <summary>RED before: an unknown table or column, a computed column, a key that is no none key, NULL in a NOT NULL column, a
    /// value that is no SQL literal, a table given twice and --save alone are refused, each by name.</summary>
    [Test] procedure WrongRecordsAreRefused;
    /// <summary>RED before: TABLE:off --save removes the saved record.</summary>
    [Test] procedure OffRemovesTheRecord;
    /// <summary>RED before: seed-fb --ddl over the three phase files keeps the none records, a dry run lists them without
    /// writing, and the next repo ddl writes the same INSERT statements.</summary>
    [Test] procedure SeedFbReadsTheInsertBack;
    /// <summary>Control: an INSERT with another key stays an unknown statement of seed-fb and is not kept.</summary>
    [Test] procedure ControlOtherInsertIsNoNoneRecord;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Paths, DLT.T3s1.Common;

const
  FB_CANDIDATES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');
  FIXTURE_DIR = 'tests\dltester\areas\v260ormnone26\fixture';
  REPO = 'r.dlrepo';
  OPT = '--none-record';
  COUNTRY_REC = 'COUNTRY:ID=0;NAME=''N/A''';
  MEASURE_REC = 'MEASURE:CODE=''N/A''';
  COUNTRY_INSERT = 'INSERT INTO "COUNTRY" ("ID", "NAME", "CODE", "KIND", "RANK_NO", "CHANGED") ' +
    'VALUES (0, ''N/A'', ''a;b'', x''00'', 3, CURRENT_TIMESTAMP);';
  MEASURE_INSERT = 'INSERT INTO "MEASURE" ("CODE", "LABEL") VALUES (''N/A'', ''-'');';
  INSERT_WORD = 'INSERT INTO';
  EXIT_OK = 0;
  EXIT_REFUSED = 2;
  PHASE_TABLES = 1;
  PHASE_BEFORE_KEYS = 2;
  PHASE_KEYS = 3;
  PHASE_FILES: array[PHASE_TABLES..PHASE_KEYS] of string = ('ddl-1-tables.sql', 'ddl-2-sequences.sql', 'ddl-3-constraints.sql');
  ISQL_TIMEOUT_MS = 120000;

function FbHome: string;
begin
  Result:= '';
  for var C: string in FB_CANDIDATES do
    if TFile.Exists(TPath.Combine(C, 'plugins\engine13.dll')) then
      Exit(C);
end;

procedure NewEmbed(const pSrc, pTarget: string);
begin
  for var D: string in ['plugins', 'intl', 'tzdata'] do
    TDirectory.CreateDirectory(TPath.Combine(pTarget, D));
  var Wanted: TRegEx:= TRegEx.Create('^(icu.*|msvcp.*|vcruntime.*|zlib.*|fbclient\.dll|firebird\.msg|ib_util\.dll|plugins\.conf|isql\.exe)$', [roIgnoreCase]);
  for var F: string in TDirectory.GetFiles(pSrc) do
    if Wanted.IsMatch(TPath.GetFileName(F)) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(pSrc, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  for var D: string in ['intl', 'tzdata'] do
    for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, D)) do
      TFile.Copy(F, TPath.Combine(TPath.Combine(pTarget, D), TPath.GetFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
end;

{ the INSERT lines of a phase file }
function Inserts(const pText: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Line: string in pText.Split([#13#10]) do
    if Line.StartsWith(INSERT_WORD) then
      Lines:= Lines + [Line + #10];
  Result:= string.Join('', Lines);
end;

function TDLV260OrmNone26.P(const pName: string): string;
begin
  Result:= TPath.Combine(FFx.Work, pName);
end;

function TDLV260OrmNone26.Ddl(const pRepo, pOut: string; const pExtra: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo', 'ddl', '--repo', P(pRepo), '--output', P(pOut)];
  Args:= Args + pExtra;
  Result:= TT3.Go(FFx, Args);
end;

function TDLV260OrmNone26.Phase(const pOut: string; pPhase: Integer): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(P(pOut), PHASE_FILES[pPhase]));
end;

procedure TDLV260OrmNone26.NewRepo(const pRepo, pScripts: string);
begin
  Assert.AreEqual(EXIT_OK, Integer(TT3.Go(FFx, ['repo', 'init', '--repo', P(pRepo)]).ExitCode), 'repo init');
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'seed-fb', '--repo', P(pRepo), '--ddl', pScripts, '--apply']);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), 'seed-fb: ' + R.Both);
end;

procedure TDLV260OrmNone26.Setup;
begin
  FFx:= TC4Fx.Create('v260ormnone26');
  TFile.Copy(TDLPaths.Repo(FIXTURE_DIR + '\none.sql'), P('none.sql'), True);
  NewRepo(REPO, P('none.sql'));
end;

procedure TDLV260OrmNone26.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV260OrmNone26.InsertIsInPhaseTwo;
begin
  var R: TDLProcResult:= Ddl(REPO, 'a', [OPT, COUNTRY_REC, OPT, MEASURE_REC]);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  Assert.AreEqual(COUNTRY_INSERT + #10 + MEASURE_INSERT + #10, Inserts(Phase('a', PHASE_BEFORE_KEYS)));
  Assert.AreEqual('', Inserts(Phase('a', PHASE_TABLES)), 'phase 1');
  Assert.AreEqual('', Inserts(Phase('a', PHASE_KEYS)), 'phase 3');
  Assert.IsTrue(Phase('a', PHASE_KEYS).Contains('FOREIGN KEY'), 'the foreign keys are in phase 3');
end;

procedure TDLV260OrmNone26.SavedRecordIsUsed;
begin
  var R: TDLProcResult:= Ddl(REPO, 'a', [OPT, COUNTRY_REC, '--save']);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  for var Mode: string in ['', '--constraints-late'] do
  begin
    var Extra: TArray<string>:= nil;
    if Mode <> '' then
      Extra:= [Mode];
    R:= Ddl(REPO, 'b', Extra);
    Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
    Assert.AreEqual(COUNTRY_INSERT + #10, Inserts(Phase('b', PHASE_BEFORE_KEYS)));
  end;
  R:= TT3.Go(FFx, ['repo', 'info', '--repo', P(REPO)]);
  Assert.IsTrue(R.Both.Contains('ID=0;NAME=''N/A'''), R.Both);
end;

{ creates pDb, runs phase 1 and 2 of pOut, adds a child row with ID 0 and 'N/A', runs phase 3; returns what isql said }
function TDLV260OrmNone26.LiveRun(const pOut, pDb: string): string;

  function Isql(const pArgs: TArray<string>; const pFile: string): string;
  begin
    var All: TArray<string>:= ['-q', '-b', '-user', 'SYSDBA', '-password', 'masterkey', '-i', pFile];
    All:= All + pArgs;
    Result:= TDLProcess.Run(P('fb\isql.exe'), All, FFx.Work, ISQL_TIMEOUT_MS).Both;
  end;

begin
  if not TDirectory.Exists(P('fb')) then
    NewEmbed(FbHome, P('fb'));
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  SetEnvironmentVariable('FIREBIRD', PChar(P('fb')));
  try
    TFile.WriteAllText(P('create.sql'), 'CREATE DATABASE ''' + P(pDb) + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(P('child.sql'), 'INSERT INTO CITY (ID, COUNTRY_ID, MEASURE_CODE) VALUES (1, 0, ''N/A'');'#13#10'COMMIT;'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(P('read.sql'), 'SELECT ''ROW='' || P.ID || ''|'' || P.NAME || ''|'' || P.CODE || ''|'' || ASCII_VAL(P.KIND) || ''|'' || P.RANK_NO || ''|'' || ' +
      'M.LABEL FROM CITY C JOIN COUNTRY P ON P.ID = C.COUNTRY_ID JOIN MEASURE M ON M.CODE = C.MEASURE_CODE;'#13#10, TEncoding.ASCII);
    var Said: TArray<string>:= [Isql([], P('create.sql'))];
    for var F: string in [P(pOut + '\' + PHASE_FILES[PHASE_TABLES]), P(pOut + '\' + PHASE_FILES[PHASE_BEFORE_KEYS]), P('child.sql'),
      P(pOut + '\' + PHASE_FILES[PHASE_KEYS]), P('read.sql')] do
      Said:= Said + [Isql([P(pDb)], F)];
    Result:= string.Join('', Said);
  finally
    SetEnvironmentVariable('FIREBIRD', (if Saved = '' then nil else PChar(Saved)));
  end;
end;

procedure TDLV260OrmNone26.ChildRowIsAccepted;
begin
  var R: TDLProcResult:= Ddl(REPO, 'a', [OPT, COUNTRY_REC, OPT, MEASURE_REC, '--save']);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'b', ['--constraints-late']).ExitCode), 'late');
  if FbHome = '' then
  begin
    Assert.Pass('SKIP: no installed Firebird 4');
    Exit;
  end;
  for var Mode: string in ['a', 'b'] do
  begin
    var Said: string:= LiveRun(Mode, Mode + '.fdb');
    Assert.IsTrue(Said.Contains('ROW=0|N/A|a;b|0|3|-'), Mode + ': ' + Said);
    Assert.IsFalse(Said.Contains('Statement failed'), Mode + ': ' + Said);
  end;
end;

procedure TDLV260OrmNone26.ControlChildRowNeedsTheRecord;
begin
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', []).ExitCode));
  if FbHome = '' then
  begin
    Assert.Pass('SKIP: no installed Firebird 4');
    Exit;
  end;
  var Said: string:= LiveRun('a', 'a.fdb');
  Assert.IsTrue(Said.Contains('violation of FOREIGN KEY constraint') and Said.Contains('FK_CITY_'), Said);
end;

procedure TDLV260OrmNone26.ControlNoRecordNoInsert;
begin
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', []).ExitCode));
  for var I: Integer:= PHASE_TABLES to PHASE_KEYS do
    Assert.AreEqual('', Inserts(Phase('a', I)), 'phase ' + I.ToString);
  if Ddl(REPO, 'b', [OPT, COUNTRY_REC]).ExitCode = EXIT_OK then
    Assert.IsFalse(Phase('b', PHASE_BEFORE_KEYS).Contains('INTO "TOOL"'), 'TOOL has no none record');
end;

procedure TDLV260OrmNone26.CheckRefused(const pRecord: string; const pNames: TArray<string>);  // dl:ok method-order@844d -- REVIEWED 2026-12-24 SELFLZ26: helper bodies stand before the first caller
begin
  var R: TDLProcResult:= Ddl(REPO, 'x', [OPT, pRecord, '--save']);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), pRecord + ': ' + R.Both);
  for var N: string in pNames do
    Assert.IsTrue(R.Both.Contains(N), pRecord + ' does not name ' + N + ': ' + R.Both);
  Assert.IsFalse(TDirectory.Exists(P('x')), pRecord + ': files written');
end;

procedure TDLV260OrmNone26.ControlMissingColumnIsRefused;
begin
  CheckRefused('TOOL:ID=0', ['TOOL', 'LABEL', 'NOT NULL']);
  Assert.IsFalse(TT3.Go(FFx, ['repo', 'info', '--repo', P(REPO)]).Both.Contains('none:TOOL'), 'saved');
end;

procedure TDLV260OrmNone26.WrongRecordsAreRefused;
begin
  CheckRefused('NOWHERE:ID=0', ['NOWHERE', 'no such table']);
  CheckRefused('TOOL:ID=0;LABEL=''-'';COLOUR=1', ['TOOL', 'COLOUR']);
  CheckRefused('COUNTRY:ID=0;NAME=''N/A'';NAME_UP=''X''', ['COUNTRY', 'NAME_UP']);
  CheckRefused('TOOL:ID=5;LABEL=''-''', ['TOOL', 'ID', '5']);
  CheckRefused('TOOL:ID=0;LABEL=NULL', ['TOOL', 'LABEL', 'NOT NULL']);
  CheckRefused('TOOL:ID=0;LABEL=N/A', ['TOOL', 'LABEL', 'N/A']);
  CheckRefused('TOOL:ID=0;LABEL=''a''); DROP TABLE TOOL; --''', ['TOOL', 'LABEL']);
  CheckRefused('TOOL:ID=0;ID=0;LABEL=''-''', ['TOOL', 'ID', 'twice']);
  var R: TDLProcResult:= Ddl(REPO, 'x', [OPT, COUNTRY_REC, OPT, COUNTRY_REC]);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(R.Both.Contains('COUNTRY') and R.Both.Contains('twice'), R.Both);
  R:= Ddl(REPO, 'x', ['--save']);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(R.Both.Contains(OPT), R.Both);
end;

procedure TDLV260OrmNone26.OffRemovesTheRecord;
begin
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', [OPT, COUNTRY_REC, OPT, MEASURE_REC, '--save']).ExitCode), 'save');
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', [OPT, 'country:off', '--save']).ExitCode), 'off');
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', []).ExitCode), 'next run');
  Assert.AreEqual(MEASURE_INSERT + #10, Inserts(Phase('a', PHASE_BEFORE_KEYS)));
end;

procedure TDLV260OrmNone26.SeedFbReadsTheInsertBack;
const
  REPO2 = 'r2.dlrepo';
begin
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO, 'a', [OPT, COUNTRY_REC, OPT, MEASURE_REC]).ExitCode), 'ddl');
  var Files: string:= P('a\' + PHASE_FILES[PHASE_TABLES]) + ';' + P('a\' + PHASE_FILES[PHASE_BEFORE_KEYS]) + ';' + P('a\' + PHASE_FILES[PHASE_KEYS]);
  Assert.AreEqual(EXIT_OK, Integer(TT3.Go(FFx, ['repo', 'init', '--repo', P(REPO2)]).ExitCode), 'init');
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'seed-fb', '--repo', P(REPO2), '--ddl', Files]);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(R.Both.Contains('none record COUNTRY: ID=0;NAME=''N/A'''), 'dry run: ' + R.Both);
  Assert.IsFalse(R.Both.Contains(INSERT_WORD), 'listed as unknown: ' + R.Both);
  Assert.IsFalse(TT3.Go(FFx, ['repo', 'info', '--repo', P(REPO2)]).Both.Contains('none:'), 'the dry run wrote');
  R:= TT3.Go(FFx, ['repo', 'seed-fb', '--repo', P(REPO2), '--ddl', Files, '--apply']);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  Assert.AreEqual(EXIT_OK, Integer(Ddl(REPO2, 'b', []).ExitCode), 'ddl again');
  Assert.AreEqual(COUNTRY_INSERT + #10 + MEASURE_INSERT + #10, Inserts(Phase('b', PHASE_BEFORE_KEYS)));
end;

procedure TDLV260OrmNone26.ControlOtherInsertIsNoNoneRecord;
const
  REPO2 = 'r2.dlrepo';
begin
  TFile.WriteAllText(P('rows.sql'), 'INSERT INTO TOOL (ID, LABEL) VALUES (5, ''x'');'#13#10, TEncoding.ASCII);
  Assert.AreEqual(EXIT_OK, Integer(TT3.Go(FFx, ['repo', 'init', '--repo', P(REPO2)]).ExitCode), 'init');
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'seed-fb', '--repo', P(REPO2), '--ddl', P('none.sql') + ';' + P('rows.sql'), '--apply']);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'unknown statement .*INSERT INTO TOOL'), R.Both);
  Assert.IsFalse(TT3.Go(FFx, ['repo', 'info', '--repo', P(REPO2)]).Both.Contains('none:'), 'kept');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmNone26);

end.
