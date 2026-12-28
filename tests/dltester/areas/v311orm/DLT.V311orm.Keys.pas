unit DLT.V311orm.Keys;

/// <summary>2.11 lane ORM311: keys Firebird treats in a way of its own, the key text of the client, and columns whose value would be cut.</summary>
/// <remarks>The program of the server units runs on a private embedded Firebird 4. Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>Identity columns, keys without a database key, key text, TIME WITH TIME ZONE.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmKeys = class
  strict private
    FRig: TOrmRig;
  public
    /// <summary>The scratch folder with the scripts.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A row with a key of its own in a GENERATED ALWAYS column is stored and changed; a key only the repository has finds the row.
    /// </summary>
    [Test] procedure RowsAreFoundByTheirKey;
    /// <summary>A table whose key the database has too gets no MATCHING, and one without an identity column no OVERRIDING.</summary>
    [Test] procedure OtherTablesAreUnchanged;
    /// <summary>The key text of the client: fractions of a second, the offset, all digits, whatever the settings of the computer; the separator
    /// in a text key is refused.</summary>
    [Test] procedure ClientKeyText;
    /// <summary>gen-orm, gen-dataservice, update-orm and gen-orm-tests refuse a table with a TIME WITH TIME ZONE column and name it; the
    /// table with a TIME column is written.</summary>
    [Test] procedure TimeWithZoneIsRefused;
    /// <summary>The way out of the message works: without a FIELD_KIND the column is left out and the table is written.</summary>
    [Test] procedure ColumnCanBeLeftOut;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DLT.Paths, DLT.T3s1.Common, DLT.T4ds1.Common, DLT.V270ormbin27.Common;

const
  REPO = 'k.dlrepo';
  UNITS = 'orm';
  ZONE_SCRIPT = 'zone.sql';
  STUBS = 'tests\fieldrepo\ormgen';

procedure TDLV311OrmKeys.Setup;
begin
  FRig:= TOrmRig.Create('v311keys');
end;

procedure TDLV311OrmKeys.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV311OrmKeys.RowsAreFoundByTheirKey;
begin
  FRig.NewRepository(REPO, 'keys.sql');
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET PRIMARY_KEY = 1 WHERE TABLE_NAME = ''NO_DB_KEY'' AND FIELD_NAME IN (''ID'', ''PART'')'));
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET PRIMARY_KEY = CASE FIELD_NAME WHEN ''CODE'' THEN 1 ELSE 0 END WHERE TABLE_NAME = ''OTHER_KEY'''));
  FRig.Generate(REPO, UNITS);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'Keys', FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', 'Keys', 'keys.sql'), 'ALL OK');
end;

procedure TDLV311OrmKeys.OtherTablesAreUnchanged;
begin
  FRig.NewRepository(REPO, 'names.sql');
  FRig.Generate(REPO, UNITS);
  for var Table: string in ['LINKS', 'LONE', 'KEYLESS', 'KEYS_OF_ALL_KINDS'] do
  begin
    var Text: string:= FRig.Fx.Text(UNITS + '\u' + Table + '_SERVER.PAS');
    Assert.Contains(Text, 'QRYSave.CommandText.Add(', Table);
    Assert.DoesNotContain(Text, 'MATCHING', Table);
    Assert.DoesNotContain(Text, 'OVERRIDING', Table);
  end;
end;

procedure TDLV311OrmKeys.ClientKeyText;
begin
  FRig.NewRepository(REPO, 'names.sql');
  var Dir: string:= FRig.Fx.P(UNITS);
  TDirectory.CreateDirectory(Dir);
  for var FileName: string in TDirectory.GetFiles(TDLPaths.Repo(STUBS), '*.pas') do
    TFile.Copy(FileName, TPath.Combine(Dir, TPath.GetFileName(FileName)));
  var Common: TArray<string>:= ['--code-dir', Dir, '--stream-form', 'both', '--table', 'LINKS,KEYS_OF_ALL_KINDS', '--no-manifest', '--no-backup', '--apply'];
  FRig.Verb(REPO, ['gen-orm'] + Common);
  FRig.Verb(REPO, ['gen-dataservice', '--server-dir', Dir, '--client-dir', Dir] + Common);
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, WIN64_BITS, 'ClientKeys', Dir, 'out'), 1, SHOWN_LEN));
  Assert.Contains(StartProgram(FRig.Fx, 'out', 'ClientKeys', []), 'ALL OK');
end;

procedure TDLV311OrmKeys.TimeWithZoneIsRefused;
const
  EXIT_REFUSED = 1;
  EXIT_KEPT = 5;
begin
  FRig.NewRepository(REPO, ZONE_SCRIPT);
  var Dir: string:= FRig.Fx.P(UNITS);
  TDirectory.CreateDirectory(Dir);
  { units a version before 2.11 wrote }
  for var FileName: string in ['iOPENING.PAS', 'uOPENING.PAS', 'uOPENING_SERVER.PAS'] do
    TFile.WriteAllText(TPath.Combine(Dir, FileName), 'unit X;'#13#10);
  var Folders: TArray<string>:= ['--code-dir', Dir, '--no-manifest', '--no-backup', '--apply'];
  var Calls: TArray<TArray<string>>:= [['gen-orm', '--base-units', 'on'] + Folders, ['gen-dataservice', '--base-units', 'on', '--server-dir', Dir] + Folders,
    ['update-orm', '--server-dir', Dir] + Folders, ['gen-orm-tests', '--tests-dir', FRig.Fx.P(UNITS), '--apply']];
  for var Call: TArray<string> in Calls do
  begin
    var Output: string:= FRig.Verb(REPO, Call, if Call[0] = 'update-orm' then EXIT_KEPT else EXIT_REFUSED).Both;
    Assert.Contains(Output, 'REFUSED', Call[0]);
    Assert.Contains(Output, 'column OPENS is a TIME WITH TIME ZONE', Call[0]);
  end;
  Assert.AreEqual('unit X;'#13#10, FRig.Fx.Text(UNITS + '\uOPENING.PAS'), 'the unit is as it was');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, 'uPLAIN_TIME.PAS')), 'control: the other table');
  Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, 'uPLAIN_TIME_SERVER.PAS')), 'control: its service');
end;

procedure TDLV311OrmKeys.ColumnCanBeLeftOut;
const
  KINDS = 'SELECT CAST(FIELD_KIND AS TEXT) FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''PLAIN_TIME'' AND FIELD_NAME = ''ID''';
begin
  FRig.NewRepository(REPO, ZONE_SCRIPT);
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET FIELD_KIND = NULL WHERE FIELD_NAME = ''OPENS'' AND TABLE_NAME = ''OPENING'''));
  FRig.Generate(REPO, UNITS);
  Assert.Contains(FRig.Fx.Text(UNITS + '\uOPENING_SERVER.PAS'), 'NAME');
  Assert.DoesNotContain(FRig.Fx.Text(UNITS + '\uOPENING_SERVER.PAS'), 'OPENS');
  { the next refresh-schema keeps the decision and says so; a row that never had the facts of the schema gets its kind }
  Assert.AreEqual(0, TT4.Exec(FRig.Fx.P(REPO), 'UPDATE DL_FIELDS_INFO SET FIELD_KIND = NULL, FIELD_TYPE = NULL WHERE TABLE_NAME = ''PLAIN_TIME'' AND FIELD_NAME = ''ID'''));
  var Output: string:=   FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(ZONE_SCRIPT), '--apply']).Both;
  Assert.Contains(Output, 'OPENING.OPENS: FIELD_KIND is NULL and stays so');
  FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--table', 'OPENING', '--no-manifest', '--no-backup', '--apply']);
  Assert.DoesNotContain(FRig.Fx.Text(UNITS + '\uOPENING.PAS'), 'OPENS');
  Assert.AreEqual('1', TT4.One(FRig.Fx, FRig.Fx.P(REPO), KINDS), 'control');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmKeys);

end.
