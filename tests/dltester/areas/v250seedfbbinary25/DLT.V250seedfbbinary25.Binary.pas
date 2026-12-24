unit DLT.V250seedfbbinary25.Binary;

/// <summary>2.5 SEEDFBBINARY25: repo ddl (ORMDDL25) writes a binary CHAR / VARCHAR as BINARY(n) / VARBINARY(n) with
/// x'NN' byte defaults, and seed-fb --ddl read those files through ReadDdlText, which did not know the two keywords:
/// BINARY became a domain name and the column fell out as "type 0 sub_type 0 has no DDL clause". The reader now maps
/// BINARY(n) to a CHAR and VARBINARY(n) (or BINARY VARYING(n)) to a VARCHAR, both in character set OCTETS with sub
/// type 1 (the binary flag the regen writer keys on), and keeps an x'NN' default as written.</summary>
/// <remarks>Category v250seedfbbinary25. Pure: no database, no file.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>BINARY / VARBINARY in the DDL reader.</summary>
  [TestFixture]
  [Category('v250seedfbbinary25')]
  TDLV250SeedFbBinaryTest = class
  public
    /// <summary>RED before the fix: a phase-1 style CREATE TABLE with BINARY(1) DEFAULT x'00' and VARBINARY(16)
    /// reads as CHAR(1) / VARCHAR(16), OCTETS, sub type 1, length 1 / 16, default kept.</summary>
    [Test] procedure Phase1BinaryColumnsRead;
    /// <summary>RED before the fix: the regen writer renders the read columns back as BINARY(1) / VARBINARY(16).</summary>
    [Test] procedure ReadColumnsRoundTripToBinary;
    /// <summary>Positive control (GREEN before too): CHAR(1) CHARACTER SET OCTETS stays sub type 0 and a UTF8 CHAR
    /// is untouched.</summary>
    [Test] procedure OctetsCharStaysText;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbDdl,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenSql;

const
  T_CHAR = 14;
  T_VARCHAR = 37;
  PHASE1 = 'SET AUTODDL OFF;' + sLineBreak +
    'CREATE TABLE "T1" (' + sLineBreak +
    '  "ID" INTEGER NOT NULL,' + sLineBreak +
    '  "B1" BINARY(1) DEFAULT x''00'' NOT NULL,' + sLineBreak +
    '  "V16" VARBINARY(16),' + sLineBreak +
    '  "O1" CHAR(1) CHARACTER SET OCTETS,' + sLineBreak +
    '  "U1" CHAR(1) CHARACTER SET UTF8,' + sLineBreak +
    '  PRIMARY KEY ("ID"));' + sLineBreak +
    'COMMIT;' + sLineBreak;

function FindColumn(const pModel: TFbSchemaModel; const pName: string; out pCol: TFbColumn): Boolean;
var
  VCol: TFbColumn;
begin
  Result := False;
  pCol := Default(TFbColumn);
  for VCol in pModel.Columns do
    if SameText(VCol.ColumnName, pName) then
    begin
      pCol := VCol;
      Exit(True);
    end;
end;

procedure TDLV250SeedFbBinaryTest.Phase1BinaryColumnsRead;
var
  VCol: TFbColumn;
  VRes: TFbDdlResult;
begin
  VRes := ReadDdlText(PHASE1, 'phase1.sql');
  Assert.IsTrue(FindColumn(VRes.Model, 'B1', VCol), 'B1 read');
  Assert.AreEqual(T_CHAR, VCol.FieldType);
  Assert.AreEqual(1, VCol.SubType);
  Assert.AreEqual('OCTETS', VCol.Charset);
  Assert.AreEqual(1, VCol.CharLength);
  Assert.AreEqual('', VCol.DomainName);
  Assert.IsTrue(LowerCase(VCol.DefaultSource).Contains('x''00'''), 'x''00'' default kept: ' + VCol.DefaultSource);
  Assert.IsTrue(FindColumn(VRes.Model, 'V16', VCol), 'V16 read');
  Assert.AreEqual(T_VARCHAR, VCol.FieldType);
  Assert.AreEqual(1, VCol.SubType);
  Assert.AreEqual('OCTETS', VCol.Charset);
  Assert.AreEqual(16, VCol.CharLength);
  Assert.AreEqual(16, VCol.FieldLength);
end;

procedure TDLV250SeedFbBinaryTest.ReadColumnsRoundTripToBinary;
var
  VCol: TFbColumn;
  VRes: TFbDdlResult;
begin
  VRes := ReadDdlText(PHASE1, 'phase1.sql');
  Assert.IsTrue(FindColumn(VRes.Model, 'B1', VCol));
  Assert.AreEqual('BINARY(1)', ColumnTypeText(VCol));
  Assert.IsTrue(FindColumn(VRes.Model, 'V16', VCol));
  Assert.AreEqual('VARBINARY(16)', ColumnTypeText(VCol));
end;

procedure TDLV250SeedFbBinaryTest.OctetsCharStaysText;
var
  VCol: TFbColumn;
  VRes: TFbDdlResult;
begin
  VRes := ReadDdlText(PHASE1, 'phase1.sql');
  Assert.IsTrue(FindColumn(VRes.Model, 'O1', VCol));
  Assert.AreEqual(0, VCol.SubType);
  Assert.AreEqual('OCTETS', VCol.Charset);
  Assert.IsTrue(FindColumn(VRes.Model, 'U1', VCol));
  Assert.AreEqual(0, VCol.SubType);
  Assert.AreEqual('UTF8', VCol.Charset);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250SeedFbBinaryTest);

end.