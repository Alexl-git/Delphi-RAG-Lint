unit DLT.T3s9.V165Ext165Store;

/// <summary>Twin of run_v165_EXT165_STORE.ps1 (1.65 EXT165-STORE): storage / emit facts. X10: argout 'field' rows follow the extractor's own 'field' rows whatever the field's visibility (a unit with FImp / FPriv / FPubl / FPub, `F := P` and `Fill(F)` on each; the const-parameter Peek writes no row). X15: the resolve log line of the argout pass names unit-variable AND Self-field reads. PP (REQUEST EXT165-PP): include placeholders (DLINC) never reach the index (symbols, refs, data_flows, call_literal_args of tests\fixtures\v165\ext165-store\dlinc).</summary>
/// <remarks>20 runner checks -> 20 tests, 1:1 (ids = the runner's Check names): index x10, the FPriv positive control, X10 FImp / FPubl / FPub (extractor row + argout row, 6), the negative twin, 2 X15, the dlinc index and 8 PP checks. The runner reads `sql` as text; the twin reads `sql --json` and joins the cells of a row with a space, one row per line, which the runner's regular expressions accept unchanged. The runner's scratch folder is $env:TEMP\drag-lint-v165-ext165store-PID; the twin works in a scratch folder under the run root. Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_EXT165_STORE.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165Ext165StoreTest = class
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
    procedure T1Ext165StoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

const
  ID_X10_IX = 'index x10 exits 0';
  ID_X10_PC = 'X10 positive control: Fill(FPriv) (private) -> argout field row';
  ID_X10_NEG = 'X10 negative twin: Peek(FPriv) (const) adds no row -- exactly 4 argout field rows';
  ID_X15_EXISTS = 'X15 the log line exists (positive control)';
  ID_X15_NAMES = 'X15 the log line names unit-variable / Self-field reads';
  ID_PP_IX = 'PP index dlinc exits 0';
  ID_PP_SYM = 'PP no DLINC placeholder symbol (enum member after a comma)';
  ID_PP_ENUM = 'PP positive control: the real enum member clA stays';
  ID_PP_REF = 'PP no DLINC placeholder ref (argument after a comma)';
  ID_PP_FLOW = 'PP no data_flows row naming the placeholder';
  ID_PP_LIT = 'PP no call_literal_args row for the placeholder';
  ID_PP_FILL = 'PP no call_literal_args row for the 0 fill of Foo({$I two.inc}) (line 22)';
  ID_PP_FOO = 'PP positive control: Foo(7, ...) keeps its literal 7';
  ID_PP_BAR = 'PP positive control: Bar(0) keeps its real literal 0';
  FIELDS: array[0..2] of string = ('FImp', 'FPubl', 'FPub');
  ARGOUT_FIELD_ROWS = 4;
  X10_SRC = 'unit VisOut;'#10'interface'#10'type'#10'  TVis = class'#10'    FImp: Integer;'#10'  private'#10'    FPriv: Integer;'#10'  public'#10'    FPubl: Integer;'#10 +
    '  published'#10'    FPub: Integer;'#10'    procedure Run(P: Integer);'#10'  end;'#10'procedure Fill(var A: Integer);'#10'procedure Peek(const A: Integer);'#10 +
    'implementation'#10'procedure Fill(var A: Integer);'#10'begin'#10'  A := 1;'#10'end;'#10'procedure Peek(const A: Integer);'#10'begin'#10'end;'#10 +
    'procedure TVis.Run(P: Integer);'#10'begin'#10'  FImp := P;'#10'  FPriv := P;'#10'  FPubl := P;'#10'  FPub := P;'#10'  Fill(FImp);'#10'  Fill(FPriv);'#10 +
    '  Fill(FPubl);'#10'  Fill(FPub);'#10'  Peek(FPriv);'#10'end;'#10'end.'#10;

function IdExtractor(const pField: string): string;
begin
  Result:= 'X10 ' + pField + ': the extractor writes its ''field'' row (F := P)';
end;

function IdArgout(const pField: string): string;
begin
  Result:= 'X10 ' + pField + ': the argout pass writes its ''field'' row too (same field set)';
end;

/// <summary>The runners' Sql text: one row per line, cells joined by a space.</summary>
function SqlText(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  Result:= '';
  for var R: TArray<string> in TT9.SqlAll(pFx, pDb, pQuery).Rows do
    Result:= Result + (if Result = '' then '' else #10) + string.Join(' ', R);
end;

procedure TDLT3s9V165Ext165StoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9ext165store');
  try
    // ---- X10: argout field rows for every visibility ----
    Fx.Put('x10\VisOut.pas', X10_SRC);
    var X10Db: string:= Fx.P('x10.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('x10'), '--db', X10Db]);
    var IxRes: string:= Ix.Both;
    FRec.Add(ID_X10_IX, Ix.ExitCode = 0);
    var W: string:= SqlText(Fx, X10Db, 'select dst_name from data_flows where dst_kind = ''field'' and src_kind = ''param'' order by dst_name');
    var A: string:= SqlText(Fx, X10Db, 'select dst_name from data_flows where dst_kind = ''field'' and src_kind = ''argout'' and dst_index = 0 order by dst_name');
    FRec.Add(ID_X10_PC, C4Rx(A, '(?m)^FPriv\s*$'), A);
    for var F: string in FIELDS do
    begin
      FRec.Add(IdExtractor(F), C4Rx(W, '(?m)^' + F + '\s*$'), W);
      FRec.Add(IdArgout(F), C4Rx(A, '(?m)^' + F + '\s*$'), A);
    end;
    var N: string:= SqlText(Fx, X10Db, 'select count(*) from data_flows where dst_kind = ''field'' and src_kind = ''argout''');
    FRec.Add(ID_X10_NEG, C4Rx(N, '^\s*' + IntToStr(ARGOUT_FIELD_ROWS) + '\s*$'), N);
    // ---- X15: the argout log line counts field reads too ----
    var Line: string:= '';
    for var L: string in IxRes.Replace(#13#10, #10).Split([#10]) do
      if C4Rx(L, 'global arg-writes') then
        Line:= Line + (if Line = '' then '' else ' ') + L;
    FRec.Add(ID_X15_EXISTS, Line <> '', Line);
    FRec.Add(ID_X15_NAMES, C4Rx(Line, 'global arg-writes: \d+ of \d+ unit-variable / Self-field read\(s\)'), Line);
    // ---- PP filter: include placeholders never reach the index ----
    Fx.CopyFixture('tests\fixtures\v165\ext165-store\dlinc', 'dlinc');
    var PpDb: string:= Fx.P('dlinc.sqlite');
    FRec.Add(ID_PP_IX, TT3.Go(Fx, ['index', Fx.P('dlinc'), '--db', PpDb]).ExitCode = 0);
    var S: string:= SqlText(Fx, PpDb, 'select kind, name from symbols where name like ''DLINC%''');
    FRec.Add(ID_PP_SYM, S = '', S);
    var En: string:= SqlText(Fx, PpDb, 'select name from symbols where kind = ''enum_value'' order by name');
    FRec.Add(ID_PP_ENUM, C4Rx(En, '(?m)^clA\s*$'), En);
    var Rf: string:= SqlText(Fx, PpDb, 'select kind, name_text, start_line from refs where name_text like ''DLINC%''');
    FRec.Add(ID_PP_REF, Rf = '', Rf);
    var Fl: string:= SqlText(Fx, PpDb, 'select dst_kind, src_kind, src_name from data_flows where src_name like ''DLINC%'' or dst_name like ''DLINC%''');
    FRec.Add(ID_PP_FLOW, Fl = '', Fl);
    var Lit: string:= SqlText(Fx, PpDb, 'select call_line, arg_index, lit_kind, value from call_literal_args order by call_line, arg_index');
    FRec.Add(ID_PP_LIT, not C4Rx(Lit, 'DLINC'), Lit);
    FRec.Add(ID_PP_FILL, not C4Rx(Lit, '(?m)^22\s'), Lit);
    FRec.Add(ID_PP_FOO, C4Rx(Lit, '(?m)^21\s+0\s+number\s+7\s*$'), Lit);
    FRec.Add(ID_PP_BAR, C4Rx(Lit, '(?m)^25\s+0\s+number\s+0\s*$'), Lit);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165Ext165StoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165Ext165StoreTest.T1Ext165StoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [ID_X10_IX, ID_X10_PC];
  for var F: string in FIELDS do
    Result:= Result + [IdExtractor(F), IdArgout(F)];
  Result:= Result + [ID_X10_NEG, ID_X15_EXISTS, ID_X15_NAMES, ID_PP_IX, ID_PP_SYM, ID_PP_ENUM, ID_PP_REF, ID_PP_FLOW, ID_PP_LIT, ID_PP_FILL, ID_PP_FOO, ID_PP_BAR];
end;

initialization
  TC4Registry.Add('T1Ext165StoreCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s9V165Ext165StoreTest);

end.
