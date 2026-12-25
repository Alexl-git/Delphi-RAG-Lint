unit DLT.T4fs16.Fusage;

/// <summary>Twin of run_v156_FUSAGE.ps1 (1.56 FUSAGE): the engine sub-verb `repo field-usage --fields "A,B,C" --json`. Two fixture projects (a .pas and a .dfm each; B = A minus the code use and the grid column of ID) are indexed with the private engine; the one-line JSON {"usage":[{"field":..,"kinds":[..]}]} the IDE plugin parses is checked: kinds per field, omitted unused field, upper-case names, case-insensitive folded request, the empty shape, the plain-text form, exit 2 without --fields, exit 2 without stdout (the reason on stderr) for a missing index, and the sub-verb list of the unknown-sub-verb message.</summary>
/// <remarks>Twin of run_v156_FUSAGE.ps1, check for check (17 checks, one id per runner label; a check inside the runner's "if parsed" arm only runs when the line parses, as in the runner). The ds_field_accesses seed arm of the runner is kept: when the engine emitted no code rows the rows are inserted into the scratch DB with FireDAC (the runner's DlSqlite) and a failed insert stops the fixture. The runner's missing-exe FAIL has no twin arm: the engine is the DLTESTER_ENGINE_EXE (TT3.Exe raises without it). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FUSAGE.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16FusageTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id (the runner's label).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FusageS16Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs16.H2Common;

const
  IdAExit = 'A exit 0';
  IdALine = 'A one line';
  IdAJson = 'A parses as JSON with a usage array';
  IdAId = 'A ID = dfm,grid,code';
  IdAQty = 'A QTY = code';
  IdACity = 'A CITY = lookup';
  IdANope = 'A NOPE (unused) omitted';
  IdAUpper = 'A field names upper-case, only usage key';
  IdBJson = 'B parses';
  IdBId = 'B ID = dfm only (code + grid dropped)';
  IdBRest = 'B QTY, CITY unchanged';
  IdCase = 'case-insensitive, duplicates folded';
  IdEmpty = 'no use -> {"usage":[]}';
  IdPlain = 'plain text: ID: dfm, grid, code';
  IdNoFields = 'no --fields -> exit 2';
  IdMissing = 'missing index -> exit 2, no stdout';
  IdList = 'sub-verb list names field-usage';
  ExitUsage = 2;

type
  TUsageRun = record
    Exit: Integer;
    Lines: TArray<string>;
  end;

function Join(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

procedure NewFixture(pFx: TC4Fx; const pDir: string; pWithIdCode, pWithIdGrid: Boolean);  // dl:ok boolean-flag-parameter@85fc -- REVIEWED 2026-12-09 DTEST4F: twin helper mirrors the runner switch parameter
begin
  var Pas: string:= 'unit Unit1;'#10#10'interface'#10#10'implementation'#10#10'uses'#10'  FireDAC.Comp.Client;'#10#10'procedure Touch(pQuery: TFDQuery);'#10'begin'#10;
  if pWithIdCode then Pas:= Pas + '  pQuery.FieldByName(''ID'').AsInteger := 1;'#10;
  Pas:= Pas + '  pQuery.FieldByName(''QTY'').AsInteger := 2;'#10'end;'#10#10'end.'#10;
  var Dfm: string:= 'object Form1: TForm1'#10'  Left = 0'#10'  object edtId: TDBEdit'#10'    Left = 8'#10'    DataField = ''ID'''#10'  end'#10;
  if pWithIdGrid then Dfm:= Dfm + '  object colId: TcxGridDBColumn'#10'    DataBinding.FieldName = ''ID'''#10'  end'#10;
  Dfm:= Dfm + '  object lcbCity: TDBLookupComboBox'#10'    KeyField = ''CITY'''#10'  end'#10'end'#10;
  pFx.Put(pDir + '\Unit1.pas', Pas);
  pFx.Put(pDir + '\Unit1.dfm', Dfm);
end;

procedure IndexFixture(const pWork, pDir, pDb: string);
begin
  TH2.RemoveDb(pDb);
  TH2.Eng(pWork, ['index', pDir, '--db', TT4fDb.Guard(pDb)]);
end;

{ The runner's Seed-Code: an engine that already wrote the literal accesses is left alone; otherwise the rows are inserted. }
procedure SeedCode(const pWork, pDb: string; const pNames: TArray<string>);
begin
  var Have: Integer:= 0;
  var R: TDLProcResult:= TH2.Eng(pWork, ['sql', '--query', 'SELECT COUNT(*) FROM ds_field_accesses', '--db', TT4fDb.Guard(pDb), '--json']);
  if (R.ExitCode = 0) and (R.StdOut <> '') then
  begin
    var J: TJSONValue:= TH2.JsonOf(R.StdOut);
    try
      if (J is TJSONObject) and (TJSONObject(J).GetValue('rows') is TJSONArray) then
        Have:= StrToIntDef(TJSONArray(TJSONArray(TJSONObject(J).GetValue('rows')).Items[0]).Items[0].Value, 0);
    finally
      J.Free;
    end;
  end;
  if Have > 0 then Exit;
  var F: string:= TH2.Scalar(pDb, 'select id from files where path like ''%Unit1.pas''');
  var S: string:= TH2.Scalar(pDb, 'select id from symbols where file_id=' + F + ' limit 1');  // dl:ok sql-injection-concat@e544 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB of the twin; the id comes from the same DB
  for var I: Integer:= 0 to High(pNames) do
  begin
    var N: string:= '''' + pNames[I].Replace('''', '''''') + '''';
    var Ln: string:= IntToStr(10 + I);  // dl:ok magic-literal@bf85 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    TH2.Exec(pDb, 'insert into ds_field_accesses values (' + F + ', ' + S + ', ' + IntToStr(I) + ', ''read'', ' + Ln + ', 3, ''FieldByName'', ''pQuery'', ' + N + ', ' + N +  // dl:ok sql-injection-concat@a19e -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB of the twin; values are the runner own seed constants
      ', ''literal'', ' + N + ', ''AsInteger'', '''', '''', -1, '''', 0, 0, 0, 0, ' + Ln + ', 3)');
  end;
end;

function RunUsage(const pWork: string; const pArgs: array of string): TUsageRun;
begin
  var All: TArray<string>:= ['repo', 'field-usage'];
  for var S: string in pArgs do All:= All + [S];
  var R: TDLProcResult:= TH2.Eng(pWork, All);
  Result.Exit:= R.ExitCode;
  Result.Lines:= TH2.Lines(R.StdOut);
end;

function ParseLine(const pRun: TUsageRun): TJSONValue;
begin
  Result:= nil;
  if Length(pRun.Lines) > 0 then Result:= TJSONObject.ParseJSONValue(pRun.Lines[0]);
end;

{ The runner's Kinds: the kinds of the first usage row of a field, ','-joined; pFound false when the field has no row. }
function Kinds(pParsed: TJSONValue; const pField: string; out pFound: Boolean): string;
begin
  Result:= '';
  pFound:= False;
  var U: TJSONValue:= (if pParsed is TJSONObject then TJSONObject(pParsed).GetValue('usage') else nil);
  if not (U is TJSONArray) then Exit;  // dl:ok is-not-operator@776e -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner -not (... -is ...) condition; same truth table
  for var E: TJSONValue in TJSONArray(U) do
    if (E is TJSONObject) and SameText(TJSONObject(E).GetValue('field').Value, pField) then
    begin
      pFound:= True;
      var K: TJSONValue:= TJSONObject(E).GetValue('kinds');
      if K is TJSONArray then
        for var Item: TJSONValue in TJSONArray(K) do
          Result:= Result + (if Result = '' then '' else ',') + Item.Value;
      Exit;
    end;
end;

function HasUsage(pParsed: TJSONValue): Boolean;
begin
  Result:= (pParsed is TJSONObject) and (TJSONObject(pParsed).GetValue('usage') <> nil);
end;

function UsageCount(pParsed: TJSONValue): Integer;
begin
  Result:= 0;
  if pParsed is TJSONObject then
  begin
    var U: TJSONValue:= TJSONObject(pParsed).GetValue('usage');
    if U is TJSONArray then Result:= TJSONArray(U).Count
    else if U <> nil then Result:= 1;
  end;
end;

procedure TDLT4fs16FusageTest.SetupFixture;  // dl:ok too-many-exit-points@38c9 -- REVIEWED 2026-12-09 DTEST4F: guard-clause Exit per runner SKIP/FAIL arm, one per runner condition
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-fusage');
  try
    var Work: string:= Fx.Work;
    var DirA: string:= Fx.P('fxA');
    var DirB: string:= Fx.P('fxB');
    var DbA: string:= Fx.P('fxA.sqlite');
    var DbB: string:= Fx.P('fxB.sqlite');
    NewFixture(Fx, 'fxA', True, True);
    NewFixture(Fx, 'fxB', False, False);
    IndexFixture(Work, DirA, DbA);
    IndexFixture(Work, DirB, DbB);
    SeedCode(Work, DbA, ['ID', 'QTY']);
    SeedCode(Work, DbB, ['QTY']);
    var Found: Boolean;

    var A: TUsageRun:= RunUsage(Work, ['--fields', 'ID, QTY,CITY,NOPE', '--json', '--db', TT4fDb.Guard(DbA)]);
    FRec.Add(IdAExit, A.Exit = 0, 'exit=' + IntToStr(A.Exit));
    FRec.Add(IdALine, Length(A.Lines) = 1, 'lines=' + IntToStr(Length(A.Lines)));
    var PA: TJSONValue:= ParseLine(A);
    try
      FRec.Add(IdAJson, HasUsage(PA));
      if PA <> nil then
      begin
        var KId: string:= Kinds(PA, 'ID', Found);
        FRec.Add(IdAId, KId = 'dfm,grid,code', 'got ' + KId);
        var KQty: string:= Kinds(PA, 'QTY', Found);
        FRec.Add(IdAQty, KQty = 'code', 'got ' + KQty);
        var KCity: string:= Kinds(PA, 'CITY', Found);
        FRec.Add(IdACity, KCity = 'lookup', 'got ' + KCity);
        Kinds(PA, 'NOPE', Found);
        FRec.Add(IdANope, not Found);
        FRec.Add(IdAUpper, (PA is TJSONObject) and (TJSONObject(PA).Count = 1));
      end;
    finally
      PA.Free;
    end;

    // B: positive control -- the code use and the grid column of ID removed
    var B: TUsageRun:= RunUsage(Work, ['--fields', 'ID,QTY,CITY', '--json', '--db', TT4fDb.Guard(DbB)]);
    var PB: TJSONValue:= ParseLine(B);
    try
      FRec.Add(IdBJson, PB <> nil);
      if PB <> nil then
      begin
        var BId: string:= Kinds(PB, 'ID', Found);
        FRec.Add(IdBId, BId = 'dfm', 'got ' + BId);
        var BQty: string:= Kinds(PB, 'QTY', Found);
        var BCity: string:= Kinds(PB, 'CITY', Found);
        FRec.Add(IdBRest, (BQty = 'code') and (BCity = 'lookup'));
      end;
    finally
      PB.Free;
    end;

    // lower-case request and duplicates give the same answer once
    var C: TUsageRun:= RunUsage(Work, ['--fields', 'id,ID,qty', '--json', '--db', TT4fDb.Guard(DbA)]);
    var PC: TJSONValue:= ParseLine(C);
    try
      FRec.Add(IdCase, (PC <> nil) and (UsageCount(PC) = 2));
    finally
      PC.Free;
    end;

    // nothing used -> still the shape
    var D: TUsageRun:= RunUsage(Work, ['--fields', 'NOPE', '--json', '--db', TT4fDb.Guard(DbA)]);
    FRec.Add(IdEmpty, (D.Exit = 0) and (Length(D.Lines) = 1) and (D.Lines[0] = '{"usage":[]}'), 'got ' + Join(D.Lines, '|'));

    // plain text form
    var E: TUsageRun:= RunUsage(Work, ['--fields', 'ID,NOPE', '--db', TT4fDb.Guard(DbA)]);
    FRec.Add(IdPlain, (E.Exit = 0) and (Length(E.Lines) = 1) and (E.Lines[0] = 'ID: dfm, grid, code'), 'got ' + Join(E.Lines, '|'));

    // usage and failure exits
    var F: TUsageRun:= RunUsage(Work, ['--json', '--db', TT4fDb.Guard(DbA)]);
    FRec.Add(IdNoFields, F.Exit = ExitUsage, 'exit=' + IntToStr(F.Exit));
    var G: TUsageRun:= RunUsage(Work, ['--fields', 'ID', '--json', '--db', TT4fDb.Guard(Fx.P('missing.sqlite'))]);
    var GErr: string:= TH2.Eng(Work, ['repo', 'field-usage', '--fields', 'ID', '--json', '--db', TT4fDb.Guard(Fx.P('missing.sqlite'))]).StdErr;
    FRec.Add(IdMissing, (G.Exit = ExitUsage) and (Length(G.Lines) = 0) and GErr.Contains('no project index'),
      'exit=' + IntToStr(G.Exit) + ' stderr=' + GErr);

    // the sub-verb is listed in the unknown-sub-verb message
    var H: TDLProcResult:= TH2.Eng(Work, ['repo', 'no-such-verb']);
    var HText: string:= Join(TH2.Lines(H.Both), ' ');
    FRec.Add(IdList, HText.Contains('field-usage'), 'got ' + HText);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16FusageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16FusageTest.T1FusageS16Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FusageS16Check', [IdAExit, IdALine, IdAJson, IdAId, IdAQty, IdACity, IdANope, IdAUpper, IdBJson, IdBId, IdBRest, IdCase, IdEmpty, IdPlain, IdNoFields, IdMissing, IdList]);
  TDUnitX.RegisterTestFixture(TDLT4fs16FusageTest);

end.
