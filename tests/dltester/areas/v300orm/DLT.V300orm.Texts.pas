unit DLT.V300orm.Texts;

/// <summary>2.10: a character above 127 in a repository or in the evidence of an enumeration reaches the generated file as it is;
/// it was a question mark before.</summary>
/// <remarks>Category v300orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.T2c4.Common;

type
  /// <summary>Generated scripts and units with characters inside and outside the code page.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300OrmTexts = class
  strict private
    FFx: TC4Fx;
    FEmbed: string;
    function P(const pName: string): string;
    function Verb(const pArgs: TArray<string>): TDLProcResult;
    procedure Good(const pArgs: TArray<string>);
    procedure Isql(const pDb, pSql: string);
    procedure NewRepo;
    function WideCandidates: string;
    procedure Compiles(const pUnit: string);
  public
    /// <summary>A scratch folder and an embedded Firebird 4.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>regen-plan, then regen-build into a new database: the default of a column with two such characters arrives in the
    /// database, and regen-build does not refuse the plan it reads.</summary>
    [Test] procedure PlanBuildsTheSameText;
    /// <summary>The scripts of repo ddl, run by isql -ch UTF8 as their first line says, give the same default.</summary>
    [Test] procedure DdlScriptsRunInIsql;
    /// <summary>repo gen-const from a repository file with such a character in its name: the header comment has the name, the unit is
    /// UTF-8 with a mark and compiles.</summary>
    [Test] procedure ConstUnitNamesItsSource;
    /// <summary>repo gen-orm: a text default keeps the letters, as character codes; the unit stays 7-bit ASCII, so update-orm still
    /// works on it.</summary>
    [Test] procedure RowClassKeepsDefaultText;
    /// <summary>repo enum-gen for a column with such a character in its name: the unit has the name and compiles.</summary>
    [Test] procedure EnumUnitNamesItsColumn;
    /// <summary>repo alter-table --to-bytetag for that column: the scripts and the report have the quoted name; 2.9 refused it.</summary>
    [Test] procedure ByteTagScriptQuotesTheName;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, Winapi.Windows, DLT.Paths, DLT.T3s1.Common, DLT.T4e.Dcc;

const
  { sharp s, in every western code page, and the euro sign, in none of the older ones }
  STREET = 'Stra'#$00DF'e'#$20AC;
  WIDE_COLUMN = 'ST'#$00C4'TUS';
  BOM_START = $EF;
  MSG_LEN = 1500;
  ISQL_TIMEOUT_MS = 120000;
  REPO_FILE = 'Gr'#$00F6#$00DF'e.dlrepo';

function TDLV300OrmTexts.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

procedure TDLV300OrmTexts.Setup;
begin
  FFx:= TC4Fx.Create('v300ormtexts');
  FEmbed:= TT4eDcc.FirebirdEmbed(P('fb'));
  if FEmbed <> '' then
    SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
end;

procedure TDLV300OrmTexts.TearDown;
begin
  SetEnvironmentVariable('FIREBIRD', nil);
  FreeAndNil(FFx);
end;

function TDLV300OrmTexts.Verb(const pArgs: TArray<string>): TDLProcResult;
begin
  var All: TArray<string>:= ['repo'];
  Result:= TT3.Go(FFx, All + pArgs);
end;

procedure TDLV300OrmTexts.Good(const pArgs: TArray<string>);
begin
  var R: TDLProcResult:= Verb(pArgs);
  Assert.AreEqual(0, Integer(R.ExitCode), string.Join(' ', pArgs) + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

{ -b: isql ends with an error code at the first statement that fails }
procedure TDLV300OrmTexts.Isql(const pDb, pSql: string);
begin
  var Exe: string:= TPath.Combine(FEmbed, 'isql.exe');
  for var Home: string in ['C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0'] do
    if TFile.Exists(TPath.Combine(Home, 'isql.exe')) and not TFile.Exists(Exe) then
      TFile.Copy(TPath.Combine(Home, 'isql.exe'), Exe);
  var Script: string:= pSql;
  if not TFile.Exists(Script) then
  begin
    FFx.Put('run.sql', pSql);
    Script:= P('run.sql');
  end;
  var Args: TArray<string>:= ['-q', '-b', '-ch', 'UTF8', '-user', 'SYSDBA', '-password', 'masterkey', '-i', Script];
  if pDb <> '' then
    Args:= Args + [P(pDb)];
  var R: TDLProcResult:= TDLProcess.Run(Exe, Args, FFx.Work, ISQL_TIMEOUT_MS);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300OrmTexts.NewRepo;
begin
  TFile.WriteAllText(P('in.sql'), 'CREATE TABLE AA (ID INTEGER NOT NULL, KIND VARCHAR(9) CHARACTER SET UTF8 DEFAULT ''' + STREET +
    ''' NOT NULL, CONSTRAINT PK_AA PRIMARY KEY (ID));', TEncoding.UTF8);
  Good(['init', '--repo', P(REPO_FILE)]);
  Good(['seed-fb', '--repo', P(REPO_FILE), '--ddl', P('in.sql'), '--apply']);
end;

const
  { fails with a division by zero unless the default is the text, byte for byte }
  CHECK_DEFAULT = 'INSERT INTO AA (ID) VALUES (1);'#13#10'COMMIT;'#13#10 +
    'SELECT 1 / (SELECT COUNT(*) FROM AA WHERE KIND = _UTF8 X''53747261C39F65E282AC'') FROM RDB$DATABASE;'#13#10;

procedure TDLV300OrmTexts.PlanBuildsTheSameText;
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  NewRepo;
  Good(['regen-plan', '--repo', P(REPO_FILE), '--output', P('plan')]);
  Assert.Contains(TFile.ReadAllText(P('plan\20-tables.sql'), TEncoding.UTF8), STREET);
  Good(['regen-build', '--plan-dir', P('plan'), '--target', 'Database=' + P('new.fdb') + ';User_Name=SYSDBA;Password=masterkey', '--apply']);
  Isql('new.fdb', CHECK_DEFAULT);
end;

procedure TDLV300OrmTexts.DdlScriptsRunInIsql;
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  NewRepo;
  TDirectory.CreateDirectory(P('ddl'));
  Good(['ddl', '--repo', P(REPO_FILE), '--output', P('ddl')]);
  Isql('', 'CREATE DATABASE ''' + P('ddl.fdb') + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10);
  Isql('ddl.fdb', P('ddl\ddl-1-tables.sql'));
  Isql('ddl.fdb', CHECK_DEFAULT);
end;

procedure TDLV300OrmTexts.Compiles(const pUnit: string);
begin
  Assert.AreEqual<Integer>(BOM_START, TFile.ReadAllBytes(P(pUnit + '.pas'))[0], 'UTF-8 with a mark');
  FFx.Put('Probe.dpr', 'program Probe;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  ' + pUnit + ' in ''' + pUnit + '.pas'';'#13#10'begin'#13#10'end.'#13#10);
  var R: TDLProcResult:= TT4eDcc.Dcc64(FFx.Work, 'Probe.dpr', '-NSSystem;Winapi;System.Win;Data');
  Assert.IsTrue(TT4eDcc.BuildOk(R.Both, ['BUILD_EXITCODE=0'], ''), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300OrmTexts.ConstUnitNamesItsSource;
begin
  NewRepo;
  Good(['gen-const', '--repo', P(REPO_FILE), '--output', P('uFieldRegistry.pas')]);
  Assert.Contains(TFile.ReadAllText(P('uFieldRegistry.pas'), TEncoding.UTF8), TPath.GetFileNameWithoutExtension(REPO_FILE));
  Compiles('uFieldRegistry');
end;

procedure TDLV300OrmTexts.RowClassKeepsDefaultText;
begin
  NewRepo;

  TDirectory.CreateDirectory(P('orm'));
  Good(['gen-orm', '--repo', P(REPO_FILE), '--code-dir', P('orm'), '--apply', '--no-backup', '--no-manifest']);
  var Text: string:= TFile.ReadAllText(P('orm\uAA.PAS'));
  Assert.Contains(Text, '''Stra''#$00DF''e''#$20AC''''');

  Good(['update-orm', '--repo', P(REPO_FILE), '--code-dir', P('orm'), '--apply', '--no-backup', '--no-manifest']);
  Assert.AreEqual(Text, TFile.ReadAllText(P('orm\uAA.PAS')), False);
end;

{ the evidence of the enum fixture with the column STATUS renamed; returns the file }
function TDLV300OrmTexts.WideCandidates: string;
begin
  Result:= P('candidates.json');
  TFile.WriteAllText(Result, TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\v165\ormtc\candidates.json')).Replace('STATUS', WIDE_COLUMN), TEncoding.UTF8);
end;

procedure TDLV300OrmTexts.EnumUnitNamesItsColumn;
begin
  var R: TDLProcResult:= Verb(['enum-gen', '--in', WideCandidates, '--output', P('uWide.pas')]);
  Assert.IsTrue(TFile.Exists(P('uWide.pas')), Copy(R.Both, 1, MSG_LEN));
  Assert.Contains(TFile.ReadAllText(P('uWide.pas'), TEncoding.UTF8), WIDE_COLUMN);
  Compiles('uWide');
end;

procedure TDLV300OrmTexts.ByteTagScriptQuotesTheName;
begin
  var R: TDLProcResult:= Verb(['alter-table', '--to-bytetag', '--in', WideCandidates, '--map', 'ORDERS.' + WIDE_COLUMN + '=TOrderState', '--output', P('alter')]);
  Assert.IsTrue(TFile.Exists(P('alter\alter.sql')), Copy(R.Both, 1, MSG_LEN));
  for var Name: string in ['alter.sql', 'rollback.sql'] do
    Assert.Contains(TFile.ReadAllText(P('alter\' + Name), TEncoding.UTF8), '"' + WIDE_COLUMN);
  Assert.Contains(TFile.ReadAllText(P('alter\report.txt'), TEncoding.UTF8), WIDE_COLUMN);
  Assert.Contains(R.Both, 'isql -ch UTF8');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300OrmTexts);

end.