unit DLT.V290ormgen29.Regen;

/// <summary>2.9: regen-plan / regen-build / regen-verify with none records, and repo seed-fb with more than one --ddl.</summary>
/// <remarks>On a private embedded Firebird 4; without one those tests pass with a SKIP line. Category v290ormgen29.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.T2c4.Common, DLT.Process;

type
  /// <summary>None records of the repository in a database built by regen-build.</summary>
  [TestFixture]
  [Category('v290ormgen29')]
  TDLV290RegenNone = class
  strict private
    FFx: TC4Fx;
    FEmbed: string;
    function P(const pName: string): string;
    function Conn(const pFile: string): string;
    function Verb(const pArgs: TArray<string>): TDLProcResult;
    procedure Good(const pArgs: TArray<string>);
    function Isql(const pDb, pSql: string): string;
    function Value(const pDb, pSelect: string): string;
    procedure NeedFirebird;
    procedure NewRepo(const pRepo: string; const pSource: TArray<string>);
    procedure SaveRecords(const pRepo: string);
  public
    /// <summary>Makes the scratch folder and the embedded server.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two --ddl options are read like one with both files; the last one alone is not enough.</summary>
    [Test] procedure RepeatedDdlReadsEveryFile;
    /// <summary>A database loaded from a source gets the none records the source lacks; a none record of the source stays as it is; a
    /// child row that points at a none record is accepted; regen-verify finds no difference.</summary>
    [Test] procedure SourceBuildAddsMissingRecords;
    /// <summary>A database built without a source (only empty tables) has the records too.</summary>
    [Test] procedure EmptyBuildHasRecords;
    /// <summary>regen-verify reports a none record deleted from the new database, and a source row that is missing beside it.</summary>
    [Test] procedure VerifyReportsMissingRecord;
    /// <summary>Without none records the plan has no file for them and its hash is that of its files as before.</summary>
    [Test] procedure PlanWithoutRecordsIsUnchanged;
    /// <summary>A record without a value for a required column stops regen-plan with the way out; nothing is written.</summary>
    [Test] procedure IncompleteRecordIsRefused;
    /// <summary>A statement with a character above 127 keeps it (2.10: UTF-8 without a mark; a "?" before) and is named on stderr and in report.txt; the same for repo ddl. Control: a plan without one is silent.</summary>
    [Test] procedure WideCharacterIsKept;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, System.RegularExpressions, Winapi.Windows, DLT.T3s1.Common, DLT.T4e.Dcc;

const
  EXIT_OK = 0;
  EXIT_FINDINGS = 1;
  EXIT_REFUSED = 2;
  MSG_LEN = 2500;
  ISQL_TIMEOUT_MS = 120000;
  NONE_FILE = '35-none-records.sql';
  DDL =
    'CREATE TABLE COUNTRY (ID BIGINT NOT NULL, NAME VARCHAR(30) NOT NULL, CONSTRAINT PK_COUNTRY PRIMARY KEY (ID));'#13#10 +
    'CREATE TABLE MEASURE (CODE VARCHAR(5) NOT NULL, LABEL VARCHAR(10) DEFAULT ''-'' NOT NULL, CONSTRAINT PK_MEASURE PRIMARY KEY (CODE));'#13#10 +
    'CREATE TABLE CITY (ID BIGINT NOT NULL, COUNTRY_ID BIGINT DEFAULT 0 NOT NULL, MEASURE_CODE VARCHAR(5) DEFAULT ''N/A'' NOT NULL, ' +
    'CONSTRAINT PK_CITY PRIMARY KEY (ID), CONSTRAINT FK_CITY_COUNTRY FOREIGN KEY (COUNTRY_ID) REFERENCES COUNTRY (ID), ' +
    'CONSTRAINT FK_CITY_MEASURE FOREIGN KEY (MEASURE_CODE) REFERENCES MEASURE (CODE));'#13#10 +
    'CREATE TABLE TOOL (ID BIGINT GENERATED ALWAYS AS IDENTITY NOT NULL, LABEL VARCHAR(10) NOT NULL, CONSTRAINT PK_TOOL PRIMARY KEY (ID));'#13#10;
  { the source keeps its own none record of COUNTRY and has none of the others }
  ROWS =
    'INSERT INTO COUNTRY VALUES (0, ''from the source'');'#13#10'INSERT INTO COUNTRY VALUES (7, ''Seven'');'#13#10 +
    'INSERT INTO MEASURE VALUES (''KG'', ''kilo'');'#13#10'INSERT INTO CITY VALUES (1, 0, ''KG'');'#13#10'COMMIT;'#13#10;

function TDLV290RegenNone.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TDLV290RegenNone.Conn(const pFile: string): string;
begin
  Result:= 'Database=' + P(pFile) + ';User_Name=SYSDBA;Password=masterkey';
end;

procedure TDLV290RegenNone.Setup;
begin
  FFx:= TC4Fx.Create('v290regen');
  FEmbed:= TT4eDcc.FirebirdEmbed(P('fb'));
  if FEmbed <> '' then
    SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
end;

procedure TDLV290RegenNone.TearDown;
begin
  SetEnvironmentVariable('FIREBIRD', nil);
  FreeAndNil(FFx);
end;

procedure TDLV290RegenNone.NeedFirebird;
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
end;

function TDLV290RegenNone.Verb(const pArgs: TArray<string>): TDLProcResult;
begin
  var All: TArray<string>:= ['repo'];
  Result:= TT3.Go(FFx, All + pArgs);
end;

procedure TDLV290RegenNone.Good(const pArgs: TArray<string>);
begin
  var R: TDLProcResult:= Verb(pArgs);
  Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), string.Join(' ', pArgs) + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

function TDLV290RegenNone.Isql(const pDb, pSql: string): string;
begin
  var Exe: string:= TPath.Combine(FEmbed, 'isql.exe');
  if not TFile.Exists(Exe) then
    for var Home: string in ['C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0'] do
      if TFile.Exists(TPath.Combine(Home, 'isql.exe')) and not TFile.Exists(Exe) then
        TFile.Copy(TPath.Combine(Home, 'isql.exe'), Exe);
  FFx.Put('run.sql', pSql);
  var Args: TArray<string>:= ['-q', '-b', '-user', 'SYSDBA', '-password', 'masterkey', '-i', P('run.sql')];
  if pDb <> '' then
    Args:= Args + [P(pDb)];
  Result:= TDLProcess.Run(Exe, Args, FFx.Work, ISQL_TIMEOUT_MS).Both;
end;

function TDLV290RegenNone.Value(const pDb, pSelect: string): string;
begin
  var Output: string:= Isql(pDb, 'SELECT ''V='' || (' + pSelect + ') || ''.'' FROM RDB$DATABASE;'#13#10);
  var Found: TMatch:= TRegEx.Match(Output, 'V=(.*?)\.');
  Result:= if Found.Success then Found.Groups[1].Value else Copy(Output, 1, MSG_LEN);
end;

procedure TDLV290RegenNone.NewRepo(const pRepo: string; const pSource: TArray<string>);
begin
  Good(['init', '--repo', P(pRepo)]);
  Good(['seed-fb', '--repo', P(pRepo), '--apply'] + pSource);
end;

procedure TDLV290RegenNone.SaveRecords(const pRepo: string);
begin
  TDirectory.CreateDirectory(P('ddl'));
  Good(['ddl', '--repo', P(pRepo), '--output', P('ddl'), '--none-record', 'COUNTRY:ID=0;NAME=''N/A''', '--none-record', 'MEASURE:CODE=''N/A''',
    '--none-record', 'TOOL:ID=0;LABEL=''N/A''', '--save']);
end;

procedure TDLV290RegenNone.WideCharacterIsKept;
const
  LOST = 'above 127';
begin
  for var Street: string in ['Weg', 'Stra' + #$00DF + 'e'] do
  begin
    var Name: string:= if Street = 'Weg' then 'plain' else 'sharp';
    TFile.WriteAllText(P(Name + '.sql'), 'CREATE TABLE AA (ID INTEGER NOT NULL, KIND VARCHAR(9) DEFAULT ''' + Street +
      ''', CONSTRAINT PK_AA PRIMARY KEY (ID));', TEncoding.UTF8);
    NewRepo(Name + '.dlrepo', ['--ddl', P(Name + '.sql')]);
    var R: TDLProcResult:= Verb(['regen-plan', '--repo', P(Name + '.dlrepo'), '--output', P(Name)]);
    Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
    var Report: string:= TFile.ReadAllText(P(Name + '\report.txt'));
    Assert.AreEqual(Name = 'sharp', R.StdErr.Contains(LOST) and R.StdErr.Contains('AA'), 'stderr: ' + Copy(R.Both, 1, MSG_LEN));
    Assert.AreEqual(Name = 'sharp', Report.Contains(LOST), 'report.txt: ' + Copy(Report, 1, MSG_LEN));
    Assert.Contains(TFile.ReadAllText(P(Name + '\20-tables.sql'), TEncoding.UTF8), Street);
    Assert.AreEqual(Name = 'sharp', TFile.ReadAllText(P(Name + '\20-tables.sql'), TEncoding.UTF8).Contains('-ch UTF8'), 'the first line');
    TDirectory.CreateDirectory(P(Name + '_ddl'));
    R:= Verb(['ddl', '--repo', P(Name + '.dlrepo'), '--output', P(Name + '_ddl')]);
    Assert.AreEqual(EXIT_OK, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
    Assert.AreEqual(Name = 'sharp', R.StdErr.Contains(LOST) and R.StdErr.Contains('AA'), 'repo ddl: ' + Copy(R.Both, 1, MSG_LEN));
    Assert.Contains(TFile.ReadAllText(P(Name + '_ddl\ddl-1-tables.sql'), TEncoding.UTF8), Street);
  end;
end;

procedure TDLV290RegenNone.RepeatedDdlReadsEveryFile;
begin
  FFx.Put('a.sql', 'CREATE TABLE AA (ID INTEGER NOT NULL, CONSTRAINT PK_AA PRIMARY KEY (ID));');
  FFx.Put('b.sql', 'CREATE TABLE BB (ID INTEGER NOT NULL, CONSTRAINT PK_BB PRIMARY KEY (ID));');
  FFx.Put('c.sql', 'CREATE TABLE CC (ID INTEGER NOT NULL, CONSTRAINT PK_CC PRIMARY KEY (ID));');
  Good(['init', '--repo', P('two.dlrepo')]);
  var R: TDLProcResult:= Verb(['seed-fb', '--repo', P('two.dlrepo'), '--ddl', P('a.sql'), '--ddl', P('b.sql') + ';' + P('c.sql')]);
  for var Table: string in ['AA', 'BB', 'CC'] do
    Assert.IsTrue(R.Both.Contains('DL_TABLES_INFO ' + Table + ':'), Table + ' is missing: ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV290RegenNone.SourceBuildAddsMissingRecords;
begin
  NeedFirebird;
  Isql('', 'CREATE DATABASE ''' + P('src.fdb') + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10 + DDL + 'COMMIT;'#13#10 + ROWS);
  Assert.AreEqual('2', Value('src.fdb', 'SELECT COUNT(*) FROM COUNTRY'), 'the source');
  NewRepo('r.dlrepo', ['--connection', Conn('src.fdb')]);
  SaveRecords('r.dlrepo');
  Good(['regen-plan', '--repo', P('r.dlrepo'), '--source', Conn('src.fdb'), '--output', P('plan')]);
  Assert.Contains(FFx.Text('plan\report.txt'), 'none record');
  Good(['regen-build', '--plan-dir', P('plan'), '--source', Conn('src.fdb'), '--target', Conn('new.fdb'), '--apply']);
  Assert.AreEqual('from the source', Value('new.fdb', 'SELECT NAME FROM COUNTRY WHERE ID = 0'), 'the row of the source stays');
  Assert.AreEqual('2', Value('new.fdb', 'SELECT COUNT(*) FROM COUNTRY'), 'COUNTRY');
  Assert.AreEqual('-', Value('new.fdb', 'SELECT LABEL FROM MEASURE WHERE CODE = ''N/A'''), 'MEASURE');
  Assert.AreEqual('1', Value('new.fdb', 'SELECT COUNT(*) FROM TOOL WHERE ID = 0'), 'TOOL, an identity column');
  Isql('new.fdb', 'INSERT INTO CITY (ID) VALUES (2);'#13#10'COMMIT;'#13#10);
  Assert.AreEqual('2', Value('new.fdb', 'SELECT COUNT(*) FROM CITY'), 'a child row with both defaults');
  Isql('new.fdb', 'DELETE FROM CITY WHERE ID = 2;'#13#10'COMMIT;'#13#10);
  Good(['regen-verify', '--plan-dir', P('plan'), '--source', Conn('src.fdb'), '--target', Conn('new.fdb')]);
end;

procedure TDLV290RegenNone.EmptyBuildHasRecords;
begin
  NeedFirebird;
  FFx.Put('s.sql', DDL);
  NewRepo('r.dlrepo', ['--ddl', P('s.sql')]);
  SaveRecords('r.dlrepo');
  Good(['regen-plan', '--repo', P('r.dlrepo'), '--output', P('plan')]);
  Good(['regen-build', '--plan-dir', P('plan'), '--target', Conn('new.fdb'), '--apply']);
  Assert.AreEqual('N/A', Value('new.fdb', 'SELECT NAME FROM COUNTRY WHERE ID = 0'));
  Assert.AreEqual('1', Value('new.fdb', 'SELECT COUNT(*) FROM MEASURE'));
  Assert.AreEqual('0', Value('new.fdb', 'SELECT COUNT(*) FROM CITY'));
end;

procedure TDLV290RegenNone.VerifyReportsMissingRecord;
begin
  NeedFirebird;
  Isql('', 'CREATE DATABASE ''' + P('src.fdb') + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10 + DDL + 'COMMIT;'#13#10 + ROWS);
  NewRepo('r.dlrepo', ['--connection', Conn('src.fdb')]);
  SaveRecords('r.dlrepo');
  Good(['regen-plan', '--repo', P('r.dlrepo'), '--source', Conn('src.fdb'), '--output', P('plan')]);
  Good(['regen-build', '--plan-dir', P('plan'), '--source', Conn('src.fdb'), '--target', Conn('new.fdb'), '--apply']);
  Isql('new.fdb', 'DELETE FROM MEASURE WHERE CODE = ''N/A'';'#13#10'DELETE FROM COUNTRY WHERE ID = 7;'#13#10'COMMIT;'#13#10);
  var R: TDLProcResult:= Verb(['regen-verify', '--plan-dir', P('plan'), '--source', Conn('src.fdb'), '--target', Conn('new.fdb')]);
  Assert.AreEqual(EXIT_FINDINGS, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(TRegEx.IsMatch(R.Both, 'MEASURE.*none record'), Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(R.Both, 'COUNTRY');
end;

procedure TDLV290RegenNone.PlanWithoutRecordsIsUnchanged;
begin
  FFx.Put('s.sql', DDL);
  NewRepo('r.dlrepo', ['--ddl', P('s.sql')]);
  Good(['regen-plan', '--repo', P('r.dlrepo'), '--output', P('plan')]);
  Assert.IsFalse(TFile.Exists(P('plan\' + NONE_FILE)));
  Assert.IsFalse(FFx.Text('plan\30-load.json').Contains('none_key'));
  SaveRecords('r.dlrepo');
  Good(['regen-plan', '--repo', P('r.dlrepo'), '--output', P('plan2')]);
  Assert.IsTrue(TFile.Exists(P('plan2\' + NONE_FILE)), 'control: with records the file is there');
  { every other file but the load map, the report and the plan is the same }
  for var FileName: string in TDirectory.GetFiles(P('plan'), '*.sql') do
    Assert.AreEqual(TFile.ReadAllText(FileName), FFx.Text('plan2\' + TPath.GetFileName(FileName)), TPath.GetFileName(FileName));
end;

procedure TDLV290RegenNone.IncompleteRecordIsRefused;
begin
  FFx.Put('s.sql', DDL);
  NewRepo('r.dlrepo', ['--ddl', P('s.sql')]);
  SaveRecords('r.dlrepo');
  { a later script gives the table a required column without a default }
  FFx.Put('s2.sql', DDL.Replace('NAME VARCHAR(30) NOT NULL', 'NAME VARCHAR(30) NOT NULL, ISO VARCHAR(2) NOT NULL'));
  Good(['refresh-schema', '--repo', P('r.dlrepo'), '--ddl', P('s2.sql'), '--apply']);
  var R: TDLProcResult:= Verb(['regen-plan', '--repo', P('r.dlrepo'), '--output', P('plan')]);
  Assert.AreEqual(EXIT_REFUSED, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('ISO') and R.Both.Contains('--none-record'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(TFile.Exists(P('plan\plan.json')), 'a plan was written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290RegenNone);

end.