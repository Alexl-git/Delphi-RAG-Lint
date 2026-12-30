program FibTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.63 lane RG-FIB (PLAN-163 N1) -- console tests for
  - DRagLint.FieldRepo.FbImport: FIB$VERSION of a source fills FIB_VERSION of a schema-8 repository;
  - DRagLint.FieldRepo.TextBackup: FIB_VERSION survives a text backup round trip;
  - DRagLint.FieldRepo.FibConsumer: the generated consumer units (const / dfm).
  No Firebird: sources are TFDMemTable. Output: one PASS / FAIL line per check, then
  "SUMMARY pass=N fail=M". Exit code 0 only when fail=0. }

uses
  DRagLint.Core.DirWalk in '..\..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Variants,
  System.IOUtils,
  System.StrUtils,
  Data.DB,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Option,
  FireDAC.Stan.Error,
  FireDAC.UI.Intf,
  FireDAC.Phys.Intf,
  FireDAC.Stan.Def,
  FireDAC.Stan.Pool,
  FireDAC.Stan.Async,
  FireDAC.Phys,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Stan.ExprFuncs,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DatS,
  FireDAC.DApt.Intf,
  FireDAC.DApt,
  FireDAC.Comp.DataSet,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.TextBackup,
  DRagLint.FieldRepo.ConstDataModule,
  DRagLint.FieldRepo.FibConsumer,
  DRagLint.FieldRepo.ConstGen in '..\..\..\..\src\sql\DRagLint.FieldRepo.ConstGen.pas',
  DRagLint.FieldRepo.ConstMark in '..\..\..\..\src\sql\DRagLint.FieldRepo.ConstMark.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.Sql.FbConnString in '..\..\..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.PageHint in '..\..\..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Sql.WideBind in '..\..\..\..\src\sql\DRagLint.Sql.WideBind.pas';

const
  FIB_VER_A = 42;
  FIB_VER_B = 7;
  SCHEMA_7 = 7;
  FIB_COL = 'FIB$VERSION';

var
  GPass: Integer = 0;
  GFail: Integer = 0;
  GDir: string;
  GSeq: Integer = 0;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function NewRepo(pVersion: Integer = REPO_SCHEMA_VERSION): TFDConnection;
var
  Path: string;
begin
  Inc(GSeq);
  Path := TPath.Combine(GDir, Format('r%d.dlrepo', [GSeq]));
  CreateRepository(Path, pVersion);
  Result := OpenRepository(Path, False);
end;

function ColFt(const pCol: TRepoColumn): TFieldType;
begin
  case pCol.Kind of
    rckString: Result := ftWideString;
    rckInteger: Result := ftInteger;
    rckSmallint: Result := ftSmallint;
    rckBoolean: Result := ftBoolean;
    rckText: Result := ftWideMemo;
  else
    Result := ftBytes;
  end;
end;

{ A FIB$ shaped source: the schema-1 columns of pName, plus FIB$VERSION when pWithVersion. }
function MakeFibSource(const pName: string; pWithVersion: Boolean): TFDMemTable;
var
  Tab: TRepoTable;
  Col: TRepoColumn;
  Size: Integer;
begin
  Result := TFDMemTable.Create(nil);
  Result.FormatOptions.StrsTrim := False;
  for Tab in RepoTablesFor(REPO_SCHEMA_MIN_VERSION) do
    if SameText(Tab.Name, pName) then
      for Col in Tab.Columns do
      begin
        Size := 0;
        if Col.Kind = rckString then
          Size := Col.MaxLen
        else if Col.Kind = rckByte then
          Size := 1;
        Result.FieldDefs.Add(Col.Name, ColFt(Col), Size);
      end;
  if pWithVersion then
    Result.FieldDefs.Add(FIB_COL, ftInteger);
  Result.CreateDataSet;
end;

{ Appends a row with every boolean field True (the NOT NULL flags of the FIB$ tables). }
procedure AppendRow(pSrc: TFDMemTable);
var
  I: Integer;
begin
  pSrc.Append;
  for I := 0 to pSrc.FieldCount - 1 do
    if pSrc.Fields[I].DataType = ftBoolean then
      pSrc.Fields[I].AsBoolean := True;
end;

procedure AddError(pSrc: TFDMemTable; const pName, pMsg: string; const pVer: Variant);
begin
  AppendRow(pSrc);
  pSrc.FieldByName('CONSTRAINT_NAME').AsWideString := pName;
  pSrc.FieldByName('MESSAGE_STRING').AsWideString := pMsg;
  pSrc.FieldByName('CONSTR_TYPE').AsWideString := 'UNIQUE';
  if pSrc.FindField(FIB_COL) <> nil then
    pSrc.FieldByName(FIB_COL).Value := pVer;
  pSrc.Post;
end;

function Scalar(pConn: TFDConnection; const pSql: string; const pArgs: array of Variant): Variant;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := pConn;
    Q.Open(pSql, pArgs);
    Result := Q.Fields[0].Value;
  finally
    Q.Free;
  end;
end;

function ErrVersion(pConn: TFDConnection; const pName: string): Variant;
begin
  Result := Scalar(pConn, 'SELECT "FIB_VERSION" FROM "DL_ERROR_MESSAGES" WHERE "CONSTRAINT_NAME" = ?', [pName]);
end;

{ ---- import ------------------------------------------------------------- }

procedure TestImportFibVersion;
var
  Conn: TFDConnection;
  Src: TFDMemTable;
  N: Integer;
begin
  Conn := NewRepo;
  try
    Src := MakeFibSource('DL_ERROR_MESSAGES', True);
    try
      AddError(Src, 'INTEG_1', 'one', FIB_VER_A);
      AddError(Src, 'INTEG_2', 'two', Null);
      N := ImportSourceDataSet(Src, Conn, 'DL_ERROR_MESSAGES');
      Check('I1 schema 8: rows copied', N = 2, IntToStr(N));
      Check('I2 schema 8: FIB$VERSION 42 -> FIB_VERSION 42', VarToStr(ErrVersion(Conn, 'INTEG_1')) = IntToStr(FIB_VER_A),
        VarToStr(ErrVersion(Conn, 'INTEG_1')));
      Check('I3 schema 8: FIB$VERSION NULL stays NULL', VarIsNull(ErrVersion(Conn, 'INTEG_2')));
    finally
      Src.Free;
    end;
    Src := MakeFibSource('DL_FIELDS_INFO', True);
    try
      AppendRow(Src);
      Src.FieldByName('TABLE_NAME').AsWideString := 'T';
      Src.FieldByName('FIELD_NAME').AsWideString := 'F';
      Src.FieldByName(FIB_COL).AsInteger := FIB_VER_B;
      Src.Post;
      ImportSourceDataSet(Src, Conn, 'DL_FIELDS_INFO');
      Check('I4 schema 8: DL_FIELDS_INFO.FIB_VERSION filled',
        VarToStr(Scalar(Conn, 'SELECT "FIB_VERSION" FROM "DL_FIELDS_INFO"', [])) = IntToStr(FIB_VER_B));
    finally
      Src.Free;
    end;
    Src := MakeFibSource('DL_DATASETS_INFO', True);
    try
      AppendRow(Src);
      Src.FieldByName('DS_ID').AsInteger := 1;
      Src.FieldByName(FIB_COL).AsInteger := FIB_VER_B;
      Src.Post;
      ImportSourceDataSet(Src, Conn, 'DL_DATASETS_INFO');
      Check('I5 schema 8: DL_DATASETS_INFO.FIB_VERSION filled',
        VarToStr(Scalar(Conn, 'SELECT "FIB_VERSION" FROM "DL_DATASETS_INFO"', [])) = IntToStr(FIB_VER_B));
    finally
      Src.Free;
    end;
  finally
    Conn.Free;
  end;
end;

procedure TestImportWithoutVersion;
var
  Conn: TFDConnection;
  Src: TFDMemTable;
  N: Integer;
begin
  Conn := NewRepo;
  try
    Src := MakeFibSource('DL_ERROR_MESSAGES', False);
    try
      AddError(Src, 'INTEG_3', 'three', Null);
      N := ImportSourceDataSet(Src, Conn, 'DL_ERROR_MESSAGES');
      Check('I6 source without FIB$VERSION: row copied, FIB_VERSION NULL', (N = 1) and VarIsNull(ErrVersion(Conn, 'INTEG_3')));
    finally
      Src.Free;
    end;
  finally
    Conn.Free;
  end;
  Conn := NewRepo(SCHEMA_7);
  try
    Src := MakeFibSource('DL_ERROR_MESSAGES', True);
    try
      AddError(Src, 'INTEG_4', 'four', FIB_VER_A);
      N := 0;
      try
        N := ImportSourceDataSet(Src, Conn, 'DL_ERROR_MESSAGES');
      except
        on E: Exception do
          Writeln('  ', E.ClassName, ': ', E.Message);
      end;
      Check('I7 schema-7 target: FIB$VERSION ignored, row copied', N = 1, IntToStr(N));
    finally
      Src.Free;
    end;
    Src := MakeFibSource('DL_ENUMVALUES', True);
    try
      AppendRow(Src);
      Src.FieldByName('ENUMTYPE').AsWideString := 'E';
      Src.FieldByName('EORDER').AsInteger := 0;
      Src.FieldByName('NAME').AsWideString := 'A';
      Src.FieldByName('ESTRING').AsWideString := 'a';
      Src.FieldByName(FIB_COL).AsInteger := 1;
      Src.Post;
      N := 0;
      try
        N := ImportSourceDataSet(Src, Conn, 'DL_ENUMVALUES');
      except
        on E: Exception do
          Writeln('  ', E.ClassName, ': ', E.Message);
      end;
      Check('I8 DL_ENUMVALUES (no FIB_VERSION column): FIB$VERSION ignored', N = 1, IntToStr(N));
    finally
      Src.Free;
    end;
  finally
    Conn.Free;
  end;
end;

{ ---- text backup ---------------------------------------------------------- }

procedure TestBackupRoundTrip;
var
  Conn, Conn2: TFDConnection;
  Src: TFDMemTable;
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Conn := NewRepo;
    try
      Src := MakeFibSource('DL_ERROR_MESSAGES', True);
      try
        AddError(Src, 'INTEG_5', 'five', FIB_VER_A);
        ImportSourceDataSet(Src, Conn, 'DL_ERROR_MESSAGES');
      finally
        Src.Free;
      end;
      BackupRepositoryToStrings(Conn, Lines);
    finally
      Conn.Free;
    end;
    Check('B1 backup carries FIB_VERSION=42', Lines.IndexOf('FIB_VERSION=' + IntToStr(FIB_VER_A)) >= 0);
    Conn2 := NewRepo;
    try
      RestoreRepositoryFromStrings(Conn2, Lines, True);
      Check('B2 restore gives FIB_VERSION 42 back', VarToStr(ErrVersion(Conn2, 'INTEG_5')) = IntToStr(FIB_VER_A));
    finally
      Conn2.Free;
    end;
  finally
    Lines.Free;
  end;
end;

{ ---- generated consumers ------------------------------------------------- }

function FilledRepo: TFDConnection;
var
  Src: TFDMemTable;
begin
  Result := NewRepo;
  Src := MakeFibSource('DL_ERROR_MESSAGES', True);
  try
    AddError(Src, 'INTEG_6', 'six', FIB_VER_A);
    AddError(Src, 'INTEG_7', 'it''s seven', Null);
    ImportSourceDataSet(Src, Result, 'DL_ERROR_MESSAGES');
  finally
    Src.Free;
  end;
  Src := MakeFibSource('DL_FIELDS_INFO', True);
  try
    AppendRow(Src);
    Src.FieldByName('TABLE_NAME').AsWideString := 'T';
    Src.FieldByName('FIELD_NAME').AsWideString := 'F';
    Src.Post;
    ImportSourceDataSet(Src, Result, 'DL_FIELDS_INFO');
  finally
    Src.Free;
  end;
end;

function Opts(const pTable: string; pMode: TFibConsumerMode; const pUnit: string): TFibConsumerOptions;
begin
  Result := Default(TFibConsumerOptions);
  Result.Table := pTable;
  Result.Mode := pMode;
  Result.UnitName := pUnit;
  Result.SourceName := 'r';
end;

function IsAsciiCrlf(const pText: string): Boolean;
var
  I: Integer;
begin
  Result := pText <> '';
  for I := 1 to Length(pText) do
  begin
    if Ord(pText[I]) > $7E then
      Exit(False);
    if (pText[I] = #10) and ((I = 1) or (pText[I - 1] <> #13)) then
      Exit(False);
    if (pText[I] = #13) and ((I = Length(pText)) or (pText[I + 1] <> #10)) then
      Exit(False);
  end;
end;

function Raises(pProc: TProc): Boolean;
begin
  Result := False;
  try
    pProc;
  except
    on E: EFibConsumerError do
      Result := True;
  end;
end;

procedure TestConsumerConst;
var
  Conn: TFDConnection;
  A, B, C: TFibConsumerSource;
  Body: string;
begin
  Conn := FilledRepo;
  try
    A := GenFibConsumer(Conn, Opts('DL_ERROR_MESSAGES', fcmConst, 'uFibErrors'));
    B := GenFibConsumer(Conn, Opts('DL_ERROR_MESSAGES', fcmConst, 'uFibErrors'));
    C := GenFibConsumer(Conn, Opts('fib$error_messages', fcmConst, 'uFibErrors'));
    Check('C1 const: unit header names the unit', StartsText('unit uFibErrors;', A.Pas), Copy(A.Pas, 1, 40));
    Check('C2 const: no form text', A.Dfm = '');
    Check('C3 const: deterministic (two runs equal)', A.Pas = B.Pas);
    Check('C4 const: the FIB$ name selects the same table', A.Pas = C.Pas);
    Check('C5 const: 7-bit ASCII, CRLF only', IsAsciiCrlf(A.Pas));
    Check('C6 const: header names the generator', ContainsText(A.Pas, '// Generated by drag-lint repo gen-fib-consumer'));
    Check('C7 const: data array kept', ContainsText(A.Pas, 'DL_ERROR_MESSAGES_ROWS: array[0..1] of TDL_ERROR_MESSAGESRow'));
    Check('C8 const: FIB_VERSION is a record field', ContainsText(A.Pas, 'FIB_VERSION: Integer;'));
    Check('C9 const: finder declared in the interface',
      ContainsText(Copy(A.Pas, 1, Pos(#13#10'implementation'#13#10, A.Pas)),
        'function FindErrorMessagesRow(const pConstraintName: string): Integer;'));
    Body := Copy(A.Pas, Pos(#13#10'implementation'#13#10, A.Pas), MaxInt);
    Check('C10 const: finder implemented', ContainsText(Body, 'function FindErrorMessagesRow(const pConstraintName: string): Integer;')
      and ContainsText(Body, 'DL_ERROR_MESSAGES_ROWS[I].CONSTRAINT_NAME = pConstraintName'));
    Check('C11 const: unit ends with end.', EndsText('end.'#13#10, A.Pas));
    A := GenFibConsumer(Conn, Opts('DL_FIELDS_INFO', fcmConst, 'uFibFields'));
    Check('C12 const: two-column key finder',
      ContainsText(A.Pas, 'function FindFieldsInfoRow(const pTableName: string; const pFieldName: string): Integer;'));
    A := GenFibConsumer(Conn, Opts('DL_DATASETS_INFO', fcmConst, 'uFibDatasets'));
    Check('C13 const: empty table -> finder returns -1 without the array',
      ContainsText(A.Pas, 'function FindDatasetsInfoRow(const pDsId: Integer): Integer;')
      and (not ContainsText(A.Pas, 'DL_DATASETS_INFO_ROWS')) and ContainsText(A.Pas, 'Result := -1;'));
  finally
    Conn.Free;
  end;
end;

procedure TestConsumerDfm;
var
  Conn: TFDConnection;
  A, B: TFibConsumerSource;
  O: TFibConsumerOptions;
begin
  Conn := FilledRepo;
  try
    O := Opts('DL_ERROR_MESSAGES', fcmDfm, 'uFibErrorsDm');
    A := GenFibConsumer(Conn, O);
    B := GenFibConsumer(Conn, O);
    Check('D1 dfm: deterministic (unit and form)', (A.Pas = B.Pas) and (A.Dfm = B.Dfm));
    Check('D2 dfm: default module name dmErrorMessages', StartsText('object dmErrorMessages: TdmErrorMessages', A.Dfm),
      Copy(A.Dfm, 1, 50));
    Check('D3 dfm: form carries the mem table', ContainsText(A.Dfm, 'object ' + ConstMemTableName('DL_ERROR_MESSAGES') + ': TFDMemTable'));
    Check('D4 dfm: locator declared',
      ContainsText(A.Pas, 'function LocateErrorMessagesRow(pModule: TdmErrorMessages; const pConstraintName: string): Boolean;'));
    Check('D5 dfm: locator uses Locate on the mem table',
      ContainsText(A.Pas, 'pModule.mtDlErrorMessages.Locate(''CONSTRAINT_NAME'', pConstraintName, [])'));
    Check('D6 dfm: 7-bit ASCII CRLF (unit and form)', IsAsciiCrlf(A.Pas) and IsAsciiCrlf(A.Dfm));
    O := Opts('DL_FIELDS_INFO', fcmDfm, 'uFibFieldsDm');
    O.ModuleName := 'dmFields';
    A := GenFibConsumer(Conn, O);
    Check('D7 dfm: two-column key uses VarArrayOf and System.Variants',
      ContainsText(A.Pas, 'Locate(''TABLE_NAME;FIELD_NAME'', VarArrayOf([pTableName, pFieldName]), [])')
      and ContainsText(A.Pas, 'System.Variants') and StartsText('object dmFields: TdmFields', A.Dfm));
  finally
    Conn.Free;
  end;
end;

procedure TestConsumerRefusals;
var
  Conn: TFDConnection;
begin
  Conn := FilledRepo;
  try
    Check('R1 refuses a non-FIB$ table (DL_META)',
      Raises(procedure begin GenFibConsumer(Conn, Opts('DL_META', fcmConst, 'uX')); end));
    Check('R2 refuses an unknown table',
      Raises(procedure begin GenFibConsumer(Conn, Opts('NOPE', fcmConst, 'uX')); end));
    Check('R3 refuses a unit name that is not an identifier',
      Raises(procedure begin GenFibConsumer(Conn, Opts('DL_ERROR_MESSAGES', fcmConst, '1bad')); end));
    Check('R4 ParseFibConsumerMode: const / dfm / other',
      (ParseFibConsumerMode('const') = fcmConst) and (ParseFibConsumerMode('DFM') = fcmDfm)
      and Raises(procedure begin ParseFibConsumerMode('xml'); end));
  finally
    Conn.Free;
  end;
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, Format('dl-rgfib-%d', [GetCurrentProcessId]));
  TDirectory.CreateDirectory(GDir);
  try
    TestImportFibVersion;
    TestImportWithoutVersion;
    TestBackupRoundTrip;
    TestConsumerConst;
    TestConsumerDfm;
    TestConsumerRefusals;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unhandled ', E.ClassName, ': ', E.Message);
    end;
  end;
  { 1.69 INBOX3 (INBOX-test-temp-dl-folder-leak): the scratch folder goes with the run; a folder a
    handle still holds is named, never silently left. }
  try
    TDirectory.Delete(GDir, True);
  except
    on E: Exception do
      Writeln('NOTE temp folder not deleted: ', GDir, ' -- ', E.Message);
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
  if GFail > 0 then
    ExitCode := 1;
end.
