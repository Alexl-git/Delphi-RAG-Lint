unit DLT.T4bs5.V156B14;

/// <summary>Native twin of the retired run_v156_B14.ps1 (1.56 EXT-B3 B14 field lineage facts: ds_field_accesses / loop_facts / data_flows dsfield rows of tests\fixtures\b14 through sql --json (T1..T12, T16)).</summary>
/// <remarks>Check-for-check: one test per Check of the runner, same ids. The engine indexes a scratch copy of the fixture; the rows come through sql --json (positional rows mapped onto columns[].name by TTwinRows). The runner's T13 / T14 arms (-BaseExe, an engine without the lane) are the runner's own SKIP and are not twinned. Category t4bs5 (PS25-05, 2.5).</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.TwinKit,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_B14.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V156B14Test = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FM: TDictionary<string, Integer>;
    FAcc: TTwinRows;
    FLoops: TTwinRows;
    FFlows: TTwinRows;
    procedure Ck(const pId: string; pOk: Boolean; const pDetail: string = '');
    function Ms(const pMarker: string): string;
    function A(const pRoutine: string; const pPairs: array of string): TArray<Integer>;
    function F(const pRoutine: string; const pPairs: array of string): TArray<Integer>;
    function FlowsAt(pAcc: Integer): TArray<Integer>;
    function Q(const pQuery: string): TTwinRows;
    procedure PartReads;
    procedure PartWrites;
    procedure PartRoots;
    procedure PartShapes;
    procedure PartLoops;
    procedure PartWith;
    procedure PartCalls;
    procedure PartNegatives;
    procedure PartReindex(const pSrc, pProbe: string);
  public
    /// <summary>Runs the whole runner logic once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V156B14Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4bs5.Common;

const
  AccSql = 'SELECT s.name AS routine, a.ordinal, a.mode, a.line, a.col, a.shape, a.dataset_text, a.field_text, a.field_name, ' +
    'a.name_kind, a.name_text, a.accessor, a.root_kind, a.root_name, a.root_index, a.with_ctx, a.rhs_start_line, ' +
    'a.rhs_start_col, a.rhs_end_line, a.rhs_end_col, a.stmt_line, a.stmt_col ' +
    'FROM ds_field_accesses a JOIN symbols s ON s.id = a.symbol_id ORDER BY a.ordinal LIMIT 100000';
  { 2.10: a row that is no access to a data field waits in ds_field_rejects under the ordinal it has; the two tables count together }
  OrdSql = 'SELECT ordinal FROM ds_field_accesses UNION ALL SELECT ordinal FROM ds_field_rejects ORDER BY ordinal LIMIT 100000';
  LoopSql = 'SELECT s.name AS routine, l.ordinal, l.parent, l.kind, l.start_line, l.start_col, l.end_line, l.end_col, ' +
    'l.cond_start_line, l.cond_start_col, l.cond_end_line, l.cond_end_col ' +
    'FROM loop_facts l JOIN symbols s ON s.id = l.symbol_id ORDER BY l.ordinal LIMIT 100000';
  RowSql = 'SELECT s.name AS routine, d.dst_kind, d.dst_line, d.dst_col, d.dst_index, d.dst_name, d.dst_receiver, ' +
    'd.src_kind, d.src_index, d.src_line, d.src_col, d.src_name, d.via_local, d.cond, d.val_class ' +
    'FROM data_flows d JOIN symbols s ON s.id = d.symbol_id LIMIT 100000';
  MinMarkers = 30;
  CondWhile = 'not qryL.Eof';
  CondFor = 'i := 0 to 9';
  NoNumber = Low(Integer);

function AllRows(const pR: TTwinRows): TArray<Integer>;
begin
  SetLength(Result, pR.Count);
  for var I: Integer:= 0 to pR.Count - 1 do
  begin
    Result[I]:= I;
  end;
end;

// The rows of pBase whose cells equal every name / value pair (case-insensitive, like PowerShell -eq).
function Sub(const pR: TTwinRows; const pBase: TArray<Integer>; const pPairs: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer in pBase do
  begin
    var Ok: Boolean:= True;
    var K: Integer:= 0;
    while Ok and (K < High(pPairs)) do
    begin
      Ok:= SameText(pR.Cell(I, pPairs[K]), pPairs[K + 1]);
      Inc(K, 2);
    end;
    if Ok then
    begin
      Result:= Result + [I];
    end;
  end;
end;

function Cnt(const pR: TTwinRows; const pBase: TArray<Integer>; const pPairs: array of string): Integer;
begin
  Result:= Length(Sub(pR, pBase, pPairs));
end;

function Has(const pR: TTwinRows; const pBase: TArray<Integer>; const pPairs: array of string): Boolean;
begin
  Result:= Cnt(pR, pBase, pPairs) > 0;
end;

// One row equals every pair.
function Mt(const pR: TTwinRows; pRow: Integer; const pPairs: array of string): Boolean;
begin
  Result:= Cnt(pR, [pRow], pPairs) = 1;
end;

function N(const pR: TTwinRows; pRow: Integer; const pCol: string): Integer;
begin
  Result:= StrToIntDef(pR.Cell(pRow, pCol), NoNumber);
end;

// The ordinal column as "0,1,..." and the expected "0..n-1" text.
function OrdinalsOk(const pR: TTwinRows): Boolean;
begin
  Result:= pR.Count > 0;
  for var I: Integer:= 0 to pR.Count - 1 do
  begin
    Result:= Result and (N(pR, I, 'ordinal') = I);  // dl:ok string-equality-comparison@8e14 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  end;
end;

procedure TDLT4bs5V156B14Test.Ck(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

// A marker's line as text; -1 for a missing marker, which no row has.
function TDLT4bs5V156B14Test.Ms(const pMarker: string): string;
begin
  var L: Integer:= -1;
  FM.TryGetValue(pMarker, L);
  Result:= IntToStr(L);
end;

function TDLT4bs5V156B14Test.A(const pRoutine: string; const pPairs: array of string): TArray<Integer>;
begin
  Result:= Sub(FAcc, Sub(FAcc, AllRows(FAcc), ['routine', pRoutine]), pPairs);
end;

function TDLT4bs5V156B14Test.F(const pRoutine: string; const pPairs: array of string): TArray<Integer>;
begin
  Result:= Sub(FFlows, Sub(FFlows, AllRows(FFlows), ['routine', pRoutine]), pPairs);
end;

function TDLT4bs5V156B14Test.FlowsAt(pAcc: Integer): TArray<Integer>;
begin
  Result:= Sub(FFlows, AllRows(FFlows), ['routine', FAcc.Cell(pAcc, 'routine'), 'dst_line', FAcc.Cell(pAcc, 'line'), 'dst_col', FAcc.Cell(pAcc, 'col')]);
end;

function TDLT4bs5V156B14Test.Q(const pQuery: string): TTwinRows;
begin
  Result:= TT5.SqlAll(FFx, FFx.Db, pQuery);
end;

procedure TDLT4bs5V156B14Test.PartReads;
begin
  var T: TArray<Integer>:= A('Direct', ['mode', 'read', 'line', Ms('M-READ2')]);
  Ck('T1 two read rows at the product line', Length(T) = 2, 'rows=' + IntToStr(Length(T)));
  Ck('T1 QTY: byname, literal, AsFloat, dataset qryO, root other', Has(FAcc, T, ['shape', 'byname', 'field_name', 'QTY', 'name_kind', 'literal', 'accessor', 'AsFloat',
    'dataset_text', 'qryO', 'root_kind', 'other', 'root_name', 'qryO', 'root_index', '-1', 'name_text', '']));
  Ck('T1 PRICE: byname, literal, AsFloat', Has(FAcc, T, ['shape', 'byname', 'field_name', 'PRICE', 'name_kind', 'literal', 'accessor', 'AsFloat']));
end;

procedure TDLT4bs5V156B14Test.PartWrites;
begin
  var W: TArray<Integer>:= A('Direct', ['mode', 'write', 'line', Ms('M-ACCW')]);
  Ck('T2 write row: shape accessor, field_text tblMTOTAL, name_kind component', (Length(W) = 1) and Mt(FAcc, W[0], ['shape', 'accessor', 'field_text', 'tblMTOTAL',
    'name_kind', 'component', 'accessor', 'AsFloat', 'dataset_text', '']));
  var FW: TArray<Integer>:= (if Length(W) = 1 then FlowsAt(W[0]) else nil);
  Ck('T2 flow rows at the SAME position are of kind write (the walk''s own row), never dsfield', (Length(W) = 1) and (Cnt(FFlows, FW, ['dst_kind', 'write']) > 0) and
    (Cnt(FFlows, FW, ['dst_kind', 'dsfield']) = 0));
  Ck('T2 dsfield source QTY, via local, class float', (Length(W) = 1) and Has(FFlows, FW, ['src_kind', 'dsfield', 'src_name', 'QTY', 'src_line', Ms('M-READ2'), 'via_local', '1', 'val_class', 'float']));
  Ck('T2 dsfield source PRICE, via local', (Length(W) = 1) and Has(FFlows, FW, ['src_kind', 'dsfield', 'src_name', 'PRICE', 'src_line', Ms('M-READ2'), 'via_local', '1']));
  var Rd: TArray<Integer>:= A('Direct', ['mode', 'read', 'field_name', 'QTY']);
  Ck('T2 the dsfield source sits at the read row''s position', (Length(W) = 1) and (Length(Rd) = 1) and Has(FFlows, FW, ['src_kind', 'dsfield', 'src_name', 'QTY',
    'src_line', FAcc.Cell(Rd[0], 'line'), 'src_col', FAcc.Cell(Rd[0], 'col')]));

  W:= A('Direct', ['mode', 'write', 'line', Ms('M-BYNAMEW')]);  // dl:ok split-variable@2654 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('T3 write row: byname NOTE on tblM, AsString', (Length(W) = 1) and Mt(FAcc, W[0], ['shape', 'byname', 'field_name', 'NOTE', 'dataset_text', 'tblM', 'accessor', 'AsString']));
  var T3: TArray<Integer>:= (if Length(W) = 1 then FlowsAt(W[0]) else nil);
  Ck('T3 flow: dst dsfield NOTE / tblM <- src dsfield NAME, direct', (Length(W) = 1) and Has(FFlows, T3, ['dst_kind', 'dsfield', 'dst_name', 'NOTE', 'dst_receiver', 'tblM',
    'src_kind', 'dsfield', 'src_name', 'NAME', 'via_local', '0', 'cond', '0']));
  Ck('T3 no write-kind row at that site (never both kinds)', (Length(W) = 1) and (Cnt(FFlows, T3, ['dst_kind', 'write']) = 0));
  Ck('T3 rhs range starts at the right side', (Length(W) = 1) and Mt(FAcc, W[0], ['rhs_start_line', Ms('M-BYNAMEW'), 'stmt_line', Ms('M-BYNAMEW')]) and
    (N(FAcc, W[0], 'rhs_start_col') > N(FAcc, W[0], 'col')) and (N(FAcc, W[0], 'rhs_end_col') > N(FAcc, W[0], 'rhs_start_col')) and
    (N(FAcc, W[0], 'stmt_col') < N(FAcc, W[0], 'col')));

  W:= A('Direct', ['mode', 'write', 'line', Ms('M-LITERAL')]);  // dl:ok split-variable@0e10 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('T4 write row: values FLAG, no accessor, rhs range 4 wide (True)', (Length(W) = 1) and Mt(FAcc, W[0], ['shape', 'values', 'field_name', 'FLAG', 'accessor', '']) and
    (N(FAcc, W[0], 'rhs_end_col') - N(FAcc, W[0], 'rhs_start_col') = Length('True')));  // dl:ok string-equality-comparison@a8fd -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  Ck('T4 no flow row at that position (positive control: T3 has one)', (Length(W) = 1) and (Length(FlowsAt(W[0])) = 0) and (Length(T3) > 0));

  W:= A('Direct', ['mode', 'write', 'line', Ms('M-EXPR')]);  // dl:ok split-variable@9ac8 -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('T5 write row: field_name empty, name_text vName, name_kind expr (a local variable)', (Length(W) = 1) and Mt(FAcc, W[0], ['field_name', '', 'name_text', 'vName', 'name_kind', 'expr']));
  Ck('T5 flow row: dsfield with an empty dst_name', (Length(W) = 1) and Has(FFlows, FlowsAt(W[0]), ['dst_kind', 'dsfield', 'dst_name', '', 'dst_receiver', 'tblM', 'src_kind', 'dsfield']));
end;

procedure TDLT4bs5V156B14Test.PartRoots;
begin
  var W: TArray<Integer>:= A('ViewModel', ['mode', 'write', 'line', Ms('M-VM-FIELD')]);
  Ck('T6 FTbl.FieldByName(''X'') write: root_kind field', (Length(W) = 1) and Mt(FAcc, W[0], ['root_kind', 'field', 'root_name', 'FTbl', 'field_name', 'X']));
  var Kinds: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    var FW: TArray<Integer>:= (if Length(W) = 1 then FlowsAt(W[0]) else nil);
    for var I: Integer in FW do
    begin
      Kinds.AddOrSetValue(FFlows.Cell(I, 'dst_kind'), True);
    end;
    Ck('T6 exactly one destination kind, with a dsfield source A from parameter 0', (Length(W) = 1) and (Kinds.Count = 1) and
      Has(FFlows, FW, ['dst_kind', 'dsfield', 'src_kind', 'dsfield', 'src_name', 'A', 'src_index', '0']));
    Ck('T8 pSrc.FieldByName(''A'') read: root_kind param, root_index 0', Has(FAcc, A('ViewModel', []), ['mode', 'read', 'field_name', 'A', 'root_kind', 'param', 'root_index', '0', 'root_name', 'pSrc']));
    W:= A('ViewModel', ['mode', 'write', 'line', Ms('M-VM-LOCAL')]);
    Ck('T7 vT[''Y''] write: shape default, root_kind local', (Length(W) = 1) and Mt(FAcc, W[0], ['shape', 'default', 'root_kind', 'local', 'field_name', 'Y', 'dataset_text', 'vT']));
    Kinds.Clear;
    FW:= (if Length(W) = 1 then FlowsAt(W[0]) else nil);
    for var I: Integer in FW do
    begin
      Kinds.AddOrSetValue(FFlows.Cell(I, 'dst_kind'), True);
    end;
    Ck('T7 exactly one destination kind (dsfield), with a dsfield source X', (Length(W) = 1) and (Kinds.Count = 1) and
      Has(FFlows, FW, ['dst_kind', 'dsfield', 'dst_name', 'Y', 'src_kind', 'dsfield', 'src_name', 'X']));
  finally
    Kinds.Free;
  end;
end;

procedure TDLT4bs5V156B14Test.PartShapes;
begin
  var Sh: TArray<Integer>:= A('Shapes', []);
  Ck('find: bare qryO.FindField(''QTY'') is a read row, shape find, no accessor', Has(FAcc, Sh, ['line', Ms('M-FIND'), 'mode', 'read', 'shape', 'find', 'field_name', 'QTY', 'accessor', '']));
  Ck('accessor read on a local (vF.AsFloat): row with root_kind local', Has(FAcc, Sh, ['line', Ms('M-LOCALACC'), 'mode', 'read', 'shape', 'accessor', 'field_text', 'vF', 'root_kind', 'local']));
  var W: TArray<Integer>:= Sub(FAcc, Sh, ['line', Ms('M-LOCALACC'), 'mode', 'write']);
  Ck('the field object read by name reaches the write through the local (dsfield QTY, via local)', (Length(W) = 1) and
    Has(FFlows, FlowsAt(W[0]), ['src_kind', 'dsfield', 'src_name', 'QTY', 'src_line', Ms('M-FIND'), 'via_local', '1']));
  Ck('index: tblM.Fields[0] write and qryC.Fields[1] read, name_kind index', Has(FAcc, Sh, ['line', Ms('M-INDEX'), 'mode', 'write', 'shape', 'index', 'name_kind', 'index', 'name_text', '0', 'dataset_text', 'tblM']) and
    Has(FAcc, Sh, ['line', Ms('M-INDEX'), 'mode', 'read', 'shape', 'index', 'name_text', '1', 'dataset_text', 'qryC']));
  Ck('Clear on a by-name field: write, accessor Clear, no rhs range', Has(FAcc, Sh, ['line', Ms('M-CLEAR'), 'mode', 'write', 'shape', 'byname', 'accessor', 'Clear', 'field_name', 'NOTE', 'rhs_start_line', '0']));
  Ck('exactly one row for the Clear site (the core is not reported a second time)', Cnt(FAcc, Sh, ['line', Ms('M-CLEAR')]) = 1);
  Ck('Assign: write, shape accessor, rhs range = the argument', Has(FAcc, Sh, ['line', Ms('M-ASSIGN'), 'mode', 'write', 'shape', 'accessor', 'accessor', 'Assign', 'field_text', 'tblMNOTE',
    'rhs_start_line', Ms('M-ASSIGN')]));
  Ck('FieldValues read and default-property read', Has(FAcc, Sh, ['line', Ms('M-VALREAD'), 'mode', 'read', 'shape', 'values', 'field_name', 'NAME']) and
    Has(FAcc, Sh, ['line', Ms('M-DEFREAD'), 'mode', 'read', 'shape', 'default', 'field_name', 'CITY', 'dataset_text', 'qryC']));
  var Ar: TArray<Integer>:= Sub(FAcc, Sh, ['line', Ms('M-ACCREAD'), 'mode', 'read']);
  Ck('accessor READ rows: the private field and the parameter, NOT the form component', (Length(Ar) = 2) and Has(FAcc, Ar, ['field_text', 'FItem', 'root_kind', 'field']) and
    Has(FAcc, Ar, ['field_text', 'pFld', 'root_kind', 'param', 'root_index', '0']));
  W:= Sub(FAcc, Sh, ['line', Ms('M-VIAFLT'), 'mode', 'write']);  // dl:ok split-variable@b39b -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('accessor read on a parameter gives a dsfield source (index 0); on the private field the walk''s own ref at the same position', (Length(W) = 1) and
    Has(FFlows, FlowsAt(W[0]), ['src_kind', 'dsfield', 'src_index', '0', 'src_line', Ms('M-ACCREAD')]) and
    Has(FFlows, FlowsAt(W[0]), ['src_kind', 'ref', 'src_name', 'AsFloat', 'src_line', Ms('M-ACCREAD')]), 'M-VIAFLT rows=' + IntToStr(Length(W)));
  W:= Sub(FAcc, Sh, ['line', Ms('M-VIASTR'), 'mode', 'write']);  // dl:ok split-variable@035c -- REVIEWED 2026-12-23 PS25-05: one variable per check group, as in the retired runner; each group re-reads the plan
  Ck('a string local carries the dsfield sources NAME and CITY to a by-name write', (Length(W) = 1) and
    Has(FFlows, FlowsAt(W[0]), ['dst_kind', 'dsfield', 'src_kind', 'dsfield', 'src_name', 'CITY', 'via_local', '1']));
end;

procedure TDLT4bs5V156B14Test.PartLoops;
begin
  var L: TArray<Integer>:= Sub(FLoops, AllRows(FLoops), ['routine', 'Sum']);
  Ck('T9 Sum: one while loop, whole statement range, no parent', (Length(L) = 1) and Mt(FLoops, L[0], ['kind', 'while', 'start_line', Ms('M-WHILE'), 'end_line', Ms('M-WHILE-END'), 'parent', '-1']));
  Ck('T9 condition range lies on the while line, after the keyword', (Length(L) = 1) and Mt(FLoops, L[0], ['cond_start_line', Ms('M-WHILE'), 'cond_end_line', Ms('M-WHILE')]) and
    (N(FLoops, L[0], 'cond_start_col') > N(FLoops, L[0], 'start_col')) and (N(FLoops, L[0], 'cond_end_col') - N(FLoops, L[0], 'cond_start_col') = Length(CondWhile)));  // dl:ok string-equality-comparison@a364 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  var W: TArray<Integer>:= A('Sum', ['mode', 'write', 'line', Ms('M-SUMW')]);
  var Inside: Boolean:= False;
  if (Length(W) = 1) and (Length(L) = 1) then
  begin
    for var I: Integer in Sub(FFlows, FlowsAt(W[0]), ['src_kind', 'dsfield', 'src_name', 'AMOUNT', 'via_local', '1']) do
    begin
      Inside:= Inside or ((N(FFlows, I, 'src_line') > N(FLoops, L[0], 'start_line')) and (N(FFlows, I, 'src_line') < N(FLoops, L[0], 'end_line')));
  end;
    end;
  Ck('T9 the write after the loop has a dsfield source AMOUNT inside the loop range, via local', Inside);
  var ForOk: Boolean:= False;
  for var I: Integer in Sub(FLoops, AllRows(FLoops), ['routine', 'Shapes', 'kind', 'for', 'start_line', Ms('M-FOR'), 'end_line', Ms('M-FORBODY'), 'cond_start_line', Ms('M-FOR')]) do
  begin
    ForOk:= ForOk or ((N(FLoops, I, 'cond_start_col') > N(FLoops, I, 'start_col')) and (N(FLoops, I, 'cond_end_col') - N(FLoops, I, 'cond_start_col') = Length(CondFor)));  // dl:ok string-equality-comparison@512d -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  end;
  Ck('T9 for loop (positive control for the kind column)', ForOk);
  var Fi: TArray<Integer>:= Sub(FLoops, AllRows(FLoops), ['routine', 'Nested', 'kind', 'for-in']);
  var Rp: TArray<Integer>:= Sub(FLoops, AllRows(FLoops), ['routine', 'Nested', 'kind', 'repeat']);
  var Nested: Boolean:= (Length(Fi) = 1) and (Length(Rp) = 1);
  Nested:= Nested and (FLoops.Cell(Rp[0], 'parent') = FLoops.Cell(Fi[0], 'ordinal')) and (FLoops.Cell(Fi[0], 'parent') = '-1');  // dl:ok string-equality-comparison@e9ed -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  Ck('T9 for-in + nested repeat: parent = the for-in''s ordinal; until condition range', Nested and Mt(FLoops, Rp[0], ['cond_start_line', Ms('M-UNTIL')]) and
    Mt(FLoops, Fi[0], ['cond_start_line', Ms('M-FORIN')]));
  Ck('T9 ordinals are 0..n-1 in file order', OrdinalsOk(FLoops));
end;

procedure TDLT4bs5V156B14Test.PartWith;
begin
  var Iw: TArray<Integer>:= A('InWith', []);
  var W: TArray<Integer>:= Sub(FAcc, Iw, ['mode', 'write', 'line', Ms('M-WITH')]);
  Ck('T10 write row: root_kind with, with_ctx tblM, TOTAL, dataset_text empty', (Length(W) = 1) and Mt(FAcc, W[0], ['root_kind', 'with', 'with_ctx', 'tblM', 'field_name', 'TOTAL',
    'dataset_text', '', 'root_name', '']));
  Ck('T10 the read row keeps dataset_text qryO and carries the with context', Has(FAcc, Iw, ['mode', 'read', 'line', Ms('M-WITH'), 'dataset_text', 'qryO', 'field_name', 'QTY',
    'with_ctx', 'tblM', 'root_kind', 'other']));
  var FW: TArray<Integer>:= (if Length(W) = 1 then FlowsAt(W[0]) else nil);
  Ck('T11 6b: dsfield row with source QTY, cond 1', (Length(W) = 1) and Has(FFlows, FW, ['dst_kind', 'dsfield', 'dst_name', 'TOTAL', 'src_kind', 'dsfield', 'src_name', 'QTY', 'cond', '1']));
  Ck('T11 6b: the parameter in the right side is a param source', (Length(W) = 1) and Has(FFlows, FW, ['dst_kind', 'dsfield', 'src_kind', 'param', 'src_index', '0', 'cond', '1']));
  var W2: TArray<Integer>:= Sub(FAcc, Iw, ['mode', 'write', 'line', Ms('M-WITH2')]);
  Ck('T10 two with entities: innermost first', (Length(W2) = 1) and Mt(FAcc, W2[0], ['with_ctx', 'qryC|tblM', 'shape', 'values']));
  Ck('T10 accessor read inside with: row emitted (private field)', Has(FAcc, Iw, ['mode', 'read', 'line', Ms('M-WITH2'), 'shape', 'accessor', 'field_text', 'FItem']));
  var InWith: TArray<Integer>:= F('InWith', ['dst_line', Ms('M-WITH')]) + F('InWith', ['dst_line', Ms('M-WITH2')]);
  var Bad: Integer:= 0;
  for var I: Integer in InWith do
  begin
    if (FFlows.Cell(I, 'dst_kind') <> 'dsfield') or (FFlows.Cell(I, 'cond') <> '1') then
    begin
      Inc(Bad);
  end;
    end;
  Ck('T11 every flow row whose destination lies in a with body is a dsfield row with cond 1', (Length(InWith) > 0) and (Bad = 0), 'rows=' + IntToStr(Length(InWith)));
end;

procedure TDLT4bs5V156B14Test.PartCalls;
begin
  var W: TArray<Integer>:= A('Fill', ['mode', 'write', 'line', Ms('M-FILL')]);
  Ck('T12 Fill: write row root_kind param, root_index 0', (Length(W) = 1) and Mt(FAcc, W[0], ['root_kind', 'param', 'root_index', '0', 'field_name', 'T']));
  Ck('T12 flow: dst dsfield, dst_index 0 <- src param 1', (Length(W) = 1) and Has(FFlows, FlowsAt(W[0]), ['dst_kind', 'dsfield', 'dst_index', '0', 'dst_name', 'T', 'dst_receiver', 'pDS',
    'src_kind', 'param', 'src_index', '1']));
  var C: TArray<Integer>:= F('Caller', ['dst_kind', 'arg', 'dst_name', 'Fill', 'dst_line', Ms('M-CALL')]);
  Ck('T12 caller: argument 1 has a dsfield source RATE; argument 0 has a row too', Has(FFlows, C, ['dst_index', '1', 'src_kind', 'dsfield', 'src_name', 'RATE']) and Has(FFlows, C, ['dst_index', '0']));
end;

procedure TDLT4bs5V156B14Test.PartNegatives;
begin
  var Pl: TArray<Integer>:= F('Plain', []);
  Ck('Plain (no dataset code): no access row, no dsfield flow (positive control: Direct has both)', (Length(A('Plain', [])) = 0) and
    (Cnt(FFlows, Pl, ['dst_kind', 'dsfield']) = 0) and (Cnt(FFlows, Pl, ['src_kind', 'dsfield']) = 0) and (Length(A('Direct', [])) > 0) and (Length(Pl) > 0));
  Ck('access ordinals are 0..n-1 in file order', OrdinalsOk(Q(OrdSql)));
  var Seen: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Kinds: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var Dupes: Integer:= 0;
    for var I: Integer:= 0 to FAcc.Count - 1 do
    begin
      var K: string:= FAcc.Cell(I, 'line') + '|' + FAcc.Cell(I, 'col') + '|' + FAcc.Cell(I, 'mode');
      if Seen.ContainsKey(K) then
      begin
        Inc(Dupes);
      end;
      Seen.AddOrSetValue(K, 1);
    end;
    Ck('no two access rows share a position and mode', (FAcc.Count > 0) and (Dupes = 0), 'dupes=' + IntToStr(Dupes));
    var Sites: Integer:= 0;
    for var I: Integer:= 0 to FFlows.Count - 1 do
    begin
      var Kd: string:= FFlows.Cell(I, 'dst_kind');
      if (Kd = 'write') or (Kd = 'dsfield') then  // dl:ok string-equality-comparison@b920 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
      begin
        var K: string:= FFlows.Cell(I, 'routine') + '|' + FFlows.Cell(I, 'dst_line') + '|' + FFlows.Cell(I, 'dst_col');
        var Old: string;
        if Kinds.TryGetValue(K, Old) then
        begin
          if (Old <> Kd) and (Old <> '*') then
          begin
            Inc(Sites);
            Kinds[K]:= '*';
          end;
        end
        else
        begin
          Kinds.Add(K, Kd);
        end;
      end;
    end;
    Ck('never a write row and a dsfield row at one position (there are rows of both kinds)', (Cnt(FFlows, AllRows(FFlows), ['dst_kind', 'dsfield']) > 0) and
      (Cnt(FFlows, AllRows(FFlows), ['dst_kind', 'write']) > 0) and (Sites = 0), 'sites=' + IntToStr(Sites));
  finally
    Kinds.Free;
    Seen.Free;
  end;
end;

procedure TDLT4bs5V156B14Test.PartReindex(const pSrc, pProbe: string);
begin
  var Text: string:= TFile.ReadAllText(pProbe, TEncoding.ASCII);
  Text:= Text.Replace('  tblMTOTAL.AsFloat := s; { M-SUMW }', '  tblMTOTAL.AsFloat := s; { M-SUMW }'#13#10'  tblM.FieldByName(''EXTRA'').AsFloat := s;');
  TFile.WriteAllText(pProbe, Text, TEncoding.ASCII);
  var Rc: Integer:= FFx.Index(pSrc, FFx.Db).Code;
  var Acc2: TTwinRows:= Q(AccSql);
  var Loop2: TTwinRows:= Q(LoopSql);
  var DbF: string:= FFx.P('fresh.sqlite');
  var RcF: Integer:= FFx.Index(pSrc, DbF).Code;
  var AccF: TTwinRows:= TT5.SqlAll(FFx, DbF, AccSql);
  var LoopF: TTwinRows:= TT5.SqlAll(FFx, DbF, LoopSql);
  Ck('T16 reindex exits 0, the new write is there', (Rc = 0) and (RcF = 0) and Has(Acc2, AllRows(Acc2), ['field_name', 'EXTRA', 'mode', 'write']));
  Ck('T16 one more access row than before, ordinals still 0..n-1', (FAcc.Count > 0) and (Acc2.Count = FAcc.Count + 1) and OrdinalsOk(Q(OrdSql)));  // dl:ok string-equality-comparison@76c7 -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
  Ck('T16 counts equal a fresh index', (Acc2.Count > 0) and (Acc2.Count = AccF.Count) and (Loop2.Count = LoopF.Count) and (Loop2.Count = FLoops.Count),  // dl:ok string-equality-comparison@fedc -- REVIEWED 2026-12-23 PS25-05: exact, case-sensitive text (or a number compare the rule misreads) like the runner -ceq
    Format('acc=%d/%d loops=%d/%d', [Acc2.Count, AccF.Count, Loop2.Count, LoopF.Count]));
end;

procedure TDLT4bs5V156B14Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FM:= TDictionary<string, Integer>.Create;
  FFx:= TC4Fx.Create('t4bs5v156b14');
  try
    FFx.CopyFixture('tests\fixtures\b14', 'src');
    var Src: string:= FFx.P('src');
    var Probe: string:= TPath.Combine(Src, 'uB14Facts.pas');
    var Ln: Integer:= 0;
    var Marker: TRegEx:= TRegEx.Create('\{ (M-[A-Z0-9-]+) \}');
    for var Line: string in TFile.ReadAllLines(Probe) do
    begin
      Inc(Ln);
      var Hit: TMatch:= Marker.Match(Line);
      if Hit.Success then
      begin
        FM.AddOrSetValue(Hit.Groups[1].Value, Ln);
      end;
    end;
    Ck('fixture markers found (fixture input)', FM.Count >= MinMarkers, 'markers=' + IntToStr(FM.Count));
    var Rc: Integer:= FFx.Index(Src, FFx.Db).Code;
    Ck('index exits 0', Rc = 0, 'rc=' + IntToStr(Rc));
    FFlows:= Q(RowSql);
    Ck('data_flows has rows at all (POSITIVE CONTROL for every negative below)', FFlows.Count > 0, 'rows=' + IntToStr(FFlows.Count));
    FAcc:= Q(AccSql);
    FLoops:= Q(LoopSql);
    Ck('ds_field_accesses has rows', FAcc.Count > 0, 'rows=' + IntToStr(FAcc.Count));
    Ck('loop_facts has rows', FLoops.Count > 0, 'rows=' + IntToStr(FLoops.Count));
    PartReads;
    PartWrites;
    PartRoots;
    PartShapes;
    PartLoops;
    PartWith;
    PartCalls;
    PartNegatives;
    PartReindex(Src, Probe);
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT4bs5V156B14Test.TearDownFixture;
begin
  FM.Free;
  FRec.Free;
end;

procedure TDLT4bs5V156B14Test.T1V156B14Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156B14Check', [
    'fixture markers found (fixture input)', 'index exits 0', 'data_flows has rows at all (POSITIVE CONTROL for every negative below)',
    'ds_field_accesses has rows', 'loop_facts has rows', 'T1 two read rows at the product line',
    'T1 QTY: byname, literal, AsFloat, dataset qryO, root other', 'T1 PRICE: byname, literal, AsFloat',
    'T2 write row: shape accessor, field_text tblMTOTAL, name_kind component',
    'T2 flow rows at the SAME position are of kind write (the walk''s own row), never dsfield', 'T2 dsfield source QTY, via local, class float',
    'T2 dsfield source PRICE, via local', 'T2 the dsfield source sits at the read row''s position', 'T3 write row: byname NOTE on tblM, AsString',
    'T3 flow: dst dsfield NOTE / tblM <- src dsfield NAME, direct', 'T3 no write-kind row at that site (never both kinds)',
    'T3 rhs range starts at the right side', 'T4 write row: values FLAG, no accessor, rhs range 4 wide (True)',
    'T4 no flow row at that position (positive control: T3 has one)',
    'T5 write row: field_name empty, name_text vName, name_kind expr (a local variable)', 'T5 flow row: dsfield with an empty dst_name',
    'T6 FTbl.FieldByName(''X'') write: root_kind field', 'T6 exactly one destination kind, with a dsfield source A from parameter 0',
    'T8 pSrc.FieldByName(''A'') read: root_kind param, root_index 0', 'T7 vT[''Y''] write: shape default, root_kind local',
    'T7 exactly one destination kind (dsfield), with a dsfield source X', 'find: bare qryO.FindField(''QTY'') is a read row, shape find, no accessor',
    'accessor read on a local (vF.AsFloat): row with root_kind local',
    'the field object read by name reaches the write through the local (dsfield QTY, via local)',
    'index: tblM.Fields[0] write and qryC.Fields[1] read, name_kind index', 'Clear on a by-name field: write, accessor Clear, no rhs range',
    'exactly one row for the Clear site (the core is not reported a second time)', 'Assign: write, shape accessor, rhs range = the argument',
    'FieldValues read and default-property read', 'accessor READ rows: the private field and the parameter, NOT the form component',
    'accessor read on a parameter gives a dsfield source (index 0); on the private field the walk''s own ref at the same position',
    'a string local carries the dsfield sources NAME and CITY to a by-name write', 'T9 Sum: one while loop, whole statement range, no parent',
    'T9 condition range lies on the while line, after the keyword',
    'T9 the write after the loop has a dsfield source AMOUNT inside the loop range, via local', 'T9 for loop (positive control for the kind column)',
    'T9 for-in + nested repeat: parent = the for-in''s ordinal; until condition range', 'T9 ordinals are 0..n-1 in file order',
    'T10 write row: root_kind with, with_ctx tblM, TOTAL, dataset_text empty', 'T10 the read row keeps dataset_text qryO and carries the with context',
    'T11 6b: dsfield row with source QTY, cond 1', 'T11 6b: the parameter in the right side is a param source',
    'T10 two with entities: innermost first', 'T10 accessor read inside with: row emitted (private field)',
    'T11 every flow row whose destination lies in a with body is a dsfield row with cond 1', 'T12 Fill: write row root_kind param, root_index 0',
    'T12 flow: dst dsfield, dst_index 0 <- src param 1', 'T12 caller: argument 1 has a dsfield source RATE; argument 0 has a row too',
    'Plain (no dataset code): no access row, no dsfield flow (positive control: Direct has both)', 'access ordinals are 0..n-1 in file order',
    'no two access rows share a position and mode', 'never a write row and a dsfield row at one position (there are rows of both kinds)',
    'T16 reindex exits 0, the new write is there', 'T16 one more access row than before, ordinals still 0..n-1', 'T16 counts equal a fresh index']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V156B14Test);

end.
