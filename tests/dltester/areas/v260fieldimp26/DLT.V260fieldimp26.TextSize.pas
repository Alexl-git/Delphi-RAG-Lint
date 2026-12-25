unit DLT.V260fieldimp26.TextSize;

/// <summary>`repo import-fields --text-size` and the generator report (2.6 lane FIELDIMP26): a text column gets a chosen
/// VARCHAR size or BLOB text, by TABLE.FIELD or by domain; the choice is saved and a later import keeps it; an existing
/// generator with a non-conforming name is reported and kept, never renamed.</summary>
/// <remarks>Runs the in-process engine with the real dl-data-fake.exe (fixture FIELDMETA); every expected value is a
/// literal. Category v260fieldimp26.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Text sizes and the generator report.</summary>
  [TestFixture]
  [Category('v260fieldimp26')]
  TDLV260FieldTextSize = class
  strict private
    FWork: string;
    FOldHome: string;
    FConn: string;
    function NewRepo(const pName: string): string;
    function Import(const pRepo: string; const pMore: TArray<string>; out pText: string): Integer;
    procedure Refused(const pRepo, pSize, pCode, pNamed: string);  // dl:ok primitive-obsession@b66a -- REVIEWED 2026-12-24 SELFLZ26: parts of one call of a test helper, named at the parameter
  public
    /// <summary>Stages the fake module beside a scratch engine home.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the engine home.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TABLE.FIELD=n gives VARCHAR(n), =text gives BLOB SUB_TYPE TEXT; a dry run stores nothing; control:
    /// without the flag the bucket types stay.</summary>
    [Test] procedure SizeAndTextAreApplied;
    /// <summary>A second import without the flag plans no change.</summary>
    [Test] procedure SecondImportKeepsTheSize;
    /// <summary>=none removes the saved size: the measured type is back and stays.</summary>
    [Test] procedure NoneRemovesTheSavedSize;
    /// <summary>A domain name sizes every text column of that domain and the domain itself; TABLE.FIELD wins over
    /// it; both survive an import without the flag.</summary>
    [Test] procedure DomainSizeAndPrecedence;
    /// <summary>An unknown table, field or domain, a non-text column and a bad size are refused by name; the
    /// repository bytes do not change.</summary>
    [Test] procedure UnknownNamesAreRefused;
    /// <summary>A key column cannot become BLOB text.</summary>
    [Test] procedure KeyColumnIsNotABlob;
    /// <summary>A size below the measured length is accepted with a warning; control: a big enough size has none.</summary>
    [Test] procedure TooSmallSizeWarns;
    /// <summary>A stored SEQUENCE_NAME that is not GEN_T_F is reported, kept, and no second generator is planned;
    /// control: a conforming one is not reported.</summary>
    [Test] procedure ForeignGeneratorIsReportedAndKept;
    /// <summary>A generator in DL_GENERATORS that looks like the table's is reported; controls: generators of other
    /// tables are not.</summary>
    [Test] procedure LookalikeGeneratorIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Variants,
  Winapi.Windows,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DRagLint.FieldRepo.FbSchemaRead,
  DRagLint.FieldRepo.ModuleImport,
  DRagLint.FieldRepo.ImportTextSize,
  DLT.Engine,
  DLT.Paths,
  DLT.Temp;

const
  AREA = 'v260fieldimp26';
  FAKE_EXE = 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  NO_CHANGES = '"changes":[]';
  EXIT_REFUSED = 2;
  SQL_TYPE = 'SELECT FIELD_TYPE || ''/'' || FIELD_SUBTYPE || ''/'' || COALESCE(CHAR_LENGTH, 0) || ''/'' || VAR_TYPE || ''/'' || ' +
    'COALESCE(DOMAIN_NAME, '''') FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = :F';
  SQL_SEQUENCE = 'SELECT SEQUENCE_NAME FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''ID''';
  BLOB_TEXT = '261/1/0/TStringList/';

function OpenRepo(const pFile: string): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.DriverName := 'SQLite';
  Result.Params.Values['Database'] := pFile;
  Result.LoginPrompt := False;
  Result.Open;
end;

procedure Exec(const pFile, pSql: string);
var
  VConn: TFDConnection;
begin
  VConn := OpenRepo(pFile);
  try
    VConn.ExecSQL(pSql);
  finally
    VConn.Free;
  end;
end;

function Scalar(const pFile, pSql: string; const pArgs: array of Variant): string;
var
  VConn: TFDConnection;
  VValue: Variant;
begin
  VConn := OpenRepo(pFile);
  try
    VValue := VConn.ExecSQLScalar(pSql, pArgs);
    Result := if VarIsNull(VValue) or VarIsEmpty(VValue) then '<null>' else VarToStr(VValue);
  finally
    VConn.Free;
  end;
end;

function TypeOf(const pFile, pField: string): string;
begin
  Result := Scalar(pFile, SQL_TYPE, [pField]);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLV260FieldTextSize.SetupFixture;
var
  VHome: string;
begin
  FWork := TDLTemp.NewTestDir(AREA, 'work');
  VHome := TPath.Combine(TDLTemp.NewTestDir(AREA, 'home'), 'drag-lint.exe');
  TDirectory.CreateDirectory(TPath.Combine(ExtractFilePath(VHome), 'modules'));
  TFile.Copy(TDLPaths.Repo(FAKE_EXE), TPath.Combine(ExtractFilePath(VHome), 'modules\dl-data-fake.exe'), True);
  FOldHome := TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(VHome);
  SetEnvironmentVariable(PChar(LAYOUT_ENV), 'v1');
  FConn := TPath.Combine(FWork, 'fake.json');
  TFile.WriteAllText(FConn, '{"meta_fixture": true}', TEncoding.ASCII);
end;

procedure TDLV260FieldTextSize.TearDownFixture;
begin
  SetEnvironmentVariable(PChar(LAYOUT_ENV), nil);
  TDLEngine.SetEngineHome(FOldHome);
end;

function TDLV260FieldTextSize.NewRepo(const pName: string): string;
begin
  Result := TPath.Combine(FWork, pName + '.sqlite');
  Assert.AreEqual(0, TDLEngine.RunInProc(['repo', 'init', '--repo', Result], FWork).ExitCode, 'repo init');
end;

function TDLV260FieldTextSize.Import(const pRepo: string; const pMore: TArray<string>; out pText: string): Integer;
var
  VArgs: TArray<string>;
  VRun: TDLRunResult;
begin
  VArgs := ['repo', 'import-fields', '--kind', 'fake', '--conn-file', FConn, '--table', 'FIELDMETA', '--repo', pRepo];
  VRun := TDLEngine.RunInProc(VArgs + pMore, FWork);
  pText := VRun.StdOut + VRun.StdErr + VRun.Escaped;
  Result := VRun.ExitCode;
end;

procedure TDLV260FieldTextSize.SizeAndTextAreApplied;
var
  VRepo: string;
  VPlain: string;
  VText: string;
  VBefore: TBytes;
begin
  VRepo := NewRepo('size');
  VBefore := TFile.ReadAllBytes(VRepo);
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=500', '--text-size', 'fieldmeta.name=text'], VText), VText);
  Assert.IsTrue(SameBytes(VBefore, TFile.ReadAllBytes(VRepo)), 'a dry run writes nothing');
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=500', '--text-size', 'fieldmeta.name=text', '--apply'],
    VText), VText);
  Assert.AreEqual('37/0/500/string/', TypeOf(VRepo, 'NOTES'));
  Assert.AreEqual(BLOB_TEXT, TypeOf(VRepo, 'NAME'));
  VPlain := NewRepo('plain');
  Assert.AreEqual(0, Import(VPlain, ['--apply'], VText), VText);
  Assert.AreEqual(BLOB_TEXT, TypeOf(VPlain, 'NOTES'), 'control: the measured type without the flag');
  Assert.IsTrue(TypeOf(VPlain, 'NAME').StartsWith('37/0/'), 'control: ' + TypeOf(VPlain, 'NAME'));
end;

procedure TDLV260FieldTextSize.SecondImportKeepsTheSize;
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('second');
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=500,FIELDMETA.F_1ST=text', '--apply'], VText), VText);
  Assert.AreEqual(0, Import(VRepo, ['--json'], VText), VText);
  Assert.IsTrue(VText.Replace(' ', '').Contains(NO_CHANGES), 'a second import plans nothing: ' + VText);
  Assert.AreEqual(0, Import(VRepo, ['--apply'], VText), VText);
  Assert.AreEqual('37/0/500/string/', TypeOf(VRepo, 'NOTES'));
  Assert.AreEqual(BLOB_TEXT, TypeOf(VRepo, 'F_1ST'));
end;

procedure TDLV260FieldTextSize.NoneRemovesTheSavedSize;
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('none');
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=500', '--apply'], VText), VText);
  Assert.AreEqual('37/0/500/string/', TypeOf(VRepo, 'NOTES'));
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=none', '--apply'], VText), VText);
  Assert.AreEqual(BLOB_TEXT, TypeOf(VRepo, 'NOTES'));
  Assert.AreEqual(0, Import(VRepo, ['--json'], VText), VText);
  Assert.IsTrue(VText.Replace(' ', '').Contains(NO_CHANGES), VText);
end;

procedure TDLV260FieldTextSize.DomainSizeAndPrecedence;
const
  SQL_DOMAIN = 'SELECT FIELD_TYPE || ''/'' || FIELD_LENGTH || ''/'' || CHAR_LENGTH FROM DL_DOMAINS WHERE DOMAIN_NAME = :D';
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('domain');
  Assert.AreEqual(0, Import(VRepo, ['--apply'], VText), VText);
  Exec(VRepo, 'INSERT INTO DL_DOMAINS (DOMAIN_NAME, FIELD_TYPE, FIELD_SUBTYPE, FIELD_LENGTH, CHAR_LENGTH, FIELD_SCALE, ' +
    'FIELD_PRECISION, NULL_FLAG, CHARSET) VALUES (''D_NOTE'', 37, 0, 400, 100, 0, 0, 0, ''UTF8'')');
  Exec(VRepo, 'UPDATE DL_FIELDS_INFO SET DOMAIN_NAME = ''D_NOTE'' WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME IN ' +
    '(''NOTES'', ''NAME'')');
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'D_NOTE=300', '--text-size', 'FIELDMETA.NOTES=500', '--apply'], VText),
    VText);
  Assert.AreEqual('37/0/300/string/D_NOTE', TypeOf(VRepo, 'NAME'), 'the domain size');
  Assert.AreEqual('37/0/500/string/', TypeOf(VRepo, 'NOTES'), 'TABLE.FIELD wins; its type is no longer the domain''s');
  Assert.AreEqual('37/1200/300', Scalar(VRepo, SQL_DOMAIN, ['D_NOTE']), 'the domain has the size too');
  Assert.IsTrue(TypeOf(VRepo, 'CODE').StartsWith('14/'), 'control: a column without the domain keeps its type');
  Assert.AreEqual(0, Import(VRepo, ['--json'], VText), VText);
  Assert.IsTrue(VText.Replace(' ', '').Contains(NO_CHANGES), 'the saved sizes plan nothing new: ' + VText);
end;

procedure TDLV260FieldTextSize.Refused(const pRepo, pSize, pCode, pNamed: string);
var
  VBefore: TBytes;
  VText: string;
  VCode: Integer;
begin
  VBefore := TFile.ReadAllBytes(pRepo);
  VCode := Import(pRepo, ['--text-size', pSize, '--apply'], VText);
  Assert.AreEqual(EXIT_REFUSED, VCode, pSize + ': ' + VText);
  Assert.IsTrue(VText.Contains('REFUSED ' + pCode), pSize + ': ' + VText);
  Assert.IsTrue(VText.Contains(pNamed), pSize + ' must name ' + pNamed + ': ' + VText);
  Assert.IsTrue(SameBytes(VBefore, TFile.ReadAllBytes(pRepo)), pSize + ' changed the repository');
end;

procedure TDLV260FieldTextSize.UnknownNamesAreRefused;
var
  VRepo: string;
begin
  VRepo := NewRepo('unknown');
  Refused(VRepo, 'NOPE.NOTES=50', 'E_NO_TABLE', 'NOPE');
  Refused(VRepo, 'FIELDMETA.NOPE=50', 'E_NO_COLUMN', 'NOPE');
  Refused(VRepo, 'D_NOPE=50', 'E_NO_DOMAIN', 'D_NOPE');
  Refused(VRepo, 'FIELDMETA.AMOUNT=50', 'E_TEXT_SIZE', 'AMOUNT');
  Refused(VRepo, 'FIELDMETA.NOTES=0', 'E_TEXT_SIZE', 'NOTES=0');
  Refused(VRepo, 'FIELDMETA.NOTES=8192', 'E_TEXT_SIZE', 'NOTES=8192');
  Refused(VRepo, 'FIELDMETA.NOTES=big', 'E_TEXT_SIZE', 'NOTES=big');
  Refused(VRepo, 'FIELDMETA.NOTES', 'E_TEXT_SIZE', 'NOTES');
end;

procedure TDLV260FieldTextSize.KeyColumnIsNotABlob;
var
  VPlan: TModuleImportPlan;
  VTable: TModuleImportTable;
  VColumn: TFbColumn;
  VKey: TFbConstraint;
  VSizes: TArray<TImportTextSize>;
  VBad: string;
  VTaken: Boolean;
begin
  VTable := Default(TModuleImportTable);
  VTable.Name := 'CODES';
  VColumn := Default(TFbColumn);
  VColumn.TableName := 'CODES';
  VColumn.ColumnName := 'CODE';
  SetImportTextType(VColumn.FieldType, VColumn.SubType, VColumn.FieldLength, VColumn.CharLength, VColumn.Charset, 20);
  VKey := Default(TFbConstraint);
  VKey.TableName := 'CODES';
  VKey.Kind := 'PK';
  VKey.Columns := ['CODE'];
  VPlan := Default(TModuleImportPlan);
  VPlan.Tables := [VTable];
  VPlan.Model.Columns := [VColumn];
  VPlan.Model.Constraints := [VKey];
  VTaken := ParseTextSizes(['CODES.CODE=50'], VSizes, VBad);
  Assert.IsTrue(VTaken, VBad);
  VTaken := CheckTextSizes(VPlan, VSizes);  // dl:ok split-variable@56eb -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Assert.IsTrue(VTaken, 'control: a key column takes a VARCHAR size: ' + VPlan.RefusalMessage);
  VTaken := ParseTextSizes(['CODES.CODE=text'], VSizes, VBad);  // dl:ok split-variable@b8a5 -- REVIEWED 2026-12-24 SELFLZ26: the result of the call above, asserted on the next line
  Assert.IsTrue(VTaken, VBad);
  Assert.IsFalse(CheckTextSizes(VPlan, VSizes), 'a key column cannot be a BLOB');
  Assert.AreEqual(E_TEXT_SIZE, VPlan.RefusalCode);
  Assert.IsTrue(VPlan.RefusalMessage.Contains('CODES.CODE'), VPlan.RefusalMessage);
end;

procedure TDLV260FieldTextSize.TooSmallSizeWarns;
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('small');
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=5'], VText), VText);
  Assert.IsTrue(VText.Contains('W_TEXT_SIZE FIELDMETA.NOTES'), VText);
  Assert.AreEqual(0, Import(VRepo, ['--text-size', 'FIELDMETA.NOTES=8191'], VText), VText);
  Assert.IsFalse(VText.Contains('W_TEXT_SIZE'), 'control: ' + VText);
end;

procedure TDLV260FieldTextSize.ForeignGeneratorIsReportedAndKept;
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('generator');
  Assert.AreEqual(0, Import(VRepo, ['--apply'], VText), VText);
  Assert.AreEqual(0, Import(VRepo, nil, VText), VText);
  Assert.IsFalse(VText.Contains('W_GENERATOR_NAME'), 'control: a conforming generator is not reported: ' + VText);
  Exec(VRepo, 'UPDATE DL_FIELDS_INFO SET SEQUENCE_NAME = ''G_OLD_ORDER'' WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''ID''');
  Exec(VRepo, 'DELETE FROM DL_GENERATORS');
  Exec(VRepo, 'INSERT INTO DL_GENERATORS (GENERATOR_NAME) VALUES (''G_OLD_ORDER'')');
  Assert.AreEqual(0, Import(VRepo, ['--apply'], VText), VText);
  Assert.IsTrue(VText.Contains('W_GENERATOR_NAME FIELDMETA.ID') and VText.Contains('G_OLD_ORDER') and
    VText.Contains('GEN_FIELDMETA_ID'), VText);
  Assert.AreEqual('G_OLD_ORDER', Scalar(VRepo, SQL_SEQUENCE, []), 'never renamed');
  Assert.AreEqual('1', Scalar(VRepo, 'SELECT COUNT(*) FROM DL_GENERATORS', []), 'no second generator');
end;

procedure TDLV260FieldTextSize.LookalikeGeneratorIsReported;
var
  VRepo: string;
  VText: string;
begin
  VRepo := NewRepo('lookalike');
  Exec(VRepo, 'INSERT INTO DL_GENERATORS (GENERATOR_NAME) VALUES (''GEN_FIELDMETAX_ID''), (''GEN_FIELDMETA_LINE_ID''), (''G_OTHER'')');
  Assert.AreEqual(0, Import(VRepo, nil, VText), VText);
  Assert.IsFalse(VText.Contains('W_GENERATOR_NAME'), 'control: generators of other tables: ' + VText);
  Exec(VRepo, 'INSERT INTO DL_GENERATORS (GENERATOR_NAME) VALUES (''FIELDMETA_SEQ'')');
  Assert.AreEqual(0, Import(VRepo, nil, VText), VText);
  Assert.IsTrue(VText.Contains('W_GENERATOR_NAME FIELDMETA.ID') and VText.Contains('FIELDMETA_SEQ'), VText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260FieldTextSize);

end.
