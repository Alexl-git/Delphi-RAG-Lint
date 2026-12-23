unit DLT.V240fieldimptail24b.SeqMax;

/// <summary>2.4 row FIELDIMPTAIL24B (O-ORM9 item 2a): a regen-build target whose rows came from a seed folder (no
/// --source) leaves every generator at its start; after the load the generator named by DL_FIELDS_INFO.SEQUENCE_NAME
/// must be set to max(key column), never lowered; a generator the source feeds keeps the source value.</summary>
/// <remarks>Category v240fieldimptail24b. Runs the spawned engine against a PRIVATE embedded Firebird 4 (client and engine13 copied
/// from an installed Firebird 4 into the fixture's scratch folder, Providers = Engine13, FIREBIRD restored afterwards); the
/// scratch databases live under the fixture folder and are dropped with it. Without Firebird 4 each test passes with a SKIP.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The generator-past-max checks.</summary>
  [TestFixture]
  [Category('v240fieldimptail24b')]
  TDLV240fieldimptail24bSeqMax = class
  strict private
    FRan: Boolean;
    FSkipped: Boolean;
    FBuildsOk: Boolean;
    FSeedShared: string;
    FSeedEmpty: string;
    FSourceFed: string;
  public
    /// <summary>Builds the seed-fed and the source-fed target once and reads the generators back with isql.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Control: both builds exit 0 (so a red check below is about the generator, not a failed build).</summary>
    [Test] procedure BuildsSucceed;
    /// <summary>RED on the base (generator stays 0): two tables name one generator, the bigger key (40) is in the table that
    /// sorts first, the smaller (3) after it; the generator ends at 40 -- raised to the max and not lowered by the
    /// second table.</summary>
    [Test] procedure SeedLoadRaisesSharedGeneratorToMaxAndNeverLowers;
    /// <summary>Control: a generator whose key column holds no rows stays at its start (0).</summary>
    [Test] procedure GeneratorOfAnEmptyTableStaysAtStart;
    /// <summary>Control: with a --source that has the generator, the target takes the source value (7), although the loaded
    /// keys reach 40.</summary>
    [Test] procedure SourceFedGeneratorKeepsTheSourceValue;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  FB_CANDIDATES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl:ok hardcoded-absolute-path@4f6e -- REVIEWED 2026-12-22 FIELDIMPTAIL24B: installed-Firebird probe, nothing is written there
  EXIT_OK = 0;
  ISQL_TIMEOUT_MS = 120000;
  SOURCE_VALUE = 7;
  MAX_KEY = 40;
  DDL = 'CREATE SEQUENCE G_ORD;'#13#10
    + 'CREATE SEQUENCE G_EMPTY;'#13#10
    + 'CREATE TABLE DL_FIELDS_INFO (TABLE_NAME VARCHAR(68) NOT NULL, FIELD_NAME VARCHAR(68) NOT NULL, SEQUENCE_NAME VARCHAR(35), CONSTRAINT PK_DLFI PRIMARY KEY (TABLE_NAME, FIELD_NAME));'#13#10
    + 'CREATE TABLE A_ORD (ID BIGINT NOT NULL, QTY SMALLINT, CONSTRAINT PK_A_ORD PRIMARY KEY (ID));'#13#10
    + 'CREATE TABLE B_LOW (ID BIGINT NOT NULL, NOTE VARCHAR(5), CONSTRAINT PK_B_LOW PRIMARY KEY (ID));'#13#10
    + 'CREATE TABLE C_EMPTY (ID BIGINT NOT NULL, NOTE VARCHAR(5), CONSTRAINT PK_C_EMPTY PRIMARY KEY (ID));'#13#10;

function FbHome: string;
begin
  Result:= '';
  for var C: string in FB_CANDIDATES do
    if TFile.Exists(TPath.Combine(C, 'plugins\engine13.dll')) then
      Exit(C);
end;

function Conn(const pFile: string): string;
begin
  Result:= 'Database=' + pFile + ';User_Name=SYSDBA;Password=masterkey';  // dl:ok hardcoded-connection-string@22dd -- REVIEWED 2026-12-22 FIELDIMPTAIL24B: private embedded Firebird scratch database with the test SYSDBA login
end;

procedure NewEmbed(const pSrc, pTarget: string);
begin
  for var D: string in [pTarget, TPath.Combine(pTarget, 'plugins'), TPath.Combine(pTarget, 'intl'), TPath.Combine(pTarget, 'tzdata')] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(TPath.Combine(pSrc, N), TPath.Combine(pTarget, N), True);
  for var F: string in TDirectory.GetFiles(pSrc) do
    if TRegEx.IsMatch(TPath.GetFileName(F), '^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(pSrc, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'intl')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'intl\' + TPath.GetFileName(F)), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'tzdata')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'tzdata\' + TPath.GetFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
end;

function RunIsql(const pIsql, pWork, pDb, pSql: string): string;
begin
  var F: string:= TPath.Combine(pWork, 'isql-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '') + '.sql');
  TFile.WriteAllText(F, pSql, TEncoding.ASCII);
  try
    var Args: TArray<string>:= ['-q', '-user', 'SYSDBA', '-password', 'masterkey', '-i', F];
    if pDb <> '' then
      Args:= Args + [pDb];
    Result:= TDLProcess.Run(pIsql, Args, pWork, ISQL_TIMEOUT_MS).Both;
  finally
    TFile.Delete(F);
  end;
end;

function GenValue(const pIsql, pWork, pDb, pGen: string): string;
begin
  var M: TMatch:= TRegEx.Match(RunIsql(pIsql, pWork, pDb, 'SELECT ''V='' || GEN_ID(' + pGen + ', 0) FROM RDB$DATABASE;'#13#10), 'V=(-?\d+)');
  Result:= (if M.Success then M.Groups[1].Value else 'unreadable');
end;

procedure Put(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, TEncoding.ASCII);
end;

procedure TDLV240fieldimptail24bSeqMax.SetupFixture;
begin
  FRan:= False;
  var Fb: string:= FbHome;
  FSkipped:= Fb = '';
  if FSkipped then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('v240fit24b');
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  try
    var Work: string:= Fx.Work;
    var Embed: string:= TPath.Combine(Work, 'fb');
    NewEmbed(Fb, Embed);
    SetEnvironmentVariable('FIREBIRD', PChar(Embed));
    var Isql: string:= TPath.Combine(Embed, 'isql.exe');
    var Seed: string:= TPath.Combine(Work, 'seed');
    TDirectory.CreateDirectory(Seed);
    Put(TPath.Combine(Work, 's.sql'), DDL);
    Put(TPath.Combine(Seed, 'DL_FIELDS_INFO.csv'), 'TABLE_NAME,FIELD_NAME,SEQUENCE_NAME'#13#10'A_ORD,ID,G_ORD'#13#10'B_LOW,ID,G_ORD'#13#10'C_EMPTY,ID,G_EMPTY'#13#10);
    Put(TPath.Combine(Seed, 'A_ORD.csv'), 'ID,QTY'#13#10'5,1'#13#10'40,2'#13#10'12,3'#13#10);
    Put(TPath.Combine(Seed, 'B_LOW.csv'), 'ID,NOTE'#13#10'3,x'#13#10);
    Put(TPath.Combine(Seed, 'C_EMPTY.csv'), 'ID,NOTE'#13#10);
    var R0: string:= TPath.Combine(Work, 'r0.dlrepo');
    var T1: string:= TPath.Combine(Work, 't1.fdb');
    var Ok1: Boolean:= (TT3.Go(Fx, ['repo', 'init', '--repo', R0]).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'seed-fb', '--repo', R0, '--ddl', TPath.Combine(Work, 's.sql'), '--apply']).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'regen-plan', '--repo', R0, '--seed-dir', Seed, '--output', TPath.Combine(Work, 'plan0')]).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'regen-build', '--plan-dir', TPath.Combine(Work, 'plan0'), '--seed-dir', Seed, '--target', Conn(T1), '--apply']).ExitCode = EXIT_OK);
    FSeedShared:= (if Ok1 then GenValue(Isql, Work, T1, 'G_ORD') else 'no build');
    FSeedEmpty:= (if Ok1 then GenValue(Isql, Work, T1, 'G_EMPTY') else 'no build');
    // the source: the same shape, the keys reach 40, its generator stands at 7
    var A: string:= TPath.Combine(Work, 'a.fdb');
    var Made: string:= RunIsql(Isql, Work, '', 'CREATE DATABASE ''' + A + ''' USER ''SYSDBA'' PASSWORD ''masterkey'' DEFAULT CHARACTER SET UTF8;'#13#10 + DDL
      + 'INSERT INTO DL_FIELDS_INFO VALUES (''A_ORD'', ''ID'', ''G_ORD'');'#13#10'INSERT INTO DL_FIELDS_INFO VALUES (''B_LOW'', ''ID'', ''G_ORD'');'#13#10
      + 'INSERT INTO A_ORD VALUES (5, 1);'#13#10'INSERT INTO A_ORD VALUES (' + IntToStr(MAX_KEY) + ', 2);'#13#10'INSERT INTO B_LOW VALUES (3, ''x'');'#13#10
      + 'SET GENERATOR G_ORD TO ' + IntToStr(SOURCE_VALUE) + ';'#13#10'COMMIT;'#13#10);
    Assert.IsTrue(TFile.Exists(A), 'isql did not create the source database: ' + Made);
    var R1: string:= TPath.Combine(Work, 'r1.dlrepo');
    var T2: string:= TPath.Combine(Work, 't2.fdb');
    var Ok2: Boolean:= (TT3.Go(Fx, ['repo', 'init', '--repo', R1]).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'seed-fb', '--repo', R1, '--connection', Conn(A), '--apply']).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'regen-plan', '--repo', R1, '--source', Conn(A), '--output', TPath.Combine(Work, 'plan1')]).ExitCode = EXIT_OK)
      and (TT3.Go(Fx, ['repo', 'regen-build', '--plan-dir', TPath.Combine(Work, 'plan1'), '--source', Conn(A), '--target', Conn(T2), '--apply']).ExitCode = EXIT_OK);
    FSourceFed:= (if Ok2 then GenValue(Isql, Work, T2, 'G_ORD') else 'no build');
    FBuildsOk:= Ok1 and Ok2;
    FRan:= True;
  finally
    SetEnvironmentVariable('FIREBIRD', (if Saved = '' then nil else PChar(Saved)));
    Fx.Free;
  end;
end;

procedure TDLV240fieldimptail24bSeqMax.BuildsSucceed;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.IsTrue(FRan and FBuildsOk, 'the seed-fed and the source-fed regen-build must both exit 0');
end;

procedure TDLV240fieldimptail24bSeqMax.SeedLoadRaisesSharedGeneratorToMaxAndNeverLowers;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual(IntToStr(MAX_KEY), FSeedShared, 'G_ORD after a seed-fed load (keys 5, 40, 12 and 3)');
end;

procedure TDLV240fieldimptail24bSeqMax.GeneratorOfAnEmptyTableStaysAtStart;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual('0', FSeedEmpty, 'G_EMPTY: no rows, no raise');
end;

procedure TDLV240fieldimptail24bSeqMax.SourceFedGeneratorKeepsTheSourceValue;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual(IntToStr(SOURCE_VALUE), FSourceFed, 'G_ORD after a source-fed load (the source stands at 7, the keys reach 40)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240fieldimptail24bSeqMax);

end.