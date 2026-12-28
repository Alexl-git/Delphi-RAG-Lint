unit DLT.V240meta24.Notices;

/// <summary>2.4 META24 (owner finding D4): the engine's own notices were rows of the findings JSON and were counted as
/// findings (FPMEAS judged 20 of 20 rule-skipped-budget rows "true"). A notice now leaves the findings array: stdout --json
/// holds findings only; the notices go to the file named by --notices-file (same row shape plus "kind":"notice"), one stderr
/// summary line and, for SARIF, toolExecutionNotifications. --notices-in-findings is the one-release escape hatch that
/// restores the 2.3 shape. Also two message fixes: circular-uses names the cycle (never a source line); instability says
/// "nothing depends on it" only when Ca = 0.</summary>
/// <remarks>RED on v2.3.0: every test but the positive controls fails for the right reason (the notice row is in the findings
/// array; --notices-file is an unknown flag; the instability message is unconditional). Written, not compiled (no compiler
/// during wave 0-D). Category v240meta24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Notices out of the findings array, end to end through the engine.</summary>
  [TestFixture]
  [Category('v240meta24')]
  TDLV240Meta24NoticesTest = class
  strict private
    FFx: TC4Fx;
    FMode: string; { how the tester starts the engine; put back after each test }
    function NoticeRules: TArray<string>;
    function Json(const pArgs: array of string): string;
    function RulesIn(const pJsonArray: string): TArray<string>;
    function NoticeKinds(const pNoticesFile: string): TArray<string>;
    procedure PutBudgetProject;
    procedure PutVendorProject;
    procedure PutCycleProject;
    procedure PutInstabilityProject;
    function FindingMessage(const pJson, pRule: string): string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint-edges: lint-all --dl-only --json has no notice rule in the array; the notices file holds the lint-edges
    /// row with kind notice and its "edges" object; positive control: --notices-in-findings puts the row back.</summary>
    [Test] procedure N1_LintEdgesLeavesTheArray;
    /// <summary>rule-skipped-budget (one rule over its budget): its row is no finding: marked kind notice in the array
    /// (2.8: the array is incomplete without it), and the notices file holds one per skipped file; positive control as N1.</summary>
    [Test] procedure N2_RuleSkippedBudgetLeavesTheArray;
    /// <summary>third-party-skipped (a vendor folder the project compiles): out of the array, in the notices file with its
    /// files_skipped; positive control as N1.</summary>
    [Test] procedure N3_ThirdPartySkippedLeavesTheArray;
    /// <summary>A notice takes no part in --fail-on, the exit code or the summary count: with --fail-on info a project whose only
    /// row was rule-skipped-budget has 0 findings and exits 2, incomplete (2.8; 2.3: 1, 2.4: 0); the stderr summary line names the notices ("notices: N").</summary>
    [Test] procedure N4_NoticeIsNotCountedNorFailsTheRun;
    /// <summary>--format sarif: no result of a notice rule; the notices sit in runs[0].invocations[0].toolExecutionNotifications
    /// (level note, descriptor id = the notice rule).</summary>
    [Test] procedure N5_SarifCarriesNoticesAsNotifications;
    /// <summary>A baseline written with a notice in play holds no notice fingerprint, and the same run compared against it
    /// has no new finding (exit 2, because the run is incomplete; 1 would be a finding).</summary>
    [Test] procedure N6_BaselineHoldsNoNoticeFingerprint;
    /// <summary>Every notice row of the notices file carries "kind":"notice" and a rule from the registry; a finding row never
    /// carries a kind (the finding shape is unchanged).</summary>
    [Test] procedure N7_KindFieldOnlyOnNotices;
    /// <summary>The rules --json catalog marks a run notice with notice true and every finding rule with notice false (2.4 META24B).</summary>
    [Test] procedure N8_RulesJsonCarriesNoticeFlag;
    /// <summary>The stale-index outcome of lint-all is a notice: in the notices file with kind notice, not in the findings array (2.4 META24B).</summary>
    [Test] procedure N9_StaleIndexIsANotice;
    /// <summary>circular-uses: a plain cycle and a cycle whose uses line sits in an include file both give a message that
    /// starts "Circular unit dependency among" and names both units; no message of the rule is a source line.</summary>
    [Test] procedure M1_CircularUsesMessageNamesTheCycle;
    /// <summary>instability: with Ca = 1 the message does not say "nothing depends on it" and names Ca; with Ca = 0 it does
    /// (positive control); the configured threshold is printed.</summary>
    [Test] procedure M2_InstabilityMessageFollowsCa;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections;

const
  LF = #13#10;
  DB = '_D-RAG\M.sqlite';
  NOTICES = 'notices.json';
  BUDGET_CFG = '{ "rule_time_budget_ms": 300 }';
  { 2.10: the budget is processor time, which Windows counts in steps of 16 ms: a budget of 1 ms was a matter of luck in a small file }
  WORK_ENV  = 'DRAGLINT_TEST_RULE_WORK_MS';
  WORK_RULE = 'writeln-in-gui-app=400';
  MODE_ENV  = 'DLTESTER_ENGINE_MODE'; { the engine reads WORK_ENV when it starts, so these tests start the program }
  GEN_CALLS = 1500;
  STALE_SHIFT_S = 30; { seconds the edited unit's mtime moves on, so the index reads stale }
  CYCLE_PREFIX = 'Circular unit dependency among';
  THRESHOLD_CFG = '{ "thresholds": { "instability": 50 } }';
  SHOWN = 600;

procedure TDLV240Meta24NoticesTest.Setup;
begin
  FFx:= TC4Fx.Create('v240-meta24');
  FMode:= GetEnvironmentVariable(MODE_ENV);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
end;

procedure TDLV240Meta24NoticesTest.TearDown;
begin
  SetEnvironmentVariable(WORK_ENV, nil);
  SetEnvironmentVariable(MODE_ENV, if FMode = '' then nil else PChar(FMode));
  FreeAndNil(FFx);
end;

{ The registry the engine keeps (DRagLint.Core.Notices.NOTICE_RULE_IDS); mirrored here on purpose so a registry edit fails a test. }
function TDLV240Meta24NoticesTest.NoticeRules: TArray<string>;
begin
  Result:= ['rule-skipped-budget', 'third-party-skipped', 'shared-unit-checks-withheld', 'lint-edges', 'library-rules-not-run',
    'own-roots-malformed'];
end;

{ stdout (or the --output file) of a lint-all --json run over the scratch project; pArgs goes after the fixed ones. }
function TDLV240Meta24NoticesTest.Json(const pArgs: array of string): string;
begin
  var Report: string:= FFx.P('report.json');
  if TFile.Exists(Report) then TFile.Delete(Report);
  var A: TArray<string>:= ['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--json', '--output', Report];
  for var X: string in pArgs do A:= A + [X];
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(A).Out.Trim;
  finally
    FFx.OutOnly:= False;
  end;
  if (Result = '') and TFile.Exists(Report) then Result:= TFile.ReadAllText(Report);
end;

function TDLV240Meta24NoticesTest.RulesIn(const pJsonArray: string): TArray<string>;
begin
  Result:= nil;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJsonArray);
  try
    Assert.IsTrue(V is TJSONArray, 'a JSON array: ' + Copy(pJsonArray, 1, SHOWN));
    for var E: TJSONValue in TJSONArray(V) do
      if E is TJSONObject then Result:= Result + [TJSONObject(E).GetValue<string>('rule', '')];
  finally
    V.Free;
  end;
end;

{ The "kind" of every row of a notices file (a row without one reads as ''). }
function TDLV240Meta24NoticesTest.NoticeKinds(const pNoticesFile: string): TArray<string>;
begin
  Result:= nil;
  Assert.IsTrue(TFile.Exists(pNoticesFile), 'the notices file was written: ' + pNoticesFile);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pNoticesFile));
  try
    Assert.IsTrue(V is TJSONArray, 'the notices file is a JSON array');
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + [TJSONObject(E).GetValue<string>('kind', '')];
  finally
    V.Free;
  end;
end;

function TDLV240Meta24NoticesTest.FindingMessage(const pJson, pRule: string): string;
begin
  Result:= '';
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(V is TJSONArray, 'a JSON array');
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = pRule) then
        Result:= Result + TJSONObject(E).GetValue<string>('message', '') + LF;
  finally
    V.Free;
  end;
end;

{ One rule works longer than its budget on every file, so each file has a rule-skipped-budget row. }
procedure TDLV240Meta24NoticesTest.PutBudgetProject;
begin
  var Src: TStringBuilder:= TStringBuilder.Create;
  try
    Src.Append('unit GenBig;' + LF + 'interface' + LF + 'function Big(I: Integer): Integer;' + LF + 'implementation' + LF +
      'function Big(I: Integer): Integer;' + LF + 'begin' + LF + '  Result := 0;' + LF);
    for var K: Integer:= 1 to GEN_CALLS do Src.Append('  Result := Result + I;' + LF);
    Src.Append('end;' + LF + 'end.' + LF);
    FFx.Put('GenBig.pas', Src.ToString);
  finally
    Src.Free;
  end;
  FFx.Put('M.dpr', 'program M;' + LF + 'uses' + LF + '  GenBig in ''GenBig.pas'';' + LF + 'begin' + LF + '  Big(1);' + LF + 'end.' + LF);
  FFx.Put('cfg.json', BUDGET_CFG);
  SetEnvironmentVariable(WORK_ENV, WORK_RULE);
  SetEnvironmentVariable(MODE_ENV, 'exe');
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('M.dpr'), '--db', FFx.P(DB), '--library-db', 'none']).Code, 'index');
end;

{ T2i1's vendor folder: UVend is compiled by the project and skipped by the own-code filter (third-party-skipped). }
procedure TDLV240Meta24NoticesTest.PutVendorProject;
const
  OWN = 'unit %s;' + LF + 'interface' + LF + 'procedure Do%s;' + LF + 'implementation' + LF + 'procedure Do%s;' + LF + 'var' + LF +
    '  Idle: Integer;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF;
begin
  FFx.Put('UApp.pas', Format(OWN, ['UApp', 'UApp', 'UApp']));
  FFx.Put('vendor\UVend.pas', Format(OWN, ['UVend', 'UVend', 'UVend']));
  FFx.Put('cfg.json', '{ "vendored_folders": ["vendor"] }');
  FFx.Put('M.dpr', 'program M;' + LF + 'uses' + LF + '  UApp in ''UApp.pas'',' + LF + '  UVend in ''vendor\UVend.pas'';' + LF +
    'begin' + LF + 'end.' + LF);
  { 2.10: a unit that a .dpr without a .dproj names with a path is own, in a vendored folder too }
  FFx.Put('M.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>M.dpr</MainSource></PropertyGroup></Project>' + LF);
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('M.dpr'), '--db', FFx.P(DB), '--library-db', 'none']).Code, 'index');
end;

{ Plain cycle UA <-> UB (interface uses) and a second cycle UC <-> UD whose uses line sits in an include file. }
procedure TDLV240Meta24NoticesTest.PutCycleProject;
begin
  FFx.Put('UA.pas', 'unit UA;' + LF + 'interface' + LF + 'uses UB;' + LF + 'procedure A;' + LF + 'implementation' + LF + 'procedure A;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  FFx.Put('UB.pas', 'unit UB;' + LF + 'interface' + LF + 'uses UA;' + LF + 'procedure B;' + LF + 'implementation' + LF + 'procedure B;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  FFx.Put('CycleUses.inc', 'uses UD;' + LF);
  FFx.Put('UC.pas', 'unit UC;' + LF + 'interface' + LF + '{$I CycleUses.inc}' + LF + 'procedure C;' + LF + 'implementation' + LF + 'procedure C;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  FFx.Put('UD.pas', 'unit UD;' + LF + 'interface' + LF + 'uses UC;' + LF + 'procedure D;' + LF + 'implementation' + LF + 'procedure D;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  { the corpus shape (a cycle whose uses clause spans lines, one name per line): the finding row's snippet then holds source text with a line break, its MESSAGE is still the cycle }
  FFx.Put('UE.pas', 'unit UE;' + LF + 'interface' + LF + 'uses' + LF + '  SysUtils,' + LF + '  UF;' + LF + 'procedure E;' + LF + 'implementation' + LF + 'procedure E;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  FFx.Put('UF.pas', 'unit UF;' + LF + 'interface' + LF + 'uses' + LF + '  Classes,' + LF + '  UE;' + LF + 'procedure F;' + LF + 'implementation' + LF + 'procedure F;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  FFx.Put('M.dpr', 'program M;' + LF + 'uses' + LF + '  UA in ''UA.pas'',' + LF + '  UB in ''UB.pas'',' + LF + '  UC in ''UC.pas'',' + LF + '  UD in ''UD.pas'',' + LF + '  UE in ''UE.pas'',' + LF + '  UF in ''UF.pas'';' + LF + 'begin' + LF + 'end.' + LF);
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('M.dpr'), '--db', FFx.P(DB), '--library-db', 'none']).Code, 'index');
end;

{ TLeaf has six efferent class dependencies (fields); TUser references TLeaf (Ca = 1); TLone has the same six and nobody
  references it (Ca = 0, the positive control). Threshold 50 % so both are over it. }
procedure TDLV240Meta24NoticesTest.PutInstabilityProject;
const
  DEP = 'TD1 = class end; TD2 = class end; TD3 = class end; TD4 = class end; TD5 = class end; TD6 = class end;' + LF;
  FLD = '    F1: TD1; F2: TD2; F3: TD3; F4: TD4; F5: TD5; F6: TD6;' + LF;
begin
  FFx.Put('UInst.pas', 'unit UInst;' + LF + 'interface' + LF + 'type' + LF + '  ' + DEP +
    '  TLeaf = class' + LF + '  private' + LF + FLD + '  end;' + LF +
    '  TLone = class' + LF + '  private' + LF + FLD + '  end;' + LF +
    '  TUser = class' + LF + '  private' + LF + '    FLeaf: TLeaf;' + LF + '  end;' + LF + 'implementation' + LF + 'end.' + LF);
  FFx.Put('M.dpr', 'program M;' + LF + 'uses' + LF + '  UInst in ''UInst.pas'';' + LF + 'begin' + LF + 'end.' + LF);
  FFx.Put('cfg.json', THRESHOLD_CFG);
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('M.dpr'), '--db', FFx.P(DB), '--library-db', 'none']).Code, 'index');
end;

procedure TDLV240Meta24NoticesTest.N1_LintEdgesLeavesTheArray;
begin
  PutVendorProject;
  var Doc: string:= Json(['--dl-only', '--notices-file', FFx.P(NOTICES)]);
  for var R: string in RulesIn(Doc) do
    Assert.IsFalse(TArray.Contains<string>(NoticeRules, R), 'a notice rule in the findings array: ' + R);
  Assert.IsTrue(TFile.ReadAllText(FFx.P(NOTICES)).Contains('"lint-edges"'), 'lint-edges is in the notices file');
  Assert.IsTrue(TFile.ReadAllText(FFx.P(NOTICES)).Contains('"edges"'), 'its edges object survives');
  // positive control: the 2.3 shape is one flag away, so the row exists and the test above can fail
  var Legacy: string:= Json(['--dl-only', '--notices-in-findings']);
  Assert.IsTrue(TArray.Contains<string>(RulesIn(Legacy), 'lint-edges'), 'control: --notices-in-findings restores the row');
end;

procedure TDLV240Meta24NoticesTest.N2_RuleSkippedBudgetLeavesTheArray;
begin
  PutBudgetProject;
  var Doc: string:= Json(['--config', FFx.P('cfg.json'), '--notices-file', FFx.P(NOTICES)]);
  Assert.IsTrue(Doc.Contains('"kind"'), 'marked as a notice: ' + Copy(Doc, 1, SHOWN));
  Assert.IsTrue(TFile.ReadAllText(FFx.P(NOTICES)).Contains('"rule-skipped-budget"'), 'one notice for the skipped file');
  var Legacy: string:= Json(['--config', FFx.P('cfg.json'), '--notices-in-findings']);
  var Skips: Integer:= 0;
  for var R: string in RulesIn(Legacy) do
    if R = 'rule-skipped-budget' then Inc(Skips);
  var Rows: Integer:= 0;
  for var R: string in RulesIn(Doc) do
    if R = 'rule-skipped-budget' then Inc(Rows);
  Assert.AreEqual(Skips, Rows, 'one row per skipped file in both shapes');
  Assert.IsTrue(Skips > 0, 'control: the budget really skipped a rule (else this test proves nothing)');
end;

procedure TDLV240Meta24NoticesTest.N3_ThirdPartySkippedLeavesTheArray;
begin
  PutVendorProject;
  var Doc: string:= Json(['--project', FFx.P('M.dpr'), '--config', FFx.P('cfg.json'), '--notices-file', FFx.P(NOTICES)]);
  Assert.IsFalse(TArray.Contains<string>(RulesIn(Doc), 'third-party-skipped'), 'not a finding: ' + Copy(Doc, 1, SHOWN));
  Assert.IsTrue(TFile.ReadAllText(FFx.P(NOTICES)).Contains('"files_skipped"'), 'the notice keeps its files_skipped count');
  var Legacy: string:= Json(['--project', FFx.P('M.dpr'), '--config', FFx.P('cfg.json'), '--notices-in-findings']);
  Assert.IsTrue(TArray.Contains<string>(RulesIn(Legacy), 'third-party-skipped'), 'control: the row exists in the 2.3 shape');
end;

procedure TDLV240Meta24NoticesTest.N4_NoticeIsNotCountedNorFailsTheRun;
begin
  PutBudgetProject;
  var Quiet: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--config', FFx.P('cfg.json'),
    '--rule', 'rule-skipped-budget', '--fail-on', 'info', '--output', FFx.P('r.txt')]);
  Assert.AreEqual(2, Quiet.Code, 'only a notice was made: no finding (1), but incomplete; '
     + Copy(Quiet.Out, 1, SHOWN));
  Assert.IsTrue(Quiet.Out.Contains('notices: '), 'stderr names the notices: ' + Copy(Quiet.Out, 1, SHOWN));
end;

procedure TDLV240Meta24NoticesTest.N5_SarifCarriesNoticesAsNotifications;
begin
  PutBudgetProject;
  FFx.OutOnly:= True;
  var Doc: string;
  try
    Doc:= FFx.Run(['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--config', FFx.P('cfg.json'), '--format', 'sarif']).Out;
  finally
    FFx.OutOnly:= False;
  end;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Doc);
  try
    Assert.IsNotNull(V, 'SARIF parses');
    var Results: TJSONArray:= V.GetValue<TJSONArray>('runs[0].results');
    for var E: TJSONValue in Results do
      Assert.AreNotEqual('rule-skipped-budget', E.GetValue<string>('ruleId', ''), 'a notice is no SARIF result');
    var Notes: TJSONArray:= V.GetValue<TJSONArray>('runs[0].invocations[0].toolExecutionNotifications');
    Assert.IsTrue(Notes.Count > 0, 'the notice is a toolExecutionNotification');
    Assert.AreEqual('note', Notes.Items[0].GetValue<string>('level', ''), 'level note');
  finally
    V.Free;
  end;
end;

procedure TDLV240Meta24NoticesTest.N6_BaselineHoldsNoNoticeFingerprint;
begin
  PutBudgetProject;
  var W: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--config', FFx.P('cfg.json'),
    '--write-baseline', FFx.P('base.json'), '--output', FFx.P('r.txt')]);
  Assert.IsTrue(TFile.Exists(FFx.P('base.json')), 'baseline written; ' + Copy(W.Out, 1, SHOWN));
  Assert.IsFalse(TFile.ReadAllText(FFx.P('base.json')).Contains('rule-skipped-budget'), 'no notice fingerprint');
  var C: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P(DB), '--library-db', 'none', '--config', FFx.P('cfg.json'),
    '--baseline', FFx.P('base.json'), '--fail-on', 'info', '--output', FFx.P('r2.txt')]);
  Assert.AreEqual(2, C.Code, 'the same run against its baseline has no new finding (1), but is incomplete; '
     + Copy(C.Out, 1, SHOWN));
end;

procedure TDLV240Meta24NoticesTest.N7_KindFieldOnlyOnNotices;
begin
  PutBudgetProject;
  var Doc: string:= Json(['--config', FFx.P('cfg.json'), '--dl-only', '--notices-file', FFx.P(NOTICES)]);
  var Kinds: TArray<string>:= NoticeKinds(FFx.P(NOTICES));
  Assert.IsTrue(Length(Kinds) >= 2, 'at least the budget and the edges notice');
  for var K: string in Kinds do
  begin
    Assert.AreEqual('notice', K, 'every notice row says kind notice');
  end;
  var Marked: Integer:= (Doc.Length - Doc.Replace('"kind"', '').Length) div Length('"kind"');
  var Skips: Integer:= 0;
  for var R: string in RulesIn(Doc) do
    if R = 'rule-skipped-budget' then Inc(Skips);
  Assert.AreEqual(Skips, Marked, 'a finding row never carries kind: ' + Copy(Doc, 1, SHOWN));
end;

procedure TDLV240Meta24NoticesTest.N8_RulesJsonCarriesNoticeFlag;
begin
  FFx.OutOnly:= True;
  var Doc: string;
  try
    Doc:= FFx.Run(['rules', '--json', '--rule', 'rule-skipped-budget,circular-uses']).Out.Trim;
  finally
    FFx.OutOnly:= False;
  end;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Doc);
  try
    var Arr: TJSONArray:= nil;
    if V is TJSONArray then
    begin
      Arr:= TJSONArray(V);
    end
    else if V is TJSONObject then
    begin
      Arr:= TJSONObject(V).GetValue('rules') as TJSONArray;
    end;
    Assert.IsNotNull(Arr, 'the catalog holds a rules array: ' + Copy(Doc, 1, SHOWN));
    var SawNotice: Boolean:= False;
    var SawFinding: Boolean:= False;
    for var E: TJSONValue in Arr do
    begin
      var Id: string:= TJSONObject(E).GetValue<string>('id', '');
      var Flag: TJSONValue:= TJSONObject(E).GetValue('notice');
      Assert.IsNotNull(Flag, 'every rule row carries notice: ' + Id);
      if SameText(Id, 'rule-skipped-budget') then
      begin
        SawNotice:= True;
        Assert.AreEqual('true', Flag.ToString, 'a run notice says notice true');
      end
      else if SameText(Id, 'circular-uses') then
      begin
        SawFinding:= True;
        Assert.AreEqual('false', Flag.ToString, 'a finding rule says notice false');
      end;
    end;
    Assert.IsTrue(SawNotice and SawFinding, 'both control rows are in the catalog: ' + Copy(Doc, 1, SHOWN));
  finally
    V.Free;
  end;
end;

procedure TDLV240Meta24NoticesTest.N9_StaleIndexIsANotice;
begin
  PutCycleProject;
  { make the index stale: an indexed unit changes on disk after the index was built }
  var Stamp: TDateTime:= TFile.GetLastWriteTime(FFx.P('UA.pas'));
  FFx.Put('UA.pas', 'unit UA;' + LF + 'interface' + LF + 'uses UB;' + LF + 'procedure A;' + LF + 'procedure A2;' + LF + 'implementation' + LF + 'procedure A;' + LF + 'begin' + LF + 'end;' + LF + 'procedure A2;' + LF + 'begin' + LF + 'end;' + LF + 'end.' + LF);
  TFile.SetLastWriteTime(FFx.P('UA.pas'), Stamp + STALE_SHIFT_S / SecsPerDay);
  var Doc: string:= Json(['--no-reindex', '--notices-file', FFx.P(NOTICES), '--project', FFx.P('M.dpr')]);
  Assert.IsFalse(Doc.Contains('stale-index'), 'the findings array holds no stale-index row: ' + Copy(Doc, 1, SHOWN));
  Assert.IsTrue(TFile.ReadAllText(FFx.P(NOTICES)).Contains('"rule": "stale-index"'), 'the notices file holds the stale-index row');
  var Kinds: TArray<string>:= NoticeKinds(FFx.P(NOTICES));
  for var K: string in Kinds do
  begin
    Assert.AreEqual('notice', K, 'every notice row says kind notice');
  end;
end;

procedure TDLV240Meta24NoticesTest.M1_CircularUsesMessageNamesTheCycle;
begin
  PutCycleProject;
  var Doc: string:= Json(['--project', FFx.P('M.dpr'), '--rule', 'circular-uses']);
  var Msgs: string:= FindingMessage(Doc, 'circular-uses');
  Assert.IsTrue(Msgs <> '', 'the cycles are reported: ' + Copy(Doc, 1, SHOWN));
  for var M: string in Msgs.Split([#10]) do
    if M.Trim <> '' then
    begin
      Assert.IsTrue(M.Trim.StartsWith(CYCLE_PREFIX) or M.Trim.StartsWith('Unit '), 'the message names the cycle, not a source line: ' + M);
      Assert.IsFalse(M.TrimLeft.StartsWith('uses ', True), 'a uses line is no message: ' + M);
    end;
  Assert.IsTrue(Msgs.Contains('UA') and Msgs.Contains('UB'), 'the plain cycle names both units');
  Assert.IsTrue(Msgs.Contains('UC') and Msgs.Contains('UD'), 'the include-borne cycle names both units');
  Assert.IsTrue(Msgs.Contains('UE') and Msgs.Contains('UF'), 'the multi-line uses cycle names both units, the message is no source line');
end;

procedure TDLV240Meta24NoticesTest.M2_InstabilityMessageFollowsCa;
begin
  PutInstabilityProject;
  var Doc: string:= Json(['--project', FFx.P('M.dpr'), '--config', FFx.P('cfg.json'), '--enable', 'instability', '--rule', 'instability']);
  var Leaf, Lone: string;
  for var M: string in FindingMessage(Doc, 'instability').Split([#10]) do
  begin
    if M.Contains('TLeaf') then Leaf:= M;
    if M.Contains('TLone') then Lone:= M;
  end;
  Assert.IsTrue(Lone <> '', 'control: TLone (Ca = 0) is reported: ' + Copy(Doc, 1, SHOWN));
  Assert.IsTrue(Lone.Contains('nothing depends on it'), 'Ca = 0 keeps the sentence: ' + Lone);
  Assert.IsTrue(Leaf <> '', 'TLeaf (Ca = 1) is reported: ' + Copy(Doc, 1, SHOWN));
  Assert.IsFalse(Leaf.Contains('nothing depends on it'), 'Ca = 1 must not say nothing depends on it: ' + Leaf);
  Assert.IsTrue(Leaf.Contains('Ca=1'), 'the message names Ca: ' + Leaf);
  Assert.IsTrue(Leaf.Contains('50%'), 'the configured threshold is printed: ' + Leaf);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Meta24NoticesTest);

end.
