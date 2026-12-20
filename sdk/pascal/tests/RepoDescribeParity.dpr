program RepoDescribeParity;

{ FR3-SDK test console.
  RepoDescribeParity --repo F --table T [--form F --view V] [--kinds K]   prints the contract JSON, exit 0 / 1 / 2
  RepoDescribeParity --selftest --fixtures DIR [--golden DIR]             checks on DIR\fr3-s4|s6|s7.dlrepo
  Exit: 0 ok, 1 repository unreadable or a failed check, 2 usage error or unknown table. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteWrapper.Stat,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Comp.Client,
  DragLint.RepoDescribe in '..\DragLint.RepoDescribe.pas',
  RepoDescribeJson in 'RepoDescribeJson.pas';

const
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SCHEMAS: array[0..2] of Integer = (4, 6, 7);
  ALL_KINDS = 'data,calc,lookup,internal-calc,aggregate,unbound';

var
  GChecks, GFailures: Integer;

procedure Say(const pText: string);
var
  VBytes: TBytes;
  VOut: THandleStream;
begin
  VBytes := TEncoding.ASCII.GetBytes(pText + #10);
  VOut := THandleStream.Create(GetStdHandle(STD_OUTPUT_HANDLE));
  try
    VOut.WriteBuffer(VBytes, Length(VBytes));
  finally
    VOut.Free;
  end;
end;

function ArgValue(const pName: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pName) then
      Exit(ParamStr(I + 1));
end;

function HasFlag(const pName: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), pName) then
      Exit(True);
end;

procedure Check(pOk: Boolean; const pName: string);
begin
  Inc(GChecks);
  if not pOk then
  begin
    Inc(GFailures);
    Say('FAIL ' + pName);
  end;
end;

function FindIn(const pDesc: TDLRepoTableDesc; const pName: string; out pField: TDLRepoFieldDesc): Boolean;
var
  VField: TDLRepoFieldDesc;
begin
  Result := False;
  pField := Default(TDLRepoFieldDesc);
  for VField in pDesc.Fields do
    if SameText(VField.Field, pName) then
    begin
      pField := VField;
      Exit(True);
    end;
end;

function AttrsText(const pField: TDLRepoFieldDesc): string;
var
  VAttr: TDLRepoAttr;
begin
  Result := '';
  for VAttr in pField.Attrs do
    Result := Result + VAttr.Name + '=' + VAttr.Value + '/' + VAttr.Source + ';';
end;

function FileStamp(const pPath: string): string;
begin
  Result := IntToStr(TFile.GetSize(pPath)) + '@' + FloatToStr(TFile.GetLastWriteTimeUtc(pPath)) + '#' +
    THashMD5.GetHashStringFromFile(pPath);
end;

function DescribeOf(const pPath, pTable, pForm, pView, pKinds: string): TDLRepoTableDesc;
var
  VReader: TDLRepoDescribe;
begin
  VReader := TDLRepoDescribe.Create;
  try
    VReader.Open(pPath);
    Result := VReader.Describe(pTable, pForm, pView, pKinds);
  finally
    VReader.Free;
  end;
end;

function Raises(const pPath, pTable, pForm, pView, pKinds: string; out pMessage: string): Boolean;
begin
  Result := False;
  pMessage := '';
  try
    DescribeOf(pPath, pTable, pForm, pView, pKinds);
  except
    on E: EDLRepoDescribe do
    begin
      Result := True;
      pMessage := E.Message;
    end;
  end;
end;

procedure SelfTestSchema(const pDir: string; pSchema: Integer);
const
  SchemaRestoredFrom = 7;  // a schema-7 fixture is migrated on open (FR-BUGS B3) ...
  SchemaRestoredAs = 12;    // ... and reads as schema 12 (2.0: DL_DATASET_ORIGINS)
var
  VPath, VTag: string;
  VPlain, VOver, VOther, VAll: TDLRepoTableDesc;
  VF, VG: TDLRepoFieldDesc;
  VOk: Boolean;
  I: Integer;
begin
  VPath := TPath.Combine(pDir, 'fr3-s' + IntToStr(pSchema) + '.dlrepo');
  VTag := 's' + IntToStr(pSchema) + ' ';
  VPlain := DescribeOf(VPath, 'folders', '', '', '');
  VOver := DescribeOf(VPath, 'FOLDERS', 'FoldersForm', 'gridFolders', '');
  VOther := DescribeOf(VPath, 'FOLDERS', 'FoldersForm', 'gridOther', '');
  VAll := DescribeOf(VPath, 'FOLDERS', '', '', ALL_KINDS);
  Check((VPlain.Schema = (if pSchema = SchemaRestoredFrom then SchemaRestoredAs else pSchema)) and (VPlain.Table = 'FOLDERS'), VTag + 'schema number, table spelling as stored');
  VOk := True;
  for VF in VPlain.Fields do
    VOk := VOk and VF.HasAttr('VISIBLE') and VF.HasAttr('READONLY');
  Check(VOk, VTag + 'every field has VISIBLE + READONLY');
  Check(FindIn(VPlain, 'NOTE', VF) and not VF.HasAttr('CAPTION'), VTag + 'NOTE has no CAPTION');
  Check(FindIn(VPlain, 'QTY', VF) and VF.HasAttr('ALIGNMENT') and (VF.AttrValue('EVENTS') = 'OnCustomDrawCell'),
    VTag + 'QTY ALIGNMENT + EVENTS: ' + AttrsText(VF));
  Check(FindIn(VPlain, 'CREATED', VG) and not VG.HasAttr('ALIGNMENT') and not VG.HasAttr('EVENTS'),
    VTag + 'CREATED has neither ALIGNMENT nor EVENTS');
  Check(VPlain.Fields[0].Field = IfThen(pSchema >= 6, 'BADGE', 'CREATED'), VTag + 'fields sorted by name');
  VOk := True;
  for I := 0 to High(VPlain.Fields) do
    VOk := VOk and (VPlain.Fields[I].Order = I + 1);
  Check(VOk, VTag + 'Order is the 1-based position');
  if pSchema >= 6 then
  Check(FindIn(VPlain, 'BADGE', VF) and (VF.Kind = 'unbound') and (VF.Offer = 'unchecked') and
    (VF.AttrValue('UNBOUND_KIND') = 'graphic'), VTag + 'BADGE unbound unchecked graphic');
  Check(FindIn(VPlain, 'TOTAL', VF) and (VF.Kind = 'calc') and (VF.AttrValue('READONLY') = '1') and
    (VF.DataType = 'FMTBcd') and (VF.Precision = 18) and (VF.Scale = 2), VTag + 'TOTAL calc FMTBcd 18,2 readonly');
  Check(FindIn(VPlain, 'CREATED', VF) and (VF.DataType = 'DateTime'), VTag + 'CREATED FB 35 -> DateTime');
  Check(FindIn(VPlain, 'NAME', VF) and (VF.DataType = 'WideString') and (VF.Size = 40) and
    not VF.HasAttr('UNBOUND_KIND') and not VF.HasAttr('LOOKUP_DATASET'), VTag + 'NAME WideString 40, no UNBOUND_KIND');
  // OQ3 ruling: a caption equal to the field name, trimmed and case-insensitive, has source default
  Check(FindIn(VPlain, 'FOLDER_ID', VF) and (VF.AttrSource('CAPTION') = 'default'), VTag + 'FOLDER_ID caption default');
  if pSchema >= 6 then
    Check(FindIn(VPlain, 'BADGE', VF) and (VF.AttrSource('CAPTION') = 'default'), VTag + 'BADGE caption (case only) default');
  Check(FindIn(VPlain, 'QTY', VF) and (VF.AttrSource('CAPTION') = 'default'), VTag + 'QTY caption (case only) default');
  Check(FindIn(VPlain, 'KIND_NAME', VF) and (VF.AttrSource('CAPTION') = 'field'), VTag + 'KIND_NAME caption field');
  Check(not FindIn(VPlain, 'SUBTOTAL', VF), VTag + 'default kinds omit aggregate');
  Check(FindIn(VAll, 'SUBTOTAL', VF) and (VF.Kind = 'aggregate') and (Length(VAll.Fields) = Length(VPlain.Fields) + 1),
    VTag + 'kinds-all adds aggregate');
  Check(Length(DescribeOf(VPath, 'KINDS', '', '', '').Fields) > 0, VTag + 'table KINDS described');
  VOk := True;
  for VF in VPlain.Fields do
    if (VF.Field <> 'QTY') and FindIn(VOver, VF.Field, VG) and (AttrsText(VF) <> AttrsText(VG)) then
      VOk := False;
  Check(VOk, VTag + 'overlay leaves every other field alone');
  Check(FindIn(VOver, 'QTY', VG) and FindIn(VPlain, 'QTY', VF) and (AttrsText(VF) <> AttrsText(VG)) and
    (VG.AttrValue('COLUMN_NAME') = 'colQty') and not VF.HasAttr('COLUMN_NAME') and VG.HasAttr('COLUMN_INDEX') and
    ((pSchema < 6) or ((VG.AttrSource('CAPTION') = 'grid') and (VG.AttrSource('WIDTH') = 'grid'))), VTag + 'overlay changes QTY: ' + AttrsText(VG));
  Check((Length(VOver.Remarks) = 0) and (VOver.Form = 'FoldersForm') and (VOver.View = 'gridFolders'),
    VTag + 'overlay: no remark, form/view echoed');
  Check(FindIn(VOther, 'NAME', VG) and (VG.AttrValue('COLUMN_NAME') = 'colName'), VTag + 'gridOther NAME colName');
  Check(Length(DescribeOf(VPath, 'FOLDERS', 'NoForm', 'noView', '').Remarks) = 1, VTag + 'no grid rows -> one remark');
  VOk := True;
  for VF in VAll.Fields do
    if VF.HasAttr('PROPERTIES_CLASS') then
      VOk := False;
  if pSchema < 5 then
    Check(VOk, VTag + 'schema 4: no PROPERTIES_CLASS')
  else
    Check(FindIn(VPlain, 'QTY', VF) and VF.HasAttr('PROPERTIES_CLASS'), VTag + 'QTY PROPERTIES_CLASS');
end;

procedure AddFutureColumn(const pFrom, pTo: string; pVersion: Integer);
var
  VConn: TFDConnection;
begin
  TFile.Copy(pFrom, pTo, True);
  VConn := TFDConnection.Create(nil);
  try
    VConn.LoginPrompt := False;
    VConn.Params.Values['DriverID'] := 'SQLite';
    VConn.Params.Values['Database'] := pTo;
    VConn.Connected := True;
    VConn.ExecSQL('ALTER TABLE DL_FIELDS_INFO ADD COLUMN SYNTH_FUTURE TEXT');
    VConn.ExecSQL('PRAGMA user_version = ' + IntToStr(pVersion));
  finally
    VConn.Free;
  end;
end;

procedure SelfTestDataSet(const pRepo: string);
var
  VReader: TDLRepoDescribe;
  VDesc: TDLRepoTableDesc;
  VMem: TFDMemTable;
begin
  VReader := TDLRepoDescribe.Create;
  try
    VReader.Open(pRepo);
    VDesc := VReader.Describe('FOLDERS');
    VMem := VReader.FieldsAsDataSet(VDesc);
    try
      Check(VMem.Active and (VMem.RecordCount = 0), 'dataset is empty and active');
      Check((VMem.FieldCount = Length(VDesc.Fields) - 1) and (VMem.FindField('BADGE') = nil),
        'dataset has every typed field but the unbound one: ' + IntToStr(VMem.FieldCount));
      Check((VMem.FieldByName('CREATED').DataType = ftDateTime) and (VMem.FieldByName('NAME').Size = 40) and
        (VMem.FieldByName('NAME').DataType = ftWideString) and (VMem.FieldByName('TOTAL').DataType = ftFMTBcd),
        'dataset field types');
      Check(VMem.FieldByName('QTY').DisplayLabel = 'Qty', 'DisplayLabel = CAPTION: ' + VMem.FieldByName('QTY').DisplayLabel);
    finally
      VMem.Free;
    end;
  finally
    VReader.Free;
  end;
end;

procedure SelfTestLocate;
var
  VTmp, VProj: string;
begin
  VTmp := TPath.Combine(TPath.GetTempPath, 'fr3-locate');
  TDirectory.CreateDirectory(TPath.Combine(VTmp, '_D-RAG'));
  TDirectory.CreateDirectory(TPath.Combine(VTmp, '_DL-REPO'));
  VProj := TPath.Combine(VTmp, 'App.dproj');
  try
    Check(TDLRepoDescribe.LocateRepo(VProj) = '', 'LocateRepo: none found');
    TFile.WriteAllText(TPath.Combine(VTmp, '_DL-REPO\App.dlrepo'), 'x');
    Check(TDLRepoDescribe.LocateRepo(VProj) = TPath.Combine(VTmp, '_DL-REPO\App.dlrepo'), 'LocateRepo: _DL-REPO fallback');
    TFile.WriteAllText(TPath.Combine(VTmp, '_D-RAG\drag-lint-project.json'), '{"fieldRepository":"db\\my.dlrepo"}');
    Check(TDLRepoDescribe.LocateRepo(VProj) = TPath.Combine(VTmp, 'db\my.dlrepo'), 'LocateRepo: json wins, relative');
    TFile.WriteAllText(TPath.Combine(VTmp, '_D-RAG\drag-lint-project.json'), '{broken');
    Check(TDLRepoDescribe.LocateRepo(VProj) = TPath.Combine(VTmp, '_DL-REPO\App.dlrepo'), 'LocateRepo: broken json = absent');
    Check(TDLRepoDescribe.LocateRepo('') = '', 'LocateRepo: empty project');
  finally
    TDirectory.Delete(VTmp, True);
  end;
end;

procedure SelfTestShared(const pDir: string);
const
  SchemaKnown = 12;  // newest schema the reader knows (2.0: DL_DATASET_ORIGINS, a wider DESTTABLE; describe reads none of the new tables)
  SchemaNewer = 13;  // one above it: read by known columns, one remark
var
  VS7, VSynth, VBefore, VMsg: string;
  VDesc: TDLRepoTableDesc;
begin
  VS7 := TPath.Combine(pDir, 'fr3-s7.dlrepo');
  Check(Raises(VS7, 'NOSUCH_TABLE', '', '', '', VMsg) and (Pos('FOLDERS', VMsg) > 0), 'unknown table names nearest: ' + VMsg);
  Check(Raises(TPath.Combine(pDir, 'nothere.dlrepo'), 'FOLDERS', '', '', '', VMsg) and (Pos('nothere.dlrepo', VMsg) > 0),
    'missing file raises with the path');
  Check(Raises(VS7, 'FOLDERS', 'F', '', '', VMsg), 'form without view raises');
  Check(Raises(VS7, 'FOLDERS', '', '', 'data,nonsense', VMsg), 'unknown kinds word raises');
  VBefore := FileStamp(VS7);
  DescribeOf(VS7, 'FOLDERS', 'FoldersForm', 'gridFolders', '');
  Check(VBefore = FileStamp(VS7), 'file bytes + mtime unchanged after Describe');
  Check(not TFile.Exists(VS7 + '-journal') and not TFile.Exists(VS7 + '-wal'), 'no journal left behind');
  VSynth := TPath.Combine(TPath.GetTempPath, 'fr3-synth10.dlrepo');
  AddFutureColumn(VS7, VSynth, SchemaKnown);
  try
    VDesc := DescribeOf(VSynth, 'FOLDERS', '', '', '');
    Check((VDesc.Schema = SchemaKnown) and (Length(VDesc.Remarks) = 0) and (Length(VDesc.Fields) > 0),
      'schema 12 (2.0): known schema, no remark, an extra column ignored');
  finally
    TFile.Delete(VSynth);
  end;
  VSynth := TPath.Combine(TPath.GetTempPath, 'fr3-synth10.dlrepo');
  AddFutureColumn(VS7, VSynth, SchemaNewer);
  try
    VDesc := DescribeOf(VSynth, 'FOLDERS', '', '', '');
    Check((VDesc.Schema = SchemaNewer) and (Length(VDesc.Remarks) = 1) and (Length(VDesc.Fields) > 0),
      'schema 13: one remark, known columns read');
  finally
    TFile.Delete(VSynth);
  end;
  SelfTestDataSet(VS7);
  SelfTestLocate;
end;

procedure GoldenCompare(const pFixtures, pGolden: string);
const
  CASES: array[0..5] of string = ('plain', 'overlay', 'overlay-other', 'nooverlay', 'kinds-all', 'kinds-table');
var
  VSchema, I, K: Integer;
  VJson, VGold: string;
  VDesc: TDLRepoTableDesc;
  VTable, VForm, VView, VKinds: string;
begin
  for VSchema in SCHEMAS do
    for I := 0 to High(CASES) do
    begin
      VTable := 'FOLDERS';
      VForm := '';
      VView := '';
      VKinds := '';
      case I of
        1: begin VForm := 'FoldersForm'; VView := 'gridFolders'; end;
        2: begin VForm := 'FoldersForm'; VView := 'gridOther'; end;
        3: begin VForm := 'NoForm'; VView := 'noView'; end;
        4: VKinds := ALL_KINDS;
        5: VTable := 'KINDS';
      end;
      VDesc := DescribeOf(TPath.Combine(pFixtures, Format('fr3-s%d.dlrepo', [VSchema])), VTable, VForm, VView, VKinds);
      VDesc.Repo := '<REPO>';
      VJson := DescribeToJson(VDesc);
      VGold := TFile.ReadAllText(TPath.Combine(pGolden, Format('s%d-%s.json', [VSchema, CASES[I]]))).TrimRight([#10, #13]);
      K := 1;
      while (K <= Length(VJson)) and (K <= Length(VGold)) and (VJson[K] = VGold[K]) do
        Inc(K);
      Check(VJson = VGold, Format('golden s%d-%s (first difference at %d: %s | %s)', [VSchema, CASES[I], K,
        Copy(VJson, K, 40), Copy(VGold, K, 40)]));
    end;
end;

procedure SelfTest;
var
  VFixtures, VGolden: string;
  VSchema: Integer;
begin
  VFixtures := ArgValue('--fixtures');
  if VFixtures = '' then
  begin
    Say('usage: --selftest --fixtures <dir with fr3-s4|s6|s7.dlrepo> [--golden <dir>]');
    ExitCode := EXIT_USAGE;
    Exit;
  end;
  for VSchema in SCHEMAS do
    SelfTestSchema(VFixtures, VSchema);
  SelfTestShared(VFixtures);
  VGolden := ArgValue('--golden');
  if VGolden <> '' then
    GoldenCompare(VFixtures, VGolden);
  Say(Format('selftest: %d checks, %d failed', [GChecks, GFailures]));
  if GFailures > 0 then
    ExitCode := EXIT_FAIL;
end;

procedure PrintDescribe;
begin
  if (ArgValue('--repo') = '') or (ArgValue('--table') = '') then
  begin
    Say('usage: RepoDescribeParity --repo <file> --table <T> [--form <F> --view <V>] [--kinds <list>]');
    ExitCode := EXIT_USAGE;
    Exit;
  end;
  try
    Say(DescribeToJson(DescribeOf(ArgValue('--repo'), ArgValue('--table'), ArgValue('--form'), ArgValue('--view'),
      ArgValue('--kinds'))));
  except
    on E: EDLRepoUnknownTable do
    begin
      Say('RepoDescribeParity: ' + E.Message);
      ExitCode := EXIT_USAGE;
    end;
    on E: EDLRepoDescribe do
    begin
      Say('RepoDescribeParity: ' + E.Message);
      ExitCode := EXIT_FAIL;
    end;
  end;
end;

begin
  try
    if HasFlag('--selftest') then
      SelfTest
    else
      PrintDescribe;
  except
    on E: Exception do
    begin
      Say('RepoDescribeParity: unexpected ' + E.ClassName + ': ' + E.Message);
      ExitCode := EXIT_FAIL;
    end;
  end;
end.
