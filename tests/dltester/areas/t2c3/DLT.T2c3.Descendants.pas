unit DLT.T2c3.Descendants;

/// <summary>`convert-apply` descendant warnings: when an ancestor form is converted, descendants[] lists
/// every descendant that still streams the converted component (.dfm re-open, code use, both; grandchildren
/// and inline frames included), skips unrelated forms and shadowing fields, is filtered by --only, is
/// per-unit in a batch, stays a warning under --apply, and is advertised in info --json.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_descendants.ps1 (28 of 29 checks -> 28 tests, same
/// expectations; fixtures areas\t2c3\fixtures\descendants). NOT twinned: LOAD1 (Delphi DfmLoadCheck driver,
/// spawns the compiler); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_descendants.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@f60f -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3DescendantsTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FBCode: string;
    FBShadow: string;
    FAncX, FAncY, FD1X, FGrX, FCoX, FYfY, FFrX, FHoX: Integer;
    FG2Dfm: string;
    function P(const pName: string): string;
    function LineOf(const pFile, pNeedle: string): Integer;
    procedure Run(const pKey: string; const pUnits: array of string; const pExtra: array of string);
    function Desc(pRoot: TJSONValue; const pUnit, pName: string): TArray<TJSONValue>;
    function DescCount(const pKey: string): Integer;
    function CountDescOf(const pKey: string; const pUnits: array of string): Integer;
    function BoundOf(pSql: TJSONValue; const pUnit: string): string;
  public
    /// <summary>Stages the fixtures, indexes and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>V2: CodeOnly's btnX ref is bound to the ancestor field.</summary>
    [Test] procedure V2_CodeOnlyBound;
    /// <summary>V3: Shadow's btnX ref is bound to its own field.</summary>
    [Test] procedure V3_ShadowBound;
    /// <summary>A1: AncForm dry run: ok, not refused, two converted.</summary>
    [Test] procedure A1_DryRun;
    /// <summary>A2: descendants[] holds exactly the four expected entries.</summary>
    [Test] procedure A2_FourDescendants;
    /// <summary>A3: each entry has exactly the keys unit,name,type,line,reason.</summary>
    [Test] procedure A3_Keys;
    /// <summary>A4: Desc1 re-opens btnX in its .dfm.</summary>
    [Test] procedure A4_Desc1;
    /// <summary>A5: grandchild Grand: reason both.</summary>
    [Test] procedure A5_Grand;
    /// <summary>A6: CodeOnly: reason code, line = first code reference.</summary>
    [Test] procedure A6_CodeOnly;
    /// <summary>A7: Other re-opens a different component: not reported.</summary>
    [Test] procedure A7_OtherNotReported;
    /// <summary>A7b: Shadow declares its own btnX: not reported.</summary>
    [Test] procedure A7b_ShadowNotReported;
    /// <summary>A7c: unrelated forms not reported.</summary>
    [Test] procedure A7c_UnrelatedNotReported;
    /// <summary>A7d: LocalUse's local btnX: not reported.</summary>
    [Test] procedure A7d_LocalUseNotReported;
    /// <summary>A7e: an unrelated class named TDesc1: not reported.</summary>
    [Test] procedure A7e_TwinNotReported;
    /// <summary>A8: warnings[] has the agreed text.</summary>
    [Test] procedure A8_WarningText;
    /// <summary>A9: items[] mirrors them as descendant-not-converted.</summary>
    [Test] procedure A9_ItemsMirror;
    /// <summary>A10: items.length = the sum of the six arrays.</summary>
    [Test] procedure A10_ItemsInvariant;
    /// <summary>B1: text mode prints the Desc1 warning line.</summary>
    [Test] procedure B1_TextMode;
    /// <summary>C1: --only btnX excludes YForm/btnY.</summary>
    [Test] procedure C1_OnlyBtnX;
    /// <summary>C2: --only btnY keeps only YForm/btnY.</summary>
    [Test] procedure C2_OnlyBtnY;
    /// <summary>D1: FrameA: HostForm reported via the inline frame.</summary>
    [Test] procedure D1_InlineFrame;
    /// <summary>D2: its warning names the frame .dfm line.</summary>
    [Test] procedure D2_FrameWarning;
    /// <summary>E1: Lonely: descendants[] present and empty.</summary>
    [Test] procedure E1_Lonely;
    /// <summary>E2: Lonely text mode: no descendant line.</summary>
    [Test] procedure E2_LonelyText;
    /// <summary>F1: batch: descendants[] per unit = 4 / 1 / 0.</summary>
    [Test] procedure F1_Batch;
    /// <summary>G1: --apply: still a warning, ancestor converted.</summary>
    [Test] procedure G1_Apply;
    /// <summary>G2: descendants are not edited.</summary>
    [Test] procedure G2_DescendantsUntouched;
    /// <summary>H1: info --json: descendant_warnings is JSON true.</summary>
    [Test] procedure H1_Capability;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'descendants';
  FILES: array[0..32] of string = ('LibA.pas', 'LibB.pas', 'AncForm.pas', 'AncForm.dfm', 'Desc1.pas', 'Desc1.dfm', 'Grand.pas',
    'Grand.dfm', 'CodeOnly.pas', 'CodeOnly.dfm', 'Other.pas', 'Other.dfm', 'YForm.pas', 'YForm.dfm', 'FrameA.pas', 'FrameA.dfm',
    'HostForm.pas', 'HostForm.dfm', 'Shadow.pas', 'Shadow.dfm', 'Stranger.pas', 'Stranger.dfm', 'ZFrame.pas', 'ZFrame.dfm',
    'ZHost.pas', 'ZHost.dfm', 'LocalUse.pas', 'LocalUse.dfm', 'OtherDesc1.pas', 'OtherDesc1.dfm', 'TwinHost.pas', 'TwinHost.dfm',
    'plain.rules');
  MORE_FILES: array[0..1] of string = ('Lonely.pas', 'Lonely.dfm');
  WARN_TAIL = ' -- convert it next (needs C8 N2)';

function TDLT2c3DescendantsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLT2c3DescendantsTest.LineOf(const pFile, pNeedle: string): Integer;
begin
  Result:= -1;
  var Ls: TArray<string>:= TFile.ReadAllLines(P(pFile));
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Trim = pNeedle then
      Exit(I + 1);
end;

procedure TDLT2c3DescendantsTest.Run(const pKey: string; const pUnits: array of string; const pExtra: array of string);
begin
  var Args: TArray<string>:= TCA.Conv(FWork, pUnits, ['--rules', P('plain.rules'), '--db', FDb]);
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

function TDLT2c3DescendantsTest.Desc(pRoot: TJSONValue; const pUnit, pName: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var Arr: TJSONArray:= TCA.Node(pRoot, 'descendants') as TJSONArray;
  if Arr <> nil then
    for var E: TJSONValue in Arr do
      if (TCA.Str(E, 'unit') = pUnit) and (TCA.Str(E, 'name') = pName) then
        Result:= Result + [E];
end;

function TDLT2c3DescendantsTest.DescCount(const pKey: string): Integer;
begin
  Result:= TCA.Count(FR.J(pKey), 'descendants');
end;

function TDLT2c3DescendantsTest.CountDescOf(const pKey: string; const pUnits: array of string): Integer;
begin
  Result:= 0;
  for var U: string in TCA.Pluck(FR.J(pKey), 'descendants', 'unit') do
    for var W: string in pUnits do
      if U = W then
        Inc(Result);
end;

function TDLT2c3DescendantsTest.BoundOf(pSql: TJSONValue; const pUnit: string): string;
begin
  Result:= '<no ref>';
  if pSql = nil then
    Exit('<no sql>');
  var Rows: TJSONArray:= TCA.Node(pSql, 'rows') as TJSONArray;
  if Rows <> nil then
    for var Row: TJSONValue in Rows do
      if SameText(TPath.GetFileName(TCA.Str(Row, '[0]')), pUnit + '.pas') then
        Exit(TCA.Str(Row, '[1]') + '|' + TCA.Str(Row, '[2]'));
end;

procedure TDLT2c3DescendantsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-descendants');
  FR:= TCARuns.Create;
  TCA.Put(FWork, SET_NAME, FILES);
  TCA.Put(FWork, SET_NAME, MORE_FILES);
  FDb:= P('fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  FR.Run('sql', ['sql', '--db', FDb, '--query', 'select f.path, r.symbol_id, s.qualified_name from refs r join files f on f.id = r.file_id ' +
    'left join symbols s on s.id = r.symbol_id where r.name_text = ''btnX'' and f.path like ''%.pas''', '--json'], FWork);
  FBCode:= BoundOf(FR.J('sql'), 'CodeOnly');
  FBShadow:= BoundOf(FR.J('sql'), 'Shadow');
  FAncX:= LineOf('AncForm.dfm', 'object btnX: TSrcA');
  FAncY:= LineOf('AncForm.dfm', 'object btnY: TSrcA');
  FD1X:= LineOf('Desc1.dfm', 'inherited btnX: TSrcA');
  FGrX:= LineOf('Grand.dfm', 'inherited btnX: TSrcA');
  FCoX:= LineOf('CodeOnly.pas', 'btnX.Caption := ''c'';');
  FYfY:= LineOf('YForm.dfm', 'inherited btnY: TSrcA');
  FFrX:= LineOf('FrameA.dfm', 'object fx: TSrcA');
  FHoX:= LineOf('HostForm.dfm', 'inherited fx: TSrcA');
  Run('A', ['AncForm.pas'], ['--format', 'json']);
  Run('B1', ['AncForm.pas'], []);
  Run('C1', ['AncForm.pas'], ['--only', 'btnX', '--format', 'json']);
  Run('C2', ['AncForm.pas'], ['--only', 'btnY', '--format', 'json']);
  Run('D', ['FrameA.pas'], ['--format', 'json']);
  Run('E1', ['Lonely.pas'], ['--format', 'json']);
  Run('E2', ['Lonely.pas'], []);
  Run('F1', ['AncForm.pas', 'FrameA.pas', 'Lonely.pas'], ['--format', 'json']);
  Run('G1', ['AncForm.pas'], ['--apply', '--no-backup', '--format', 'json']);
  FG2Dfm:= TCA.Text(P('Desc1.dfm'));
  FR.Run('H1', ['info', '--json'], FWork);
end;

procedure TDLT2c3DescendantsTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3DescendantsTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3DescendantsTest.V2_CodeOnlyBound;
begin
  Assert.IsTrue(TCA.Rx(FBCode, '^\d+\|AncForm\.TAncForm\.btnX$'), FBCode + ' -- ' + FR.Out('sql'));
end;

procedure TDLT2c3DescendantsTest.V3_ShadowBound;
begin
  Assert.IsTrue(TCA.Rx(FBShadow, '^\d+\|Shadow\.TShadow\.btnX$'), FBShadow + ' -- ' + FR.Out('sql'));
end;

procedure TDLT2c3DescendantsTest.A1_DryRun;
begin
  Assert.AreEqual(0, FR.Code('A'), FR.Out('A'));
  Assert.IsNotNull(FR.J('A'), 'json parses');
  Assert.AreEqual('true', TCA.Str(FR.J('A'), 'ok'), 'ok');
  Assert.AreEqual('false', TCA.Str(FR.J('A'), 'refused'), 'refused');
  Assert.AreEqual(2, TCA.Count(FR.J('A'), 'converted'), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A2_FourDescendants;
begin
  Assert.AreEqual(4, DescCount('A'), FR.Out('A'));  // dl:ok magic-literal@0a8e -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  Assert.AreEqual(1, Integer(Length(Desc(FR.J('A'), 'Desc1', 'btnX'))), 'Desc1/btnX');
  Assert.AreEqual(1, Integer(Length(Desc(FR.J('A'), 'Grand', 'btnX'))), 'Grand/btnX');
  Assert.AreEqual(1, Integer(Length(Desc(FR.J('A'), 'CodeOnly', 'btnX'))), 'CodeOnly/btnX');
  Assert.AreEqual(1, Integer(Length(Desc(FR.J('A'), 'YForm', 'btnY'))), 'YForm/btnY');
end;

procedure TDLT2c3DescendantsTest.A3_Keys;
begin
  var Keys: string:= '';
  var First: TJSONValue:= TCA.Node(FR.J('A'), 'descendants[0]');
  if First is TJSONObject then
    for var Pair: TJSONPair in TJSONObject(First) do
      Keys:= Keys + (if Keys = '' then '' else ',') + Pair.JsonString.Value;
  Assert.AreEqual('unit,name,type,line,reason', Keys, 'keys');
end;

procedure TDLT2c3DescendantsTest.A4_Desc1;
begin
  var D: TArray<TJSONValue>:= Desc(FR.J('A'), 'Desc1', 'btnX');
  Assert.AreEqual(1, Integer(Length(D)), 'count');
  Assert.AreEqual('TSrcA', TCA.Str(D[0], 'type'), 'type');
  Assert.AreEqual(IntToStr(FD1X), TCA.Str(D[0], 'line'), 'line');
  Assert.AreEqual('dfm', TCA.Str(D[0], 'reason'), 'reason');
end;

procedure TDLT2c3DescendantsTest.A5_Grand;
begin
  var D: TArray<TJSONValue>:= Desc(FR.J('A'), 'Grand', 'btnX');
  Assert.AreEqual(1, Integer(Length(D)), 'count');
  Assert.AreEqual(IntToStr(FGrX), TCA.Str(D[0], 'line'), 'line');
  Assert.AreEqual('both', TCA.Str(D[0], 'reason'), 'reason');
end;

procedure TDLT2c3DescendantsTest.A6_CodeOnly;  // dl:ok duplicate-code@d931 -- REVIEWED 2026-12-03 DTEST2c: scenario setup repeated per case as in the old runner
begin
  var D: TArray<TJSONValue>:= Desc(FR.J('A'), 'CodeOnly', 'btnX');
  Assert.AreEqual(1, Integer(Length(D)), 'count');
  Assert.AreEqual(IntToStr(FCoX), TCA.Str(D[0], 'line'), 'line');
  Assert.AreEqual('code', TCA.Str(D[0], 'reason'), 'reason');
end;

procedure TDLT2c3DescendantsTest.A7_OtherNotReported;
begin
  Assert.AreEqual(0, CountDescOf('A', ['Other']), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A7b_ShadowNotReported;
begin
  Assert.AreEqual(0, CountDescOf('A', ['Shadow']), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A7c_UnrelatedNotReported;
begin
  Assert.AreEqual(0, CountDescOf('A', ['Stranger', 'ZHost', 'ZFrame']), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A7d_LocalUseNotReported;
begin
  Assert.AreEqual(0, CountDescOf('A', ['LocalUse']), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A7e_TwinNotReported;
begin
  Assert.AreEqual(0, CountDescOf('A', ['TwinHost', 'OtherDesc1']), FR.Out('A'));
end;

procedure TDLT2c3DescendantsTest.A8_WarningText;
begin
  var W: TArray<string>:= nil;
  for var S: string in TCA.Pluck(FR.J('A'), 'warnings', '') do
    if TCA.Rx(S, '^line \d+: warning: descendant ') then
      W:= W + [S];
  Assert.AreEqual(4, Integer(Length(W)), TCA.Join(W, ' | '));  // dl:ok magic-literal@2707 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  Assert.IsTrue(TCA.Join(W, #10).Contains(Format('line %d: warning: descendant Desc1 still streams btnX as TSrcA%s', [FAncX, WARN_TAIL])),
    TCA.Join(W, ' | '));
  Assert.IsTrue(TCA.Join(W, #10).Contains(Format('line %d: warning: descendant YForm still streams btnY as TSrcA%s', [FAncY, WARN_TAIL])),
    TCA.Join(W, ' | '));
end;

procedure TDLT2c3DescendantsTest.A9_ItemsMirror;
begin
  var N: Integer:= 0;
  var Bad: Integer:= 0;
  var Y: Integer:= 0;
  var Arr: TJSONArray:= TCA.Node(FR.J('A'), 'items') as TJSONArray;
  if Arr <> nil then
    for var I: TJSONValue in Arr do
      if TCA.Str(I, 'kind') = 'descendant-not-converted' then
      begin
        Inc(N);
        if TCA.Str(I, 'field') <> 'warnings' then
          Inc(Bad);
        if TCA.Str(I, 'instance') = 'btnY' then
          Inc(Y);
      end;
  Assert.AreEqual(4, N, 'descendant-not-converted items');
  Assert.AreEqual(0, Bad, 'items whose field is not warnings');
  Assert.AreEqual(1, Y, 'items for btnY');
end;

procedure TDLT2c3DescendantsTest.A10_ItemsInvariant;
begin
  var J: TJSONValue:= FR.J('A');
  var Sum: Integer:= 0;
  for var K: string in ['converted', 'access_sites', 'creator_sites', 'todos', 'reemit_notes', 'warnings'] do
    Inc(Sum, TCA.Count(J, K));
  Assert.AreEqual(Sum, TCA.Count(J, 'items'), 'items vs sum of the six arrays');
end;

procedure TDLT2c3DescendantsTest.B1_TextMode;
begin
  Assert.AreEqual(0, FR.Code('B1'), FR.Out('B1'));
  Assert.IsTrue(TCA.Rx(FR.Out('B1'), Format('(?m)^\s*line %d: warning: descendant Desc1 still streams btnX as TSrcA -- convert it next \(needs C8 N2\)', [FAncX])),
    FR.Out('B1'));
end;

procedure TDLT2c3DescendantsTest.C1_OnlyBtnX;
begin
  Assert.AreEqual(0, FR.Code('C1'), FR.Out('C1'));
  Assert.AreEqual(3, DescCount('C1'), FR.Out('C1'));  // dl:ok magic-literal@c4e2 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  for var N: string in TCA.Pluck(FR.J('C1'), 'descendants', 'name') do
    Assert.AreEqual('btnX', N, 'descendant name under --only btnX');
end;

procedure TDLT2c3DescendantsTest.C2_OnlyBtnY;
begin
  Assert.AreEqual(0, FR.Code('C2'), FR.Out('C2'));
  Assert.AreEqual(1, DescCount('C2'), FR.Out('C2'));
  var D: TArray<TJSONValue>:= Desc(FR.J('C2'), 'YForm', 'btnY');
  Assert.AreEqual(1, Integer(Length(D)), 'YForm/btnY');
  Assert.AreEqual(IntToStr(FYfY), TCA.Str(D[0], 'line'), 'line');
end;

procedure TDLT2c3DescendantsTest.D1_InlineFrame;
begin
  Assert.AreEqual(0, FR.Code('D'), FR.Out('D'));
  var D: TArray<TJSONValue>:= Desc(FR.J('D'), 'HostForm', 'fx');
  Assert.AreEqual(1, Integer(Length(D)), 'HostForm/fx');
  Assert.AreEqual(IntToStr(FHoX), TCA.Str(D[0], 'line'), 'line');
  Assert.AreEqual('dfm', TCA.Str(D[0], 'reason'), 'reason');
  Assert.AreEqual(1, DescCount('D'), 'descendants count');
end;

procedure TDLT2c3DescendantsTest.D2_FrameWarning;
begin
  var Want: string:= Format('line %d: warning: descendant HostForm still streams fx as TSrcA%s', [FFrX, WARN_TAIL]);
  Assert.IsTrue(TCA.Join(TCA.Pluck(FR.J('D'), 'warnings', ''), #10).Contains(Want), TCA.Join(TCA.Pluck(FR.J('D'), 'warnings', ''), ' | '));
end;

procedure TDLT2c3DescendantsTest.E1_Lonely;
begin
  var J: TJSONValue:= FR.J('E1');
  Assert.AreEqual(0, FR.Code('E1'), FR.Out('E1'));
  Assert.IsNotNull(J, 'json parses');
  Assert.AreEqual(1, TCA.Count(J, 'converted'), 'converted');
  Assert.IsTrue(TCA.Node(J, 'descendants') is TJSONArray, 'descendants[] present');
  Assert.AreEqual(0, TCA.Count(J, 'descendants'), 'descendants empty');
  for var W: string in TCA.Pluck(J, 'warnings', '') do
    Assert.IsFalse(TCA.Rx(W, 'descendant'), 'no descendant warning: ' + W);
  for var K: string in TCA.Pluck(J, 'items', 'kind') do
    Assert.AreNotEqual('descendant-not-converted', K, 'no descendant item');
end;

procedure TDLT2c3DescendantsTest.E2_LonelyText;
begin
  Assert.AreEqual(0, FR.Code('E2'), FR.Out('E2'));
  Assert.IsFalse(TCA.Rx(FR.Out('E2'), 'warning: descendant'), FR.Out('E2'));
end;

procedure TDLT2c3DescendantsTest.F1_Batch;
begin
  var J: TJSONValue:= FR.J('F1');
  Assert.AreEqual(0, FR.Code('F1'), FR.Out('F1'));
  Assert.AreEqual('apply-batch/1', TCA.Str(J, 'schema'), 'schema');
  Assert.AreEqual(3, TCA.Count(J, 'units'), 'units');
  Assert.AreEqual(4, TCA.Count(J, 'units[0].descendants'), 'units[0]');
  Assert.AreEqual(1, TCA.Count(J, 'units[1].descendants'), 'units[1]');
  Assert.AreEqual('HostForm', TCA.Str(J, 'units[1].descendants[0].unit'), 'units[1] unit');
  Assert.IsTrue(TCA.Node(J, 'units[2].descendants') is TJSONArray, 'units[2].descendants present');
  Assert.AreEqual(0, TCA.Count(J, 'units[2].descendants'), 'units[2]');
end;

procedure TDLT2c3DescendantsTest.G1_Apply;
begin
  var J: TJSONValue:= FR.J('G1');
  Assert.AreEqual(0, FR.Code('G1'), FR.Out('G1'));
  Assert.AreEqual('true', TCA.Str(J, 'ok'), 'ok');
  Assert.AreEqual('false', TCA.Str(J, 'refused'), 'refused');
  Assert.AreEqual(4, DescCount('G1'), 'descendants');
  Assert.IsTrue(TCA.Rx(TCA.Text(P('AncForm.dfm')), 'object btnX: TDstB'), 'AncForm.dfm converted');
end;

procedure TDLT2c3DescendantsTest.G2_DescendantsUntouched;
begin
  Assert.IsTrue(TCA.Rx(FG2Dfm, 'inherited btnX: TSrcA'), FG2Dfm);
end;

procedure TDLT2c3DescendantsTest.H1_Capability;
begin
  Assert.IsNotNull(FR.J('H1'), 'info --json parses');
  Assert.IsTrue(TCA.Node(FR.J('H1'), 'capabilities.descendant_warnings') is TJSONTrue, 'descendant_warnings is JSON true');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3DescendantsTest);

end.
