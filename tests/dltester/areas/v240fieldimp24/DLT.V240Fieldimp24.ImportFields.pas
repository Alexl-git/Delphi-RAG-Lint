unit DLT.V240Fieldimp24.ImportFields;

/// <summary>`repo import-fields` (2.4 lane FIELDIMP24, field-import spec 2026-12-22 section 7 host cases H1-H11, owner
/// rulings O-ORM1..9): the tables a data module describes with cap field-meta become a change set on the field
/// repository. Driven through the IN-PROCESS engine whose home is a scratch folder holding modules\dl-data-fake.exe and
/// modules\dl-data-firebird.exe (built from this tree), so module discovery is the real one and no deployed folder is
/// touched.</summary>
/// <remarks>Expected values are literals of the fake's FIELDMETA fixture (PipeMod.FakeDriver FieldMetaColumns) and of
/// spec section 4 as amended by the owner rulings; the repository is read back through FireDAC SQLite. H6 is the CONTROL
/// of the plan row (a module without field-meta is refused E_CAP_MISSING with the documented text, nothing created);
/// H7 is the positive control of the cap check through a module that otherwise works. H10 compares the `--ddl` change
/// set and rows with the 2.3 engine (E:\lanes-scratch\v240\_engine23, or DLTESTER_ENGINE23_EXE). Category
/// v240fieldimp24.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>repo import-fields host cases.</summary>
  [TestFixture]
  [Category('v240fieldimp24')]
  TDLV240FieldImportTest = class
  strict private
    FResults: TDictionary<string, string>;
    FHome: string;
    FWork: string;
    FOldHome: string;
    procedure Rec(const pId: string; pOk: Boolean; const pDetail: string);
    procedure Check(const pId: string);
  public
    /// <summary>Stages the modules, runs every case once and records the verdicts.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the engine home.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>H1 dry run on an empty repository: the literal inserts (hint columns included), no byte written.</summary>
    [Test] procedure H1DryRunLiterals;
    /// <summary>H2 --apply: DL_FIELDS_INFO rows equal the literals of section 4 / O-ORM1..9; import: key written.</summary>
    [Test] procedure H2ApplyRows;
    /// <summary>H3 a second run on the unchanged fixture plans nothing.</summary>
    [Test] procedure H3Idempotent;
    /// <summary>H4 a vanished column: one UNCHECKED delete; --apply keeps the row, --select all deletes it.</summary>
    [Test] procedure H4VanishedColumn;
    /// <summary>H5 a Firebird-sourced table of the same name: E_TABLE_OWNED, bytes unchanged; --table-prefix accepted.</summary>
    [Test] procedure H5TableOwned;
    /// <summary>H6 CONTROL: --kind firebird (no field-meta) is refused E_CAP_MISSING naming refresh-schema; no repository.</summary>
    [Test] procedure H6FirebirdRefused;
    /// <summary>H7 positive control: the fake with no_field_meta is refused E_CAP_MISSING.</summary>
    [Test] procedure H7NoFieldMetaRefused;
    /// <summary>H8 names: UNIT_PRICE, UNIT_PRICE_2 (+ W_NAME_SUFFIXED), F_1ST; DISPLAY_LABEL keeps the source text.</summary>
    [Test] procedure H8Names;
    /// <summary>H9 an unsupported column BLOCKS its table only; a --table run plans nothing for the tables it did not
    /// name.</summary>
    [Test] procedure H9UnsupportedBlocked;
    /// <summary>H10 refresh-schema --ddl: change set and rows identical to the 2.3 engine, but for VISIBLE of a new row: True, there False.</summary>
    [Test] procedure H10DdlRegression;
    /// <summary>H11 a password of the connection reaches no output line and no DL_META value.</summary>
    [Test] procedure H11NoCredential;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Variants,
  Winapi.Windows,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  AREA = 'v240fieldimp24';
  FAKE_EXE = 'src\tools\data-modules\fake\Win64\Debug\dl-data-fake.exe';
  FIREBIRD_EXE = 'src\tools\data-modules\firebird\Win64\Debug\dl-data-firebird.exe';
  ENGINE23_DEFAULT = 'E:\lanes-scratch\v240\_engine23\drag-lint.exe';
  CANARY = 'Canary-FIMP-7731';
  FAULTS_ENV = 'DL_DATA_FAKE_FAULTS';
  LAYOUT_ENV = 'DRAGLINT_LAYOUT';
  CAP_MISSING = 'E_CAP_MISSING';
  TABLE_OWNED = 'E_TABLE_OWNED';
  FB_ALTERNATIVE = 'repo refresh-schema --connection';
  UNSUP_REASON = 'wire unsupported: ARR (ARRAY)';
  { the FIELDMETA literals: FIELD_NAME = FIELD_TYPE / FIELD_SUBTYPE / VAR_TYPE / NULL_FLAG }
  FIELD_ROWS: array[0..22] of string = (
    'ID=16/0/Int64/1', 'UNIT_PRICE=16/1/TBCD/0', 'UNIT_PRICE_2=27/0/double/0', 'F_1ST=37/0/string/0',
    'FLAG=23/0/Boolean/1', 'SMALL=7/0/integer/0', 'BIG=16/0/Int64/0', 'RATIO=10/0/double/0', 'AMOUNT=25/0/TBCD/0',
    'WIDE=26/1/TBCD/0', 'MONEY=16/1/Currency/0', 'BORN=12/0/TDateTime/1', 'AT=13/0/TDateTime/0',
    'STAMP=29/0/TSQLTimeStampOffset/1', 'STAMPZ=29/0/TSQLTimeStampOffset/1', 'TIMEZ=28/0/TDateTime/0',
    'NAME=37/0/string/0', 'CODE=14/0/string/0', 'NOTES=261/1/TStringList/0', 'RAW=37/1/TBytes/0', 'DATA=261/0/TBytes/0',
    'PHOTO=261/0/TPicture/0', 'MEMO=261/1/TStringList/0');
  DDL_A = 'CREATE TABLE CUST (ID BIGINT NOT NULL, NAME VARCHAR(40), CITY VARCHAR(30), CONSTRAINT PK_CUST PRIMARY KEY (ID));' +
    sLineBreak + 'CREATE SEQUENCE GEN_CUST_ID;' + sLineBreak +
    'CREATE TABLE ORD (ID INTEGER NOT NULL, CUST_ID BIGINT, CONSTRAINT PK_ORD PRIMARY KEY (ID));' + sLineBreak;
  DDL_B = 'CREATE TABLE CUST (ID BIGINT NOT NULL, NAME VARCHAR(60), CONSTRAINT PK_CUST PRIMARY KEY (ID));' + sLineBreak +
    'CREATE SEQUENCE GEN_CUST_ID;' + sLineBreak + 'CREATE TABLE ITEM (CODE CHAR(8) NOT NULL, CONSTRAINT PK_ITEM PRIMARY KEY (CODE));' +
    sLineBreak;
  OWNED_DDL = 'CREATE TABLE FIELDMETA (ID INTEGER NOT NULL, CONSTRAINT PK_FIELDMETA PRIMARY KEY (ID));' + sLineBreak;

type
  TRun = record
    Code: Integer;
    Out, Err: string;
    function Both: string;
  end;

function TRun.Both: string;
begin
  Result := Out + Err;
end;

function Engine(const pWork: string; const pArgs: array of string): TRun;
var
  VR: TDLRunResult;
begin
  VR := TDLEngine.RunInProc(pArgs, pWork);
  Result.Code := VR.ExitCode;
  Result.Out := VR.StdOut;
  Result.Err := VR.StdErr + VR.Escaped;
end;

function WithEnv(const pName, pValue: string; const pWork: string; const pArgs: array of string): TRun;
begin
  SetEnvironmentVariable(PChar(pName), PChar(pValue));
  try
    Result := Engine(pWork, pArgs);
  finally
    SetEnvironmentVariable(PChar(pName), nil);
  end;
end;

function OpenRepo(const pFile: string): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.DriverName := 'SQLite';
  Result.Params.Values['Database'] := pFile;
  Result.Params.Values['OpenMode'] := 'ReadOnly';
  Result.LoginPrompt := False;
  Result.Open;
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

{ 'NAME=type/sub/vartype/nullflag' rows of one table, in FIELD_NAME order of pOrder }
function FieldFacts(const pFile, pTable: string): TDictionary<string, string>;
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
begin
  Result := TDictionary<string, string>.Create;
  VConn := OpenRepo(pFile);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VConn;
    VQuery.Open('SELECT FIELD_NAME, FIELD_TYPE, FIELD_SUBTYPE, VAR_TYPE, NULL_FLAG FROM DL_FIELDS_INFO WHERE TABLE_NAME = :T',
      [pTable]);
    while not VQuery.Eof do
    begin
      Result.AddOrSetValue(VQuery.Fields[0].AsString, Format('%s=%s/%s/%s/%s', [VQuery.Fields[0].AsString,
        VQuery.Fields[1].AsString, VQuery.Fields[2].AsString, VQuery.Fields[3].AsString, VQuery.Fields[4].AsString]));
      VQuery.Next;
    end;
  finally
    VQuery.Free;
    VConn.Free;
  end;
end;

{ every row of the schema tables a --ddl run writes, as text (DL_META left out: it carries time stamps) }
{ The rows of a repository. VISIBLE of a new field row is True since 2.13.1 and was False before: a row that has pNewVisible reads 'new row' there.
  LONG_LABEL and SENSITIVE came with schema 15 (2.15): empty they are left out, as in an older file, a value is shown. }
function SchemaDump(const pFile, pNewVisible: string): string;
const
  TABLES: array[0..3] of string = ('DL_FIELDS_INFO', 'DL_CONSTRAINTS', 'DL_GENERATORS', 'DL_DATASETS_INFO');
var
  VConn: TFDConnection;
  VQuery: TFDQuery;
  VLine: string;
begin
  Result := '';
  VConn := OpenRepo(pFile);
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := VConn;
    for var VTable in TABLES do
    begin
      VQuery.Open('SELECT * FROM ' + VTable + ' ORDER BY 1, 2');
      while not VQuery.Eof do
      begin
        VLine := VTable;
        for var i := 0 to VQuery.FieldCount - 1 do
          if SameText(VQuery.Fields[i].FieldName, 'VISIBLE') and SameText(VQuery.Fields[i].AsString, pNewVisible) then
            VLine := VLine + '|new row'
          else if not SameText(VQuery.Fields[i].FieldName, 'DESCRIPTION') and not (VQuery.Fields[i].AsString.IsEmpty and
            (SameText(VQuery.Fields[i].FieldName, 'LONG_LABEL') or SameText(VQuery.Fields[i].FieldName, 'SENSITIVE'))) then
            VLine := VLine + '|' + VQuery.Fields[i].AsString;
        Result := Result + VLine + sLineBreak;
        VQuery.Next;
      end;
      VQuery.Close;
    end;
  finally
    VQuery.Free;
    VConn.Free;
  end;
end;

function Changes(const pJson: string; out pRoot: TJSONObject): TJSONArray;
var
  VValue: TJSONValue;
  VText: string;
begin
  pRoot := nil;
  Result := nil;
  VText := Trim(pJson);
  if Pos(sLineBreak, VText) > 0 then
    VText := Copy(VText, 1, Pos(sLineBreak, VText) - 1);
  VValue := TJSONObject.ParseJSONValue(VText);
  if VValue is TJSONObject then
  begin
    pRoot := TJSONObject(VValue);
    Result := pRoot.GetValue('changes') as TJSONArray;
  end
  else
    VValue.Free;
end;

function FileBytesEqual(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLV240FieldImportTest.Rec(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FResults.AddOrSetValue(pId, if pOk then '' else (if pDetail = '' then 'failed' else pDetail));
end;

procedure TDLV240FieldImportTest.Check(const pId: string);
var
  VDetail: string;
begin
  Assert.IsTrue(FResults.TryGetValue(pId, VDetail), pId + ' did not run');
  Assert.AreEqual('', VDetail, pId);
end;

procedure TDLV240FieldImportTest.SetupFixture;
var
  VConnFile, VDropFile, VCanaryFile, VRepo, VRepo5, VMissing, VSelectAll, VDdlA, VDdlB, VOwned: string;
  VRun: TRun;
  VRoot: TJSONObject;
  VList: TJSONArray;
  VOk: Boolean;
  VDetail: string;
  VFacts: TDictionary<string, string>;
  VBefore: TBytes;
  VEngine23: string;
  VProc: TDLProcResult;
  VJsonLane, VJsonOld, VR1, VR2: string;
begin
  FResults := TDictionary<string, string>.Create;
  FWork := TDLTemp.NewTestDir(AREA, 'work');
  FHome := TPath.Combine(TDLTemp.NewTestDir(AREA, 'home'), 'drag-lint.exe');
  TDirectory.CreateDirectory(TPath.Combine(ExtractFilePath(FHome), 'modules'));
  TFile.Copy(TDLPaths.Repo(FAKE_EXE), TPath.Combine(ExtractFilePath(FHome), 'modules\dl-data-fake.exe'), True);
  if TFile.Exists(TDLPaths.Repo(FIREBIRD_EXE)) then
    TFile.Copy(TDLPaths.Repo(FIREBIRD_EXE), TPath.Combine(ExtractFilePath(FHome), 'modules\dl-data-firebird.exe'), True);
  FOldHome := TDLEngine.EngineHome;
  TDLEngine.SetEngineHome(FHome);
  SetEnvironmentVariable(PChar(LAYOUT_ENV), 'v1');

  VConnFile := TPath.Combine(FWork, 'fake.json');
  TFile.WriteAllText(VConnFile, '{"meta_fixture": true}');
  VDropFile := TPath.Combine(FWork, 'fake-drop.json');
  TFile.WriteAllText(VDropFile, '{"meta_fixture": true, "meta_drop_column": "Memo"}');
  VCanaryFile := TPath.Combine(FWork, 'fake-canary.json');
  TFile.WriteAllText(VCanaryFile, '{"meta_fixture": true, "password": "' + CANARY + '"}');
  VSelectAll := TPath.Combine(FWork, 'all.txt');
  TFile.WriteAllText(VSelectAll, 'all');
  VRepo := TPath.Combine(FWork, 'repo.sqlite');
  Engine(FWork, ['repo', 'init', '--repo', VRepo]);

  { H1: dry run, empty repository }
  VBefore := TFile.ReadAllBytes(VRepo);
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'FIELDMETA',
    '--repo', VRepo, '--json']);
  VList := Changes(VRun.Out, VRoot);
  try
    VOk := (VRun.Code = 0) and (VList <> nil) and FileBytesEqual(VBefore, TFile.ReadAllBytes(VRepo));
    VDetail := Format('exit %d: %s', [VRun.Code, VRun.Both]);
    if VOk then
    begin
      VR1 := '';
      for var VItem in VList do
        if TJSONObject(VItem).GetValue<string>('op') = 'insert' then
          VR1 := VR1 + TJSONObject(VItem).GetValue<string>('target') + '=' + TJSONObject(VItem).GetValue<string>('new') +
            sLineBreak;
      for var VLit in FIELD_ROWS do
        if VOk and not VR1.Contains('DL_FIELDS_INFO FIELDMETA|' + VLit.Split(['='])[0] + '=') then
        begin
          VOk := False;
          VDetail := 'no insert for ' + VLit + ' in ' + VR1;
        end;
      VOk := VOk and VR1.Contains('DL_FIELDS_INFO FIELDMETA|AMOUNT=type=25 sub=0 len=16 DISPLAY_LABEL=Amount ' +
        'DISPLAY_FORMAT=#,##0.00 DISPLAY_WIDTH=14') and VR1.Contains('DL_FIELDS_INFO FIELDMETA|AT=type=13 sub=0 len=4 ' +
        'DISPLAY_LABEL=At DISPLAY_FORMAT=hh:nn') and VR1.Contains('DL_FIELDS_INFO FIELDMETA|RATIO=type=10 sub=0 len=4 ' +
        'DISPLAY_LABEL=Ratio' + sLineBreak) and VR1.Contains('DL_CONSTRAINTS PK_FIELDMETA=') and
        VR1.Contains('DL_GENERATORS GEN_FIELDMETA_ID=');
      if not VOk and VDetail.StartsWith('exit') then
        VDetail := 'insert literals differ: ' + VR1;
    end;
  finally
    VRoot.Free;
  end;
  Rec('H1', VOk, VDetail);

  { H2: apply }
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'FIELDMETA',
    '--repo', VRepo, '--apply']);
  VFacts := FieldFacts(VRepo, 'FIELDMETA');
  try
    VOk := (VRun.Code = 0) and (VFacts.Count = Length(FIELD_ROWS));
    VDetail := Format('exit %d, %d row(s): %s', [VRun.Code, VFacts.Count, VRun.Both]);
    for var VLit in FIELD_ROWS do
      if VOk and (not VFacts.ContainsKey(VLit.Split(['='])[0]) or (VFacts[VLit.Split(['='])[0]] <> VLit)) then
      begin
        VOk := False;
        VDetail := 'expected ' + VLit + ', got ' + (if VFacts.ContainsKey(VLit.Split(['='])[0]) then
          VFacts[VLit.Split(['='])[0]] else '<no row>');
      end;
  finally
    VFacts.Free;
  end;
  VOk := VOk and Scalar(VRepo, 'SELECT META_VALUE FROM DL_META WHERE META_KEY = :K', ['import:FIELDMETA']).StartsWith(
    'kind=fake;conn=fake:memory;source=fake:FIELDMETA;label=FieldMeta;zone=') and
    (Scalar(VRepo, 'SELECT SEQUENCE_NAME FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''ID''',
    []) = 'GEN_FIELDMETA_ID') and (Scalar(VRepo, 'SELECT DEFAULTVAL FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' ' +
    'AND FIELD_NAME = ''BORN''', []) = '''1899-12-30''') and (Scalar(VRepo, 'SELECT DEFAULTVAL FROM DL_FIELDS_INFO WHERE ' +
    'TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''FLAG''', []) = 'FALSE') and (Scalar(VRepo, 'SELECT DISPLAY_FORMAT FROM ' +
    'DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''AMOUNT''', []) = '#,##0.00') and
    (Scalar(VRepo, 'SELECT EDIT_FORMAT FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''CODE''',
    []) = '>LLL') and (Scalar(VRepo, 'SELECT FIELD_LENGTH FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND ' +
    'FIELD_NAME = ''F_1ST''', []) = '80') and (Scalar(VRepo, 'SELECT COUNT(*) FROM DL_DATASETS_INFO WHERE ' +
    'UPDATE_TABLE_NAME = ''FIELDMETA''', []) = '1');
  Rec('H2', VOk, VDetail + ' / meta ' + Scalar(VRepo, 'SELECT META_VALUE FROM DL_META WHERE META_KEY = :K',
    ['import:FIELDMETA']));

  { H8: names (on the H2 rows) }
  VOk := (Scalar(VRepo, 'SELECT DISPLAY_LABEL FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ' +
    '''UNIT_PRICE''', []) = 'Unit price') and (Scalar(VRepo, 'SELECT DISPLAY_LABEL FROM DL_FIELDS_INFO WHERE TABLE_NAME = ' +
    '''FIELDMETA'' AND FIELD_NAME = ''UNIT_PRICE_2''', []) = 'unit-price') and (Scalar(VRepo, 'SELECT DISPLAY_LABEL FROM ' +
    'DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND FIELD_NAME = ''F_1ST''', []) = '1st') and
    VRun.Both.Contains('W_NAME_SUFFIXED FIELDMETA.UNIT_PRICE_2');
  Rec('H8', VOk, VRun.Both);

  { H3: idempotent }
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'FIELDMETA',
    '--repo', VRepo, '--json']);
  VList := Changes(VRun.Out, VRoot);
  try
    Rec('H3', (VRun.Code = 0) and (VList <> nil) and (VList.Count = 0), Format('exit %d: %s', [VRun.Code, VRun.Both]));
  finally
    VRoot.Free;
  end;

  { H4: a vanished column }
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VDropFile, '--table', 'FIELDMETA',
    '--repo', VRepo, '--json']);
  VList := Changes(VRun.Out, VRoot);
  try
    VOk := (VRun.Code = 0) and (VList <> nil) and (VList.Count = 1) and
      (TJSONObject(VList.Items[0]).GetValue<string>('op') = 'delete') and
      (TJSONObject(VList.Items[0]).GetValue<string>('target') = 'DL_FIELDS_INFO FIELDMETA|MEMO') and
      not TJSONObject(VList.Items[0]).GetValue<Boolean>('checked');
    VDetail := Format('exit %d: %s', [VRun.Code, VRun.Both]);
  finally
    VRoot.Free;
  end;
  Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VDropFile, '--table', 'FIELDMETA', '--repo',
    VRepo, '--apply']);
  VOk := VOk and (Scalar(VRepo, 'SELECT COUNT(*) FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND ' +
    'FIELD_NAME = ''MEMO''', []) = '1');
  Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VDropFile, '--table', 'FIELDMETA', '--repo',
    VRepo, '--select', VSelectAll]);
  VOk := VOk and (Scalar(VRepo, 'SELECT COUNT(*) FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA'' AND ' +
    'FIELD_NAME = ''MEMO''', []) = '0');
  Rec('H4', VOk, VDetail);

  { H5: a table owned by another source }
  VOwned := TPath.Combine(FWork, 'owned.sql');
  TFile.WriteAllText(VOwned, OWNED_DDL);
  VRepo5 := TPath.Combine(FWork, 'repo5.sqlite');
  Engine(FWork, ['repo', 'seed-fb', '--ddl', VOwned, '--repo', VRepo5, '--apply']);
  VBefore := TFile.ReadAllBytes(VRepo5);
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'FIELDMETA',
    '--repo', VRepo5, '--apply']);
  VOk := (VRun.Code = 2) and VRun.Err.Contains('REFUSED ' + TABLE_OWNED + ' fake FIELDMETA') and
    FileBytesEqual(VBefore, TFile.ReadAllBytes(VRepo5));
  VDetail := Format('exit %d: %s', [VRun.Code, VRun.Both]);
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'FIELDMETA',
    '--table-prefix', 'X_', '--repo', VRepo5]);
  VOk := VOk and (VRun.Code = 0) and VRun.Out.Contains('DL_FIELDS_INFO X_FIELDMETA|');
  Rec('H5', VOk, VDetail + ' / prefix: ' + VRun.Both);

  { H6: CONTROL -- firebird has no field-meta; nothing is created }
  VMissing := TPath.Combine(FWork, 'never.sqlite');
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'firebird', '--conn-file', VConnFile, '--repo', VMissing,
    '--apply']);
  Rec('H6', (VRun.Code = 2) and VRun.Err.Contains('REFUSED ' + CAP_MISSING + ' firebird') and
    VRun.Err.Contains(FB_ALTERNATIVE) and not TFile.Exists(VMissing), Format('exit %d: %s', [VRun.Code, VRun.Both]) +
    (if TFile.Exists(TDLPaths.Repo(FIREBIRD_EXE)) then '' else ' MISSING-INPUT ' + FIREBIRD_EXE + ' is not built: DLBattery builds it, unless --no-build'));

  { H7: the fake without the cap }
  VRun := WithEnv(FAULTS_ENV, '{"no_field_meta":true}', FWork, ['repo', 'import-fields', '--kind', 'fake',
    '--conn-file', VConnFile, '--repo', VMissing, '--apply']);
  Rec('H7', (VRun.Code = 2) and VRun.Err.Contains('REFUSED ' + CAP_MISSING + ' fake') and not TFile.Exists(VMissing),
    Format('exit %d: %s', [VRun.Code, VRun.Both]));

  { H9: an unsupported column blocks its table only }
  VR2 := TPath.Combine(FWork, 'repo9.sqlite');
  Engine(FWork, ['repo', 'init', '--repo', VR2]);
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table',
    'UNSUP,FIELDMETA', '--repo', VR2, '--json']);
  VList := Changes(VRun.Out, VRoot);
  try
    VOk := (VRun.Code = 0) and (VList <> nil);
    for var VItem in VList do
      if VOk and TJSONObject(VItem).GetValue<string>('target').Contains(' UNSUP') then
        VOk := TJSONObject(VItem).GetValue<string>('blocked') = UNSUP_REASON;
    VDetail := Format('exit %d: %s', [VRun.Code, VRun.Both]);
  finally
    VRoot.Free;
  end;
  Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'UNSUP,FIELDMETA',
    '--repo', VR2, '--apply']);
  VOk := VOk and (Scalar(VR2, 'SELECT COUNT(*) FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''UNSUP''', []) = '0') and
    (Scalar(VR2, 'SELECT COUNT(*) FROM DL_FIELDS_INFO WHERE TABLE_NAME = ''FIELDMETA''', []) = IntToStr(Length(FIELD_ROWS)));
  { a --table run leaves the tables it did not ask for alone: no FIELDMETA delete on the H2 repository }
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VConnFile, '--table', 'UNSUP',
    '--repo', VRepo, '--json']);
  VList := Changes(VRun.Out, VRoot);
  try
    VOk := VOk and (VRun.Code = 0) and (VList <> nil);
    for var VItem in VList do
      if VOk and TJSONObject(VItem).GetValue<string>('target').Contains('FIELDMETA') then
      begin
        VOk := False;
        VDetail := 'a --table UNSUP run plans ' + TJSONObject(VItem).GetValue<string>('target');
      end;
  finally
    VRoot.Free;
  end;
  Rec('H9', VOk, VDetail);

  { H10: --ddl regression against the 2.3 engine }
  VEngine23 := GetEnvironmentVariable('DLTESTER_ENGINE23_EXE');
  if VEngine23 = '' then
    VEngine23 := ENGINE23_DEFAULT;
  VDdlA := TPath.Combine(FWork, 'a.sql');
  VDdlB := TPath.Combine(FWork, 'b.sql');
  TFile.WriteAllText(VDdlA, DDL_A);
  TFile.WriteAllText(VDdlB, DDL_B);
  if not TFile.Exists(VEngine23) then
    Rec('H10', False, 'the 2.3 engine is not there: ' + VEngine23 + ' (set DLTESTER_ENGINE23_EXE)')
  else
  begin
    VR1 := TPath.Combine(FWork, 'ddl-lane.sqlite');
    VR2 := TPath.Combine(FWork, 'ddl-23.sqlite');
    Engine(FWork, ['repo', 'seed-fb', '--ddl', VDdlA, '--repo', VR1, '--apply']);
    TDLProcess.Run(VEngine23, ['repo', 'seed-fb', '--ddl', VDdlA, '--repo', VR2, '--apply'], FWork);
    VJsonLane := Engine(FWork, ['repo', 'refresh-schema', '--ddl', VDdlB, '--repo', VR1, '--json']).Out;
    VProc := TDLProcess.Run(VEngine23, ['repo', 'refresh-schema', '--ddl', VDdlB, '--repo', VR2, '--json'], FWork);
    VJsonOld := VProc.StdOut;
    Engine(FWork, ['repo', 'refresh-schema', '--ddl', VDdlB, '--repo', VR1, '--select', VSelectAll]);
    TDLProcess.Run(VEngine23, ['repo', 'refresh-schema', '--ddl', VDdlB, '--repo', VR2, '--select', VSelectAll], FWork);
    Rec('H10', (Trim(VJsonLane) <> '') and (Trim(VJsonLane) = Trim(VJsonOld)) and (SchemaDump(VR1, 'True') = SchemaDump(VR2, 'False'))
      and (SchemaDump(VR1, 'False') <> SchemaDump(VR2, 'False')), { control: another VISIBLE than that of a new row is seen }
      'lane: ' + VJsonLane + sLineBreak + '2.3: ' + VJsonOld + sLineBreak + 'rows lane:' + sLineBreak + SchemaDump(VR1, 'True') +
      'rows 2.3:' + sLineBreak + SchemaDump(VR2, 'False'));
  end;

  { H11: the connection's password reaches nothing }
  VR2 := TPath.Combine(FWork, 'repo11.sqlite');
  VRun := Engine(FWork, ['repo', 'import-fields', '--kind', 'fake', '--conn-file', VCanaryFile, '--table', 'FIELDMETA',
    '--repo', VR2, '--apply', '--json']);
  VOk := (VRun.Code = 0) and not VRun.Both.Contains(CANARY) and
    (Scalar(VR2, 'SELECT COUNT(*) FROM DL_META WHERE META_VALUE LIKE :P', ['%' + CANARY + '%']) = '0') and
    (Scalar(VR2, 'SELECT COUNT(*) FROM DL_META WHERE META_KEY = :K', ['import:FIELDMETA']) = '1');
  Rec('H11', VOk, Format('exit %d: %s', [VRun.Code, VRun.Both]));
end;

procedure TDLV240FieldImportTest.TearDownFixture;
begin
  SetEnvironmentVariable(PChar(LAYOUT_ENV), nil);
  TDLEngine.SetEngineHome(FOldHome);
  FResults.Free;
end;

procedure TDLV240FieldImportTest.H1DryRunLiterals;
begin
  Check('H1');
end;

procedure TDLV240FieldImportTest.H2ApplyRows;
begin
  Check('H2');
end;

procedure TDLV240FieldImportTest.H3Idempotent;
begin
  Check('H3');
end;

procedure TDLV240FieldImportTest.H4VanishedColumn;
begin
  Check('H4');
end;

procedure TDLV240FieldImportTest.H5TableOwned;
begin
  Check('H5');
end;

procedure TDLV240FieldImportTest.H6FirebirdRefused;
begin
  Check('H6');
end;

procedure TDLV240FieldImportTest.H7NoFieldMetaRefused;
begin
  Check('H7');
end;

procedure TDLV240FieldImportTest.H8Names;
begin
  Check('H8');
end;

procedure TDLV240FieldImportTest.H9UnsupportedBlocked;
begin
  Check('H9');
end;

procedure TDLV240FieldImportTest.H10DdlRegression;
begin
  Check('H10');
end;

procedure TDLV240FieldImportTest.H11NoCredential;
begin
  Check('H11');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240FieldImportTest);

end.
