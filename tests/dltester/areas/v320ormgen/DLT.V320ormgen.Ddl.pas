unit DLT.V320ormgen.Ddl;

/// <summary>2.20 lane ORMGEN320: what `repo seed-fb --ddl` and `repo refresh-schema --ddl` read wrongly or left out.</summary>
/// <remarks>The expected types were read from RDB$FIELDS of Firebird 4.0 for the same script (1 Jan 2027).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The DDL reader; no database.</summary>
  [TestFixture]
  [Category('v320ormgen')]
  TDLV320DdlTest = class
  public
    /// <summary>Type, sub type, length in characters and character set of a column and of a domain.</summary>
    [TestCase('nchar varying', 'NCHAR VARYING(10)|37|0|10|ISO8859_1', '|')]
    [TestCase('nchar', 'NCHAR(10)|14|0|10|ISO8859_1', '|')]
    [TestCase('national char varying', 'NATIONAL CHAR VARYING(8)|37|0|8|ISO8859_1', '|')]
    [TestCase('float', 'FLOAT|10|0|0|', '|')]
    [TestCase('float 24', 'FLOAT(24)|10|0|0|', '|')]
    [TestCase('float 25', 'FLOAT(25)|27|0|0|', '|')]
    [TestCase('float 53', 'FLOAT(53)|27|0|0|', '|')]
    [TestCase('long float', 'LONG FLOAT|27|0|0|', '|')]
    [TestCase('blob head', 'BLOB(80, 1)|261|1|0|', '|')]
    [TestCase('blob head 0', 'BLOB(80, 0)|261|0|0|', '|')]
    [TestCase('blob segment', 'BLOB(100)|261|0|0|', '|')]
    [TestCase('blob own type', 'BLOB SUB_TYPE -5|261|-5|0|', '|')]
    [TestCase('blob text', 'BLOB SUB_TYPE TEXT SEGMENT SIZE 80|261|1|0|', '|')]
    procedure Types(const pSql: string; pFieldType, pSubType, pChars: Integer; const pCharset: string);
    /// <summary>Each ADD of one ALTER TABLE is a column or constraint of its own.</summary>
    [Test] procedure AlterTableWithSeveralClauses;
    /// <summary>A clause that is no ADD is listed with its text, the others are read.</summary>
    [Test] procedure OtherClausesAreListed;
    /// <summary>RECREATE TABLE is read and replaces the table declared before; other tables stay.</summary>
    [Test] procedure RecreateTable;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbDdl,
  DRagLint.FieldRepo.FbSchemaRead;

{ the columns of a table as NAME:type:null flag, in the order of the script }
function ColumnsOf(const pRead: TFbDdlResult; const pTable: string): string;
begin
  Result := '';
  for var VPos: Integer := 0 to High(pRead.Model.Columns) do
    for var VCol: TFbColumn in pRead.Model.Columns do
      if (VCol.TableName = pTable) and (VCol.Position = VPos) then
        Result := Result + Format('%s:%d:%d ', [VCol.ColumnName, VCol.FieldType, VCol.NullFlag]);
end;

{ the constraints of a table as NAME(columns) }
function KeysOf(const pRead: TFbDdlResult; const pTable: string): string;
begin
  Result := '';
  for var VKey: TFbConstraint in pRead.Model.Constraints do
    if VKey.TableName = pTable then
      Result := Result + VKey.Name + '(' + string.Join(',', VKey.Columns) + ') ';
end;

procedure TDLV320DdlTest.Types(const pSql: string; pFieldType, pSubType, pChars: Integer; const pCharset: string);
begin
  var VRead: TFbDdlResult := ReadDdlText('CREATE DOMAIN D AS ' + pSql + ';' + sLineBreak + 'CREATE TABLE T (C ' + pSql + ' NOT NULL, E D);', 't.sql');
  Assert.AreEqual(Format('C:%d:1 E:%0:d:0 ', [pFieldType]), ColumnsOf(VRead, 'T'));
  for var VCol: TFbColumn in VRead.Model.Columns do
  begin
    Assert.AreEqual(pSubType, VCol.SubType, VCol.ColumnName);
    Assert.AreEqual(pChars, VCol.CharLength, VCol.ColumnName);
    Assert.AreEqual(pCharset, VCol.Charset, VCol.ColumnName);
  end;
  Assert.AreEqual<Integer>(0, Length(VRead.Unknown));
end;

procedure TDLV320DdlTest.AlterTableWithSeveralClauses;
begin
  var VRead: TFbDdlResult := ReadDdlText('CREATE TABLE T (ID INTEGER NOT NULL);' + sLineBreak +
    'ALTER TABLE T ADD N1 INTEGER, ADD N2 VARCHAR(20) NOT NULL, ADD CONSTRAINT UQ_T UNIQUE (N2, ID),' + sLineBreak +
    '  ADD COLUMN N3 NUMERIC(9,2) DEFAULT 1, ADD PRIMARY KEY (ID);', 't.sql');
  Assert.AreEqual('ID:8:1 N1:8:0 N2:37:1 N3:8:0 ', ColumnsOf(VRead, 'T'));
  Assert.AreEqual('INTEG_T_PK_1(ID) UQ_T(N2,ID) ', KeysOf(VRead, 'T'));
  Assert.AreEqual<Integer>(0, Length(VRead.Unknown));
end;

procedure TDLV320DdlTest.OtherClausesAreListed;
begin
  var VRead: TFbDdlResult := ReadDdlText('CREATE TABLE T (ID INTEGER);' + sLineBreak + 'ALTER TABLE T ALTER ID POSITION 1, ADD N4 DATE, DROP N5;' +
    sLineBreak + 'ALTER TABLE T DROP N6;', 't.sql');
  Assert.AreEqual('ID:8:0 N4:12:0 ', ColumnsOf(VRead, 'T'));
  Assert.AreEqual<Integer>(3, Length(VRead.Unknown));
  Assert.AreEqual('ALTER TABLE T ALTER ID POSITION 1', VRead.Unknown[0].Text);
  Assert.AreEqual('ALTER TABLE T DROP N5', VRead.Unknown[1].Text);
  Assert.AreEqual('ALTER TABLE T DROP N6', VRead.Unknown[2].Text);
  Assert.AreEqual(3, VRead.Unknown[2].Line);
end;

procedure TDLV320DdlTest.RecreateTable;
begin
  var VRead: TFbDdlResult := ReadDdlText('CREATE TABLE T (ID INTEGER NOT NULL PRIMARY KEY, GONE DATE);' + sLineBreak +
    'CREATE INDEX IX_GONE ON T (GONE);' + sLineBreak + 'CREATE TABLE T_PK (ID INTEGER NOT NULL PRIMARY KEY);' + sLineBreak +
    'RECREATE TABLE T (ID BIGINT NOT NULL PRIMARY KEY, V VARCHAR(5));' + sLineBreak +
    'RECREATE GLOBAL TEMPORARY TABLE G (ID INTEGER) ON COMMIT PRESERVE ROWS;', 't.sql');
  Assert.AreEqual('ID:16:1 V:37:0 ', ColumnsOf(VRead, 'T'));
  Assert.AreEqual('INTEG_T_PK_1(ID) ', KeysOf(VRead, 'T'));
  Assert.AreEqual('INTEG_T_PK_PK_1(ID) ', KeysOf(VRead, 'T_PK'), 'control: another table');
  Assert.AreEqual('ID:8:0 ', ColumnsOf(VRead, 'G'));
  Assert.AreEqual<Integer>(0, Length(VRead.Model.Indices));
  Assert.AreEqual<Integer>(3, Length(VRead.Model.Tables));
  Assert.AreEqual<Integer>(0, Length(VRead.Unknown));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320DdlTest);

end.
