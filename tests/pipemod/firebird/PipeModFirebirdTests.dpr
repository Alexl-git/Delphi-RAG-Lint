program PipeModFirebirdTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.67 lane PIPEMOD-FB -- console tests of dl-data-firebird (SPEC-PIPEMOD 8.1) and of T-FB-PARITY, on a PRIVATE
  embedded Firebird 4 (folder in DL_TEST_FB_EMBED; runner tests\autotest\run_v167_PIPEMOD_fb.ps1).
  F = the module through the real protocol (the driver on a thread over pipes, TPipeModSession / the regen adapter):
      hello caps, list / describe / count / read with order + skip, the S2 write gate (C-OWN: no mark, another plan's
      mark, the right mark), write-new with zero-length / NULL BLOBs and CHARACTER SET NONE text, E_ROW rolls back its
      batch only, truncate, a write on a read connection refused; and the exe itself (DL_TEST_FB_MODULE) answering hello.
  T = T-FB-PARITY: one source (the RG-A fixture + a zero-length BLOB table + 100000 generated rows) built twice --
      in-engine and --via-modules -- both verify 0, and the module `checksum` of every loaded table is equal between
      the two targets; the load rates of both are printed (INFO). POSITIVE CONTROL: a target with one changed value
      must give a different checksum.
  Output: PASS / FAIL / SKIP / INFO lines, then "SUMMARY pass=N fail=M"; exit 0 only when fail=0. }

uses
  DRagLint.Core.DirWalk in '..\..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Variants,
  System.Diagnostics,
  System.StrUtils,
  System.Math,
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
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.ConsoleUI.Wait,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  FireDAC.Comp.Client,
  DRagLint.PipeMod.Protocol in '..\..\..\src\pipemod\DRagLint.PipeMod.Protocol.pas',
  DRagLint.PipeMod.Wire in '..\..\..\src\pipemod\DRagLint.PipeMod.Wire.pas',
  DRagLint.PipeMod.Driver in '..\..\..\src\pipemod\DRagLint.PipeMod.Driver.pas',
  DRagLint.PipeMod.CsvText in '..\..\..\src\pipemod\DRagLint.PipeMod.CsvText.pas',
  DRagLint.PipeMod.ModuleMain in '..\..\..\src\pipemod\DRagLint.PipeMod.ModuleMain.pas',
  PipeMod.Firebird.Driver in '..\..\..\src\tools\data-modules\firebird\PipeMod.Firebird.Driver.pas',
  DRagLint.FieldRepo.FbSchemaRead in '..\..\..\src\sql\DRagLint.FieldRepo.FbSchemaRead.pas',
  DRagLint.FieldRepo.RegenProc in '..\..\..\src\sql\DRagLint.FieldRepo.RegenProc.pas',
  DRagLint.FieldRepo.RegenPlan in '..\..\..\src\sql\DRagLint.FieldRepo.RegenPlan.pas',
  DRagLint.FieldRepo.RegenBuild in '..\..\..\src\sql\DRagLint.FieldRepo.RegenBuild.pas',
  DRagLint.Sql.WideBind in '..\..\..\src\sql\DRagLint.Sql.WideBind.pas',
  DRagLint.FieldRepo.RegenVerifyFb in '..\..\..\src\sql\DRagLint.FieldRepo.RegenVerifyFb.pas',
  DRagLint.FieldRepo.RegenBuildFb in '..\..\..\src\sql\DRagLint.FieldRepo.RegenBuildFb.pas',
  DRagLint.PipeMod.RegenAdapter in '..\..\..\src\sql\DRagLint.PipeMod.RegenAdapter.pas',
  DRagLint.Core.JsonFile in '..\..\..\src\core\DRagLint.Core.JsonFile.pas',
  DRagLint.Core.Model in '..\..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.FieldRepo.BackupManifest in '..\..\..\src\sql\DRagLint.FieldRepo.BackupManifest.pas',
  DRagLint.FieldRepo.DbProvider in '..\..\..\src\sql\DRagLint.FieldRepo.DbProvider.pas',
  DRagLint.FieldRepo.DbProviderFb in '..\..\..\src\sql\DRagLint.FieldRepo.DbProviderFb.pas',
  DRagLint.FieldRepo.FbImport in '..\..\..\src\sql\DRagLint.FieldRepo.FbImport.pas',
  DRagLint.FieldRepo.Kinds in '..\..\..\src\sql\DRagLint.FieldRepo.Kinds.pas',
  DRagLint.FieldRepo.NoneRecord in '..\..\..\src\sql\DRagLint.FieldRepo.NoneRecord.pas',
  DRagLint.FieldRepo.RegenDdl in '..\..\..\src\sql\DRagLint.FieldRepo.RegenDdl.pas',
  DRagLint.FieldRepo.RegenProcFb in '..\..\..\src\sql\DRagLint.FieldRepo.RegenProcFb.pas',
  DRagLint.FieldRepo.RegenSql in '..\..\..\src\sql\DRagLint.FieldRepo.RegenSql.pas',
  DRagLint.FieldRepo.RegenVerify in '..\..\..\src\sql\DRagLint.FieldRepo.RegenVerify.pas',
  DRagLint.FieldRepo.Schema in '..\..\..\src\sql\DRagLint.FieldRepo.Schema.pas',
  DRagLint.Sql.FbConnString in '..\..\..\src\sql\DRagLint.Sql.FbConnString.pas',
  DRagLint.Core.PageHint in '..\..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.OutputEncoding in '..\..\..\src\core\DRagLint.Core.OutputEncoding.pas',
  DRagLint.Core.ThreadEnd in '..\..\..\src\core\DRagLint.Core.ThreadEnd.pas';

const
  PLAN_HASH = 'abc123';
  OTHER_HASH = 'other9';
  PARITY_ROWS = 100000;
  WRITE_BATCH = 2;

var
  GPass, GFail: Integer;
  GDir, GModuleExe: string;
  GFbLink: TFDPhysFBDriverLink;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, (if pDetail = '' then '' else ' -- ' + pDetail));
  end;
end;

function Conn(const pFile: string): string;
begin
  Result := 'Database=' + pFile + ';User_Name=SYSDBA;Password=canary-pw-7731';
end;

function OpenConn(const pFile: string; pCreate: Boolean; const pCharset: string = 'UTF8'): TFDConnection;
begin
  Result := TFDConnection.Create(nil);
  Result.LoginPrompt := False;
  Result.Params.Text := 'DriverID=FB' + sLineBreak + StringReplace(Conn(pFile), ';', sLineBreak, [rfReplaceAll]) + sLineBreak +
    'CharacterSet=' + pCharset + (if pCreate then sLineBreak + 'OpenMode=Create' + sLineBreak + 'PageSize=8192' + sLineBreak +
    'SQLDialect=3' else '');
  Result.ResourceOptions.MacroCreate := False;
  Result.ResourceOptions.MacroExpand := False;
  Result.ResourceOptions.EscapeExpand := False;
  Result.ResourceOptions.ParamCreate := False;
  Result.ResourceOptions.ParamExpand := False;
  Result.Open;
end;

procedure Exec(const pFile: string; const pStatements: TArray<string>; const pCharset: string = 'UTF8');
var
  vConn: TFDConnection;
begin
  vConn := OpenConn(pFile, not TFile.Exists(pFile), pCharset);
  try
    for var vSql in pStatements do
      vConn.ExecSQL(vSql);
  finally
    vConn.Free;
  end;
end;

function Scalar(const pFile, pSql: string): Variant;
var
  vConn: TFDConnection;
begin
  vConn := OpenConn(pFile, False);
  try
    Result := vConn.ExecSQLScalar(pSql);
  finally
    vConn.Free;
  end;
end;

function FixtureStatements(const pFile: string): TArray<string>;
var
  vCurrent: string;
begin
  Result := nil;
  vCurrent := '';
  for var vLine in TFile.ReadAllLines(pFile) do
    if vLine.StartsWith('--') then
      Continue
    else if vLine.Trim = '^' then
    begin
      if vCurrent.Trim <> '' then
        Result := Result + [vCurrent.Trim];
      vCurrent := '';
    end
    else
      vCurrent := vCurrent + vLine + sLineBreak;
end;

{ a Variant byte array (varByte elements), the form TField.Value gives a BLOB }
function ByteArray(const pBytes: array of Byte): Variant;
begin
  Result := VarArrayCreate([0, High(pBytes)], varByte);
  for var i := 0 to High(pBytes) do
    Result[i] := pBytes[i];
end;

function Job(const pHash: string): TPipeModJob;
begin
  Result := Default(TPipeModJob);
  Result.Id := pHash;
  Result.PlanHash := pHash;
end;

function NewSession(pWrite: Boolean; const pFile, pHash: string): TPipeModSession;
var
  vConn: TJSONObject;
begin
  Result := TPipeModSession.Create(PmThreadLink(FirebirdDriverFactory(), nil), PM_KIND_FIREBIRD, nil);
  vConn := PmFbConnOf(Conn(pFile), PmLoadedFbClient);
  try
    try
      Result.Start(pWrite, vConn, Job(pHash));
    except
      Result.Free;
      raise;
    end;
  finally
    vConn.Free;
  end;
end;

function ErrorCodeOf(const pProc: TProc): string;
begin
  Result := '';
  try
    pProc();
  except
    on E: EPipeModError do
      Result := E.Code;
    on E: Exception do
      Result := E.ClassName;
  end;
end;

function Load(const pTable: string; const pColumns, pOrder: TArray<string>): TRgLoad;
begin
  Result := Default(TRgLoad);
  Result.Table := pTable;
  Result.From := RG_FROM_SOURCE;
  Result.OrderBy := pOrder;
  for var vName in pColumns do
  begin
    var vColumn := Default(TRgLoadColumn);
    vColumn.Name := vName;
    vColumn.Expression := '"' + vName + '"';
    Result.Columns := Result.Columns + [vColumn];
  end;
end;

{ ---- F: the module ---------------------------------------------------------------------------------------------------- }

procedure TestModule;
var
  vSource, vTarget: string;
  vSession: TPipeModSession;
  vMsg, vReply: TJSONObject;
  vColumns: TArray<TPipeModColumn>;
  vText: string;
  vSink: TPipeModRowSink;
  vSinkRef: IRegenRowSink;
  vSourceAdapter: TPipeModRowSource;
  vSourceRef: IRegenRowSource;
  vBatch: TRgRowBatch;
  vLoad: TRgLoad;
  vIds: string;
  vLink: IPipeModLink;
  vFrame: TPipeModFrame;
begin
  Check('F1 FB_JOB_MARK is the INCOMPLETE mark regen-build writes (DRagLint.FieldRepo.RegenBuildFb INCOMPLETE_MARK)',
    FB_JOB_MARK = 'drag-lint regen-build INCOMPLETE plan ');
  vSource := TPath.Combine(GDir, 'f-source.fdb');
  Exec(vSource, FixtureStatements(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\fieldrepo\regen\verify\source.sql')));

  vSession := NewSession(False, vSource, '');
  try
    vText := string.Join(',', vSession.Caps);
    Check('F2 hello: kind firebird; caps read, write-new, expr-sql, order-by, skip-rows, snapshot, truncate; no tz',
      (vText = 'read,write-new,expr-sql,order-by,skip-rows,snapshot,count-exact,truncate'), vText);
    vReply := vSession.Request(PmMessage(PM_T_LIST_TABLES), PM_T_TABLES, 60000);
    try
      vText := vReply.ToJSON;
    finally
      vReply.Free;
    end;
    Check('F3 list-tables names the user tables and the view (kind view), no system table', vText.Contains('"CUSTOMER"')
      and vText.Contains('"Mixed Case"') and vText.Contains('{"name":"V_ORD","kind":"view"') and not vText.Contains('RDB$'),
      vText);
    vMsg := PmMessage(PM_T_DESCRIBE);
    vMsg.AddPair('table', 'ORD');
    vReply := vSession.Request(vMsg, PM_T_DESCRIBED, 60000);
    try
      vColumns := PmColumnsFromJson(vReply, 'columns');
      vText := '';
      for var vColumn in vColumns do
        vText := vText + Format('%s:%s%s%s%s ', [vColumn.Name, PmWireName(vColumn.Wire), if vColumn.Key then '+key' else '',
          if vColumn.Nullable then '' else '+nn', if vColumn.Computed then '+computed' else '']);
      Check('F4 describe ORD: key ID, QTY NOT NULL, TOTAL computed; wire i64 / i16 / dec / ts / dec / dec / bool',
        vText.Contains('ID:i64+key+nn ') and vText.Contains('QTY:i16+nn ') and vText.Contains('PRICE:dec ')
        and vText.Contains('+computed') and vText.Contains('STAMP:ts ') and vText.Contains('AMOUNT:dec ')
        and vText.Contains('BIG:dec ') and vText.Contains('FLAG:bool ') and (PmStrArray(vReply, 'key')[0] = 'ID'), vText);
    finally
      vReply.Free;
    end;
    Check('F5 describe of a missing table is E_NO_TABLE', ErrorCodeOf(
      procedure
      begin
        var vAsk := PmMessage(PM_T_DESCRIBE);
        vAsk.AddPair('table', 'NO_SUCH');
        vSession.Request(vAsk, PM_T_DESCRIBED, 60000).Free;
      end) = E_NO_TABLE);
    Check('F12 write-begin on a read connection is E_READ_ONLY', ErrorCodeOf(
      procedure
      var
        vWrite: TPipeModWrite;
      begin
        vWrite := Default(TPipeModWrite);
        vWrite.Table := 'CUSTOMER';
        vSession.Request(PmWriteToJson(vWrite, -1), PM_T_WRITE_READY, 60000).Free;
      end) = E_READ_ONLY);
  finally
    vSession.Free;
  end;

  { the regen adapter's source over the module: count, order by key, skip 1 row, zero-length / NULL / bytes }
  vSourceAdapter := TPipeModRowSource.Create(PmThreadLink(FirebirdDriverFactory(), nil), PM_KIND_FIREBIRD,
    PmFbConnOf(Conn(vSource), PmLoadedFbClient), Job(''), nil);
  vSourceRef := vSourceAdapter;
  vSourceRef.BeginLoad;
  try
    vLoad := Load('CUSTOMER', ['ID', 'NOTE', 'PIC'], ['ID']);
    Check('F6 count CUSTOMER = 3', vSourceAdapter.OpenTableAt(vLoad, 1) = 3);
    vIds := '';
    vBatch := Default(TRgRowBatch);
    while vSourceRef.ReadBatch(WRITE_BATCH, vBatch) do
      for var vRow in vBatch.Rows do
        vIds := vIds + VarToStr(vRow[0]) + '/' + (if VarIsNull(vRow[2]) then 'null' else 'bytes') + ' ';
    vSourceRef.CloseTable;
    Check('F7 read ORDER BY ID with skip_rows 1 delivers exactly rows 2 and 3 (PIC NULL both)', vIds = '2/null 3/null ', vIds);
    vSourceAdapter.OpenTable(vLoad);
    vSourceRef.ReadBatch(WRITE_BATCH, vBatch);
    Check('F7b the row batch types follow 3.5 (ftInteger, ftWideMemo, ftBlob) and the blob is the byte array DEADBEEF',
      (Length(vBatch.Types) = 3) and (vBatch.Types[0] = ftInteger) and (vBatch.Types[1] = ftWideMemo) and (vBatch.Types[2] = ftBlob)
      and VarIsArray(vBatch.Rows[0][2]) and (VarArrayHighBound(vBatch.Rows[0][2], 1) = 3) and (vBatch.Rows[0][2][0] = $DE)
      and (VarToStr(vBatch.Rows[0][1]) = 'a long note'));
    vSourceRef.CloseTable; { abandons the read: cancel mid-table }
    Check('F7c a table abandoned mid-read is cancelled cleanly: the next count still answers', vSourceAdapter.OpenTable(
      Load('NODE', ['ID'], ['ID'])) = 2);
  finally
    vSourceRef.EndLoad;
    vSourceRef := nil;
  end;

  { the S2 write gate (C-OWN) }
  vTarget := TPath.Combine(GDir, 'f-target.fdb');
  Exec(vTarget, ['CREATE TABLE T (ID INTEGER NOT NULL PRIMARY KEY, B BLOB SUB_TYPE 0, M BLOB SUB_TYPE TEXT CHARACTER SET UTF8, ' +
    'S VARCHAR(10) CHARACTER SET NONE)'], 'NONE');
  Check('F8a write-new on a database WITHOUT the INCOMPLETE mark is E_TARGET_NOT_JOB_OWNED', ErrorCodeOf(
    procedure
    begin
      NewSession(True, vTarget, PLAN_HASH).Free;
    end) = E_TARGET_NOT_JOB_OWNED);
  Exec(vTarget, ['COMMENT ON DATABASE IS ''' + FB_JOB_MARK + OTHER_HASH + '''']);
  Check('F8b write-new on a database carrying ANOTHER plan''s mark is E_TARGET_NOT_JOB_OWNED', ErrorCodeOf(
    procedure
    begin
      NewSession(True, vTarget, PLAN_HASH).Free;
    end) = E_TARGET_NOT_JOB_OWNED);
  Exec(vTarget, ['COMMENT ON DATABASE IS ''' + FB_JOB_MARK + PLAN_HASH + '''']);
  Check('F8c ... and the same database with THIS plan''s mark opens (positive control of F8a/b)', ErrorCodeOf(
    procedure
    begin
      NewSession(True, vTarget, PLAN_HASH).Free;
    end) = '');
  Check('F8d nothing was written by the refused opens', Scalar(vTarget, 'SELECT COUNT(*) FROM T') = 0);

  { write-new through the regen adapter's sink: zero-length BLOBs, NULL, NONE text; E_ROW; truncate }
  vSink := TPipeModRowSink.Create(PmThreadLink(FirebirdDriverFactory(), nil), PM_KIND_FIREBIRD,
    PmFbConnOf(Conn(vTarget), PmLoadedFbClient), Job(PLAN_HASH), nil);
  vSinkRef := vSink;
  try
    vLoad := Load('T', ['ID', 'B', 'M', 'S'], ['ID']);
    vSinkRef.OpenTable(vLoad);
    vBatch := Default(TRgRowBatch);
    vBatch.Types := [ftInteger, ftBlob, ftWideMemo, ftWideString];
    vBatch.Rows := [[Variant(1), Variant(''), Variant(''), Variant('admin2')], [Variant(2), Null, Null, Null]];
    vSinkRef.WriteBatch(vBatch);
    vBatch.Rows := [[Variant(3), ByteArray([1, 2, 3]), Variant('x'), Variant('y')]];
    vSinkRef.WriteBatch(vBatch);
    vBatch.Rows := [[Variant(4), Null, Null, Null], [Variant(1), Null, Null, Null]]; { a duplicate key in the second row }
    Check('F10 a row the target refuses (duplicate key) is E_ROW', ErrorCodeOf(
      procedure
      begin
        vSinkRef.WriteBatch(vBatch);
      end) = E_ROW);
  finally
    vSink.Finish;
    vSinkRef := nil;
  end;
  Check('F9 zero-length BLOB / memo stay zero-length (not NULL), NULL stays NULL, VARCHAR NONE keeps 6 octets',
    (Scalar(vTarget, 'SELECT COUNT(*) FROM T WHERE ID = 1 AND B IS NOT NULL AND OCTET_LENGTH(B) = 0 AND M IS NOT NULL ' +
    'AND OCTET_LENGTH(M) = 0 AND OCTET_LENGTH(S) = 6') = 1) and (Scalar(vTarget, 'SELECT COUNT(*) FROM T WHERE ID = 2 AND ' +
    'B IS NULL AND M IS NULL AND S IS NULL') = 1) and (Scalar(vTarget, 'SELECT OCTET_LENGTH(B) FROM T WHERE ID = 3') = 3));
  Check('F10b E_ROW rolled back its batch only: rows 1, 2, 3 of the acknowledged batches are there, row 4 is not',
    (Scalar(vTarget, 'SELECT COUNT(*) FROM T') = 3) and (Scalar(vTarget, 'SELECT COUNT(*) FROM T WHERE ID = 4') = 0));
  vSink := TPipeModRowSink.Create(PmThreadLink(FirebirdDriverFactory(), nil), PM_KIND_FIREBIRD,
    PmFbConnOf(Conn(vTarget), PmLoadedFbClient), Job(PLAN_HASH), nil);
  vSinkRef := vSink;
  try
    Check('F11a CommittedRows (count) on the target = 3', vSink.CommittedRows(vLoad) = 3);
    vSink.Truncate(vLoad);
    Check('F11 truncate empties the table', vSink.CommittedRows(vLoad) = 0);
  finally
    vSink.Finish;
    vSinkRef := nil;
  end;

  { the exe itself }
  if GModuleExe = '' then
    Writeln('SKIP F13 DL_TEST_FB_MODULE not set (the exe is tested by run_v167_PIPEMOD_fb.ps1)')
  else
  begin
    vLink := PmProcessLink(GModuleExe, PM_KIND_FIREBIRD, nil);
    vMsg := PmMessage(PM_T_HELLO, 1);
    vMsg.AddPair('protocol', TJSONNumber.Create(PM_PROTOCOL));
    vLink.Send(PM_FRAME_CONTROL, PmJsonBytes(vMsg));
    vMsg.Free;
    vText := '';
    if vLink.Receive(5000, vFrame) then
      vText := TEncoding.UTF8.GetString(vFrame.Payload);
    vLink.Finish(10000);
    Check('F13 dl-data-firebird.exe answers hello: kind firebird, bitness 64, protocol 1; it exits when its input closes',
      vText.Contains('"kind":"firebird"') and vText.Contains('"bitness":64') and vText.Contains('"protocol":1')
      and (vLink.ExitCode >= 0), vText + ' exit=' + IntToStr(vLink.ExitCode));
    vLink := nil;
  end;
end;

{ ---- T: T-FB-PARITY --------------------------------------------------------------------------------------------------- }

function ChecksumOf(const pFile: string; const pLoad: TRgLoad; const pBlobs: TArray<string>): string;
var
  vSession: TPipeModSession;
  vRead: TPipeModRead;
  vMsg, vReply: TJSONObject;
begin
  vSession := NewSession(False, pFile, '');
  try
    vRead := PmDefaultRead(pLoad.Table);
    for var vColumn in LoadedColumns(pLoad) do
    begin
      var vItem := Default(TPipeModReadColumn);
      vItem.Name := vColumn.Name;
      vRead.Columns := vRead.Columns + [vItem];
      { a table without a key is compared in the order of all its non-BLOB columns }
      if (pLoad.OrderBy = nil) and (IndexText(vColumn.Name, pBlobs) < 0) then
        vRead.OrderBy := vRead.OrderBy + [vColumn.Name];
    end;
    if pLoad.OrderBy <> nil then
      vRead.OrderBy := pLoad.OrderBy;
    vMsg := PmReadToJson(vRead, -1);
    vMsg.RemovePair('t').Free;
    vMsg.AddPair('t', PM_T_CHECKSUM);
    vReply := vSession.Request(vMsg, PM_T_CHECKSUMMED, 300000);
    try
      Result := IntToStr(PmInt(vReply, 'rows', -1)) + ':' + PmStr(vReply, 'chain');
    finally
      vReply.Free;
    end;
  finally
    vSession.Free;
  end;
end;

function BuildOnce(const pPlan, pSource, pTarget: string; pVia: Boolean; out pMs: Int64): TRgBuildResult;
var
  vOptions: TRgBuildOptions;
  vWatch: TStopwatch;
begin
  vOptions := Default(TRgBuildOptions);
  vOptions.PlanDir := pPlan;
  vOptions.Source := Conn(pSource);
  vOptions.Target := Conn(pTarget);
  vOptions.Apply := True;
  vOptions.ViaModules := pVia;
  if pVia then
    vOptions.ModuleLink :=
      function(const pKind: string): IPipeModLink
      begin
        if pKind <> PM_KIND_FIREBIRD then
          Result := nil
        else if GModuleExe <> '' then
          Result := PmProcessLink(GModuleExe, pKind, nil)
        else
          Result := PmThreadLink(FirebirdDriverFactory(), nil);
      end;
  vWatch := TStopwatch.StartNew;
  Result := RunRegenBuild(vOptions, nil);
  pMs := vWatch.ElapsedMilliseconds;
end;

{ 'yyyy-mm-dd hh:nn:ss' at the start of a journal line }
function StampOf(const pLine: string): TDateTime;
begin
  Result := EncodeDate(StrToInt(Copy(pLine, 1, 4)), StrToInt(Copy(pLine, 6, 2)), StrToInt(Copy(pLine, 9, 2))) +
    EncodeTime(StrToInt(Copy(pLine, 12, 2)), StrToInt(Copy(pLine, 15, 2)), StrToInt(Copy(pLine, 18, 2)), 0);
end;

{ seconds from the step before the load (25-generators) to the last LOAD line of a journal }
function LoadSeconds(const pJournal: string): Int64;
var
  vStart, vEnd: TDateTime;
begin
  vStart := 0;
  vEnd := 0;
  for var vLine in TFile.ReadAllLines(pJournal) do
    if vLine.Contains(' STEP 25-generators') then
      vStart := StampOf(vLine)
    else if vLine.Contains(' LOAD ') then
      vEnd := StampOf(vLine);
  Result := Round((vEnd - vStart) * SecsPerDay);
end;

{ The T-FB-PARITY source in pFile: the RG-A fixture + ZB (zero-length BLOBs) + BULK with pRows generated rows; pInput =
  its plan input. }
procedure MakeParitySource(const pFile: string; pRows: Integer; out pInput: TRgPlanInput);
var
  VConn: TFDConnection;
begin
  Exec(pFile, FixtureStatements(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..\fieldrepo\regen\verify\source.sql')) +
    ['CREATE TABLE ZB (ID INTEGER NOT NULL PRIMARY KEY, B BLOB SUB_TYPE 0 NOT NULL, M BLOB SUB_TYPE TEXT NOT NULL)',
     'INSERT INTO ZB VALUES (1, x'''', '''')',
     'INSERT INTO ZB VALUES (2, x''00FF'', ''text'')',
     'CREATE TABLE BULK (ID INTEGER NOT NULL PRIMARY KEY, N NUMERIC(15,4), D DOUBLE PRECISION, TS TIMESTAMP, ' +
       'S VARCHAR(40) CHARACTER SET UTF8, C CHAR(5), B BOOLEAN)',
     'EXECUTE BLOCK AS DECLARE I INTEGER = 1; BEGIN WHILE (I <= ' + IntToStr(pRows) + ') DO BEGIN ' +
       'INSERT INTO BULK VALUES (:I, :I / 7.0, :I / 3.0, DATEADD(:I SECOND TO TIMESTAMP ''2026-01-01 00:00:00.123''), ' +
       '''row '' || :I || '' '' || ASCII_CHAR(65 + MOD(:I, 26)), MOD(:I, 1000), MOD(:I, 2) = 0); I = I + 1; END END']);
  VConn := OpenConn(pFile, False);
  try
    pInput := Default(TRgPlanInput);
    ReadSourceForPlan(VConn, pInput.Source, pInput.Procedural, pInput.RowCounts);
  finally
    VConn.Free;
  end;
  pInput.Repo := pInput.Source;
  pInput.RepoName := 'parity.dlrepo';
  pInput.HasSource := True;
  pInput.SourceName := pFile;
  pInput.HasProcedural := True;
end;

procedure TestParity;
var
  VSource, VPlan, VInEngine, VViaModules: string;
  VInput: TRgPlanInput;
  VA, VB: TRgBuildResult;
  VMsA, VMsB: Int64;
  VLoads: TArray<TRgLoad>;
  VSame: Boolean;
  VDiff, VBlobs: TArray<string>;
  VSumA, VSumB: string;
begin
  VSource := TPath.Combine(GDir, 'p-source.fdb');
  MakeParitySource(VSource, PARITY_ROWS, VInput);
  VPlan := TPath.Combine(GDir, 'p-plan');
  WriteRegenPlan(BuildRegenPlan(VInput), VPlan);
  VLoads := ParseBuildLoads(TFile.ReadAllText(TPath.Combine(VPlan, RG_FILE_LOAD)));

  VInEngine := TPath.Combine(GDir, 'p-in-engine.fdb');
  VViaModules := TPath.Combine(GDir, 'p-via-modules.fdb');
  VA := BuildOnce(VPlan, VSource, VInEngine, False, VMsA);
  { the same plan again for the second target: a new plan directory, so each build has its own journal }
  WriteRegenPlan(BuildRegenPlan(VInput), VPlan + '-2');
  VB := BuildOnce(VPlan + '-2', VSource, VViaModules, True, VMsB);
  Check('T1 in-engine build: exit 0, verify 0 findings', (VA.ExitCode = 0) and VA.Verified and (Length(VA.Verify.Items) = 0),
    VA.Failed);
  Check('T2 --via-modules build (' + (if GModuleExe = '' then 'in-process driver' else 'dl-data-firebird.exe') +
    '): exit 0, verify 0 findings', (VB.ExitCode = 0) and VB.Verified and (Length(VB.Verify.Items) = 0), VB.Failed);
  VBlobs := ['NOTE', 'PIC', 'B', 'M'];
  VSame := True;
  VDiff := nil;
  for var VLoad in VLoads do
    if VLoad.From = RG_FROM_SOURCE then
    begin
      VSumA := ChecksumOf(VInEngine, VLoad, VBlobs);
      VSumB := ChecksumOf(VViaModules, VLoad, VBlobs);
      if VSumA <> VSumB then
      begin
        VSame := False;
        VDiff := VDiff + [VLoad.Table + ' ' + VSumA + ' <> ' + VSumB];
      end;
    end;
  Check('T3 T-FB-PARITY: the module checksum of every loaded table is equal between the two targets', VSame,
    string.Join('; ', VDiff));
  Exec(VViaModules, ['UPDATE ZB SET M = ''changed'' WHERE ID = 2']);
  for var VLoad in VLoads do
    if VLoad.Table = 'ZB' then
      Check('T4 POSITIVE CONTROL: one changed memo value makes the ZB checksums differ',
        ChecksumOf(VInEngine, VLoad, VBlobs) <> ChecksumOf(VViaModules, VLoad, VBlobs));
  Writeln(Format('INFO T-FB-PARITY %d BULK rows + fixture: in-engine build %d ms, --via-modules build %d ms (%.2f x)',
    [PARITY_ROWS, VMsA, VMsB, VMsB / Max(Int64(1), VMsA)]));
  Writeln(Format('INFO load span (journal, 1 s resolution): in-engine %d s, --via-modules %d s',
    [LoadSeconds(TPath.Combine(VPlan, RG_FILE_JOURNAL)), LoadSeconds(TPath.Combine(VPlan + '-2', RG_FILE_JOURNAL))]));
  VSumA := TFile.ReadAllText(TPath.Combine(VPlan + '-2', RG_FILE_JOURNAL));
  Check('T5 C-CRED: the --via-modules journal names both modules and never the password', VSumA.Contains(' MODULE role=sink ')
    and VSumA.Contains(' MODULE role=source ') and not VSumA.Contains('canary-pw-7731'));
end;

{ ---- PROFILE (v167 TAILS167B B6; DL_TEST_FB_PROFILE=<BULK rows> runs ONLY this): where the --via-modules load spends
  its time against the in-engine load. The sink is wrapped (TRgBuildOptions.WrapSink) on both paths, the module links
  (ModuleLink) on the module path; every counter is wall-clock ticks of the calling (engine) thread. ---- }

type
  TProfCounters = record
    Sink: Int64;                  { inside any sink call }
    SinkWrite: Int64;             { inside WriteBatch }
    Batches: Int64;
    First, Last: Int64;           { stamps: the first OpenTable, the last CloseTable = the load span }
    Send, Recv: array[0..1] of Int64; { link 0 = the first one made (the sink), 1 = the second (the source) }
    Frames: array[0..1] of Int64;
    Links: Integer;
  end;

  TProfLink = class(TInterfacedObject, IPipeModLink)
  private
    FInner: IPipeModLink;
    FRole: Integer;
  public
    constructor Create(const pInner: IPipeModLink; pRole: Integer);
    procedure Send(pKind: Byte; const pPayload: TBytes);
    procedure SendBatch(const pBatch: TPipeModBatchWriter; const pChain: TPipeModChain);
    function Receive(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame): Boolean;
    procedure SetMaxFrame(pMax: Cardinal);
    procedure Finish(pTimeoutMs: Cardinal);
    procedure Kill;
    function ExitCode: Integer;
    function Where: string;
    function LastLog: TArray<string>;
  end;

  TProfSink = class(TInterfacedObject, IRegenRowSink)
  protected
    FInner: IRegenRowSink;
    procedure Mark(pStart: Int64; pWrite: Boolean);
    procedure Opened;
  public
    constructor Create(const pInner: IRegenRowSink);
    procedure OpenTable(const pLoad: TRgLoad);
    procedure WriteBatch(const pBatch: TRgRowBatch);
    function CloseTable: Int64;
  end;

  TProfSinkResumable = class(TProfSink, IRegenRowSinkResumable)
  private
    FResumable: IRegenRowSinkResumable;
  public
    constructor Create(const pInner: IRegenRowSink);
    function CommittedRows(const pLoad: TRgLoad): Int64;
    procedure Truncate(const pLoad: TRgLoad);
    procedure OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
    function Chain: string;
  end;

var
  GProf: TProfCounters;

function Stamp: Int64;
begin
  Result := TStopwatch.GetTimeStamp;
end;

function TicksMs(pTicks: Int64): Int64;
const
  MS_PER_S = 1000;
begin
  Result := pTicks * MS_PER_S div TStopwatch.Frequency;
end;

constructor TProfLink.Create(const pInner: IPipeModLink; pRole: Integer);
begin
  inherited Create;
  FInner := pInner;
  FRole := pRole;
end;

procedure TProfLink.Send(pKind: Byte; const pPayload: TBytes);
var
  VT: Int64;
begin
  VT := Stamp;
  FInner.Send(pKind, pPayload);
  Inc(GProf.Send[FRole], Stamp - VT);
end;

procedure TProfLink.SendBatch(const pBatch: TPipeModBatchWriter; const pChain: TPipeModChain);
var
  VT: Int64;
begin
  VT := Stamp;
  FInner.SendBatch(pBatch, pChain);
  Inc(GProf.Send[FRole], Stamp - VT);
end;

function TProfLink.Receive(pTimeoutMs: Cardinal; out pFrame: TPipeModFrame): Boolean;
var
  VT: Int64;
begin
  VT := Stamp;
  Result := FInner.Receive(pTimeoutMs, pFrame);
  Inc(GProf.Recv[FRole], Stamp - VT);
  Inc(GProf.Frames[FRole]);
end;

procedure TProfLink.SetMaxFrame(pMax: Cardinal);
begin
  FInner.SetMaxFrame(pMax);
end;

procedure TProfLink.Finish(pTimeoutMs: Cardinal);
begin
  FInner.Finish(pTimeoutMs);
end;

procedure TProfLink.Kill;
begin
  FInner.Kill;
end;

function TProfLink.ExitCode: Integer;
begin
  Result := FInner.ExitCode;
end;

function TProfLink.Where: string;
begin
  Result := FInner.Where;
end;

function TProfLink.LastLog: TArray<string>;
begin
  Result := FInner.LastLog;
end;

constructor TProfSink.Create(const pInner: IRegenRowSink);
begin
  inherited Create;
  FInner := pInner;
end;

procedure TProfSink.Mark(pStart: Int64; pWrite: Boolean);
var
  VD: Int64;
begin
  VD := Stamp - pStart;
  Inc(GProf.Sink, VD);
  if pWrite then
  begin
    Inc(GProf.SinkWrite, VD);
    Inc(GProf.Batches);
  end;
end;

procedure TProfSink.Opened;
begin
  if GProf.First = 0 then
    GProf.First := Stamp;
end;

procedure TProfSink.OpenTable(const pLoad: TRgLoad);
var
  VT: Int64;
begin
  Opened;
  VT := Stamp;
  FInner.OpenTable(pLoad);
  Mark(VT, False);
end;

procedure TProfSink.WriteBatch(const pBatch: TRgRowBatch);
var
  VT: Int64;
begin
  VT := Stamp;
  FInner.WriteBatch(pBatch);
  Mark(VT, True);
end;

function TProfSink.CloseTable: Int64;
var
  VT: Int64;
begin
  VT := Stamp;
  Result := FInner.CloseTable;
  Mark(VT, False);
  GProf.Last := Stamp;
end;

constructor TProfSinkResumable.Create(const pInner: IRegenRowSink);
begin
  inherited Create(pInner);
  if not Supports(pInner, IRegenRowSinkResumable, FResumable) then
    raise EArgumentException.Create('TProfSinkResumable needs a resumable sink');
end;

function TProfSinkResumable.CommittedRows(const pLoad: TRgLoad): Int64;
var
  VT: Int64;
begin
  VT := Stamp;
  Result := FResumable.CommittedRows(pLoad);
  Mark(VT, False);
end;

procedure TProfSinkResumable.Truncate(const pLoad: TRgLoad);
var
  VT: Int64;
begin
  VT := Stamp;
  FResumable.Truncate(pLoad);
  Mark(VT, False);
end;

procedure TProfSinkResumable.OpenTableAt(const pLoad: TRgLoad; const pFrom: TRgBatchMark);
var
  VT: Int64;
begin
  Opened;
  VT := Stamp;
  FResumable.OpenTableAt(pLoad, pFrom);
  Mark(VT, False);
end;

function TProfSinkResumable.Chain: string;
begin
  Result := FResumable.Chain;
end;

function ProfiledSink(const pInner: IRegenRowSink): IRegenRowSink;
begin
  Result := if Supports(pInner, IRegenRowSinkResumable) then TProfSinkResumable.Create(pInner) else
    TProfSink.Create(pInner);
end;

{ One build with the counters reset and the sink / links wrapped; returns its wall-clock ms. pThread: the module path
  runs the driver in THIS process on a thread (PmThreadLink) instead of dl-data-firebird.exe. }
function BuildProfiled(const pPlan, pSource, pTarget: string; pVia, pThread: Boolean; pBatchRows: Integer): Int64;
var
  VOptions: TRgBuildOptions;
  VWatch: TStopwatch;
  VResult: TRgBuildResult;
begin
  GProf := Default(TProfCounters);
  VOptions := Default(TRgBuildOptions);
  VOptions.PlanDir := pPlan;
  VOptions.Source := Conn(pSource);
  VOptions.Target := Conn(pTarget);
  VOptions.Apply := True;
  VOptions.ViaModules := pVia;
  VOptions.BatchRows := pBatchRows;
  VOptions.WrapSink :=
    function(pSink: IRegenRowSink): IRegenRowSink
    begin
      Result := ProfiledSink(pSink);
    end;
  if pVia then
    VOptions.ModuleLink :=
      function(const pKind: string): IPipeModLink
      begin
        if pKind <> PM_KIND_FIREBIRD then
          Exit(nil);
        Result := TProfLink.Create(if (GModuleExe <> '') and not pThread then PmProcessLink(GModuleExe, pKind, nil)
          else PmThreadLink(FirebirdDriverFactory(), nil), Min(GProf.Links, 1));
        Inc(GProf.Links);
      end;
  VWatch := TStopwatch.StartNew;
  VResult := RunRegenBuild(VOptions, nil);
  Result := VWatch.ElapsedMilliseconds;
  if VResult.ExitCode <> 0 then
    Writeln('PROFILE build FAILED: ', VResult.Failed);
end;

{ The wire codec alone on BULK-shaped rows (ID i32, N dec, D f64, TS ts, S text, C text, B bool): how much of the sink
  module's time the batch encode (source module) and decode (sink module) can explain. }
procedure ProfileCodec(pRows: Integer);
const
  BATCH = 1000;
  WIRES: array[0..6] of TPipeModWireType = (pwI32, pwDec, pwF64, pwTs, pwText, pwText, pwBool);
  DAY0 = 20454;
  SEVEN = 7.0;
  THREE = 3.0;
  LETTERS = 26;
  CHARS = 1000;
var
  VColumns: TArray<TPipeModColumn>;
  VRow: TPipeModRow;
  VWriter: TPipeModBatchWriter;
  VReader: TPipeModBatchReader;
  VPayloads: TArray<TBytes>;
  VEncode, VDecode: TStopwatch;
  VDecoded: Int64;
begin
  VColumns := nil;
  for var i := 0 to High(WIRES) do
  begin
    var VColumn := Default(TPipeModColumn);
    VColumn.Name := 'C' + IntToStr(i);
    VColumn.Wire := WIRES[i];
    VColumn.Nullable := True;
    VColumns := VColumns + [VColumn];
  end;
  SetLength(VRow, Length(WIRES));
  VPayloads := nil;
  VWriter := TPipeModBatchWriter.Create(VColumns);
  try
    VEncode := TStopwatch.StartNew;
    VWriter.Start(0);
    for var r := 1 to pRows do
    begin
      VRow[0] := TPipeModValue.OfInt(r);
      VRow[1] := TPipeModValue.OfText(FormatFloat('0.0000', r / SEVEN, TFormatSettings.Invariant));
      VRow[2] := TPipeModValue.OfFloat(r / THREE);
      VRow[3] := TPipeModValue.OfStamp(DAY0, Cardinal(r));
      VRow[4] := TPipeModValue.OfText('row ' + IntToStr(r) + ' ' + Char(Ord('A') + r mod LETTERS));
      VRow[5] := TPipeModValue.OfText(IntToStr(r mod CHARS));
      VRow[6] := TPipeModValue.OfInt(Ord(r mod 2 = 0));
      VWriter.AddRow(VRow);
      if Integer(VWriter.RowCount) >= BATCH then
      begin
        VPayloads := VPayloads + [VWriter.Payload];
        VWriter.Start(VWriter.Batch + 1);
      end;
    end;
    if VWriter.RowCount > 0 then
      VPayloads := VPayloads + [VWriter.Payload];
    VEncode.Stop;
  finally
    VWriter.Free;
  end;
  VDecoded := 0;
  VReader := TPipeModBatchReader.Create(VColumns);
  try
    VDecode := TStopwatch.StartNew;
    for var VPayload in VPayloads do
    begin
      VReader.Decode(VPayload);
      Inc(VDecoded, Length(VReader.Rows));
    end;
    VDecode.Stop;
  finally
    VReader.Free;
  end;
  Writeln(Format('PROFILE codec rows=%d decoded=%d encode_ms=%d decode_ms=%d', [pRows, VDecoded,
    VEncode.ElapsedMilliseconds, VDecode.ElapsedMilliseconds]));
end;

procedure ProfileRegen(pRows: Integer);
const
  REPEATS = 2;
  SMALL_BATCH = 1000;
  LARGE_BATCH = 10000;
  { 0 = in-engine, 1 = --via-modules, 2 = --via-modules with LARGE_BATCH rows per batch (= per module commit),
    3 = --via-modules with the driver on a thread of this process (no module process, same Firebird engine) }
  CONFIGS: array[0..3] of Integer = (0, 1, 2, 3);
  MODES: array[0..3] of string = ('in-engine', 'via-modules', 'via-modules', 'via-thread');
  CFG_IN_ENGINE = 0;
  CFG_LARGE = 2;
  CFG_THREAD = 3;
var
  VSource, VPlan, VTarget: string;
  VInput: TRgPlanInput;
  VMs: Int64;
  VRun: Integer;
begin
  VSource := TPath.Combine(GDir, 'prof-source.fdb');
  MakeParitySource(VSource, pRows, VInput);
  VRun := 0;
  for var VRep := 1 to REPEATS do
    for var VConfig in CONFIGS do
    begin
      Inc(VRun);
      VPlan := TPath.Combine(GDir, 'prof-plan-' + IntToStr(VRun));
      WriteRegenPlan(BuildRegenPlan(VInput), VPlan);
      VTarget := TPath.Combine(GDir, 'prof-target-' + IntToStr(VRun) + '.fdb');
      VMs := BuildProfiled(VPlan, VSource, VTarget, VConfig <> CFG_IN_ENGINE, VConfig = CFG_THREAD, if VConfig = CFG_LARGE then LARGE_BATCH else
        SMALL_BATCH);
      Writeln(Format('PROFILE rows=%d rep=%d mode=%s batch=%d build_ms=%d load_ms=%d sink_ms=%d sink_write_ms=%d ' +
        'batches=%d outside_sink_ms=%d sinklink_send_ms=%d sinklink_wait_ms=%d srclink_wait_ms=%d frames_sink=%d ' +
        'frames_src=%d', [pRows, VRep, MODES[VConfig], if VConfig = CFG_LARGE then
        LARGE_BATCH else SMALL_BATCH, VMs, TicksMs(GProf.Last - GProf.First), TicksMs(GProf.Sink),
        TicksMs(GProf.SinkWrite), GProf.Batches, TicksMs(GProf.Last - GProf.First - GProf.Sink), TicksMs(GProf.Send[0]),
        TicksMs(GProf.Recv[0]), TicksMs(GProf.Recv[1]), GProf.Frames[0], GProf.Frames[1]]));
      try
        TFile.Delete(VTarget);
      except
        on E: Exception do
          Writeln('note: ', VTarget, ' kept: ', E.Message);
      end;
    end;
end;

begin
  GDir := TPath.Combine(TPath.GetTempPath, 'drag-lint-pipemod-fb-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(GDir);
  GModuleExe := GetEnvironmentVariable('DL_TEST_FB_MODULE');
  try
    try
      var vEmbed := GetEnvironmentVariable('DL_TEST_FB_EMBED');
      if (vEmbed = '') or not TFile.Exists(TPath.Combine(vEmbed, 'fbclient.dll')) then
        Writeln('SKIP F T no private embedded Firebird (DL_TEST_FB_EMBED)')
      else
      begin
        GFbLink := TFDPhysFBDriverLink.Create(nil);
        GFbLink.VendorLib := TPath.Combine(vEmbed, 'fbclient.dll');
        if GetEnvironmentVariable('DL_TEST_FB_PROFILE') <> '' then
        begin
          ProfileCodec(StrToIntDef(GetEnvironmentVariable('DL_TEST_FB_PROFILE'), PARITY_ROWS));
          ProfileRegen(StrToIntDef(GetEnvironmentVariable('DL_TEST_FB_PROFILE'), PARITY_ROWS));
        end
        else
        begin
          TestModule;
          TestParity;
        end;
      end;
    except
      on E: Exception do
        Check('X unexpected exception', False, E.ClassName + ': ' + E.Message);
    end;
  finally
    FreeAndNil(GFbLink);
    try
      TDirectory.Delete(GDir, True);
    except
      Writeln('note: scratch folder kept: ', GDir);
    end;
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
