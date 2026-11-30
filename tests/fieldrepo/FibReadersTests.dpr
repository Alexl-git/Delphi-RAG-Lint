program FibReadersTests;

{$APPTYPE CONSOLE}

{ drag-lint 1.61 lane FIBINV -- console tests for DRagLint.FieldRepo.FibReaders (the FIB$ reader inventory
  classifier) over hand-built TStringLitMatch arrays; no database. K1 classes (positive + negative per rule),
  K2 grouping, K3 mentions hidden, K4 table names, K5 generator name, K6 text report, K7 JSON report.
  Output: PASS / FAIL lines, then "SUMMARY pass=N fail=M"; exit code 0 only when fail=0. }

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.FieldRepo.FibReaders in '..\..\src\sql\DRagLint.FieldRepo.FibReaders.pas';

var
  GPass: Integer = 0;
  GFail: Integer = 0;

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

function Hit(const pFile, pRoutine, pKind, pText: string; pLine: Integer): TStringLitMatch;
begin
  Result:= Default(TStringLitMatch);
  Result.FilePath:= pFile;
  Result.Source:= 'pas';
  Result.Kind:= pKind;
  Result.OwnerName:= pRoutine;
  Result.Text:= pText;
  Result.StartLine:= pLine;
  Result.EndLine:= pLine;
end;

function ClassOf(const pKind, pText: string): TFibRefClass;
begin
  Result:= ClassifyFibHit(Hit('u.pas', 'U.R', pKind, pText, 1));
end;

function ClassName(pClass: TFibRefClass): string;
begin
  Result:= FIB_CLASS_WORDS[pClass];
end;

procedure TestK1Classes;
begin
  Check('K1a read', ClassOf('literal', 'SELECT * FROM FIB$FIELDS_INFO') = frcSqlRead, ClassName(ClassOf('literal', 'SELECT * FROM FIB$FIELDS_INFO')));
  Check('K1b read FROM line', ClassOf('literal', '  from fib$datasets_info d') = frcSqlRead);
  Check('K1c write', ClassOf('format', 'UPDATE OR INSERT INTO FIB$FIELDS_INFO (%s)') = frcSqlWrite);
  Check('K1d write DELETE', ClassOf('literal', 'DELETE FROM FIB$ENUMVALUES WHERE X = 1') = frcSqlWrite);
  Check('K1e pipe', ClassOf('literal', 'TABLE=FIB$FIELDS_INFO|BLOBS=0|WHERE=') = frcPipeTable);
  Check('K1f name', ClassOf('const', 'FIB$ENUMVALUES') = frcNameLiteral);
  Check('K1g mention comment', ClassOf('comment', 'reads FIB$FIELDS_INFO through the pipe') = frcMention);
  Check('K1h mention doc', ClassOf('doc', 'SELECT FROM FIB$X') = frcMention);
  Check('K1i message', ClassOf('literal', 'FIB$DATASETS_INFO has no row for table %s') = frcMessage);
  { negatives: an identifier containing a verb is not the verb, a column name is not FROM }
  Check('K1j UPDATE_TABLE_NAME is not a write', ClassOf('literal', 'SELECT UPDATE_TABLE_NAME FROM FIB$DATASETS_INFO') = frcSqlRead);
  Check('K1k no TABLE= is not pipe', ClassOf('literal', 'MYTABLE FIB$FIELDS_INFO') = frcNameLiteral);
  Check('K1l two words is not a message', ClassOf('literal', 'table FIB$X missing') = frcNameLiteral);
  { ORM3 shapes (uFIB_DATASETS_INFO_SERVER.PAS 274 / 321): prose with "from FIB$" is a message; an upper-case
    SQL column list is no prose; lower-case SQL with SELECT stays a read }
  Check('K1m prose with from FIB$ is a message', ClassOf('format', 'Key field(s) <%s> are not set. Cannot Load from FIB$DATASETS_INFO') = frcMessage,
    ClassName(ClassOf('format', 'Key field(s) <%s> are not set. Cannot Load from FIB$DATASETS_INFO')));
  Check('K1n upper-case column list is a name', ClassOf('literal', '  CONDITIONS AS CONDITIONS,  DS_ID AS DS_ID,  FIB$VERSION AS FIB_VERSION') = frcNameLiteral,
    ClassName(ClassOf('literal', '  CONDITIONS AS CONDITIONS,  DS_ID AS DS_ID,  FIB$VERSION AS FIB_VERSION')));
  Check('K1o lower-case SQL with select is a read', ClassOf('literal', 'select a, b from fib$x where c = 1') = frcSqlRead);
  Check('K1p upper-case FROM line is a read', ClassOf('literal', '  DELETE_SQL, REFRESH_SQL FROM FIB$DATASETS_INFO') = frcSqlRead);
end;

procedure TestK2Grouping;
var
  VR: TArray<TFibReader>;
  VDfm: TStringLitMatch;
begin
  VR:= GroupFibReaders([
    Hit('b.pas', 'B.Save', 'literal', 'UPDATE OR INSERT INTO FIB$FIELDS_INFO', 30),
    Hit('a.pas', 'A.Load', 'literal', 'SELECT * FROM FIB$DATASETS_INFO', 12),
    Hit('b.pas', 'B.Save', 'literal', 'SELECT ID FROM FIB$FIELDS_INFO', 20),
    Hit('b.pas', 'B.Save', 'literal', 'no fib dollar here', 25)], False);
  Check('K2a two readers', Length(VR) = 2, IntToStr(Length(VR)));
  if Length(VR) <> 2 then Exit;
  Check('K2b ordered by file', SameText(VR[0].FilePath, 'a.pas') and SameText(VR[1].FilePath, 'b.pas'));
  Check('K2c both classes', VR[1].Classes = [frcSqlWrite, frcSqlRead]);
  Check('K2d first line + hits', (VR[1].FirstLine = 20) and (VR[1].Hits = 2), Format('%d %d', [VR[1].FirstLine, VR[1].Hits]));
  Check('K2e lines ascending', (Length(VR[1].Lines) = 2) and (VR[1].Lines[0] = 20) and (VR[1].Lines[1] = 30));
  VR:= GroupFibReaders([Hit('c.pas', '', 'literal', 'FIB$X', 3)], False);
  Check('K2f empty routine -> <unit>', (Length(VR) = 1) and (VR[0].Routine = '<unit>'));
  VDfm:= Hit('f.dfm', 'TableName', 'dfm-prop', 'FIB$FIELDS_INFO', 5);
  VDfm.Source:= 'dfm';
  VDfm.EnclosingQName:= 'FbForm.tblFields';
  VR:= GroupFibReaders([VDfm], False);
  Check('K2g dfm routine = component path + property', (Length(VR) = 1) and (VR[0].Routine = 'FbForm.tblFields.TableName'),
    if Length(VR) = 1 then VR[0].Routine else '');
end;

procedure TestK3Mentions;
var
  VHits: TArray<TStringLitMatch>;
  VR: TArray<TFibReader>;
begin
  VHits:= [Hit('m.pas', 'M.X', 'comment', 'see FIB$FIELDS_INFO', 5), Hit('n.pas', 'N.Y', 'literal', 'FIB$ENUMVALUES', 7)];
  VR:= GroupFibReaders(VHits, False);
  Check('K3a mention hidden', (Length(VR) = 1) and SameText(VR[0].FilePath, 'n.pas'));
  VR:= GroupFibReaders(VHits, True);
  Check('K3b mention shown', (Length(VR) = 2) and (VR[0].Classes = [frcMention]));
end;

procedure TestK4Tables;
var
  VT: TArray<string>;
begin
  VT:= FibTableNames('SELECT * FROM fib$fields_info f JOIN FIB$DATASETS_INFO d ON 1=1 JOIN FIB$FIELDS_INFO');
  Check('K4a two names sorted upper', (Length(VT) = 2) and (VT[0] = 'FIB$DATASETS_INFO') and (VT[1] = 'FIB$FIELDS_INFO'), string.Join(',', VT));
  VT:= FibTableNames('PK_FIB$FIELDS_INFO and NOT STARTING WITH ''FIB$''');
  Check('K4b glued and bare give nothing', Length(VT) = 0, string.Join(',', VT));
end;

procedure TestK5Generator;
var
  VR: TArray<TFibReader>;
begin
  VR:= GroupFibReaders([Hit('g.pas', 'G.Next', 'literal', 'GEN_ID(FIB$FIELD_INFO_VERSION, 1)', 9)], False);
  Check('K5 generator name literal', (Length(VR) = 1) and (VR[0].Classes = [frcNameLiteral])
    and (Length(VR[0].Tables) = 1) and (VR[0].Tables[0] = 'FIB$FIELD_INFO_VERSION'));
end;

procedure TestK6Text;
var
  VL: TArray<string>;
begin
  VL:= FibReadersLines(GroupFibReaders([
    Hit('a.pas', 'A.Load', 'literal', 'SELECT * FROM FIB$DATASETS_INFO', 12),
    Hit('a.pas', 'A.Load', 'literal', 'UPDATE FIB$DATASETS_INFO SET X = 1', 14),
    Hit('b.pas', 'B.Pipe', 'literal', 'TABLE=FIB$FIELDS_INFO|BLOBS=0', 4)], False), True);
  Check('K6a two readers + summary + capped', Length(VL) = 4, IntToStr(Length(VL)));
  if Length(VL) <> 4 then Exit;
  Check('K6b reader line', VL[0] = 'a.pas:12  A.Load  write,read  FIB$DATASETS_INFO', VL[0]);
  Check('K6c summary', VL[2] = 'readers: 2 (write 1, read 1, pipe 1, name 0, message 0, mention 0)', VL[2]);
  Check('K6d capped', VL[3] = 'capped', VL[3]);
end;

procedure TestK7Json;
var
  VJ: TJSONValue;
  VText: string;
begin
  VText:= FibReadersJson(GroupFibReaders([Hit('c:\x\"q".pas', 'Q.R', 'literal', 'SELECT 1 FROM FIB$X', 2)], False), False);
  VJ:= TJSONObject.ParseJSONValue(VText);
  try
    Check('K7a parses', VJ is TJSONObject, VText);
    if not (VJ is TJSONObject) then Exit;
    Check('K7b file escaped', TJSONObject(VJ).GetValue<string>('readers[0].file') = 'c:\x\"q".pas');
    Check('K7c classes', TJSONObject(VJ).GetValue<string>('readers[0].classes[0]') = 'read');
    Check('K7d counts', (TJSONObject(VJ).GetValue<Integer>('counts.readers') = 1) and (TJSONObject(VJ).GetValue<Integer>('counts.read') = 1));
    Check('K7e capped false', not TJSONObject(VJ).GetValue<Boolean>('capped'));
  finally
    VJ.Free;
  end;
end;

begin
  try
    TestK1Classes;
    TestK2Grouping;
    TestK3Mentions;
    TestK4Tables;
    TestK5Generator;
    TestK6Text;
    TestK7Json;
  except
    on E: Exception do Check('EXCEPTION', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then ExitCode:= 1;
end.
