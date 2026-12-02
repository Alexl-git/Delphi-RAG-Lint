program FibConsumerProbe;

{$APPTYPE CONSOLE}

{ drag-lint 1.63 lane RG-FIB -- compiled against the eight units `repo gen-fib-consumer` writes for
  tests\fieldrepo\v163\rg-fib\fib8.dlrepo.txt (four tables x const / dfm). Prints one line per check; the runner
  compares the output with probe-expected.txt. Exit code 0 only when every self-check passed. }

uses
  System.SysUtils,
  System.Classes,
  Data.DB,
  uFibFieldsInfo,
  uFibDatasetsInfo,
  uFibEnumvalues,
  uFibErrorMessages,
  uFibFieldsInfoDm,
  uFibDatasetsInfoDm,
  uFibEnumvaluesDm,
  uFibErrorMessagesDm;

var
  GBad: Integer = 0;

procedure Say(const pName: string; pOk: Boolean; const pDetail: string);
begin
  if not pOk then
    Inc(GBad);
  Writeln(pName, ' ', if pOk then 'ok' else 'BAD', ' ', pDetail);
end;

procedure ConstChecks;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := True;
  for I := Low(DL_FIELDS_INFO_ROWS) to High(DL_FIELDS_INFO_ROWS) do
    Ok := Ok and (FindFieldsInfoRow(DL_FIELDS_INFO_ROWS[I].TABLE_NAME, DL_FIELDS_INFO_ROWS[I].FIELD_NAME) = I);
  I := FindFieldsInfoRow('CUSTOMER', 'ID');
  Say('const DL_FIELDS_INFO', Ok and (I >= 0) and (FindFieldsInfoRow('CUSTOMER', 'NOPE') = -1)
    and (FindFieldsInfoRow('customer', 'ID') = -1),
    Format('rows=%d CUSTOMER|ID fib_version=%d', [DL_FIELDS_INFO_ROW_COUNT, DL_FIELDS_INFO_ROWS[I].FIB_VERSION]));

  Ok := True;
  for I := Low(DL_DATASETS_INFO_ROWS) to High(DL_DATASETS_INFO_ROWS) do
    Ok := Ok and (FindDatasetsInfoRow(DL_DATASETS_INFO_ROWS[I].DS_ID) = I);
  I := FindDatasetsInfoRow(1);
  Say('const DL_DATASETS_INFO', Ok and (I >= 0) and (FindDatasetsInfoRow(99) = -1),
    Format('rows=%d 1 fib_version=%d', [DL_DATASETS_INFO_ROW_COUNT, DL_DATASETS_INFO_ROWS[I].FIB_VERSION]));

  Ok := True;
  for I := Low(DL_ENUMVALUES_ROWS) to High(DL_ENUMVALUES_ROWS) do
    Ok := Ok and (FindEnumvaluesRow(DL_ENUMVALUES_ROWS[I].ENUMTYPE, DL_ENUMVALUES_ROWS[I].EORDER) = I);
  I := FindEnumvaluesRow('COLOR', 1);
  Say('const DL_ENUMVALUES', Ok and (I >= 0) and (FindEnumvaluesRow('COLOR', 9) = -1),
    Format('rows=%d COLOR|1 name=%s', [DL_ENUMVALUES_ROW_COUNT, DL_ENUMVALUES_ROWS[I].NAME]));

  Ok := True;
  for I := Low(DL_ERROR_MESSAGES_ROWS) to High(DL_ERROR_MESSAGES_ROWS) do
    Ok := Ok and (FindErrorMessagesRow(DL_ERROR_MESSAGES_ROWS[I].CONSTRAINT_NAME) = I);
  I := FindErrorMessagesRow('INTEG_27');
  Say('const DL_ERROR_MESSAGES', Ok and (I >= 0) and (FindErrorMessagesRow('INTEG_0') = -1),
    Format('rows=%d INTEG_27 fib_version=%d message=%s', [DL_ERROR_MESSAGES_ROW_COUNT,
      DL_ERROR_MESSAGES_ROWS[I].FIB_VERSION, DL_ERROR_MESSAGES_ROWS[I].MESSAGE_STRING]));
end;

{ Every row: pLocate reads the key of the current row, moves away and locates it; the cursor must come back. }
function SelfLocate(pData: TDataSet; pLocate: TFunc<Boolean>): Boolean;
var
  I: Integer;
begin
  Result := pData.RecordCount > 0;
  for I := 1 to pData.RecordCount do
  begin
    pData.RecNo := I;
    Result := Result and pLocate() and (pData.RecNo = I);
  end;
end;

procedure DfmChecks;
var
  F: TdmFieldsInfo;
  D: TdmDatasetsInfo;
  E: TdmEnumvalues;
  M: TdmErrorMessages;
  Ok: Boolean;
  K1, K2: string;
  KI: Integer;
begin
  F := TdmFieldsInfo.Create(nil);
  try
    Ok := SelfLocate(F.mtDlFieldsInfo,
      function: Boolean
      begin
        K1 := F.mtDlFieldsInfo.FieldByName('TABLE_NAME').AsString;
        K2 := F.mtDlFieldsInfo.FieldByName('FIELD_NAME').AsString;
        F.mtDlFieldsInfo.First;
        Result := LocateFieldsInfoRow(F, K1, K2);
      end);
    Ok := Ok and LocateFieldsInfoRow(F, 'CUSTOMER', 'ID');
    Say('dfm DL_FIELDS_INFO', Ok and (not LocateFieldsInfoRow(F, 'CUSTOMER', 'NOPE'))
      and F.mtDlFieldsInfo.FieldByName('FIELD_NAME').AsString.Equals('ID'),
      Format('rows=%d CUSTOMER|ID fib_version=%s', [F.mtDlFieldsInfo.RecordCount,
        F.mtDlFieldsInfo.FieldByName('FIB_VERSION').AsString]));
  finally
    F.Free;
  end;
  D := TdmDatasetsInfo.Create(nil);
  try
    Ok := SelfLocate(D.mtDlDatasetsInfo,
      function: Boolean
      begin
        KI := D.mtDlDatasetsInfo.FieldByName('DS_ID').AsInteger;
        D.mtDlDatasetsInfo.First;
        Result := LocateDatasetsInfoRow(D, KI);
      end);
    Ok := Ok and LocateDatasetsInfoRow(D, 1);
    Say('dfm DL_DATASETS_INFO', Ok and not LocateDatasetsInfoRow(D, 99) and (D.mtDlDatasetsInfo.FieldByName('DS_ID').AsInteger = 1),
      Format('rows=%d 1 fib_version=%s', [D.mtDlDatasetsInfo.RecordCount, D.mtDlDatasetsInfo.FieldByName('FIB_VERSION').AsString]));
  finally
    D.Free;
  end;
  E := TdmEnumvalues.Create(nil);
  try
    Ok := SelfLocate(E.mtDlEnumvalues,
      function: Boolean
      begin
        K1 := E.mtDlEnumvalues.FieldByName('ENUMTYPE').AsString;
        KI := E.mtDlEnumvalues.FieldByName('EORDER').AsInteger;
        E.mtDlEnumvalues.First;
        Result := LocateEnumvaluesRow(E, K1, KI);
      end);
    Ok := Ok and LocateEnumvaluesRow(E, 'COLOR', 1);
    Say('dfm DL_ENUMVALUES', Ok and not LocateEnumvaluesRow(E, 'COLOR', 9),
      Format('rows=%d COLOR|1 name=%s', [E.mtDlEnumvalues.RecordCount, E.mtDlEnumvalues.FieldByName('NAME').AsString]));
  finally
    E.Free;
  end;
  M := TdmErrorMessages.Create(nil);
  try
    Ok := SelfLocate(M.mtDlErrorMessages,
      function: Boolean
      begin
        K1 := M.mtDlErrorMessages.FieldByName('CONSTRAINT_NAME').AsString;
        M.mtDlErrorMessages.First;
        Result := LocateErrorMessagesRow(M, K1);
      end);
    Ok := Ok and LocateErrorMessagesRow(M, 'INTEG_27');
    Say('dfm DL_ERROR_MESSAGES', Ok and not LocateErrorMessagesRow(M, 'INTEG_0'),
      Format('rows=%d INTEG_27 fib_version=%s message=%s', [M.mtDlErrorMessages.RecordCount,
        M.mtDlErrorMessages.FieldByName('FIB_VERSION').AsString, M.mtDlErrorMessages.FieldByName('MESSAGE_STRING').AsString]));
  finally
    M.Free;
  end;
end;

begin
  try
    ConstChecks;
    DfmChecks;
  except
    on Ex: Exception do
    begin
      Inc(GBad);
      Writeln('EXCEPTION ', Ex.ClassName, ': ', Ex.Message);
    end;
  end;
  if GBad > 0 then
    ExitCode := 1;
end.
