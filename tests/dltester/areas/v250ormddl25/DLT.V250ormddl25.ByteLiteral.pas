unit DLT.V250ormddl25.ByteLiteral;

/// <summary>2.5 ORMDDL25 (owner requirement relayed by ORM3): on a one-byte binary column (BINARY(1), or CHAR(1)
/// CHARACTER SET OCTETS) Firebird accepts DEFAULT 0 and stores the CHARACTER '0' (48), and a CHECK that compares the
/// column with a number raises a conversion error on every insert. ByteLiteralModel writes such a default as x'00' and
/// such a comparison as ASCII_VAL(column) op n, for repo ddl and regen-plan.</summary>
/// <remarks>Category v250ormddl25. Pure. The live check (a BINARY(1) default and a CHECK on a scratch database, ASCII_VAL
/// reads the intended number) is in C:\TEMP\claude\lanes\v250\ORMDDL25\NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Byte literals in generated DDL.</summary>
  [TestFixture]
  [Category('v250ormddl25')]
  TDLV250OrmDdl25ByteTest = class
  public
    /// <summary>RED before the rewrite: DEFAULT 0 / 00 / 1 / -1 on a byte domain or column become x'00' / x'00' /
    /// x'01' / x'FF', the comment after the number is kept; the change is listed.</summary>
    [Test] procedure NumberDefaultsBecomeBytes;
    /// <summary>RED before the rewrite: CHECK (KIND &lt;= 5), (KIND IN (0, 1)), (KIND BETWEEN 0 AND 2) and a domain
    /// CHECK (VALUE &lt; 3) compare ASCII_VAL(..); an ASCII_VAL already there is not doubled.</summary>
    [Test] procedure ChecksCompareAsciiVal;
    /// <summary>Positive controls: a quoted letter or digit default stays (the digit is listed as kept); a
    /// two-byte binary, a UTF8 CHAR(1) and an INTEGER column are untouched; another column of the table is untouched.</summary>
    [Test] procedure OthersUntouched;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenDdl;

type
  /// <summary>The schema model lacks an object the test asks for by name.</summary>
  EFbObjectMissing = class(Exception);

const
  T_CHAR = 14;
  T_INTEGER = 8;
  SUB_BIN = 1;

function Dom(const pName: string; pSub, pLength: Integer; const pCharset, pDefault, pCheck: string): TFbDomain;
begin
  Result := Default(TFbDomain);
  Result.Name := pName;
  Result.FieldType := T_CHAR;
  Result.SubType := pSub;
  Result.FieldLength := pLength;
  Result.CharLength := pLength;
  Result.Charset := pCharset;
  Result.DefaultSource := pDefault;
  Result.CheckSource := pCheck;
end;

function Col(const pName, pDomain: string; pType, pSub: Integer; const pCharset, pDefault: string): TFbColumn;
begin
  Result := Default(TFbColumn);
  Result.TableName := 'T';
  Result.ColumnName := pName;
  Result.DomainName := pDomain;
  Result.FieldType := pType;
  Result.SubType := pSub;
  Result.FieldLength := 1;
  Result.CharLength := 1;
  Result.Charset := pCharset;
  Result.OwnDefaultSource := pDefault;
  Result.DefaultSource := pDefault;
end;

function Chk(const pName, pSource: string): TFbConstraint;
begin
  Result := Default(TFbConstraint);
  Result.Name := pName;
  Result.TableName := 'T';
  Result.Kind := 'CHECK';
  Result.CheckSource := pSource;
end;

function Model: TFbSchemaModel;
begin
  Result := Default(TFbSchemaModel);
  Result.Domains := [Dom('D_BYTETAG', SUB_BIN, 1, 'OCTETS', 'DEFAULT 0 /* none */', 'CHECK (VALUE < 3)'),
    Dom('D_OCT', 0, 1, 'OCTETS', 'DEFAULT 1', ''), Dom('D_LETTER', SUB_BIN, 1, 'OCTETS', 'DEFAULT ''A''', ''),
    Dom('D_TWO', SUB_BIN, 2, 'OCTETS', 'DEFAULT 0', ''), Dom('D_UTF', 0, 1, 'UTF8', 'DEFAULT 0', '')];
  Result.Columns := [Col('KIND', '', T_CHAR, SUB_BIN, 'OCTETS', 'DEFAULT 00'), Col('FLAG', 'D_BYTETAG', 0, 0, '', 'DEFAULT -1'),
    Col('DIGIT', 'D_BYTETAG', 0, 0, '', 'DEFAULT ''1'''), Col('N', '', T_INTEGER, 0, '', 'DEFAULT 0'),
    Col('KINDS', '', T_CHAR, 0, 'UTF8', 'DEFAULT 0')];
  Result.Constraints := [Chk('CK1', 'CHECK (KIND <= 5)'), Chk('CK2', 'CHECK ("KIND" IN (0, 1))'),
    Chk('CK3', 'CHECK (KIND BETWEEN 0 AND 2 AND N > 0)'), Chk('CK4', 'CHECK (ASCII_VAL(KIND) < 9)'),
    Chk('CK5', 'CHECK (KINDS = 0)')];
end;

function DomainOf(const pModel: TFbSchemaModel; const pName: string): TFbDomain;
var
  VDomain: TFbDomain;
begin
  for VDomain in pModel.Domains do
    if VDomain.Name = pName then
      Exit(VDomain);
  raise EFbObjectMissing.Create('no domain ' + pName);
end;

function ColumnOf(const pModel: TFbSchemaModel; const pName: string): TFbColumn;
var
  VColumn: TFbColumn;
begin
  for VColumn in pModel.Columns do
    if VColumn.ColumnName = pName then
      Exit(VColumn);
  raise EFbObjectMissing.Create('no column ' + pName);
end;

function CheckOf(const pModel: TFbSchemaModel; const pName: string): string;
var
  VCon: TFbConstraint;
begin
  for VCon in pModel.Constraints do
    if VCon.Name = pName then
      Exit(VCon.CheckSource);
  raise EFbObjectMissing.Create('no check ' + pName);
end;

procedure TDLV250OrmDdl25ByteTest.NumberDefaultsBecomeBytes;
var
  VModel: TFbSchemaModel;
  VChanges: TArray<string>;
begin
  VModel := ByteLiteralModel(Model, VChanges);
  Assert.AreEqual('DEFAULT x''00'' /* none */', DomainOf(VModel, 'D_BYTETAG').DefaultSource);
  Assert.AreEqual('DEFAULT x''01''', DomainOf(VModel, 'D_OCT').DefaultSource);
  Assert.AreEqual('DEFAULT x''00''', ColumnOf(VModel, 'KIND').OwnDefaultSource);
  Assert.AreEqual('DEFAULT x''FF''', ColumnOf(VModel, 'FLAG').OwnDefaultSource);
  Assert.IsTrue(string.Join('|', VChanges).Contains('T.KIND: DEFAULT 00 -> DEFAULT x''00'''), string.Join('|', VChanges));
  Assert.AreEqual('DEFAULT 0 /* none */', DomainOf(Model, 'D_BYTETAG').DefaultSource, 'the input model was changed');
end;

procedure TDLV250OrmDdl25ByteTest.ChecksCompareAsciiVal;
var
  VModel: TFbSchemaModel;
  VChanges: TArray<string>;
begin
  VModel := ByteLiteralModel(Model, VChanges);
  Assert.AreEqual('CHECK (ASCII_VAL(VALUE) < 3)', DomainOf(VModel, 'D_BYTETAG').CheckSource);
  Assert.AreEqual('CHECK (ASCII_VAL(KIND) <= 5)', CheckOf(VModel, 'CK1'));
  Assert.AreEqual('CHECK (ASCII_VAL("KIND") IN (0, 1))', CheckOf(VModel, 'CK2'));
  Assert.AreEqual('CHECK (ASCII_VAL(KIND) BETWEEN 0 AND 2 AND N > 0)', CheckOf(VModel, 'CK3'));
  Assert.AreEqual('CHECK (ASCII_VAL(KIND) < 9)', CheckOf(VModel, 'CK4'));
end;

procedure TDLV250OrmDdl25ByteTest.OthersUntouched;
var
  VModel: TFbSchemaModel;
  VChanges: TArray<string>;
begin
  VModel := ByteLiteralModel(Model, VChanges);
  Assert.AreEqual('DEFAULT ''A''', DomainOf(VModel, 'D_LETTER').DefaultSource);
  Assert.AreEqual('DEFAULT ''1''', ColumnOf(VModel, 'DIGIT').OwnDefaultSource);
  Assert.IsTrue(string.Join('|', VChanges).Contains('T.DIGIT: DEFAULT ''1'' kept'), string.Join('|', VChanges));
  Assert.AreEqual('DEFAULT 0', DomainOf(VModel, 'D_TWO').DefaultSource);
  Assert.AreEqual('DEFAULT 0', DomainOf(VModel, 'D_UTF').DefaultSource);
  Assert.AreEqual('DEFAULT 0', ColumnOf(VModel, 'N').OwnDefaultSource);
  Assert.AreEqual('DEFAULT 0', ColumnOf(VModel, 'KINDS').OwnDefaultSource);
  Assert.AreEqual('CHECK (KINDS = 0)', CheckOf(VModel, 'CK5'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmDdl25ByteTest);

end.