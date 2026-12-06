unit DLT.T3s1.FoldFlow;

/// <summary>Twin of run_v163_FOLD_FLOW.ps1 (1.63 FOLD-FLOW): two data_flows emit facts. F1: a class-field SOURCE row (src_kind 'field') carries the position of the field read it came from (bare F or Self.F, through a local too), a unit-variable source keeps src_line 0, a 'ref' source keeps its own position, the LK-PROOF reader shape finds the field mention. F11: a qualified unit variable U.G and a class FIELD of Self passed to a var / out parameter get a 'global' / 'field' row (const parameter, another object's field and by-value write none; a re-index re-derives each row once). VU: `ask value-use` still says ONE row for a single read and "2 rows" for two reads.</summary>
/// <remarks>Same 24 checks as the runner (3 index checks, F1 x8, F11 x9, VU x4 -> 24 tests; check names carry no line:col numbers, which the fixtures fix anyway). Fixtures are the runner's here-strings, kept verbatim as tests\dltester\areas\t3s1\fixtures\foldflow_1..4.txt. The engine is SPAWNED (index, `sql` text tables, `index --force-reparse`, `ask value-use` with DRAGLINT_ASK_REPORT pointed at a missing script and --out-root in the scratch folder). Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_FOLD_FLOW.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FoldFlowTest = class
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
    procedure T1FoldFlowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

/// <summary>The runner's Sql: the text table of `sql --query`, loaded-banner / row-count / blank lines dropped, the two header lines skipped, joined with LF.</summary>
function SqlText(pFx: TC4Fx; const pDb, pQuery: string): string;
begin
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= TT3.Go(pFx, ['sql', '--db', pDb, '--query', pQuery]).Both;
    var Kept: TStringList:= TStringList.Create;
    try
      for var L: string in Ls do
        if not L.StartsWith('(loaded') and not L.Contains('row(s) in') and (L.Trim <> '') then
          Kept.Add(L);
      Result:= '';
      for var I: Integer:= 2 to Kept.Count - 1 do
        Result:= Result + (if I > 2 then #10 else '') + Kept[I];
    finally
      Kept.Free;
    end;
  finally
    Ls.Free;
  end;
end;

/// <summary>1-based line of the first fixture line holding the marker and the 1-based column of the token on it.</summary>
procedure PosOf(const pText, pMarker, pToken: string; out pLine, pCol: Integer);
begin
  pLine:= TT3.LineOfText(pText, pMarker);
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= pText;
    pCol:= Ls[pLine - 1].IndexOf(pToken) + 1;
  finally
    Ls.Free;
  end;
end;

/// <summary>Writes the files of one fixture folder, indexes it and records the exit-0 check.</summary>
function IndexDir(pFx: TC4Fx; pRec: TC4Rec; const pName: string; const pFiles: array of string; const pTexts: array of string): string;
begin
  for var I: Integer:= 0 to High(pFiles) do  // dl:ok index-possibly-out-of-range@71ab -- REVIEWED 2026-12-05 DTEST3: parallel arrays of equal length, index comes from a caller loop over the same constant array
    pFx.Put(pName + '\' + pFiles[I], pTexts[I]);
  Result:= pFx.P(pName + '.sqlite');
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pFx.P(pName), '--db', Result]);
  pRec.Add('index ' + pName + ' exits 0', R.ExitCode = 0, R.Both);
end;

/// <summary>Regex match with the line numbers and columns filled in.</summary>
function M(const pText, pFormat: string; const pArgs: array of const): Boolean;
begin
  Result:= C4Rx(pText, Format(pFormat, pArgs));
end;

procedure TDLT3s1FoldFlowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1foldflow');
  try
    // ---- F1: field source rows carry the read position ----
    var F1: string:= TT3.Fix('foldflow_1.txt');
    var X1: string:= IndexDir(Fx, FRec, 'f1', ['FfSrc.pas'], [F1]);
    var DL, DC, LL, LC, UL, UC, SL, SC, GL, GC, RL, RC: Integer;
    PosOf(F1, 'm-direct', 'FQuery', DL, DC);
    PosOf(F1, 'm-local', 'FName', LL, LC);
    PosOf(F1, 'm-use', 'Take', UL, UC);
    PosOf(F1, 'm-self', 'FName', SL, SC);
    PosOf(F1, 'm-global', 'GVal', GL, GC);
    PosOf(F1, 'm-ref', 'GetName', RL, RC);
    var R: string:= SqlText(Fx, X1, 'select dst_name, dst_line, src_kind, src_name, src_line, src_col, via_local from data_flows where dst_kind=''arg'' and coalesce(val_class,'''')='''' order by dst_line, src_kind');
    FRec.Add('F1 Use(FQuery) -> field source at the read position', M(R, '(?m)^Use\s+%d\s+field\s+FQuery\s+%d\s+%d\s+0\s*$', [DL, DL, DC]), R);
    FRec.Add('F1 S := FName; Take(S) -> field source at the READ position, via_local 1', M(R, '(?m)^Take\s+%d\s+field\s+FName\s+%d\s+%d\s+1\s*$', [UL, LL, LC]), R);
    FRec.Add('F1 Take(Self.FName) -> field source at FName position', M(R, '(?m)^Take\s+%d\s+field\s+FName\s+%d\s+%d\s+0\s*$', [SL, SL, SC]), R);
    FRec.Add('F1 no field source row keeps src_line 0', not C4Rx(R, '(?m)^\S+\s+\d+\s+field\s+\S+\s+0\s+0\s'), R);
    FRec.Add('F1 negative twin: Take(GVal) global source keeps src_line 0', M(R, '(?m)^Take\s+%d\s+global\s+GVal\s+0\s+0\s+0\s*$', [GL]), R);
    FRec.Add('F1 positive control: Take(GetName) ref source keeps its position', M(R, '(?m)^Take\s+%d\s+ref\s+GetName\s+%d\s+%d\s+0\s*$', [RL, RL, RC]), R);
    var Lk: string:= SqlText(Fx, X1, Format('select dst_kind, dst_name from data_flows where src_line = %d and src_name = ''FQuery'' collate nocase and dst_kind in (''write'',''arg'')', [DL]));
    FRec.Add('F1 LK-PROOF reader shape: src_line = mention line finds arg:Use for FQuery', C4Rx(Lk, '(?m)^arg\s+Use\s*$'), Lk);
    var LkOld: string:= SqlText(Fx, X1, Format('select dst_kind, dst_name from data_flows where (src_line = %d or (src_line = 0 and dst_line = %d)) and src_name = ''FQuery'' collate nocase and dst_kind in (''write'',''arg'')', [DL, DL]));
    FRec.Add('F1 LK-PROOF fallback shape (src_line = 0 OR ...) still finds it', C4Rx(LkOld, '(?m)^arg\s+Use\s*$'), LkOld);

    // ---- F11: argout of a qualified U.G and of a field ----
    var F11: string:= TT3.Fix('foldflow_3.txt');
    var X11: string:= IndexDir(Fx, FRec, 'f11', ['HbG.pas', 'HbOut2.pas'], [TT3.Fix('foldflow_2.txt'), F11]);
    var QQL, QQC, CQL, CQC, QBL, QBC, CBL, CBC, QFL, QFC, CFL, CFC, QSL, QSC, CSL, CSC, QIL, QIC, CIL, CIC, QCL, QCC, QOL, QOC: Integer;
    PosOf(F11, 'm-qual', 'GCount', QQL, QQC);
    PosOf(F11, 'm-qual', 'Fill', CQL, CQC);
    PosOf(F11, 'm-bare', 'GCount', QBL, QBC);
    PosOf(F11, 'm-bare', 'Fill', CBL, CBC);
    PosOf(F11, 'm-field', 'FCount', QFL, QFC);
    PosOf(F11, 'm-field', 'Fill', CFL, CFC);
    PosOf(F11, 'm-self', 'FAny', QSL, QSC);
    PosOf(F11, 'm-self', 'Fill', CSL, CSC);
    PosOf(F11, 'm-inh', 'FInh', QIL, QIC);
    PosOf(F11, 'm-inh', 'Fill', CIL, CIC);
    PosOf(F11, 'm-const', 'FCount', QCL, QCC);
    PosOf(F11, 'm-other', 'FCount', QOL, QOC);
    var G: string:= SqlText(Fx, X11, 'select dst_kind, dst_line, dst_col, dst_index, dst_name, src_index, src_line, src_col, src_name from data_flows where src_kind=''argout'' and dst_kind in (''global'',''field'') order by dst_line');
    FRec.Add('F11 positive control: Fill(GCount) bare -> global at position', M(G, '(?m)^global\s+%d\s+%d\s+0\s+GCount\s+0\s+%d\s+%d\s+Fill\s*$', [QBL, QBC, CBL, CBC]), G);
    FRec.Add('F11 Fill(HbG.GCount) qualified -> global GCount at position', M(G, '(?m)^global\s+%d\s+%d\s+0\s+GCount\s+0\s+%d\s+%d\s+Fill\s*$', [QQL, QQC, CQL, CQC]), G);
    FRec.Add('F11 Fill(FCount) -> field FCount at position <- argout 0 of Fill', M(G, '(?m)^field\s+%d\s+%d\s+0\s+FCount\s+0\s+%d\s+%d\s+Fill\s*$', [QFL, QFC, CFL, CFC]), G);
    FRec.Add('F11 Fill(Self.FAny) -> field FAny at position', M(G, '(?m)^field\s+%d\s+%d\s+0\s+FAny\s+0\s+%d\s+%d\s+Fill\s*$', [QSL, QSC, CSL, CSC]), G);
    FRec.Add('F11 Fill(FInh) (ancestor''s field) -> field FInh at position', M(G, '(?m)^field\s+%d\s+%d\s+0\s+FInh\s+0\s+%d\s+%d\s+Fill\s*$', [QIL, QIC, CIL, CIC]), G);
    FRec.Add('F11 negative twin: Peek(FCount) (const) writes no row', not M(G, '(?m)^\S+\s+%d\s', [QCL]), G);
    FRec.Add('F11 negative twin: Fill(B.FCount) (another object) writes no field row', not M(G, '(?m)^\S+\s+%d\s', [QOL]), G);
    var Own: string:= SqlText(Fx, X11, 'select count(*) from data_flows d join symbols s on s.id = d.owner_id where d.dst_kind=''field'' and d.src_kind=''argout'' and s.name=''TBar''');
    FRec.Add('F11 the field rows carry the owning class TBar (owner_id)', C4Rx(Own, '^\s*3\s*$'), Own);
    TT3.Go(Fx, ['index', Fx.P('f11'), '--db', X11, '--force-reparse']);
    var N: string:= SqlText(Fx, X11, 'select count(*) from data_flows where src_kind=''argout'' and dst_kind in (''global'',''field'') and dst_index >= 0');
    FRec.Add('F11 a re-index re-derives the rows once (5, not 10)', C4Rx(N, '^\s*5\s*$'), N);

    // ---- VU pin: value-use through a field-source hop ----
    var Vu: string:= TT3.Fix('foldflow_4.txt');
    var Xv: string:= IndexDir(Fx, FRec, 'vu', ['FfUse.pas'], [Vu]);
    var LO, LT, Dummy: Integer;
    PosOf(Vu, 'm-once', 'FV', LO, Dummy);
    PosOf(Vu, 'm-twice', 'FV', LT, Dummy);
    var AskOut: string:= Fx.P('vu-ask');
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(Fx.P('no-such-Ask-Report.ps1')));
    var Ask: TDLProcResult;
    try
      Ask:= TT3.Go(Fx, ['ask', 'value-use', '--target', 'FfUse.TFoo.FV', '--db', Xv, '--plain', '--out-root', AskOut]);
    finally
      SetEnvironmentVariable('DRAGLINT_ASK_REPORT', nil);
    end;
    FRec.Add('VU value-use exits 0', Ask.ExitCode = 0, Ask.Both);
    var Metas: TArray<string>:= (if TDirectory.Exists(AskOut) then TDirectory.GetFiles(AskOut, 'meta.json', TSearchOption.soAllDirectories) else nil);
    var Rows, Step1: Integer;
    Rows:= -1;
    Step1:= -1;
    var Dot: string:= '';
    if Length(Metas) > 0 then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Metas[0]));
      try
        if (J <> nil) and (J.FindValue('emitter') <> nil) then
        begin
          Rows:= C4Int(J, 'emitter.Rows');
          Step1:= C4Int(J, 'emitter.Step1');
        end;
      finally
        J.Free;
      end;
      Dot:= TFile.ReadAllText(TPath.Combine(ExtractFileDir(Metas[0]), 'graph.dot'));
    end;
    FRec.Add('VU two hops, one per routine (Rows=2, Step1=2)', (Rows = 2) and (Step1 = 2), 'Rows=' + IntToStr(Rows) + ' Step1=' + IntToStr(Step1));
    var Once: string:= TRegEx.Match(Dot, Format('TITLE="Take\(S\) -- FfUse\.pas:%d -- [^"]*"', [LO]), [roIgnoreCase]).Value;
    var Twice: string:= TRegEx.Match(Dot, Format('TITLE="Take\(S\) -- FfUse\.pas:%d -- [^"]*"', [LT]), [roIgnoreCase]).Value;
    FRec.Add('VU a single read is ONE row: no duplicate from the two HopSql arms', (Once <> '') and not C4Rx(Once, '\d+ rows'), Once);
    FRec.Add('VU positive control: two reads say 2 rows', C4Rx(Twice, ', 2 rows'), Twice);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FoldFlowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FoldFlowTest.T1FoldFlowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FoldFlowCheck', ['index f1 exits 0', 'F1 Use(FQuery) -> field source at the read position', 'F1 S := FName; Take(S) -> field source at the READ position, via_local 1',
    'F1 Take(Self.FName) -> field source at FName position', 'F1 no field source row keeps src_line 0', 'F1 negative twin: Take(GVal) global source keeps src_line 0',
    'F1 positive control: Take(GetName) ref source keeps its position', 'F1 LK-PROOF reader shape: src_line = mention line finds arg:Use for FQuery',
    'F1 LK-PROOF fallback shape (src_line = 0 OR ...) still finds it', 'index f11 exits 0', 'F11 positive control: Fill(GCount) bare -> global at position',
    'F11 Fill(HbG.GCount) qualified -> global GCount at position', 'F11 Fill(FCount) -> field FCount at position <- argout 0 of Fill', 'F11 Fill(Self.FAny) -> field FAny at position',
    'F11 Fill(FInh) (ancestor''s field) -> field FInh at position', 'F11 negative twin: Peek(FCount) (const) writes no row', 'F11 negative twin: Fill(B.FCount) (another object) writes no field row',
    'F11 the field rows carry the owning class TBar (owner_id)', 'F11 a re-index re-derives the rows once (5, not 10)', 'index vu exits 0', 'VU value-use exits 0',
    'VU two hops, one per routine (Rows=2, Step1=2)', 'VU a single read is ONE row: no duplicate from the two HopSql arms', 'VU positive control: two reads say 2 rows']);
  TDUnitX.RegisterTestFixture(TDLT3s1FoldFlowTest);

end.
