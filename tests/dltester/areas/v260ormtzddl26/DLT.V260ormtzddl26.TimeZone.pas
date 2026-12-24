unit DLT.V260ormtzddl26.TimeZone;

/// <summary>2.6 ORMTZDDL26: the offline DDL reader keeps WITH TIME ZONE. A TIMESTAMP WITH TIME ZONE is field type 29 and
/// a TIME WITH TIME ZONE is 28, written directly in a column, in a domain and in ALTER TABLE ADD; before, the three words
/// were skipped and the column was stored as 35 / 13, so the zone was lost silently.</summary>
/// <remarks>Category v260ormtzddl26. Pure: fixture\tz.sql is read through ReadDdlText, no database.</remarks>

interface

uses
  DUnitX.TestFramework, DRagLint.FieldRepo.FbDdl;

type
  /// <summary>WITH / WITHOUT TIME ZONE in the DDL reader.</summary>
  [TestFixture]
  [Category('v260ormtzddl26')]
  TDLV260OrmTzDdl26 = class
  strict private
    FRead: TFbDdlResult;
    procedure CheckType(const pColumn: string; pType, pLength: Integer);
  public
    /// <summary>Reads fixture\tz.sql once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>RED before the fix: the domain itself is type 29, 12 bytes, and keeps its default.</summary>
    [Test] procedure DomainKeepsZone;
    /// <summary>RED before the fix: a column USING the domain is type 29.</summary>
    [Test] procedure ColumnOfDomainKeepsZone;
    /// <summary>RED before the fix: the type written directly in a column is type 29 and its 'UTC' default is kept.</summary>
    [Test] procedure DirectColumnKeepsZone;
    /// <summary>RED before the fix: ALTER TABLE ADD with the type is type 29.</summary>
    [Test] procedure AddedColumnKeepsZone;
    /// <summary>RED before the fix: TIME WITH TIME ZONE is type 28, 8 bytes.</summary>
    [Test] procedure TimeKeepsZone;
    /// <summary>RED before the fix: the DDL writer gives TIMESTAMP WITH TIME ZONE back, and reading that again gives
    /// the same column type (stable).</summary>
    [Test] procedure WriterAndReaderAreStable;
    /// <summary>RED before the fix (ORM3's wish): a type clause the reader does not understand completely is listed in
    /// Unknown, naming the words, instead of being dropped silently.</summary>
    [Test] procedure UnknownTypeWordsAreListed;
    /// <summary>Control (GREEN before too): TIMESTAMP, TIMESTAMP WITHOUT TIME ZONE and TIME WITHOUT TIME ZONE stay
    /// 35 / 35 / 13, and NOT NULL after the clause is still read.</summary>
    [Test] procedure ControlWithoutZoneUnchanged;
    /// <summary>Control (GREEN before too): the fixture itself, fully understood, lists nothing as unknown.</summary>
    [Test] procedure ControlNothingUnknown;
    /// <summary>Control (GREEN before too): a copy of tests\fixtures\v169\chartstail\Sql\MS1.SQL gives no false 'type clause
    /// not understood' warning.</summary>
    [Test] procedure ControlMs1NoFalseWarning;
    /// <summary>The plan row's loop (repo ddl -> seed-fb -> repo ddl) at the reader level: the fixture is read, written back with the
    /// regen-plan writers (domains, then tables), read again; every domain and column keeps its type and length.</summary>
    [Test] procedure RegenLoopIsStable;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DLT.Paths, DRagLint.FieldRepo.FbSchemaRead, DRagLint.FieldRepo.RegenSql;

const
  T_TIME = 13;
  T_TIME_TZ = 28;
  T_TIMESTAMP_TZ = 29;
  T_TIMESTAMP = 35;
  { RDB$FIELD_LENGTH of the types in Firebird 4 }
  LEN_TIME = 4;
  LEN_TIMESTAMP = 8;
  LEN_TIME_TZ = 8;
  LEN_TIMESTAMP_TZ = 12;
  UTC_DEFAULT = '0001-01-01 00:00:00 UTC';
  ODD_WORDS = 'CREATE TABLE ODD26 (ID INTEGER NOT NULL PRIMARY KEY, X TIMESTAMP WITH LOCAL CLOCK);';

function ColumnOf(const pRead: TFbDdlResult; const pName: string): TFbColumn;
begin
  for var C: TFbColumn in pRead.Model.Columns do
    if SameText(C.ColumnName, pName) then
      Exit(C);
  Result:= Default(TFbColumn);
  Assert.Fail('column not read: ' + pName);
end;

procedure TDLV260OrmTzDdl26.SetupFixture;
begin
  FRead:= ReadDdlText(TFile.ReadAllText(TPath.Combine(TDLPaths.RepoRoot,
    'tests\dltester\areas\v260ormtzddl26\fixture\tz.sql')), 'tz.sql');
end;

procedure TDLV260OrmTzDdl26.CheckType(const pColumn: string; pType, pLength: Integer);
begin
  var C: TFbColumn:= ColumnOf(FRead, pColumn);
  Assert.AreEqual(pType, C.FieldType, pColumn + ' type');
  Assert.AreEqual(pLength, C.FieldLength, pColumn + ' length');
end;

procedure TDLV260OrmTzDdl26.DomainKeepsZone;
begin
  for var D: TFbDomain in FRead.Model.Domains do
    if SameText(D.Name, 'D_INSTANT') then
    begin
      Assert.AreEqual(T_TIMESTAMP_TZ, D.FieldType, 'type');
      Assert.AreEqual(LEN_TIMESTAMP_TZ, D.FieldLength, 'length');
      Assert.AreEqual(1, D.NullFlag, 'NOT NULL');
      Assert.IsTrue(D.DefaultSource.Contains(UTC_DEFAULT), 'default: ' + D.DefaultSource);
      Exit;
    end;
  Assert.Fail('domain D_INSTANT not read');
end;

procedure TDLV260OrmTzDdl26.ColumnOfDomainKeepsZone;
begin
  Assert.AreEqual('D_INSTANT', ColumnOf(FRead, 'BY_DOMAIN').DomainName);
  CheckType('BY_DOMAIN', T_TIMESTAMP_TZ, LEN_TIMESTAMP_TZ);
end;

procedure TDLV260OrmTzDdl26.DirectColumnKeepsZone;
begin
  CheckType('DIRECT_TZ', T_TIMESTAMP_TZ, LEN_TIMESTAMP_TZ);
  var C: TFbColumn:= ColumnOf(FRead, 'DIRECT_TZ');
  Assert.AreEqual(1, C.NullFlag, 'NOT NULL');
  Assert.IsTrue(C.DefaultSource.Contains(UTC_DEFAULT), 'default: ' + C.DefaultSource);
end;

procedure TDLV260OrmTzDdl26.AddedColumnKeepsZone;
begin
  CheckType('ADDED_TZ', T_TIMESTAMP_TZ, LEN_TIMESTAMP_TZ);
end;

procedure TDLV260OrmTzDdl26.TimeKeepsZone;
begin
  CheckType('DIRECT_TIME', T_TIME_TZ, LEN_TIME_TZ);
end;

procedure TDLV260OrmTzDdl26.WriterAndReaderAreStable;
begin
  var Written: string:= ColumnTypeText(ColumnOf(FRead, 'DIRECT_TZ'));
  Assert.AreEqual('TIMESTAMP WITH TIME ZONE', Written);
  var Again: TFbDdlResult:= ReadDdlText('CREATE TABLE AGAIN26 (X ' + Written + ');', 'again.sql');
  Assert.AreEqual(T_TIMESTAMP_TZ, ColumnOf(Again, 'X').FieldType, 'read again');
  Assert.AreEqual(Written, ColumnTypeText(ColumnOf(Again, 'X')), 'written again');
end;

procedure TDLV260OrmTzDdl26.UnknownTypeWordsAreListed;
begin
  var Strange: TFbDdlResult:= ReadDdlText(ODD_WORDS, 'odd.sql');
  for var U: TFbDdlUnknown in Strange.Unknown do
    if U.Text.Contains('LOCAL CLOCK') then
    begin
      Assert.AreEqual('odd.sql', U.FileName);
      Exit;
    end;
  Assert.Fail('WITH LOCAL CLOCK was dropped silently');
end;

procedure TDLV260OrmTzDdl26.ControlWithoutZoneUnchanged;
begin
  CheckType('PLAIN_TS', T_TIMESTAMP, LEN_TIMESTAMP);
  CheckType('PLAIN_WITHOUT', T_TIMESTAMP, LEN_TIMESTAMP);
  CheckType('PLAIN_DOMAIN', T_TIMESTAMP, LEN_TIMESTAMP);
  CheckType('PLAIN_TIME', T_TIME, LEN_TIME);
  Assert.AreEqual(1, ColumnOf(FRead, 'PLAIN_WITHOUT').NullFlag, 'NOT NULL after WITHOUT TIME ZONE');
end;

procedure TDLV260OrmTzDdl26.ControlNothingUnknown;
begin
  Assert.AreEqual(0, Integer(Length(FRead.Unknown)));
end;

procedure TDLV260OrmTzDdl26.ControlMs1NoFalseWarning;
begin
  var Ms1: TFbDdlResult:= ReadDdlText(TFile.ReadAllText(TPath.Combine(TDLPaths.RepoRoot,
    'tests\dltester\areas\v260ormtzddl26\fixture\ms1.sql')), 'ms1.sql');
  var VFalse: Integer:= 0;
  for var U: TFbDdlUnknown in Ms1.Unknown do
    if U.Text.StartsWith('type clause not understood') then
      Inc(VFalse);
  Assert.AreEqual(0, VFalse, 'false type-clause warnings');
  Assert.IsTrue(Length(Ms1.Model.Columns) > 0, 'MS1 read');
end;

procedure TDLV260OrmTzDdl26.RegenLoopIsStable;
begin
  var Script: string:= '';
  for var D: TFbDomain in FRead.Model.Domains do
    Script:= Script + DomainStatement(D) + ';' + #13#10;
  for var T: TFbTable in FRead.Model.Tables do
    Script:= Script + CreateTableStatement(T, FRead.Model) + ';' + #13#10;
  var Again: TFbDdlResult:= ReadDdlText(Script, 'loop.sql');
  Assert.AreEqual(Length(FRead.Model.Columns), Length(Again.Model.Columns), 'column count; script: ' + Script);
  for var C: TFbColumn in FRead.Model.Columns do
  begin
    var N: TFbColumn:= ColumnOf(Again, C.ColumnName);
    Assert.AreEqual(C.FieldType, N.FieldType, C.ColumnName + ' type');
    Assert.AreEqual(C.FieldLength, N.FieldLength, C.ColumnName + ' length');
  end;
  Assert.AreEqual(0, Integer(Length(Again.Unknown)), 'unknown after the loop');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260OrmTzDdl26);

end.
