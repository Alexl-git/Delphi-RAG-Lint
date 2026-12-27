program EnumAlterTests;

{ v165 ORMT-C harness (ORM3 enum tool E3): plans candidates.json with TEnumAlter and checks the plan, the forward
  script, the rollback script and the report. Pure: no database. Parameter: <fixture dir>.
  Exit 0 = every check passed. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , System.IOUtils
  , DRagLint.FieldRepo.EnumGen in '..\..\..\..\src\sql\DRagLint.FieldRepo.EnumGen.pas'
  , DRagLint.FieldRepo.EnumAlter in '..\..\..\..\src\sql\DRagLint.FieldRepo.EnumAlter.pas'
  ;

var
  Failed: Integer = 0;
  Checks: Integer = 0;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  Inc(Checks);
  if pOk then
    Writeln('  [PASS] ', pName)
  else
  begin
    Inc(Failed);
    Writeln('  [FAIL] ', pName, ' ', pDetail);
  end;
end;

function IsAscii7Crlf(const pText: string): Boolean;
begin
  Result:= True;
  for var VIdx: Integer:= 1 to Length(pText) do
  begin
    if Ord(pText[VIdx]) > 126 then Exit(False);
    if (pText[VIdx] = #10) and ((VIdx = 1) or (pText[VIdx - 1] <> #13)) then Exit(False);
  end;
end;

function Raises(const pJson, pMap, pSelect: string): Boolean;
begin
  Result:= False;
  try
    TEnumAlter.Plan(pJson, pMap, pSelect);
  except
    on E: EEnumAlterError do Result:= True;
  end;
end;

function MapRaises(const pMap: string): Boolean;
begin
  Result:= False;
  try
    TEnumAlter.ParseMap(pMap);
  except
    on E: EEnumAlterError do Result:= True;
  end;
end;

function RefusalHas(const pPlan: TEnumAlterPlan; const pText: string): Boolean;
begin
  Result:= False;
  for var VRefusal: string in pPlan.Refusals do
    if VRefusal.Contains(pText) then Exit(True);
end;

function ChangeOf(const pPlan: TEnumAlterPlan; const pId: string): TEnumAlterChange;
begin
  Result:= Default(TEnumAlterChange);
  for var VChange: TEnumAlterChange in pPlan.Changes do
    if VChange.Id = pId then Exit(VChange);
end;

{ The enum-gen ordinal of a code of the candidate pIdentity; -1 when enum-gen has no such member. }
function GenOrdinal(const pJson, pIdentity, pCode: string): Integer;
begin
  Result:= -1;
  for var VSpec: TEnumGenSpec in TEnumGen.Plan(pJson, nil).Specs do
    if VSpec.Identity = pIdentity then
      for var VMember: TEnumGenMember in VSpec.Members do
        if (VMember.Kind = gmCode) and (VMember.Code = pCode) then Exit(VMember.Ordinal);
end;

var
  Json, Sql, Back, Rep: string;
  Plan: TEnumAlterPlan;
  Entries: TArray<TEnumAlterMapEntry>;
  Same: Boolean;
  VByte: Integer;

begin
  try
    Json:= TFile.ReadAllText(TPath.Combine(ParamStr(1), 'candidates.json'));

    Writeln('E3 --map PARSING');
    Entries:= TEnumAlter.ParseMap('ORDERS.STATUS=TStatus; ITEMS.FLAG:Z=78,#44=1');
    Check('M-1 two entries, table / column / enum type', (Length(Entries) = 2) and (Entries[0].Table = 'ORDERS') and
      (Entries[0].Column = 'STATUS') and (Entries[0].EnumType = 'TStatus') and (Entries[1].EnumType = ''));
    Check('M-2 codes and bytes, #44 = a comma', (Length(Entries) = 2) and (Length(Entries[1].Codes) = 2) and
      (Entries[1].Codes[0] = 'Z') and (Entries[1].Bytes[0] = 78) and (Entries[1].Codes[1] = ',') and (Entries[1].Bytes[1] = 1));
    Check('M-3 no TABLE.COLUMN raises', MapRaises('STATUS'));
    Check('M-4 a byte past 255 raises', MapRaises('T.C:A=256'));
    Check('M-5 a code without = raises', MapRaises('T.C:A'));
    Check('M-6 a column named twice raises', MapRaises('T.C;t.c'));
    Check('M-7 an empty --map raises in Plan', Raises(Json, '', ''));
    Check('M-8 an input that is not enum-candidates/1 raises', Raises('{"format":"x"}', 'ORDERS.STATUS', ''));

    Writeln('E3 CHAR(1) -> D_BYTETAG, enum-gen ordinals, drop BLOCKED');
    Plan:= TEnumAlter.Plan(Json, 'ORDERS.STATUS', '');
    Check('P-1 one column, no refusal', (Length(Plan.Columns) = 1) and (Plan.Refusals = nil), string.Join('|', Plan.Refusals));
    Check('P-2 byte = enum-gen ordinal for every code (A=65, R=82, X=88)', (Length(Plan.Columns) = 1) and
      Plan.Columns[0].ByteOf('A', VByte) and (VByte = 65) and (VByte = GenOrdinal(Json, 'FIELD:STATUS', 'A')) and
      Plan.Columns[0].ByteOf('R', VByte) and (VByte = GenOrdinal(Json, 'FIELD:STATUS', 'R')) and
      Plan.Columns[0].ByteOf('X', VByte) and (VByte = 88));
    Check('P-3 enum type from enum-gen: TStatus', (Length(Plan.Columns) = 1) and (Plan.Columns[0].EnumType = 'TStatus'));
    Check('P-4 convert selected by default, not blocked', ChangeOf(Plan, 'bytetag-column:ORDERS.STATUS').Selected and
      (ChangeOf(Plan, 'bytetag-column:ORDERS.STATUS').Blocked = ''));
    Check('P-5 drop-old-column BLOCKED and NOT selected by all', (ChangeOf(Plan, 'drop-old-column:ORDERS.STATUS').Blocked <> '') and
      not ChangeOf(Plan, 'drop-old-column:ORDERS.STATUS').Selected);
    Check('P-6 result code 1 (blocked left out)', Plan.ResultCode = 1, IntToStr(Plan.ResultCode));
    Sql:= TEnumAlter.AlterScript(Plan);
    Back:= TEnumAlter.RollbackScript(Plan);
    Check('S-1 domain check, guard, ADD, CASE with hex bytes', Sql.Contains('RDB$FIELD_NAME = ''D_BYTETAG''') and
      Sql.Contains('STATUS NOT IN (''A'', ''R'', ''X'')') and Sql.Contains('ALTER TABLE ORDERS ADD STATUS_BT D_BYTETAG;') and
      Sql.Contains('WHEN ''A'' THEN X''41''') and Sql.Contains('WHEN ''X'' THEN X''58''') and Sql.Contains('WHERE STATUS IS NOT NULL;'), Sql);
    Check('S-2 copy check present, no DROP of the old column', Sql.Contains('STATUS IS NOT NULL AND STATUS_BT IS NULL') and
      not Sql.Contains('DROP STATUS;') and Sql.Contains('BLOCKED, not selected'));
    Check('S-3 SET BAIL ON first statement', Sql.Contains('SET BAIL ON;'));
    Check('S-4 rollback drops only the byte copy', Back.Contains('ALTER TABLE ORDERS DROP STATUS_BT;') and not Back.Contains('STATUS_CH'), Back);

    Writeln('E3 drop-old-column selected');
    Plan:= TEnumAlter.Plan(Json, 'ORDERS.STATUS', 'all,drop-old-column:ORDERS.STATUS');
    Sql:= TEnumAlter.AlterScript(Plan);
    Back:= TEnumAlter.RollbackScript(Plan);
    Check('D-1 result code 0', Plan.ResultCode = 0, IntToStr(Plan.ResultCode));
    Check('D-2 DROP + rename after the copy check', Sql.Contains('ALTER TABLE ORDERS DROP STATUS;') and
      Sql.Contains('ALTER TABLE ORDERS ALTER COLUMN STATUS_BT TO STATUS;') and
      (Sql.IndexOf('STATUS_BT IS NULL') < Sql.IndexOf('DROP STATUS;')), Sql);
    Check('D-3 rollback rebuilds CHAR(1) from the bytes', Back.Contains('ALTER TABLE ORDERS ADD STATUS_CH CHAR(1);') and
      Back.Contains('WHEN X''41'' THEN ''A''') and Back.Contains('ALTER COLUMN STATUS_CH TO STATUS;'), Back);
    Plan:= TEnumAlter.Plan(Json, 'ORDERS.STATUS', 'drop-old-column:ORDERS.STATUS');
    Check('D-4 a drop without its copy is refused and left out', RefusalHas(Plan, 'needs bytetag-column:ORDERS.STATUS') and
      not ChangeOf(Plan, 'drop-old-column:ORDERS.STATUS').Selected and (Plan.ResultCode = 2));
    Plan:= TEnumAlter.Plan(Json, 'ORDERS.STATUS', 'all,bogus:X.Y');
    Check('D-5 an unknown --select id is refused', RefusalHas(Plan, 'no change "bogus:X.Y"') and (Plan.ResultCode = 2));

    Writeln('E3 SMALLINT, -1 = 255');
    Plan:= TEnumAlter.Plan(Json, 'TESTS.LEVEL', '');
    Sql:= TEnumAlter.AlterScript(Plan);
    Check('I-1 -1 -> X''FF'', 0 -> X''00'', 2 -> X''02''', Sql.Contains('WHEN -1 THEN X''FF''') and Sql.Contains('WHEN 0 THEN X''00''') and
      Sql.Contains('WHEN 2 THEN X''02''') and Sql.Contains('LEVEL NOT IN (0, 2, -1)'), Sql);
    Check('I-2 enum type from the input column (TTestLevel)', (Length(Plan.Columns) = 1) and (Plan.Columns[0].EnumType = 'TTestLevel'));
    Check('I-3 byte of -1 = the enum-gen ordinal', (Length(Plan.Columns) = 1) and Plan.Columns[0].ByteOf('-1', VByte) and
      (VByte = GenOrdinal(Json, 'FIELD:LEVEL', '-1')) and (VByte = 255));

    Writeln('E3 refusals and the lossy map');
    Plan:= TEnumAlter.Plan(Json, 'ITEMS.FLAG', '');
    Check('R-1 a database value without a byte refuses the column', RefusalHas(Plan, 'Z=1') and (Plan.Columns = nil) and (Plan.ResultCode = 2));
    Plan:= TEnumAlter.Plan(Json, 'ITEMS.FLAG:Z=78', '');
    Check('R-2 Z=78 joins N=78: convert BLOCKED as lossy, not selected', (ChangeOf(Plan, 'bytetag-column:ITEMS.FLAG').Blocked.Contains('N,Z -> 78')) and
      not ChangeOf(Plan, 'bytetag-column:ITEMS.FLAG').Selected and (Plan.ResultCode = 1), ChangeOf(Plan, 'bytetag-column:ITEMS.FLAG').Blocked);
    Plan:= TEnumAlter.Plan(Json, 'ITEMS.FLAG:Z=78', 'bytetag-column:ITEMS.FLAG,drop-old-column:ITEMS.FLAG');
    Back:= TEnumAlter.RollbackScript(Plan);
    Check('R-3 selected by id; rollback says LOSSY and restores byte 78 as N once', ChangeOf(Plan, 'bytetag-column:ITEMS.FLAG').Selected and
      Back.Contains('LOSSY') and Back.Contains('WHEN X''4E'' THEN ''N''') and not Back.Contains('THEN ''Z'''), Back);
    Plan:= TEnumAlter.Plan(Json, 'JOBS.MODE;TAGS.TAG;PAINT.SHADE;NOPE.COL', '');
    Check('R-4 CHAR(2) refused', RefusalHas(Plan, 'JOBS.MODE is CHAR(2)'));
    Check('R-5 BINARY(1) refused as already a byte column', RefusalHas(Plan, 'TAGS.TAG is already a byte column'));
    Check('R-6 low confidence: no enum-gen map and no --map codes refused', RefusalHas(Plan, 'PAINT.SHADE has no code map'));
    Check('R-7 a column not in the input refused', RefusalHas(Plan, 'NOPE.COL is not a column'));
    Check('R-8 nothing planned from refused columns', Plan.Columns = nil);
    Plan:= TEnumAlter.Plan(Json, 'PAINT.SHADE=TShade:L=76,D=68', '');
    Check('R-9 --map codes alone make the map (FromMap), enum type from --map', (Length(Plan.Columns) = 1) and
      Plan.Columns[0].Codes[0].FromMap and (Plan.Columns[0].EnumType = 'TShade') and (Plan.ResultCode = 1));
    Plan:= TEnumAlter.Plan(Json, 'MARKS.GRADE', '');
    Rep:= TEnumAlter.Report(Plan);
    Check('R-10 VARCHAR(1) without database values: planned, the report says so', (Length(Plan.Columns) = 1) and
      Rep.Contains('values not read'), Rep);

    Plan:= TEnumAlter.Plan(Json.Replace('ORDERS', 'ORDER' + Chr($D6)), 'ORDER' + Chr($D6) + '.STATUS', '');
    Check('R-11 a non-ASCII identifier is planned and keeps its letter in the script (2.10)', (Length(Plan.Columns) = 1) and
      TEnumAlter.AlterScript(Plan).Contains('ORDER' + Chr($D6)));
    Writeln('E3 OUTPUT');
    Plan:= TEnumAlter.Plan(Json, 'ORDERS.STATUS;TESTS.LEVEL;ITEMS.FLAG:Z=78', 'all,drop-old-column:ORDERS.STATUS');
    Sql:= TEnumAlter.AlterScript(Plan);
    Back:= TEnumAlter.RollbackScript(Plan);
    Rep:= TEnumAlter.Report(Plan);
    Check('O-1 7-bit ASCII, CRLF in all three', IsAscii7Crlf(Sql) and IsAscii7Crlf(Back) and IsAscii7Crlf(Rep));
    Same:= (Sql = TEnumAlter.AlterScript(TEnumAlter.Plan(Json, 'ORDERS.STATUS;TESTS.LEVEL;ITEMS.FLAG:Z=78', 'all,drop-old-column:ORDERS.STATUS')));
    Check('O-2 deterministic: same inputs, same script', Same);
    Check('O-3 rollback undoes the last column first', Back.IndexOf('TESTS') < Back.IndexOf('ORDERS'), Back);
    Check('O-4 report: states and summary', Rep.Contains('[SELECTED] bytetag-column:ORDERS.STATUS') and
      Rep.Contains('[BLOCKED, SELECTED] drop-old-column:ORDERS.STATUS') and Rep.Contains('[BLOCKED] bytetag-column:ITEMS.FLAG') and
      Rep.Contains('summary: columns=3 changes=6 selected=3 blocked-unselected=3 refused=0'), Rep);
    Check('O-5 a not-selected column has no DDL in the script', not Sql.Contains('ADD FLAG_BT'));
  except
    on E: Exception do
      Check('X no exception', False, E.ClassName + ': ' + E.Message);
  end;
  if Failed > 0 then
  begin
    Writeln(Format('FAIL (%d of %d checks)', [Failed, Checks]));
    ExitCode:= 1;
  end
  else
    Writeln(Format('PASS (%d checks)', [Checks]));
end.
