unit DLT.V250ormddl25.Phases;

/// <summary>2.5 ORMDDL25 (owner requirement relayed by ORM3): `repo ddl` writes the DDL of a NEW empty database in three
/// phase files a loader runs around its load -- phase 1 domains, tables, computed columns, primary keys (no foreign key
/// inside CREATE TABLE); phase 2 sequences; phase 3 unique keys, CHECK constraints, foreign keys, secondary indices,
/// comments. --constraints-late moves NOT NULL / DEFAULT (and domain CHECKs) to the head of phase 3 as ALTER DOMAIN /
/// ALTER TABLE .. ALTER COLUMN .. SET DEFAULT / SET NOT NULL; a primary-key column keeps NOT NULL in phase 1.</summary>
/// <remarks>Category v250ormddl25. Pure: BuildPhasedDdl over a small model, no database. The live proof (phase 1, 2,
/// an orphan child row, phase 3 refused, row fixed, phase 3 green) is in C:\TEMP\claude\lanes\v250\ORMDDL25\NOTES.md.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The phase split of repo ddl.</summary>
  [TestFixture]
  [Category('v250ormddl25')]
  TDLV250OrmDdl25PhaseTest = class
  public
    /// <summary>RED on INT24 (no such unit): three files, names and order; each ends with COMMIT; phase 1 holds the
    /// domains with NOT NULL / DEFAULT, the tables and the primary key and NO foreign key, unique key, check, index or
    /// sequence; phase 2 only the sequence; phase 3 the unique key, check, foreign key, index and comment, and no
    /// CREATE TABLE.</summary>
    [Test] procedure DefaultPhaseSplit;
    /// <summary>--constraints-late: phase 1 has no NOT NULL / DEFAULT / domain CHECK except NOT NULL on the primary-key
    /// column; phase 3 starts with the ADD CHECK, SET NOT NULL and then SET DEFAULT statements, before the first key.</summary>
    [Test] procedure ConstraintsLateMovesNotNullAndDefault;
    /// <summary>Determinism: the same model gives the same bytes; the text is 7-bit ASCII with CRLF only.</summary>
    [Test] procedure Deterministic;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.RegenDdl;

const
  T_BIGINT = 16;
  T_VARCHAR = 37;
  LEN_BIGINT = 8;
  LEN_NAME = 10;

function Col(const pTable, pName, pDomain: string; pPos, pNull: Integer; const pDefault: string): TFbColumn;  // dl:ok primitive-obsession@e570 -- REVIEWED 2026-12-23 test fixture builder: one call per column row, a record type would only wrap the same six values
begin
  Result := Default(TFbColumn);
  Result.TableName := pTable;
  Result.ColumnName := pName;
  Result.DomainName := pDomain;
  Result.Position := pPos;
  Result.NullFlag := pNull;
  Result.OwnDefaultSource := pDefault;
  if pDomain = '' then
  begin
    Result.FieldType := T_VARCHAR;
    Result.FieldLength := LEN_NAME;
    Result.CharLength := LEN_NAME;
    Result.Charset := 'UTF8';
  end;
end;

function Con(const pName, pTable, pKind: string; const pColumns: TArray<string>): TFbConstraint;
begin
  Result := Default(TFbConstraint);
  Result.Name := pName;
  Result.TableName := pTable;
  Result.Kind := pKind;
  Result.Columns := pColumns;
  Result.IndexName := pName;
end;

function Model: TFbSchemaModel;
var
  VKey, VText: TFbDomain;
  VP, VC: TFbTable;
  VFk, VCheck: TFbConstraint;
  VIndex: TFbIndex;
  VGen: TFbGenerator;
begin
  Result := Default(TFbSchemaModel);
  VKey := Default(TFbDomain);
  VKey.Name := 'D_KEY';
  VKey.FieldType := T_BIGINT;
  VKey.FieldLength := LEN_BIGINT;
  VKey.NullFlag := 1;
  VKey.DefaultSource := 'DEFAULT 0';
  VText := Default(TFbDomain);
  VText.Name := 'D_TXT';
  VText.FieldType := T_VARCHAR;
  VText.FieldLength := LEN_NAME;
  VText.CharLength := LEN_NAME;
  VText.Charset := 'UTF8';
  VText.CheckSource := 'CHECK (VALUE <> '''')';
  Result.Domains := [VKey, VText];
  VP := Default(TFbTable);
  VP.Name := 'P';
  VC := Default(TFbTable);
  VC.Name := 'C';
  Result.Tables := [VC, VP];
  Result.Columns := [Col('P', 'ID', 'D_KEY', 0, 1, ''), Col('P', 'NAME', '', 1, 1, 'DEFAULT ''x'''),
    Col('C', 'ID', 'D_KEY', 0, 1, ''), Col('C', 'PID', 'D_KEY', 1, 1, ''), Col('C', 'NOTE', 'D_TXT', 2, 0, '')];
  VFk := Con('FK_C_P', 'C', 'FK', ['PID']);
  VFk.RefTable := 'P';
  VFk.RefConstraint := 'PK_P';
  VFk.DeleteRule := 'CASCADE';
  VCheck := Con('CHK_C', 'C', 'CHECK', []);
  VCheck.IndexName := '';
  VCheck.CheckSource := 'CHECK (PID >= 0)';
  Result.Constraints := [Con('PK_P', 'P', 'PK', ['ID']), Con('PK_C', 'C', 'PK', ['ID']), Con('UQ_P_NAME', 'P', 'UNIQUE', ['NAME']),
    VFk, VCheck];
  VIndex := Default(TFbIndex);
  VIndex.Name := 'IX_C_NOTE';
  VIndex.TableName := 'C';
  VIndex.Segments := ['NOTE'];
  VIndex.Description := 'by note';
  Result.Indices := [VIndex];
  VGen := Default(TFbGenerator);
  VGen.Name := 'GEN_P_ID';
  VGen.InitialValue := 1;
  VGen.IncrementBy := 1;
  Result.GeneratorFacts := [VGen];
end;

function Has(const pText, pPart: string): Boolean;
begin
  Result := pText.Contains(pPart);
end;

procedure TDLV250OrmDdl25PhaseTest.DefaultPhaseSplit;
var
  VFiles: TArray<TRgDdlFile>;
  VOne, VTwo, VThree: string;
begin
  VFiles := BuildPhasedDdl(Model, False, 'repo.dlrepo', nil);
  Assert.AreEqual(3, Integer(Length(VFiles)));
  Assert.AreEqual(RG_DDL_PHASE1, VFiles[0].Name);
  Assert.AreEqual(RG_DDL_PHASE2, VFiles[1].Name);
  Assert.AreEqual(RG_DDL_PHASE3, VFiles[2].Name);
  Assert.AreEqual('COMMIT', VFiles[0].Statements[High(VFiles[0].Statements)]);
  Assert.AreEqual('COMMIT', VFiles[2].Statements[High(VFiles[2].Statements)]);
  Assert.AreEqual('SET AUTODDL OFF', VFiles[0].Statements[0]);
  Assert.AreEqual('SET AUTODDL OFF', VFiles[2].Statements[0]);
  VOne := VFiles[0].Text;
  VTwo := VFiles[1].Text;
  VThree := VFiles[2].Text;
  Assert.IsTrue(Has(VOne, 'CREATE DOMAIN "D_KEY" AS BIGINT DEFAULT 0 NOT NULL;'), VOne);
  Assert.IsTrue(Has(VOne, 'CREATE DOMAIN "D_TXT" AS VARCHAR(10) CHARACTER SET UTF8 CHECK (VALUE <> '''');'), VOne);
  Assert.IsTrue(Has(VOne, 'CREATE TABLE "P" ("ID" "D_KEY", "NAME" VARCHAR(10) CHARACTER SET UTF8 DEFAULT ''x'' NOT NULL);'), VOne);  // dl:ok sql-table-without-primary-key@8916 -- REVIEWED 2026-12-23 expected DDL text: the key is added by ALTER TABLE in the same phase file, which is what the test checks
  Assert.IsTrue(Has(VOne, 'ADD CONSTRAINT "PK_P" PRIMARY KEY ("ID")'), VOne);
  Assert.IsFalse(Has(VOne, 'FOREIGN KEY'), 'phase 1 has a foreign key');
  Assert.IsFalse(Has(VOne, 'UNIQUE'), 'phase 1 has a unique key');
  Assert.IsFalse(Has(VOne, 'CHK_C'), 'phase 1 has a table check');
  Assert.IsFalse(Has(VOne, 'CREATE INDEX'), 'phase 1 has an index');
  Assert.IsFalse(Has(VOne, 'CREATE SEQUENCE'), 'phase 1 has a sequence');
  Assert.IsTrue(Has(VTwo, 'CREATE SEQUENCE "GEN_P_ID" START WITH 1 INCREMENT BY 1;'), VTwo);
  Assert.IsFalse(Has(VTwo, 'CREATE TABLE'), 'phase 2 has a table');
  Assert.IsTrue(Has(VThree, 'ADD CONSTRAINT "UQ_P_NAME" UNIQUE ("NAME")'), VThree);
  Assert.IsTrue(Has(VThree, 'ADD CONSTRAINT "CHK_C" CHECK (PID >= 0);'), VThree);
  Assert.IsTrue(Has(VThree, 'ADD CONSTRAINT "FK_C_P" FOREIGN KEY ("PID") REFERENCES "P" ("ID") ON DELETE CASCADE'), VThree);
  Assert.IsTrue(Has(VThree, 'CREATE INDEX "IX_C_NOTE" ON "C" ("NOTE");'), VThree);
  Assert.IsTrue(Has(VThree, 'COMMENT ON INDEX "IX_C_NOTE" IS ''by note'';'), VThree);
  Assert.IsFalse(Has(VThree, 'CREATE TABLE'), 'phase 3 has a table');
  Assert.IsFalse(Has(VThree, 'SET NOT NULL'), 'default mode moved NOT NULL');
  Assert.IsTrue(VThree.IndexOf('UNIQUE') < VThree.IndexOf('FOREIGN KEY'), 'the foreign key before the unique key');
end;

procedure TDLV250OrmDdl25PhaseTest.ConstraintsLateMovesNotNullAndDefault;
var
  VFiles: TArray<TRgDdlFile>;
  VOne, VThree: string;
  VFirstKey: Integer;
begin
  VFiles := BuildPhasedDdl(Model, True, 'repo.dlrepo', nil);
  VOne := VFiles[0].Text;
  VThree := VFiles[2].Text;
  Assert.IsTrue(Has(VOne, 'CREATE DOMAIN "D_KEY" AS BIGINT;'), VOne);
  Assert.IsTrue(Has(VOne, 'CREATE DOMAIN "D_TXT" AS VARCHAR(10) CHARACTER SET UTF8;'), VOne);
  Assert.IsTrue(Has(VOne, 'CREATE TABLE "P" ("ID" "D_KEY" NOT NULL, "NAME" VARCHAR(10) CHARACTER SET UTF8);'), VOne);  // dl:ok sql-table-without-primary-key@79f7 -- REVIEWED 2026-12-23 expected DDL text: the key is added by ALTER TABLE in the same phase file, which is what the test checks
  Assert.IsTrue(Has(VOne, 'CREATE TABLE "C" ("ID" "D_KEY" NOT NULL, "PID" "D_KEY", "NOTE" "D_TXT");'), VOne);  // dl:ok sql-table-without-primary-key@6c36 -- REVIEWED 2026-12-23 expected DDL text: the key is added by ALTER TABLE in the same phase file, which is what the test checks
  Assert.IsTrue(Has(VOne, 'PRIMARY KEY ("ID")'), VOne);
  Assert.IsTrue(Has(VThree, 'ALTER DOMAIN "D_KEY" SET DEFAULT 0;'), VThree);
  Assert.IsTrue(Has(VThree, 'ALTER TABLE "P" ALTER COLUMN "NAME" SET DEFAULT ''x'';'), VThree);
  Assert.IsTrue(Has(VThree, 'ALTER DOMAIN "D_TXT" ADD CHECK (VALUE <> '''');'), VThree);
  Assert.IsTrue(Has(VThree, 'ALTER DOMAIN "D_KEY" SET NOT NULL;'), VThree);
  Assert.IsTrue(Has(VThree, 'ALTER TABLE "P" ALTER COLUMN "NAME" SET NOT NULL;'), VThree);
  Assert.IsFalse(Has(VThree, 'ALTER COLUMN "PID" SET NOT NULL'), 'a column on a NOT NULL domain got its own NOT NULL');
  VFirstKey := VThree.IndexOf('ADD CONSTRAINT');
  Assert.IsTrue(VThree.IndexOf('SET NOT NULL') < VFirstKey, 'late statements after the first key');
  Assert.IsTrue(VThree.IndexOf('SET NOT NULL') < VThree.IndexOf('SET DEFAULT'), 'a default before NOT NULL (FB4 then accepts NULL rows)');
end;

procedure TDLV250OrmDdl25PhaseTest.Deterministic;
var
  VA, VB: TArray<TRgDdlFile>;
  i: Integer;
  VChar: Char;
begin
  VA := BuildPhasedDdl(Model, True, 'repo.dlrepo', nil);
  VB := BuildPhasedDdl(Model, True, 'repo.dlrepo', nil);
  for i := 0 to 2 do
  begin
    Assert.AreEqual(VA[i].Text, VB[i].Text);
    Assert.IsFalse(VA[i].Text.Replace(#13#10, '').Contains(#10), 'a bare LF');
    for VChar in VA[i].Text do
      Assert.IsTrue(Ord(VChar) < 128, 'a non-ASCII character');
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250OrmDdl25PhaseTest);

end.
