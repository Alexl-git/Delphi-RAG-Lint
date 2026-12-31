unit DLT.V315reporest.Ddl;

/// <summary>2.15 REPOREST315: `repo seed-fb --ddl` stores the types that Firebird 4 stores, and `repo refresh-schema` names a binary
/// column by its declaration.</summary>
/// <remarks>The expected types were read from RDB$FIELDS of Firebird 4.0 for the same declarations (30 Dec 2026).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.V315reporest.Base;

type
  /// <summary>The DDL reader against the measured types; no database.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315DdlTypesTest = class
  public
    /// <summary>DECIMAL up to 9 digits is an INTEGER, with a scale and in a domain too; NUMERIC up to 4 digits is a SMALLINT.</summary>
    [TestCase('decimal 1', 'DECIMAL(1,0)|8|1', '|')]
    [TestCase('decimal 4', 'DECIMAL(4,0)|8|4', '|')]
    [TestCase('decimal 4,2', 'DECIMAL(4,2)|8|4', '|')]
    [TestCase('dec 2', 'DEC(2)|8|2', '|')]
    [TestCase('decimal 9', 'DECIMAL(9,2)|8|9', '|')]
    [TestCase('decimal 10', 'DECIMAL(10,0)|16|10', '|')]
    [TestCase('decimal 19', 'DECIMAL(19,0)|26|19', '|')]
    [TestCase('decimal', 'DECIMAL|8|9', '|')]
    [TestCase('numeric 4', 'NUMERIC(4,0)|7|4', '|')]
    [TestCase('numeric 4,2', 'NUMERIC(4,2)|7|4', '|')]
    [TestCase('numeric 5', 'NUMERIC(5,0)|8|5', '|')]
    procedure ExactNumbers(const pSql: string; pFieldType, pPrecision: Integer);
    /// <summary>Text without a character set has the default of CREATE DATABASE or ALTER DATABASE; a stated one, NCHAR and binary
    /// columns keep theirs; without such a statement it stays unknown ('').</summary>
    [Test] procedure DefaultCharset;
  end;

  /// <summary>refresh-schema over the engine.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315DdlTextTest = class(TDLV315RestBase)
  public
    /// <summary>VARCHAR in OCTETS that becomes VARBINARY, and CHAR that becomes BINARY, are named so.</summary>
    [Test] procedure BinaryIsNamed;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DRagLint.FieldRepo.FbDdl,
  DRagLint.FieldRepo.FbSchemaRead;

function ColumnOf(const pResult: TFbDdlResult; const pName: string): TFbColumn;
var
  VCol: TFbColumn;
begin
  Result := Default(TFbColumn);
  for VCol in pResult.Model.Columns do
    if VCol.ColumnName = pName then
      Exit(VCol);
  Assert.Fail('no column ' + pName);
end;

procedure TDLV315DdlTypesTest.ExactNumbers(const pSql: string; pFieldType, pPrecision: Integer);
var
  VRead: TFbDdlResult;
  VName: string;
begin
  VRead := ReadDdlText('CREATE DOMAIN D AS ' + pSql + ';' + sLineBreak + 'CREATE TABLE T (C ' + pSql + ', E D);', 't.sql');
  for VName in ['C', 'E'] do
  begin
    Assert.AreEqual(pFieldType, ColumnOf(VRead, VName).FieldType, VName);
    Assert.AreEqual(pPrecision, ColumnOf(VRead, VName).Precision, VName);
  end;
end;

procedure TDLV315DdlTypesTest.DefaultCharset;
const
  TABLE_SQL = 'CREATE DOMAIN D AS VARCHAR(7);' + sLineBreak +
    'CREATE TABLE T (A VARCHAR(10), B CHAR(5) CHARACTER SET WIN1252, N NCHAR(3), V VARBINARY(6), E D, I INTEGER, M BLOB SUB_TYPE TEXT, P BLOB);';

  procedure Check(const pHead, pDefault: string; pBytes: Integer);
  var
    VRead: TFbDdlResult;
  begin
    VRead := ReadDdlText(pHead + sLineBreak + TABLE_SQL, 't.sql');
    Assert.AreEqual(pDefault, ColumnOf(VRead, 'A').Charset, pHead);
    Assert.AreEqual(10 * pBytes, ColumnOf(VRead, 'A').FieldLength, pHead);
    Assert.AreEqual(10, ColumnOf(VRead, 'A').CharLength, pHead);
    Assert.AreEqual(0, ColumnOf(VRead, 'A').SubType, pHead);
    Assert.AreEqual(pDefault, ColumnOf(VRead, 'E').Charset, pHead + ' domain');
    Assert.AreEqual(pDefault, ColumnOf(VRead, 'M').Charset, pHead + ' text blob');
    Assert.AreEqual('WIN1252', ColumnOf(VRead, 'B').Charset, pHead);
    Assert.AreEqual('ISO8859_1', ColumnOf(VRead, 'N').Charset, pHead);
    Assert.AreEqual('OCTETS', ColumnOf(VRead, 'V').Charset, pHead);
    Assert.AreEqual('', ColumnOf(VRead, 'I').Charset, pHead);
    Assert.AreEqual('', ColumnOf(VRead, 'P').Charset, pHead);
  end;

begin
  Check('CREATE DATABASE ''x.fdb'' USER ''SYSDBA'' PAGE_SIZE 8192;', '', 1);
  Check('CREATE DATABASE ''x.fdb'' USER ''SYSDBA'' DEFAULT CHARACTER SET OCTETS;', 'OCTETS', 1);
  Check('CREATE DATABASE ''x.fdb'' DEFAULT CHARACTER SET utf8 COLLATION UNICODE_CI;', 'UTF8', 4);
  Check('ALTER DATABASE SET DEFAULT CHARACTER SET UTF8;', 'UTF8', 4);
end;

procedure TDLV315DdlTextTest.BinaryIsNamed;
var
  VR: TDLRunResult;
begin
  TFile.WriteAllText(TPath.Combine(FDir, 'old.sql'),
    'CREATE TABLE OCT (ID INTEGER NOT NULL PRIMARY KEY, C VARCHAR(255) CHARACTER SET OCTETS, D CHAR(8) CHARACTER SET OCTETS);'#13#10);
  TFile.WriteAllText(TPath.Combine(FDir, 'new.sql'), 'CREATE TABLE OCT (ID INTEGER NOT NULL PRIMARY KEY, C VARBINARY(255), D BINARY(8));'#13#10);
  VR := RunRepo(['refresh-schema', '--ddl', 'old.sql', '--table', 'OCT', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := RunRepo(['refresh-schema', '--ddl', 'new.sql', '--table', 'OCT']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, 'OCT.C: VARCHAR(255) -> VARBINARY(255)');
  Assert.Contains(VR.StdOut, 'OCT.D: CHAR(8) -> BINARY(8)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315DdlTypesTest);
  TDUnitX.RegisterTestFixture(TDLV315DdlTextTest);

end.