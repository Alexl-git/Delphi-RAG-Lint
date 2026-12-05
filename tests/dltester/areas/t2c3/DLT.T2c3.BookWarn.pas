unit DLT.T2c3.BookWarn;

/// <summary>Rules-book `#warn` and `#check-ref` directives: convert-validate line errors,
/// #warn expansion (one pass, absent property = no warning, absent {Prop} = empty), the
/// ref-path-like / ref-dangling findings across every .dfm of the project, the clean --apply
/// output (a #warn carries nothing), and a single ref-not-checked on an index without .dfm
/// property facts.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_book_warn.ps1 (26 of 28 checks -> 26 tests, same
/// expectations; fixtures areas\t2c3\fixtures\book_warn). NOT twinned: the 'V load checker' check and
/// 'L' (Delphi DfmLoadCheck driver, which spawns the compiler); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_book_warn.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@eee4 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3BookWarnTest = class
  strict private
    FWork: string;
    FNf: string;
    FDb: string;
    FR: TCARuns;
    FDfm: string;
    function Items(pRoot: TJSONValue; const pKind: string): TArray<TJSONValue>;
    function CountPath(const pKind, pPath: string): Integer;
    function Warnings: TArray<string>;
    function CountWarn(const pPattern: string): Integer;
  public
    /// <summary>Stages both trees, indexes them and runs every call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>P1: --print-parsed shows the new directives.</summary>
    [Test] procedure P1_PrintParsed;
    /// <summary>P2: the book validates.</summary>
    [Test] procedure P2_BookValidates;
    /// <summary>P3: exit 1 on a bad book.</summary>
    [Test] procedure P3_BadBookExit1;
    /// <summary>P4: a #warn path naming no member is a line error.</summary>
    [Test] procedure P4_WarnPathUnknown;
    /// <summary>P5: a placeholder naming no member is a line error.</summary>
    [Test] procedure P5_PlaceholderUnknown;
    /// <summary>P6: a malformed #warn is a line error.</summary>
    [Test] procedure P6_MalformedWarn;
    /// <summary>P7: a #check-ref ToPath naming no member is a line error.</summary>
    [Test] procedure P7_CheckRefToPath;
    /// <summary>P8: a malformed #check-ref is a line error.</summary>
    [Test] procedure P8_MalformedCheckRef;
    /// <summary>A0: dry run apply/1 JSON, ok.</summary>
    [Test] procedure A0_DryRunOk;
    /// <summary>W1: #warn with the property present fires with placeholders expanded.</summary>
    [Test] procedure W1_WarnPresentFires;
    /// <summary>W2: #warn with the property absent does not fire.</summary>
    [Test] procedure W2_WarnAbsentSilent;
    /// <summary>W3: an absent {Prop} expands to empty.</summary>
    [Test] procedure W3_AbsentPlaceholderEmpty;
    /// <summary>W4: a file-scope #warn applies once; one-pass expansion.</summary>
    [Test] procedure W4_FileScopeOnePass;
    /// <summary>W5: the book-warning item carries instance, path, value, text, rule_line.</summary>
    [Test] procedure W5_ItemFields;
    /// <summary>R1: a path-like value warns.</summary>
    [Test] procedure R1_PathLike;
    /// <summary>R2: a dangling name warns.</summary>
    [Test] procedure R2_Dangling;
    /// <summary>R3: positive control: a matching name in the same unit does not warn.</summary>
    [Test] procedure R3_SameUnitNoWarn;
    /// <summary>R4: a matching name in another unit does not warn, case-insensitively.</summary>
    [Test] procedure R4_OtherUnitNoWarn;
    /// <summary>R5: no ref-not-checked when the index has .dfm facts.</summary>
    [Test] procedure R5_NoNotCheckedWithFacts;
    /// <summary>A1: --apply exits 0.</summary>
    [Test] procedure A1_ApplyExit0;
    /// <summary>A2: a #warn carries nothing into the .dfm.</summary>
    [Test] procedure A2_WarnCarriesNothing;
    /// <summary>N0: the no-facts index was built.</summary>
    [Test] procedure N0_NoFactsIndex;
    /// <summary>N1: one ref-not-checked for a two-unit, four-instance run.</summary>
    [Test] procedure N1_OneNotChecked;
    /// <summary>N2: no ref-dangling guessed instead.</summary>
    [Test] procedure N2_NoDanglingGuessed;
    /// <summary>I: info --json: book_warn and check_ref capabilities are JSON true.</summary>
    [Test] procedure I_Capabilities;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'book_warn';

function TDLT2c3BookWarnTest.Items(pRoot: TJSONValue; const pKind: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var Arr: TJSONArray:= TCA.Node(pRoot, 'items') as TJSONArray;
  if Arr <> nil then
    for var E: TJSONValue in Arr do
      if TCA.Str(E, 'kind') = pKind then
        Result:= Result + [E];
end;

function TDLT2c3BookWarnTest.CountPath(const pKind, pPath: string): Integer;
begin
  Result:= 0;
  for var I: TJSONValue in Items(FR.J('A0'), pKind) do
    if TCA.Str(I, 'path') = pPath then
      Inc(Result);
end;

function TDLT2c3BookWarnTest.Warnings: TArray<string>;
begin
  Result:= TCA.Pluck(FR.J('A0'), 'warnings', '');
end;

function TDLT2c3BookWarnTest.CountWarn(const pPattern: string): Integer;
begin
  Result:= 0;
  for var W: string in Warnings do
    if TCA.Rx(W, pPattern) then
      Inc(Result);
end;

procedure TDLT2c3BookWarnTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-bookwarn');
  FNf:= TPath.Combine(FWork, 'nf');
  TDirectory.CreateDirectory(FNf);
  FR:= TCARuns.Create;
  for var D: string in [FWork, FNf] do
  begin
    TCA.PutAs(D, SET_NAME, 'v_LibS', 'LibS.pas');
    TCA.PutAs(D, SET_NAME, 'v_LibT', 'LibT.pas');
  end;
  TCA.Put(FWork, SET_NAME, ['WarnDM.pas', 'WarnDM.dfm', 'OtherDM.pas', 'OtherDM.dfm', 'bad.rules']);
  TCA.PutAs(FWork, SET_NAME, 'v_Book', 'warn.rules');
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  FR.Run('print', ['convert-validate', '--rules', TPath.Combine(FWork, 'warn.rules'), '--print-parsed'], FWork);
  FR.Run('val', ['convert-validate', '--rules', TPath.Combine(FWork, 'warn.rules'), '--from', 'LibS.TSrcTable', '--to',
    'LibT.TDstTable', '--db', FDb], FWork);
  FR.Run('bad', ['convert-validate', '--rules', TPath.Combine(FWork, 'bad.rules'), '--from', 'LibS.TSrcTable', '--to',
    'LibT.TDstTable', '--db', FDb], FWork);
  FR.Run('A0', ['convert-apply', '--unit', TPath.Combine(FWork, 'WarnDM.pas'), '--rules', TPath.Combine(FWork, 'warn.rules'),
    '--db', FDb, '--format', 'json'], FWork);
  FR.Run('A1', ['convert-apply', '--unit', TPath.Combine(FWork, 'WarnDM.pas'), '--rules', TPath.Combine(FWork, 'warn.rules'),
    '--db', FDb, '--apply', '--no-backup'], FWork);
  FDfm:= TCA.Text(TPath.Combine(FWork, 'WarnDM.dfm'));
  for var U: string in ['NfA', 'NfB'] do
  begin
    TCA.Write(TPath.Combine(FNf, U + '.pas'), 'unit ' + U + ';'#10#10'interface'#10#10'uses'#10'  System.Classes, LibS;'#10#10'type'#10 +
      '  T' + U + ' = class(TDataModule)'#10'    t1: TSrcTable;'#10'    t2: TSrcTable;'#10'  end;'#10#10'implementation'#10#10 +
      '{$R *.dfm}'#10#10'end.'#10);
    TCA.Write(TPath.Combine(FNf, U + '.dfm'), 'object ' + U + ': T' + U + #10'  object t1: TSrcTable'#10'  end'#10 +
      '  object t2: TSrcTable'#10'  end'#10'end'#10);
  end;
  TCA.Put(FNf, SET_NAME, ['nf.rules']);
  FR.Run('nfidx', ['index', FNf, '--db', TPath.Combine(FNf, 'nf.sqlite')], FWork);
  FR.Run('N1', ['convert-apply', '--unit', TPath.Combine(FNf, 'NfA.pas'), '--unit', TPath.Combine(FNf, 'NfB.pas'), '--rules',
    TPath.Combine(FNf, 'nf.rules'), '--db', TPath.Combine(FNf, 'nf.sqlite'), '--format', 'json'], FWork);
  FR.Run('info', ['info', '--json'], FWork);
end;

procedure TDLT2c3BookWarnTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3BookWarnTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3BookWarnTest.P1_PrintParsed;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('print'), 'line 8: warn IndexName "index <value> must exist'), FR.Out('print'));
end;

procedure TDLT2c3BookWarnTest.P2_BookValidates;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('val'), '(?m)^OK\r?$'), FR.Out('val'));
end;

procedure TDLT2c3BookWarnTest.P3_BadBookExit1;
begin
  Assert.AreEqual(1, FR.Code('bad'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.P4_WarnPathUnknown;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('bad'), 'line 2: warn FromPath not found in --from tree: NoSuchProp'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.P5_PlaceholderUnknown;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('bad'), 'line 3: warn placeholder \{NoSuchProp\} not found in --from tree'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.P6_MalformedWarn;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('bad'), 'line 4: #warn needs <FromPath> "<text>"') and
    TCA.Rx(FR.Out('bad'), 'line 5: #warn needs <FromPath> "<text>"'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.P7_CheckRefToPath;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('bad'), 'line 6: check-ref ToPath not found in --to tree: NoSuchTarget'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.P8_MalformedCheckRef;
begin
  Assert.IsTrue(TCA.Rx(FR.Out('bad'), 'line 7: #check-ref target "NotDotted" is not <Class>\.<Prop>') and
    TCA.Rx(FR.Out('bad'), 'line 8: #check-ref needs <ToPath>'), FR.Out('bad'));
end;

procedure TDLT2c3BookWarnTest.A0_DryRunOk;
begin
  Assert.IsNotNull(FR.J('A0'), FR.Out('A0'));
  Assert.AreEqual('true', TCA.Str(FR.J('A0'), 'ok'), FR.Out('A0'));
end;

procedure TDLT2c3BookWarnTest.W1_WarnPresentFires;
begin
  Assert.AreEqual(1, CountWarn('^line \d+: warning: tGood: index IX_A must exist on table Parts in the target database \(tGood\)$'),
    TCA.Join(Warnings, ' | '));
end;

procedure TDLT2c3BookWarnTest.W2_WarnAbsentSilent;
begin
  Assert.AreEqual(1, CountPath('book-warning', 'IndexName'), 'book-warning items for IndexName');
end;

procedure TDLT2c3BookWarnTest.W3_AbsentPlaceholderEmpty;
begin
  Assert.AreEqual(1, CountWarn(': tPath: table T2 idx \[\]$'), TCA.Join(Warnings, ' | '));
end;

procedure TDLT2c3BookWarnTest.W4_FileScopeOnePass;
begin
  Assert.AreEqual(1, CountWarn(': tGood: file-scope note on tGood: n1 <name> \{TableName\}$'), TCA.Join(Warnings, ' | '));
  Assert.AreEqual(1, CountPath('book-warning', 'Note'), 'book-warning items for Note');
end;

procedure TDLT2c3BookWarnTest.W5_ItemFields;
begin
  var It: TJSONValue:= nil;
  for var I: TJSONValue in Items(FR.J('A0'), 'book-warning') do
    if (It = nil) and (TCA.Str(I, 'instance') = 'tGood') and (TCA.Str(I, 'path') = 'IndexName') then
      It:= I;
  Assert.IsNotNull(It, 'tGood IndexName item');
  Assert.AreEqual('IX_A', TCA.Str(It, 'value'), 'value');
  Assert.AreEqual('8', TCA.Str(It, 'rule_line'), 'rule_line');
  Assert.IsTrue(TCA.Rx(TCA.Str(It, 'text'), 'index IX_A'), 'text');
  Assert.AreEqual('warnings', TCA.Str(It, 'field'), 'field');
end;

procedure TDLT2c3BookWarnTest.R1_PathLike;
begin
  var Pl: TArray<TJSONValue>:= Items(FR.J('A0'), 'ref-path-like');
  Assert.AreEqual(1, Integer(Length(Pl)), 'ref-path-like count');
  Assert.AreEqual('tPath', TCA.Str(Pl[0], 'instance'), 'instance');
  Assert.AreEqual('c:\micrnite\system', TCA.Str(Pl[0], 'value'), 'value');  // dl:ok hardcoded-absolute-path@2513 -- REVIEWED 2026-12-03 DTEST2c: fixture data: the path is test input, not a location this code opens
  Assert.AreEqual('line 11: warning: tPath: ConnectionName ''c:\micrnite\system'' looks like a file path, not a TSrcDb.DatabaseName / ' +
    'TDstConn.ConnectionName name (#check-ref line 10)', TCA.Str(Pl[0], 'text'), 'text');
end;

procedure TDLT2c3BookWarnTest.R2_Dangling;
begin
  var Dg: TArray<TJSONValue>:= Items(FR.J('A0'), 'ref-dangling');
  Assert.AreEqual(2, Integer(Length(Dg)), 'ref-dangling count');
  var N: Integer:= 0;
  for var I: TJSONValue in Dg do
    if (TCA.Str(I, 'instance') = 'tDang') and (TCA.Str(I, 'value') = 'Nowhere') and
      TCA.Rx(TCA.Str(I, 'text'), '^line \d+: warning: tDang: ConnectionName ''Nowhere'' matches no TSrcDb\.DatabaseName / ' +
        'TDstConn\.ConnectionName in the project''s \.dfm files -- the reference dangles unless it is defined outside the project''s ' +
        '\.dfm files \(e\.g\. a FireDAC connection definition\) \(#check-ref line 10\)$') then
      Inc(N);
  Assert.AreEqual(1, N, 'tDang item with the full text');
end;

procedure TDLT2c3BookWarnTest.R3_SameUnitNoWarn;
begin
  for var K: string in ['ref-path-like', 'ref-dangling'] do
    for var I: TJSONValue in Items(FR.J('A0'), K) do
      Assert.AreNotEqual('tGood', TCA.Str(I, 'instance'), 'tGood must not warn (' + K + ')');
end;

procedure TDLT2c3BookWarnTest.R4_OtherUnitNoWarn;
begin
  for var K: string in ['ref-path-like', 'ref-dangling'] do
    for var I: TJSONValue in Items(FR.J('A0'), K) do
      Assert.AreNotEqual('tOther', TCA.Str(I, 'instance'), 'tOther must not warn (' + K + ')');
end;

procedure TDLT2c3BookWarnTest.R5_NoNotCheckedWithFacts;
begin
  Assert.AreEqual(0, Integer(Length(Items(FR.J('A0'), 'ref-not-checked'))), 'ref-not-checked count');
end;

procedure TDLT2c3BookWarnTest.A1_ApplyExit0;
begin
  Assert.AreEqual(0, FR.Code('A1'), FR.Out('A1'));
end;

procedure TDLT2c3BookWarnTest.A2_WarnCarriesNothing;
begin
  Assert.IsFalse(TCA.Rx(FDfm, 'Note ='), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'IndexName = ''IX_A'''), FDfm);
  Assert.IsTrue(TCA.Rx(FDfm, 'ConnectionName = ''c:\\micrnite\\system'''), FDfm);
end;

procedure TDLT2c3BookWarnTest.N0_NoFactsIndex;
begin
  Assert.AreEqual(0, FR.Code('nfidx'), FR.Out('nfidx'));
  Assert.IsTrue(TFile.Exists(TPath.Combine(FNf, 'nf.sqlite')), 'nf.sqlite exists');
end;

procedure TDLT2c3BookWarnTest.N1_OneNotChecked;
begin
  var N: Integer:= 0;
  var Txt: string:= '';
  var Units: TJSONArray:= TCA.Node(FR.J('N1'), 'units') as TJSONArray;
  if Units <> nil then
    for var U: TJSONValue in Units do
      for var I: TJSONValue in Items(U, 'ref-not-checked') do
      begin
        Inc(N);
        Txt:= TCA.Str(I, 'text');
      end;
  Assert.AreEqual(1, N, 'ref-not-checked count: ' + FR.Out('N1'));
  Assert.AreEqual('line 3: warning: #check-ref not checked -- the project index holds no .dfm property facts (reindex it with this engine)',
    Txt, 'text');
end;

procedure TDLT2c3BookWarnTest.N2_NoDanglingGuessed;
begin
  var N: Integer:= 0;
  var Units: TJSONArray:= TCA.Node(FR.J('N1'), 'units') as TJSONArray;
  if Units <> nil then
    for var U: TJSONValue in Units do
      Inc(N, Length(Items(U, 'ref-dangling')));
  Assert.AreEqual(0, N, 'ref-dangling count');
end;

procedure TDLT2c3BookWarnTest.I_Capabilities;
begin
  var J: TJSONValue:= FR.J('info');
  Assert.IsNotNull(J, 'info --json parses');
  Assert.IsTrue(TCA.Node(J, 'capabilities.book_warn') is TJSONTrue, 'book_warn is JSON true');
  Assert.IsTrue(TCA.Node(J, 'capabilities.check_ref') is TJSONTrue, 'check_ref is JSON true');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3BookWarnTest);

end.
