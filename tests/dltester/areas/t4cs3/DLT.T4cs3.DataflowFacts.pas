unit DLT.T4cs3.DataflowFacts;

/// <summary>Twin of run_dataflow_facts.ps1: taint wave T1: indexes tests\index\dataflow\uTaintProbe.pas plus a GENERATED uTaintBig.pas (a routine over the 2,000-block CFG cap and one over the 4000 data_flows row cap) into a scratch DB and asserts the data_flows rows the extractor wrote -- every shape of plan section 9 (positive rows and the no-row negatives: flow-sensitive kill, literal-only, numeric-only, the with body), the argout cut, container / record / hard-cast / constant-loop / lambda shapes, the flow-insensitive fallback and row-cap notes, the join of every arg / write / src-ref row onto a refs row, and cascade on reindex of a touched file.</summary>
/// <remarks>52 of the runner 52 checks -> 52 tests, 1:1 (ids = the runner Check names). The last two (the current extractor version read from DRagLint.Core.Model.pas, and "a DB stamped 1.25.0 re-parses and gets its rows back") restamp schema_meta / files and empty data_flows through the FireDAC scratch-DB writer TH2.Exec of DLT.T4fs16.H2Common (the engine sql verb is read-only). Sites are located by the { M-... } marker comments of the probe, never by line number. Rows are read with `sql --json` (positional arrays mapped onto columns by TTwinRows). Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dataflow_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3DataflowFactsTest = class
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
    procedure T1DataflowFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  DLT.T4fs16.H2Common,
  DLT.T4cs3.Common;

const
  ID_TABLE = 'data_flows exists';
  ID_ROWS = 'the index wrote rows at all (POSITIVE CONTROL for every no-row negative below)';
  ID_TRIM_ARG = 'param -> Trim argument (direct)';
  ID_TRIM_RES = 'Trim result -> Result (src ref at the Trim call)';
  ID_TRIM_TWO = 'TrimParam has exactly those 2 rows';
  ID_SINKPARAM = 'param 1 (Q is 0) -> Q.SQL.Add argument';
  ID_VIALOCAL = 'S := Edit1.Text; Q.SQL.Text := S -> write row via local';
  ID_KILLED = 'NEGATIVE: S := ''x'' kills the earlier source (flow-sensitive)';
  ID_BRANCH_AB = 'branch: both A and B reach Sink, cond 1';
  ID_BRANCH_C = 'branch: the Boolean C reaches nothing';
  ID_LOOP = 'loop accumulation S := S + Lines[I] -> Sink, cond 1';
  ID_LITERAL = 'NEGATIVE: literal-only call emits nothing';
  ID_QUOTED = 'QuotedStr(A) result IS a row (sanitising is the linter''s job)';
  ID_NUMERIC = 'NEGATIVE: numeric-only routine emits nothing';
  ID_WITHBODY = 'NEGATIVE: a with body emits nothing';
  ID_EXITVALUE = 'Exit(A) -> result at the Exit site, cond 1 (one path only)';
  ID_SELFINDEX = 'method parameter indices exclude Self (B is 1)';
  ID_FIELDW = 'field write FSql := A';
  ID_FIELDR = 'field read Sink(FSql)';
  ID_GLOBALW = 'unit global write GConn := A';
  ID_GLOBALR = 'unit global read Sink(GConn)';
  ID_OUTPARAM = 'out param S := ParamStr(1) -> outparam 0';
  ID_ARGOUT = 'argout: GetName(N); Sink(N)';
  ID_ARGVAL_POS = 'ArgValueOnly: POSITIVE CONTROL -- the ParamStr ref reaches Sink(N)';
  ID_ARGVAL_NEG = 'NEGATIVE: same-unit value param TrimParam(N) -> no argout at Sink(N)';
  ID_ARGRTL_POS = 'ArgRtlValue: POSITIVE CONTROL -- the ParamStr ref reaches Sink(N)';
  ID_ARGRTL_NEG = 'NEGATIVE: RTL value-only Trim(N) -> no argout at Sink(N)';
  ID_ARGUNRES = 'unresolved ExternalFill(N) KEEPS its argout row';
  ID_ARGTRY_V = 'TryGetValue(K, V): argout at position 1 reaches Sink(V)';
  ID_ARGTRY_KNEG = 'NEGATIVE: TryGetValue(K, V): no argout at position 0 for Sink(K)';
  ID_ARGTRY_KPOS = 'ArgTryGet: POSITIVE CONTROL -- the ParamStr ref reaches Sink(K)';
  ID_LISTCARRIER = 'container: L.Add(A); Sink(L.Text)';
  ID_SHELL_ARG = 'record member: Info.lpFile := PChar(A); ShellExecuteEx(@Info)';
  ID_SHELL_WRITE = 'record member write row Info.lpFile';
  ID_G5_WRITE = 'G5 hard-cast write TEditStub(O).Text := A gives a write row';
  ID_G5_READ = 'G5 hard-cast read X := TEditStub(O).Text gives a src ref row';
  ID_G5_SINK = 'G5 hard-cast read keeps the receiver (cast-call) ref: Sink(X) still gets the TEditStub ref (no recall loss vs. before G5)';
  ID_CWHILE_POS = 'ConstWhile: POSITIVE CONTROL -- A reaches the sink inside while True';
  ID_CWHILE_NEG = 'NEGATIVE: while True has no test exit -- A does not reach the sink after the loop (only the Break, after the kill)';
  ID_CREPEAT_POS = 'ConstRepeat: POSITIVE CONTROL -- A reaches the sink inside repeat..until False';
  ID_CREPEAT_NEG = 'NEGATIVE: until False with no Break -- the code after the loop is unreachable, no row';
  ID_LAMBDA = 'lambda body sees the captured local (cond 1)';
  ID_FALLBACK_NOTE = 'over-cap routine takes the flow-insensitive fallback (note printed)';
  ID_FALLBACK_ROWS = 'fallback rows exist and are all cond 1';
  ID_ROWCAP = 'row cap: CapRoutine stops at 4000 rows (note printed)';
  ID_JOIN_DST = 'every arg/write row lands on a refs row';
  ID_JOIN_SRC = 'every src ref row lands on a refs row';
  ID_REINDEX = 'reindex of a touched file: count unchanged (cascade, no duplicates)';
  ID_ORPHANS = 'no orphan rows';
  ID_SCHEMA = '`schema` lists data_flows';
  ID_EXTRACTOR = 'the current extractor version is read from DRagLint.Core.Model.pas (fixture input)';
  ID_RESTAMP = 'a DB stamped 1.25.0 (rows emptied) re-parses and gets its rows back';
  SQL_RESTAMP_META = 'update schema_meta set value = replace(value, ''@CUR@'', ''1.25.0-alpha'') where key like ''%fingerprint%'' and key not like ''resolver%''';
  SQL_RESTAMP_FILES = 'update files set indexed_at_fingerprint = replace(indexed_at_fingerprint, ''@CUR@'', ''1.25.0-alpha'')';
  SQL_FP_KEYS = 'select count(*) as n from schema_meta where key like ''%fingerprint%'' and key not like ''resolver%''';
  CAP_ROWS = 4000;
  ROW_LIMIT = '100000';
  BIG_IFS = 1100;
  CAP_CALLS = 4100;
  SQL_ROUTINE_ROWS = 'select d.*, s.name as routine from data_flows d join symbols s on s.id = d.symbol_id where d.val_class = ''''';
  SQL_DST_MISS = 'select count(*) as n from data_flows d where d.dst_kind in (''arg'',''write'') and not exists (select 1 from refs r where r.file_id = d.file_id and r.start_line = d.dst_line and r.start_col = d.dst_col)';
  SQL_SRC_MISS = 'select count(*) as n from data_flows d where d.src_kind = ''ref'' and not exists (select 1 from refs r where r.file_id = d.file_id and r.start_line = d.src_line and r.start_col = d.src_col)';
  SQL_DST_TOTAL = 'select count(*) as n from data_flows where dst_kind in (''arg'',''write'')';
  SQL_SRC_TOTAL = 'select count(*) as n from data_flows where src_kind = ''ref''';
  SQL_TOTAL = 'select count(*) as n from data_flows';
  SQL_ORPHANS = 'select count(*) as n from data_flows d left join symbols s on s.id = d.symbol_id where s.id is null';
  SQL_HAS_TABLE = 'select count(*) as n from sqlite_master where type=''table'' and name=''data_flows''';
  MARKER_NAMES: array[0..34] of string = ('M-TRIM', 'M-SINKPARAM', 'M-VIALOCAL-SRC', 'M-VIALOCAL-DST', 'M-KILL-SRC', 'M-KILL-DST', 'M-BRANCH', 'M-LOOP',
    'M-QUOTED', 'M-EXIT', 'M-SELFINDEX', 'M-SETFIELD', 'M-READFIELD', 'M-SETGLOBAL', 'M-READGLOBAL', 'M-OUTPARAM', 'M-ARGOUT-CALL', 'M-ARGOUT-SINK',
    'M-LIST', 'M-SHELLREC', 'M-LAMBDA', 'M-ARGVAL-SINK', 'M-ARGRTL-SINK', 'M-ARGUNRES-CALL', 'M-ARGUNRES-SINK', 'M-ARGTRY-CALL', 'M-ARGTRY-K',
    'M-ARGTRY-V', 'M-G5WRITE', 'M-G5READ', 'M-G5SINK', 'M-CWHILE-IN', 'M-CWHILE-AFTER', 'M-CREPEAT-IN', 'M-CREPEAT-AFTER');

type
  /// <summary>The data_flows rows of one index run plus the probe marker lines.</summary>
  TFacts = class
  strict private
    FRows: TTwinRows;
    FMarks: TStringList;
  public
    constructor Create(pRows: TTwinRows; pMarks: TStringList);
    destructor Destroy; override;
    /// <summary>Row numbers of one routine (the name, or a qualified name ending in .name).</summary>
    function Rt(const pName: string): TArray<Integer>;
    /// <summary>The rows (of pRows) whose cells equal all name/value pairs.</summary>
    function Sel(const pRows: TArray<Integer>; const pPairs: array of string): TArray<Integer>;
    /// <summary>True when at least one of the rows matches all pairs.</summary>
    function Has(const pRows: TArray<Integer>; const pPairs: array of string): Boolean;
    /// <summary>Line of a probe marker as text.</summary>
    function L(const pMarker: string): string;
    /// <summary>True when every row has cond = 1.</summary>
    function AllCond1(const pRows: TArray<Integer>): Boolean;
  end;

constructor TFacts.Create(pRows: TTwinRows; pMarks: TStringList);
begin
  inherited Create;
  FRows:= pRows;
  FMarks:= pMarks;
end;

destructor TFacts.Destroy;
begin
  FMarks.Free;
  inherited Destroy;
end;

function TFacts.Rt(const pName: string): TArray<Integer>;
begin
  Result:= FRows.OfRoutine('routine', pName);
end;

function TFacts.Sel(const pRows: TArray<Integer>; const pPairs: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var Ix: Integer in pRows do
  begin
    var Ok: Boolean:= True;
    var K: Integer:= 0;
    while Ok and (K < Length(pPairs)) do
    begin
      Ok:= SameText(FRows.Cell(Ix, pPairs[K]), pPairs[K + 1]);
      Inc(K, 2);
    end;
    if Ok then
      Result:= Result + [Ix];
  end;
end;

function TFacts.Has(const pRows: TArray<Integer>; const pPairs: array of string): Boolean;
begin
  Result:= Length(Sel(pRows, pPairs)) > 0;
end;

function TFacts.L(const pMarker: string): string;
begin
  Result:= FMarks.Values[pMarker];
end;

function TFacts.AllCond1(const pRows: TArray<Integer>): Boolean;
begin
  Result:= True;
  for var Ix: Integer in pRows do
    Result:= Result and (FRows.Cell(Ix, 'cond') = '1');
end;

/// <summary>Reads the facts of the DB: every data_flows row with val_class empty plus the marker lines of the probe.</summary>
function ReadFacts(pFx: TC4Fx; const pDb, pProbe: string): TFacts;
begin
  var Marks: TStringList:= TStringList.Create;
  var Lines: TArray<string>:= TFile.ReadAllText(pProbe).Split([#10]);
  for var M: string in MARKER_NAMES do
  begin
    var Ln: Integer:= -1;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('{ ' + M + ' }') then
      begin
        Ln:= I + 1;
        Break;
      end;
    Marks.Values[M]:= IntToStr(Ln);
  end;
  Result:= TFacts.Create(TTwinKit.Sql(pFx, pDb, SQL_ROUTINE_ROWS, ROW_LIMIT), Marks);
end;

/// <summary>One scalar count from a query.</summary>
function Scalar(pFx: TC4Fx; const pDb, pQuery: string): Integer;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pDb, pQuery);
  Result:= (if R.Count > 0 then StrToIntDef(R.Cell(0, 'n'), -1) else -1);
end;

/// <summary>The generated uTaintBig.pas: a routine over the CFG block cap and one over the row cap.</summary>
function BigUnit: string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    Sb.Append('unit uTaintBig;'#13#10#13#10'interface'#13#10#13#10'procedure BigSink(const S: string);'#13#10'procedure BigRoutine(C: Boolean; const A: string);'#13#10'procedure CapRoutine(const A: string);'#13#10#13#10'implementation'#13#10#13#10);
    Sb.Append('procedure BigSink(const S: string);'#13#10'begin'#13#10'end;'#13#10#13#10);
    Sb.Append('procedure BigRoutine(C: Boolean; const A: string);'#13#10'var'#13#10'  S: string;'#13#10'begin'#13#10'  S:= A;'#13#10);
    for var I: Integer:= 1 to BIG_IFS do
      Sb.Append('  if C then S:= S + ''x'';'#13#10);
    Sb.Append('  BigSink(S); { M-BIG }'#13#10'end;'#13#10#13#10);
    Sb.Append('procedure CapRoutine(const A: string);'#13#10'begin'#13#10);
    for var I: Integer:= 1 to CAP_CALLS do
      Sb.Append('  BigSink(A);'#13#10);
    Sb.Append('end;'#13#10#13#10'end.'#13#10);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

procedure TDLT4cs3DataflowFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3dataflow');
  var F: TFacts:= nil;
  try
    var Src: string:= Fx.P('src');
    TDirectory.CreateDirectory(Src);
    var Probe: string:= Src + '\uTaintProbe.pas';
    TFile.Copy(TDLPaths.Repo('tests\index\dataflow\uTaintProbe.pas'), Probe, True);
    TFile.WriteAllText(Src + '\uTaintBig.pas', BigUnit, TEncoding.ASCII);
    var Db: string:= Fx.P('dataflow.sqlite');
    var Out1: string:= TT4cs3.Eng(Fx, ['index', Src, '--db', Db]).Both;
    var Has1: Boolean:= Scalar(Fx, Db, SQL_HAS_TABLE) = 1;
    FRec.Add(ID_TABLE, Has1);
    if not Has1 then
      Exit;
    F:= ReadFacts(Fx, Db, Probe);
    var Total: Integer:= Scalar(Fx, Db, SQL_TOTAL);
    FRec.Add(ID_ROWS, Total > 0, 'total=' + IntToStr(Total));
    // shapes
    var T: TArray<Integer>:= F.Rt('TrimParam');
    FRec.Add(ID_TRIM_ARG, F.Has(T, ['dst_kind', 'arg', 'dst_name', 'Trim', 'dst_index', '0', 'src_kind', 'param', 'src_index', '0', 'via_local', '0', 'cond', '0']));
    FRec.Add(ID_TRIM_RES, F.Has(T, ['dst_kind', 'result', 'src_kind', 'ref', 'src_name', 'Trim', 'src_line', F.L('M-TRIM'), 'via_local', '0', 'cond', '0']));
    FRec.Add(ID_TRIM_TWO, Length(T) = 2, 'rows=' + IntToStr(Length(T)));
    FRec.Add(ID_SINKPARAM, F.Has(F.Rt('SinkParam'), ['dst_kind', 'arg', 'dst_name', 'Add', 'dst_receiver', 'Q.SQL', 'src_kind', 'param', 'src_index', '1', 'via_local', '0']));
    FRec.Add(ID_VIALOCAL, F.Has(F.Rt('ViaLocal'), ['dst_kind', 'write', 'dst_name', 'Text', 'dst_receiver', 'Q.SQL', 'dst_line', F.L('M-VIALOCAL-DST'), 'src_kind', 'ref',
      'src_name', 'Text', 'src_line', F.L('M-VIALOCAL-SRC'), 'via_local', '1', 'cond', '0']));
    FRec.Add(ID_KILLED, not F.Has(F.Rt('Killed'), ['dst_line', F.L('M-KILL-DST')]));
    T:= F.Sel(F.Rt('Branch'), ['dst_kind', 'arg', 'dst_line', F.L('M-BRANCH')]);
    FRec.Add(ID_BRANCH_AB, F.Has(T, ['src_kind', 'param', 'src_index', '1', 'cond', '1', 'via_local', '1']) and F.Has(T, ['src_kind', 'param', 'src_index', '2', 'cond', '1']), 'rows=' + IntToStr(Length(T)));
    FRec.Add(ID_BRANCH_C, not F.Has(T, ['src_kind', 'param', 'src_index', '0']));
    FRec.Add(ID_LOOP, F.Has(F.Rt('Loop'), ['dst_kind', 'arg', 'dst_line', F.L('M-LOOP'), 'src_kind', 'param', 'src_index', '0', 'cond', '1']));
    FRec.Add(ID_LITERAL, Length(F.Rt('LiteralOnly')) = 0, 'rows=' + IntToStr(Length(F.Rt('LiteralOnly'))));
    FRec.Add(ID_QUOTED, F.Has(F.Rt('Quoted'), ['dst_kind', 'result', 'src_kind', 'ref', 'src_name', 'QuotedStr']));
    FRec.Add(ID_NUMERIC, Length(F.Rt('NumericOnly')) = 0, 'rows=' + IntToStr(Length(F.Rt('NumericOnly'))));
    FRec.Add(ID_WITHBODY, Length(F.Rt('WithBody')) = 0, 'rows=' + IntToStr(Length(F.Rt('WithBody'))));
    FRec.Add(ID_EXITVALUE, F.Has(F.Rt('ExitValue'), ['dst_kind', 'result', 'dst_line', F.L('M-EXIT'), 'src_kind', 'param', 'src_index', '0', 'cond', '1']));
    FRec.Add(ID_SELFINDEX, F.Has(F.Rt('SelfIndex'), ['dst_kind', 'arg', 'src_kind', 'param', 'src_index', '1', 'src_name', 'B']));
    FRec.Add(ID_FIELDW, F.Has(F.Rt('SetField'), ['dst_kind', 'field', 'dst_name', 'FSql', 'dst_line', F.L('M-SETFIELD'), 'src_kind', 'param', 'src_index', '0']));
    FRec.Add(ID_FIELDR, F.Has(F.Rt('ReadField'), ['dst_kind', 'arg', 'src_kind', 'field', 'src_name', 'FSql']));
    FRec.Add(ID_GLOBALW, F.Has(F.Rt('SetGlobal'), ['dst_kind', 'global', 'dst_name', 'GConn', 'src_kind', 'param']));
    FRec.Add(ID_GLOBALR, F.Has(F.Rt('SetGlobal'), ['dst_kind', 'arg', 'dst_line', F.L('M-READGLOBAL'), 'src_kind', 'global', 'src_name', 'GConn']));
    FRec.Add(ID_OUTPARAM, F.Has(F.Rt('GetName'), ['dst_kind', 'outparam', 'dst_index', '0', 'dst_name', 'S', 'src_kind', 'ref', 'src_name', 'ParamStr']));
    FRec.Add(ID_ARGOUT, F.Has(F.Rt('UseOut'), ['dst_kind', 'arg', 'dst_line', F.L('M-ARGOUT-SINK'), 'src_kind', 'argout', 'src_index', '0', 'src_name', 'GetName', 'src_line', F.L('M-ARGOUT-CALL')]));
    // argout cut
    T:= F.Sel(F.Rt('ArgValueOnly'), ['dst_line', F.L('M-ARGVAL-SINK')]);
    FRec.Add(ID_ARGVAL_POS, F.Has(T, ['src_kind', 'ref', 'src_name', 'ParamStr']), 'rows=' + IntToStr(Length(T)));
    FRec.Add(ID_ARGVAL_NEG, not F.Has(T, ['src_kind', 'argout']));
    T:= F.Sel(F.Rt('ArgRtlValue'), ['dst_line', F.L('M-ARGRTL-SINK')]);
    FRec.Add(ID_ARGRTL_POS, F.Has(T, ['src_kind', 'ref', 'src_name', 'ParamStr']), 'rows=' + IntToStr(Length(T)));
    FRec.Add(ID_ARGRTL_NEG, not F.Has(T, ['src_kind', 'argout']));
    FRec.Add(ID_ARGUNRES, F.Has(F.Rt('ArgUnresolved'), ['dst_line', F.L('M-ARGUNRES-SINK'), 'src_kind', 'argout', 'src_name', 'ExternalFill', 'src_index', '0', 'src_line', F.L('M-ARGUNRES-CALL')]));
    FRec.Add(ID_ARGTRY_V, F.Has(F.Rt('ArgTryGet'), ['dst_line', F.L('M-ARGTRY-V'), 'src_kind', 'argout', 'src_name', 'TryGetValue', 'src_index', '1']));
    FRec.Add(ID_ARGTRY_KNEG, not F.Has(F.Rt('ArgTryGet'), ['dst_line', F.L('M-ARGTRY-K'), 'src_kind', 'argout']));
    FRec.Add(ID_ARGTRY_KPOS, F.Has(F.Rt('ArgTryGet'), ['dst_line', F.L('M-ARGTRY-K'), 'src_kind', 'ref', 'src_name', 'ParamStr']));
    FRec.Add(ID_LISTCARRIER, F.Has(F.Rt('ListCarrier'), ['dst_kind', 'arg', 'dst_line', F.L('M-LIST'), 'src_kind', 'param', 'src_index', '0', 'via_local', '1']));
    FRec.Add(ID_SHELL_ARG, F.Has(F.Rt('ShellRecord'), ['dst_kind', 'arg', 'dst_name', 'ShellExecuteEx', 'src_kind', 'param', 'src_index', '0']));
    FRec.Add(ID_SHELL_WRITE, F.Has(F.Rt('ShellRecord'), ['dst_kind', 'write', 'dst_name', 'lpFile', 'dst_receiver', 'Info', 'src_kind', 'param']));
    FRec.Add(ID_G5_WRITE, F.Has(F.Rt('HardCast'), ['dst_kind', 'write', 'dst_name', 'Text', 'dst_line', F.L('M-G5WRITE'), 'src_kind', 'param', 'src_index', '1']));
    FRec.Add(ID_G5_READ, F.Has(F.Rt('HardCast'), ['src_kind', 'ref', 'src_name', 'Text', 'src_line', F.L('M-G5READ')]));
    FRec.Add(ID_G5_SINK, F.Has(F.Rt('HardCast'), ['dst_kind', 'arg', 'dst_name', 'Sink', 'dst_line', F.L('M-G5SINK'), 'src_kind', 'ref', 'src_name', 'TEditStub']));
    // constant loops, lambda
    FRec.Add(ID_CWHILE_POS, F.Has(F.Rt('ConstWhile'), ['dst_kind', 'arg', 'dst_line', F.L('M-CWHILE-IN'), 'src_kind', 'param', 'src_index', '1']));
    FRec.Add(ID_CWHILE_NEG, not F.Has(F.Rt('ConstWhile'), ['dst_line', F.L('M-CWHILE-AFTER'), 'src_kind', 'param']));
    FRec.Add(ID_CREPEAT_POS, F.Has(F.Rt('ConstRepeat'), ['dst_kind', 'arg', 'dst_line', F.L('M-CREPEAT-IN'), 'src_kind', 'param', 'src_index', '1']));
    FRec.Add(ID_CREPEAT_NEG, not F.Has(F.Rt('ConstRepeat'), ['dst_line', F.L('M-CREPEAT-AFTER')]));
    FRec.Add(ID_LAMBDA, F.Has(F.Rt('LambdaCapture'), ['dst_kind', 'arg', 'dst_line', F.L('M-LAMBDA'), 'src_kind', 'param', 'src_index', '0', 'cond', '1']));
    // fallback and cap
    FRec.Add(ID_FALLBACK_NOTE, TT4cs3.Rx(Out1, 'data_flows: flow-insensitive fallback.*BigRoutine'));
    FRec.Add(ID_FALLBACK_ROWS, (Length(F.Rt('BigRoutine')) > 0) and F.AllCond1(F.Rt('BigRoutine')), 'rows=' + IntToStr(Length(F.Rt('BigRoutine'))));
    FRec.Add(ID_ROWCAP, (Length(F.Rt('CapRoutine')) = CAP_ROWS) and TT4cs3.Rx(Out1, 'data_flows: row cap.*CapRoutine'), 'rows=' + IntToStr(Length(F.Rt('CapRoutine'))));
    // positions join refs
    var DstTotal: Integer:= Scalar(Fx, Db, SQL_DST_TOTAL);
    var DstMiss: Integer:= Scalar(Fx, Db, SQL_DST_MISS);
    FRec.Add(ID_JOIN_DST, (DstMiss = 0) and (DstTotal > 0), 'total=' + IntToStr(DstTotal) + ' miss=' + IntToStr(DstMiss));
    var SrcTotal: Integer:= Scalar(Fx, Db, SQL_SRC_TOTAL);
    var SrcMiss: Integer:= Scalar(Fx, Db, SQL_SRC_MISS);
    FRec.Add(ID_JOIN_SRC, (SrcMiss = 0) and (SrcTotal > 0), 'total=' + IntToStr(SrcTotal) + ' miss=' + IntToStr(SrcMiss));
    // invalidation
    TFile.AppendAllText(Probe, '{ touched }'#13#10, TEncoding.ASCII);
    TT4cs3.Eng(Fx, ['index', Src, '--db', Db]);
    var Total2: Integer:= Scalar(Fx, Db, SQL_TOTAL);
    FRec.Add(ID_REINDEX, (Total > 0) and (Total2 = Total), 'before=' + IntToStr(Total) + ' after=' + IntToStr(Total2));
    FRec.Add(ID_ORPHANS, Scalar(Fx, Db, SQL_ORPHANS) = 0, 'orphans=' + IntToStr(Scalar(Fx, Db, SQL_ORPHANS)));
    FRec.Add(ID_SCHEMA, TT4cs3.Rx(TT4cs3.Eng(Fx, ['schema', '--db', Db]).Both, 'data_flows'));
    // pre-1.26 DB re-parses: restamp the CURRENT extractor version as 1.25.0 (the version is read, never a literal)
    var Cur: string:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.Model.pas')),
      'DRAGLINT_EXTRACTOR_VERSION\s*(?::\s*string\s*)?=\s*''([^'']+)''').Groups[1].Value;
    FRec.Add(ID_EXTRACTOR, TRegEx.IsMatch(Cur, '^\d+\.\d+\.\d+'), 'got ''' + Cur + '''');
    var FpKeys: Integer:= Scalar(Fx, Db, SQL_FP_KEYS);
    TH2.Exec(Db, SQL_RESTAMP_META.Replace('@CUR@', Cur));
    TH2.Exec(Db, SQL_RESTAMP_FILES.Replace('@CUR@', Cur));
    TH2.Exec(Db, 'delete from data_flows');
    var Wiped: Integer:= Scalar(Fx, Db, SQL_TOTAL);
    TT4cs3.Eng(Fx, ['index', Src, '--db', Db]);
    var Total3: Integer:= Scalar(Fx, Db, SQL_TOTAL);
    FRec.Add(ID_RESTAMP, (FpKeys >= 1) and (Wiped = 0) and (Total > 0) and (Total3 = Total),
      'fingerprint keys/rows after wipe=' + IntToStr(FpKeys) + ' ' + IntToStr(Wiped) + ', rows after index=' + IntToStr(Total3) + ' (expected ' + IntToStr(Total) + ')');
  finally
    F.Free;
    Fx.Free;
  end;
end;

procedure TDLT4cs3DataflowFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3DataflowFactsTest.T1DataflowFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DataflowFactsCheck', [
    ID_TABLE,
    ID_ROWS,
    ID_TRIM_ARG,
    ID_TRIM_RES,
    ID_TRIM_TWO,
    ID_SINKPARAM,
    ID_VIALOCAL,
    ID_KILLED,
    ID_BRANCH_AB,
    ID_BRANCH_C,
    ID_LOOP,
    ID_LITERAL,
    ID_QUOTED,
    ID_NUMERIC,
    ID_WITHBODY,
    ID_EXITVALUE,
    ID_SELFINDEX,
    ID_FIELDW,
    ID_FIELDR,
    ID_GLOBALW,
    ID_GLOBALR,
    ID_OUTPARAM,
    ID_ARGOUT,
    ID_ARGVAL_POS,
    ID_ARGVAL_NEG,
    ID_ARGRTL_POS,
    ID_ARGRTL_NEG,
    ID_ARGUNRES,
    ID_ARGTRY_V,
    ID_ARGTRY_KNEG,
    ID_ARGTRY_KPOS,
    ID_LISTCARRIER,
    ID_SHELL_ARG,
    ID_SHELL_WRITE,
    ID_G5_WRITE,
    ID_G5_READ,
    ID_G5_SINK,
    ID_CWHILE_POS,
    ID_CWHILE_NEG,
    ID_CREPEAT_POS,
    ID_CREPEAT_NEG,
    ID_LAMBDA,
    ID_FALLBACK_NOTE,
    ID_FALLBACK_ROWS,
    ID_ROWCAP,
    ID_JOIN_DST,
    ID_JOIN_SRC,
    ID_REINDEX,
    ID_ORPHANS,
    ID_SCHEMA,
    ID_EXTRACTOR,
    ID_RESTAMP]);
  TDUnitX.RegisterTestFixture(TDLT4cs3DataflowFactsTest);

end.