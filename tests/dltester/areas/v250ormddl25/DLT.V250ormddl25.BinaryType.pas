unit DLT.V250ormddl25.BinaryType;

/// <summary>2.5 ORMDDL25: the DDL that repo regen-plan writes from the field repository (10-domains.sql, the inline
/// column types of 20-tables.sql and the type of every DOMAIN / COLUMN line of schema.facts) wrote a binary CHAR /
/// VARCHAR (RDB$FIELD_SUB_TYPE 1, the type Firebird 4 declares as BINARY(n) / VARBINARY(n)) as
/// "CHAR(n) CHARACTER SET OCTETS". Firebird 4 stores that declaration with sub type 0, so a database built from the
/// ORM3 repository lost the binary flag on D_BYTETAG, D_CODELETTER, D_INTTAG and D_MET1BUTTONS, and regen-verify
/// could not see it (both sides rendered the same text). Sub type 1 now renders BINARY(n) / VARBINARY(n); a CHAR /
/// VARCHAR in character set OCTETS with sub type 0 keeps "CHARACTER SET OCTETS".</summary>
/// <remarks>Category v250ormddl25. Pure: no database, no file. Notes: C:\TEMP\claude\lanes\v250\ORMDDL25\NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Binary CHAR / VARCHAR in the regen DDL.</summary>
  [TestFixture]
  [Category('v250ormddl25')]
  TDLV250OrmDdl25Test = class
  public
    /// <summary>RED on INT24: a CHAR(1) domain with sub type 1 is CREATE DOMAIN .. AS BINARY(1), a VARCHAR(144) one
    /// AS VARBINARY(144), with its DEFAULT kept.</summary>
    [Test] procedure BinaryDomainIsBinary;
    /// <summary>RED on INT24: an inline column type with sub type 1 is BINARY(n) (20-tables.sql and schema.facts).</summary>
    [Test] procedure BinaryInlineColumnIsBinary;
    /// <summary>Positive controls (GREEN on INT24 too): sub type 0 in OCTETS stays CHAR(n) CHARACTER SET OCTETS, a
    /// UTF8 CHAR keeps its character set, a domain-typed column is its quoted domain name.</summary>
    [Test] procedure TextTypesUnchanged;
  end;

implementation

uses
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenSql;

const
  T_CHAR = 14;
  T_VARCHAR = 37;
  SUB_TEXT = 0;
  SUB_BIN = 1;

function Domain(const pName: string; pType, pSub, pLength: Integer; const pCharset, pDefault: string): TFbDomain;
begin
  Result := Default(TFbDomain);
  Result.Name := pName;
  Result.FieldType := pType;
  Result.SubType := pSub;
  Result.FieldLength := pLength;
  Result.CharLength := pLength;
  Result.Charset := pCharset;
  Result.DefaultSource := pDefault;
end;

function Column(pType, pSub, pLength: Integer; const pCharset, pDomain: string): TFbColumn;
begin
  Result := Default(TFbColumn);
  Result.TableName := 'T';
  Result.ColumnName := 'C';
  Result.DomainName := pDomain;
  Result.FieldType := pType;
  Result.SubType := pSub;
  Result.FieldLength := pLength;
  Result.CharLength := pLength;
  Result.Charset := pCharset;
end;

procedure TDLV250OrmDdl25Test.BinaryDomainIsBinary;
begin
  Assert.AreEqual('CREATE DOMAIN "D_BYTETAG" AS BINARY(1)',
    DomainStatement(Domain('D_BYTETAG', T_CHAR, SUB_BIN, 1, 'OCTETS', '')));
  Assert.AreEqual('CREATE DOMAIN "D_CODELETTER" AS BINARY(1) DEFAULT ''A''',
    DomainStatement(Domain('D_CODELETTER', T_CHAR, SUB_BIN, 1, 'OCTETS', 'DEFAULT ''A''')));
  Assert.AreEqual('CREATE DOMAIN "D_VB" AS VARBINARY(144)',
    DomainStatement(Domain('D_VB', T_VARCHAR, SUB_BIN, 144, 'OCTETS', '')));
end;

procedure TDLV250OrmDdl25Test.BinaryInlineColumnIsBinary;
begin
  Assert.AreEqual('BINARY(4)', ColumnTypeText(Column(T_CHAR, SUB_BIN, 4, 'OCTETS', '')));
  Assert.AreEqual('VARBINARY(16)', ColumnTypeText(Column(T_VARCHAR, SUB_BIN, 16, 'OCTETS', '')));
end;

procedure TDLV250OrmDdl25Test.TextTypesUnchanged;
begin
  Assert.AreEqual('CREATE DOMAIN "D_OCT" AS CHAR(1) CHARACTER SET OCTETS',
    DomainStatement(Domain('D_OCT', T_CHAR, SUB_TEXT, 1, 'OCTETS', '')));
  Assert.AreEqual('CHAR(10) CHARACTER SET UTF8', ColumnTypeText(Column(T_CHAR, SUB_TEXT, 10, 'UTF8', '')));
  Assert.AreEqual('VARCHAR(40) CHARACTER SET UTF8', ColumnTypeText(Column(T_VARCHAR, SUB_TEXT, 40, 'UTF8', '')));
  Assert.AreEqual('"D_BYTETAG"', ColumnTypeText(Column(T_CHAR, SUB_BIN, 1, 'OCTETS', 'D_BYTETAG')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmDdl25Test);

end.
