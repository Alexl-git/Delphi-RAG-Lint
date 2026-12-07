unit DLT.T4ds7.ExtB1Valclass;

/// <summary>Twin of run_v156_EXTB1_valclass.ps1: numeric / Boolean / date-time value classes in data_flows (val_class int / float / currency / datetime / bool), the negatives, the declared-scalar-type sources (lane EXT-B1F) and the self-test hook seam.</summary>
/// <remarks>39 checks, 1:1 with the runner's 39 PASS lines (the V4 arm needs -BaseExe, an engine built from the lane base, and is not run by the runner either). Fixture tests\fixtures\v156-extb1 copied into a scratch folder; row predicates are TTwinRows name/value pairs. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_EXTB1_valclass.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7ExtB1ValclassTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ExtB1ValclassCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4ds7.Common;

const
  CRowSql = 'SELECT s.name AS routine, d.dst_kind, d.dst_line, d.dst_col, d.dst_index, d.dst_name, d.dst_receiver, ' +
    'd.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local, d.cond, d.val_class ' +
    'FROM data_flows d JOIN symbols s ON s.id = d.symbol_id LIMIT 100000';

type
  /// <summary>One run's state: the marker lines of the fixture and the row sets of the runs.</summary>
  TValRun = class
  strict private
    FRec: TC4Rec;
    FM: TDictionary<string, Integer>;
    FAll: TTwinRows;
    function L(const pMarker: string): string;
    function RoutineRows(const pRoutine: string): TArray<Integer>;
    function Cls(const pSub: TArray<Integer>): string;
    function DistinctCls: TArray<string>;
    procedure V1;
    procedure V3;
    procedure V6;
    procedure V5(pFx: TC4Fx; const pSrc: string);
  public
    /// <summary>Creates the run.</summary>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Frees the marker table.</summary>
    destructor Destroy; override;
    /// <summary>Runs every section.</summary>
    /// <param name="pFx">The scratch folder.</param>
    procedure Run(pFx: TC4Fx);
  end;

constructor TValRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FM:= TDictionary<string, Integer>.Create;
end;

destructor TValRun.Destroy;
begin
  FM.Free;
  inherited;
end;

function TValRun.L(const pMarker: string): string;
begin
  Result:= IntToStr(FM[pMarker]);  // dl:ok dictionary-get-without-check@8cf2 -- REVIEWED 2026-12-06 DTEST4D: marker table filled from the fixture just read: a missing marker raising is the runner marker-not-found failure
end;

function TValRun.RoutineRows(const pRoutine: string): TArray<Integer>;
begin
  Result:= FAll.OfRoutine('routine', pRoutine);
end;

function TValRun.Cls(const pSub: TArray<Integer>): string;
begin
  Result:= TT47.ColOf(FAll, pSub, 'val_class', ',');
end;

function TValRun.DistinctCls: TArray<string>;
begin
  Result:= nil;
  for var R: Integer:= 0 to FAll.Count - 1 do
  begin
    var C: string:= FAll.Cell(R, 'val_class');
    if not TArray.Contains<string>(Result, C) then
      Result:= Result + [C];
  end;
end;

procedure TValRun.V1;
begin
  FRec.Add('IntArg: Integer param -> SinkI argument, val_class int, direct', TT47.HasIn(FAll, RoutineRows('IntArg'), ['dst_kind', 'arg', 'dst_name', 'SinkI', 'dst_line', L('M-INT'), 'dst_index', '0', 'src_kind', 'param', 'src_index', '0', 'val_class', 'int', 'via_local', '0', 'cond', '0']));
  FRec.Add('StampArg: TDateTime param -> SinkD argument, val_class datetime', TT47.HasIn(FAll, RoutineRows('StampArg'), ['dst_kind', 'arg', 'dst_line', L('M-DATE'), 'src_kind', 'param', 'val_class', 'datetime']));
  FRec.Add('FloatMul: d := Q.A.AsFloat * Q.B.AsFloat; M.T.AsFloat := d -> write row, val_class float, via local', TT47.HasIn(FAll, RoutineRows('FloatMul'), ['dst_kind', 'write', 'dst_name', 'AsFloat', 'dst_receiver', 'M.T', 'dst_line', L('M-MUL-DST'), 'src_kind', 'param', 'src_index', '0', 'val_class', 'float', 'via_local', '1']));
  FRec.Add('IsBlank: Result := S = '''' -> result row from the string param, val_class bool', TT47.HasIn(FAll, RoutineRows('IsBlank'), ['dst_kind', 'result', 'src_kind', 'param', 'src_index', '0', 'val_class', 'bool']));
  FRec.Add('LenOf: Result := Length(S) -> result row from the string param, val_class int', TT47.HasIn(FAll, RoutineRows('LenOf'), ['dst_kind', 'result', 'src_kind', 'param', 'src_index', '0', 'val_class', 'int']));
  FRec.Add('SumUp: Total := Total + Q.Amount.AsCurrency in a loop -> result row, val_class currency, via local, cond 1', TT47.HasIn(FAll, RoutineRows('SumUp'), ['dst_kind', 'result', 'src_kind', 'param', 'src_index', '0', 'val_class', 'currency', 'via_local', '1', 'cond', '1']));
  FRec.Add('CountUp: Inc(Cnt, Step) -> result row from Step, val_class int', TT47.HasIn(FAll, RoutineRows('CountUp'), ['dst_kind', 'result', 'src_kind', 'param', 'src_index', '0', 'val_class', 'int']));
  var T: TArray<Integer>:= TT47.Narrow(FAll, RoutineRows('Mixed'), ['dst_kind', 'arg', 'dst_line', L('M-MIXED')]);
  FRec.Add('Mixed: the string param row keeps val_class empty', TT47.HasIn(FAll, T, ['src_kind', 'param', 'src_index', '0', 'val_class', '']));
  FRec.Add('Mixed: the Integer param reaches the same sink as a value row (int)', TT47.HasIn(FAll, T, ['src_kind', 'param', 'src_index', '1', 'val_class', 'int']));
  FRec.Add('ParseIt: TryStrToInt(S, N); SinkI(N) -> argout source, val_class int', TT47.HasIn(FAll, RoutineRows('ParseIt'), ['dst_kind', 'arg', 'dst_line', L('M-TRY-SINK'), 'src_kind', 'argout', 'src_index', '1', 'src_line', L('M-TRY'), 'val_class', 'int']));
  var Classes: TArray<string>:= DistinctCls;
  var Bad: Integer:= 0;
  var NReal: Integer:= 0;
  for var C: string in Classes do
  begin
    if not TArray.Contains<string>(['', 'int', 'float', 'currency', 'datetime', 'bool'], C) then
      Inc(Bad);
    if C <> '' then
      Inc(NReal);
  end;
  var Shown: string:= '[' + string.Join(',', Classes) + ']';
  FRec.Add('every val_class is one this lane emits', Bad = 0, 'classes=' + Shown);
  FRec.Add('the fixture shows all five classes', NReal = 5, 'classes=' + Shown);  // dl:ok magic-literal@f8fa -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
end;

procedure TValRun.V3;
begin
  var T: TArray<Integer>:= RoutineRows('Plain');
  FRec.Add('Plain: POSITIVE CONTROL -- the string rows exist', Length(T) = 2, 'rows=' + IntToStr(Length(T)));
  var Val: Boolean:= False;
  for var R: Integer in T do
    if FAll.Cell(R, 'val_class') <> '' then
      Val:= True;
  FRec.Add('NEGATIVE: Plain (strings only) has no value row', not Val);
  T:= TT47.Narrow(FAll, RoutineRows('KillInt'), ['dst_line', L('M-KILL')]);
  FRec.Add('KillInt: POSITIVE CONTROL -- B reaches the sink', TT47.HasIn(FAll, T, ['src_kind', 'param', 'src_index', '1', 'val_class', 'int']));
  FRec.Add('NEGATIVE: KillInt: the overwritten A does not reach the sink', not TT47.HasIn(FAll, T, ['src_kind', 'param', 'src_index', '0']));
  var Cnt: Integer:= 0;
  for var R: Integer:= 0 to FAll.Count - 1 do
    if SameText(FAll.Cell(R, 'dst_kind'), 'raise') or SameText(FAll.Cell(R, 'dst_kind'), 'dsfield') or SameText(FAll.Cell(R, 'src_kind'), 'dsfield') then
      Inc(Cnt);
  FRec.Add('plain run: the real emitters (EXT-B2 raise, EXT-B3 dsfield) write their rows', Cnt > 0, 'rows=' + IntToStr(Cnt));
end;

procedure TValRun.V6;
begin
  var T: TArray<Integer>:= TT47.Narrow(FAll, RoutineRows('Recalc'), ['dst_kind', 'global', 'dst_name', 'GLastTotal', 'dst_line', L('M-F-GLOBAL'), 'src_kind', 'field', 'src_name', 'FTotal']);
  FRec.Add('(a) GLastTotal := FTotal: POSITIVE CONTROL -- the pre-1.56 row is kept (val_class empty)', TT47.HasIn(FAll, T, ['val_class', '']));
  FRec.Add('(a) GLastTotal := FTotal: a value row, val_class currency', TT47.HasIn(FAll, T, ['val_class', 'currency']), 'classes=[' + Cls(T) + ']');
  T:= TT47.Narrow(FAll, RoutineRows('Recalc'), ['dst_line', L('M-F-GLOBAL-STR')]);
  FRec.Add('(a) GLastName := FName: POSITIVE CONTROL -- the string row exists', TT47.HasIn(FAll, T, ['dst_kind', 'global', 'src_kind', 'field', 'src_name', 'FName', 'val_class', '']));
  var Val: Boolean:= False;
  for var R: Integer in T do
    if FAll.Cell(R, 'val_class') <> '' then
      Val:= True;
  FRec.Add('NEGATIVE: (a) a string field written to a string unit variable gains no value row', not Val);
  T:= TT47.Narrow(FAll, RoutineRows('Describe'), ['dst_kind', 'arg', 'dst_name', 'IntToStr', 'dst_index', '0', 'dst_line', L('M-F-ARG'), 'src_kind', 'field', 'src_name', 'FQty']);
  FRec.Add('(b) IntToStr(FQty): POSITIVE CONTROL -- the pre-1.56 argument row is kept', TT47.HasIn(FAll, T, ['val_class', '']));
  FRec.Add('(b) IntToStr(FQty): a value row, val_class int', TT47.HasIn(FAll, T, ['val_class', 'int']), 'classes=[' + Cls(T) + ']');
  T:= TT47.Narrow(FAll, RoutineRows('Feed'), ['dst_kind', 'arg', 'dst_name', 'SetQty', 'dst_index', '0', 'dst_receiver', 'pOrder', 'dst_line', L('M-F-FUNC'), 'src_kind', 'ref', 'src_name', 'Twice', 'src_line', L('M-F-FUNC')]);
  FRec.Add('(c) SetQty(Twice(pCount)): POSITIVE CONTROL -- the pre-1.56 ref row is kept', TT47.HasIn(FAll, T, ['val_class', '']));
  FRec.Add('(c) SetQty(Twice(pCount)): the function result is a value row, val_class int', TT47.HasIn(FAll, T, ['val_class', 'int']), 'classes=[' + Cls(T) + ']');
  T:= TT47.Narrow(FAll, RoutineRows('Report'), ['dst_kind', 'global', 'dst_name', 'GLastTotal', 'dst_line', L('M-F-NOPAREN')]);
  FRec.Add('(d) GLastTotal := pOrder.Total: POSITIVE CONTROL -- the pre-1.56 object row is kept', TT47.HasIn(FAll, T, ['src_kind', 'param', 'src_index', '0', 'val_class', '']));
  FRec.Add('(d) GLastTotal := pOrder.Total: the source is the method result (ref Total), val_class currency', TT47.HasIn(FAll, T, ['src_kind', 'ref', 'src_name', 'Total', 'src_line', L('M-F-NOPAREN'), 'val_class', 'currency']));
  var Cl: TArray<Integer>:= TT47.Narrow(FAll, T, ['src_kind', 'ref', 'val_class', '']);
  FRec.Add('(d) GLastTotal := pOrder.Total: exactly one class-less ref row, the parameter-rooted member Total (1.67 EXT-PARAMCHAIN)', (Length(Cl) = 1) and (FAll.Cell(Cl[0], 'src_name') = 'Total') and (FAll.Cell(Cl[0], 'src_line') = L('M-F-NOPAREN')), 'class-less ref rows=' + IntToStr(Length(Cl)));
  T:= TT47.Narrow(FAll, RoutineRows('Untyped'), ['dst_kind', 'global', 'dst_line', L('M-F-DST'), 'src_kind', 'param', 'src_index', '0']);
  FRec.Add('Untyped: a Currency unit variable types what is written to it (param row, val_class currency)', TT47.HasIn(FAll, T, ['val_class', '']) and TT47.HasIn(FAll, T, ['val_class', 'currency']), 'classes=[' + Cls(T) + ']');  // dl:ok duplicate-code@d988 -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of two runner sections kept 1:1 with the runner
  T:= TT47.Narrow(FAll, RoutineRows('Ambiguous'), ['dst_line', L('M-F-AMBIG')]);
  FRec.Add('Ambiguous: POSITIVE CONTROL -- the FCode argument row exists', TT47.HasIn(FAll, T, ['dst_kind', 'arg', 'src_kind', 'field', 'src_name', 'FCode', 'val_class', '']));
  var Other: Boolean:= False;
  for var R: Integer in T do
    if (FAll.Cell(R, 'val_class') <> '') and (FAll.Cell(R, 'val_class') <> 'int') then
      Other:= True;
  FRec.Add('FIXR-B #6: FCode is Integer in THIS class (a string in TOtherStub): the row takes its owner''s class, int', TT47.HasIn(FAll, T, ['src_kind', 'field', 'val_class', 'int']) and not Other, 'classes=[' + Cls(T) + ']');
end;

procedure TValRun.V5(pFx: TC4Fx; const pSrc: string);
begin
  var DbH: string:= pFx.P('hook.sqlite');
  SetEnvironmentVariable('DRAGLINT_TEST_V156_DFHOOK', '1');
  var Rc: Integer;
  try
    Rc:= TT3.Go(pFx, ['index', pSrc, '--db', DbH]).ExitCode;
  finally
    SetEnvironmentVariable('DRAGLINT_TEST_V156_DFHOOK', nil);
  end;
  var Hk: TTwinRows:= TT3.Sql(pFx, DbH, CRowSql);
  var T: TArray<Integer>:= Hk.OfRoutine('routine', 'Hooked');
  FRec.Add('hook run exits 0', Rc = 0, 'rc=' + IntToStr(Rc));
  FRec.Add('expression hook: the dsfield source born at .AsFloat reaches the write through d', TT47.HasIn(Hk, T, ['dst_kind', 'write', 'dst_line', L('M-HOOK-WRITE'), 'src_kind', 'dsfield', 'src_line', L('M-HOOK-READ'), 'val_class', 'float', 'via_local', '1']));
  FRec.Add('write hook: a dsfield destination row at the accessor write', TT47.HasIn(Hk, T, ['dst_kind', 'dsfield', 'dst_line', L('M-HOOK-WRITE'), 'dst_receiver', 'M.T', 'src_kind', 'param', 'src_index', '0']));
  FRec.Add('statement hook: Msg reaches the raise (dst raise, argument 0)', TT47.HasIn(Hk, T, ['dst_kind', 'raise', 'dst_line', L('M-HOOK-RAISE'), 'dst_index', '0', 'dst_name', 'EHookStub', 'src_kind', 'param', 'src_index', '2', 'val_class', '']));
  var Ka: TArray<string>:= nil;
  var Kh: TArray<string>:= nil;
  for var Pass: Integer:= 0 to 1 do
  begin
    var Rows: TTwinRows:= (if Pass = 0 then FAll else Hk);
    for var R: Integer:= 0 to Rows.Count - 1 do
    begin
      if (Rows.Cell(R, 'dst_kind') = 'raise') or (Rows.Cell(R, 'dst_kind') = 'dsfield') or (Rows.Cell(R, 'src_kind') = 'dsfield') then
        Continue;
      var Key: string:= '';
      for var C: string in ['routine', 'dst_kind', 'dst_line', 'dst_col', 'dst_index', 'dst_name', 'dst_receiver', 'src_kind', 'src_index', 'src_line', 'src_col', 'src_name', 'via_local', 'cond', 'val_class'] do
        Key:= Key + Rows.Cell(R, C) + '|';
      if Pass = 0 then
        Ka:= Ka + [Key]
      else
        Kh:= Kh + [Key];
    end;
  end;
  TArray.Sort<string>(Ka);
  TArray.Sort<string>(Kh);
  FRec.Add('hooks only ADD rows: every other row is identical to the plain run', (Length(Ka) > 0) and (string.Join(#1, Ka) = string.Join(#1, Kh)), 'plain=' + IntToStr(Length(Ka)) + ' hooked-rest=' + IntToStr(Length(Kh)));
end;

procedure TValRun.Run(pFx: TC4Fx);
begin
  pFx.CopyFixture('tests\fixtures\v156-extb1', 'src');
  var Src: string:= pFx.P('src');
  var Probe: TArray<string>:= TFile.ReadAllLines(Src + '\uExtB1.pas');
  for var I: Integer:= 0 to High(Probe) do
  begin
    var Hit: TMatch:= TRegEx.Match(Probe[I], '\{ (M-[A-Z-]+) \}');
    if Hit.Success then
      FM.AddOrSetValue(Hit.Groups[1].Value, I + 1);
  end;
  FRec.Add('fixture markers found (fixture input)', FM.Count >= 14, 'markers=' + IntToStr(FM.Count));  // dl:ok magic-literal@bb93 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  var Db: string:= pFx.P('a.sqlite');
  var Rc: Integer:= TT3.Go(pFx, ['index', Src, '--db', Db]).ExitCode;
  FRec.Add('index exits 0', Rc = 0, 'rc=' + IntToStr(Rc));
  FAll:= TT3.Sql(pFx, Db, CRowSql);
  FRec.Add('data_flows has rows at all (POSITIVE CONTROL for every negative below)', FAll.Count > 0, 'rows=' + IntToStr(FAll.Count));
  V1;
  V3;
  V6;
  V5(pFx, Src);
end;

procedure TDLT4ds7ExtB1ValclassTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7extb1');
  var Run: TValRun:= TValRun.Create(FRec);
  try
    Run.Run(Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7ExtB1ValclassTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7ExtB1ValclassTest.T1ExtB1ValclassCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExtB1ValclassCheck', [
    'IntArg: Integer param -> SinkI argument, val_class int, direct',
    'StampArg: TDateTime param -> SinkD argument, val_class datetime',
    'FloatMul: d := Q.A.AsFloat * Q.B.AsFloat; M.T.AsFloat := d -> write row, val_class float, via local',
    'IsBlank: Result := S = '''' -> result row from the string param, val_class bool',
    'LenOf: Result := Length(S) -> result row from the string param, val_class int',
    'SumUp: Total := Total + Q.Amount.AsCurrency in a loop -> result row, val_class currency, via local, cond 1',
    'CountUp: Inc(Cnt, Step) -> result row from Step, val_class int',
    'Mixed: the string param row keeps val_class empty',
    'Mixed: the Integer param reaches the same sink as a value row (int)',
    'ParseIt: TryStrToInt(S, N); SinkI(N) -> argout source, val_class int',
    'every val_class is one this lane emits',
    'the fixture shows all five classes',
    'Plain: POSITIVE CONTROL -- the string rows exist',
    'NEGATIVE: Plain (strings only) has no value row',
    'KillInt: POSITIVE CONTROL -- B reaches the sink',
    'NEGATIVE: KillInt: the overwritten A does not reach the sink',
    'plain run: the real emitters (EXT-B2 raise, EXT-B3 dsfield) write their rows',
    '(a) GLastTotal := FTotal: POSITIVE CONTROL -- the pre-1.56 row is kept (val_class empty)',
    '(a) GLastTotal := FTotal: a value row, val_class currency',
    '(a) GLastName := FName: POSITIVE CONTROL -- the string row exists',
    'NEGATIVE: (a) a string field written to a string unit variable gains no value row',
    '(b) IntToStr(FQty): POSITIVE CONTROL -- the pre-1.56 argument row is kept',
    '(b) IntToStr(FQty): a value row, val_class int',
    '(c) SetQty(Twice(pCount)): POSITIVE CONTROL -- the pre-1.56 ref row is kept',
    '(c) SetQty(Twice(pCount)): the function result is a value row, val_class int',
    '(d) GLastTotal := pOrder.Total: POSITIVE CONTROL -- the pre-1.56 object row is kept',
    '(d) GLastTotal := pOrder.Total: the source is the method result (ref Total), val_class currency',
    '(d) GLastTotal := pOrder.Total: exactly one class-less ref row, the parameter-rooted member Total (1.67 EXT-PARAMCHAIN)',
    'Untyped: a Currency unit variable types what is written to it (param row, val_class currency)',
    'Ambiguous: POSITIVE CONTROL -- the FCode argument row exists',
    'FIXR-B #6: FCode is Integer in THIS class (a string in TOtherStub): the row takes its owner''s class, int',
    'hook run exits 0',
    'expression hook: the dsfield source born at .AsFloat reaches the write through d',
    'write hook: a dsfield destination row at the accessor write',
    'statement hook: Msg reaches the raise (dst raise, argument 0)',
    'hooks only ADD rows: every other row is identical to the plain run',
    'fixture markers found (fixture input)',
    'index exits 0',
    'data_flows has rows at all (POSITIVE CONTROL for every negative below)']);
  TDUnitX.RegisterTestFixture(TDLT4ds7ExtB1ValclassTest);

end.