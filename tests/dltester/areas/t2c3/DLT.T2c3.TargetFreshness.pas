unit DLT.T2c3.TargetFreshness;

/// <summary>`convert-apply`'s freshness check covers the TARGET unit's own .pas and .dfm, not only the
/// #convert From/To type units (B-18, 1.31.7): D a .dfm edited in place after indexing, P a .pas edited,
/// F positive control (unedited unit is fresh and converts), T positive control (an edited From/To
/// type unit is still caught by the type check). Each stale arm checks the json dry run, the text dry
/// run WARNING, the json --apply refusal, the text --apply REFUSED line and byte identity.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_target_freshness.ps1 (15 checks -> 15 tests: D1-D5,
/// P1-P5, F1-F3, T1-T2; same fixtures [fixtures\target_freshness], same arguments, same assertions;
/// engine output is CR-stripped before matching because the runner's output has no CR). The scenarios
/// run once in SetupFixture. The runner's failure-only checks ("V sub fixture index built", "V edit
/// anchor present") are assertions inside SetupFixture. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_target_freshness.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3TargetFreshnessTest = class
  strict private
    FWork: string;
    FRuns: TCARuns;
    FStale: array[0..1] of string;
    FSame: array[0..1] of Boolean;
    FFDfmHasTo: Boolean;
    FTSame: Boolean;
    function NewFixture(const pSub: string): string;
    class function Hashes(const pDir: string): string;
    class procedure Edit(const pPath, pOld, pNew: string);
    procedure Run(const pKey, pDir: string; const pExtra: array of string);
    procedure StaleScenario(pIdx: Integer; const pTag, pDir, pStale: string);
    function O(const pKey: string): string;
    function Pat(pIdx: Integer): string;
    procedure AssertJsonDry(pIdx: Integer; const pTag: string);
    procedure AssertTextDry(pIdx: Integer; const pTag: string);
    procedure AssertJsonApply(pIdx: Integer; const pTag: string);
    procedure AssertTextApply(pIdx: Integer; const pTag: string);
  public
    /// <summary>Builds the four fixtures, applies the post-index edits and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run recorder and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>D1: .dfm edited: json dry run fresh=false, a reason names Frm.dfm, not refused.</summary>
    [Test] procedure D1_JsonDryRunStale;
    /// <summary>D2: text dry run: WARNING freshness line + the reason.</summary>
    [Test] procedure D2_TextDryRunWarns;
    /// <summary>D3: json --apply: exit 1, ok=false, refused=true, reason names Frm.dfm.</summary>
    [Test] procedure D3_JsonApplyRefused;
    /// <summary>D4: text --apply: exit 1, one REFUSED line naming the file.</summary>
    [Test] procedure D4_TextApplyRefused;
    /// <summary>D5: .pas and .dfm byte-identical after both --apply runs.</summary>
    [Test] procedure D5_ByteIdentical;
    /// <summary>P1: .pas edited: json dry run fresh=false, a reason names Frm.pas, not refused.</summary>
    [Test] procedure P1_JsonDryRunStale;
    /// <summary>P2: text dry run: WARNING freshness line + the reason.</summary>
    [Test] procedure P2_TextDryRunWarns;
    /// <summary>P3: json --apply: exit 1, ok=false, refused=true, reason names Frm.pas.</summary>
    [Test] procedure P3_JsonApplyRefused;
    /// <summary>P4: text --apply: exit 1, one REFUSED line naming the file.</summary>
    [Test] procedure P4_TextApplyRefused;
    /// <summary>P5: .pas and .dfm byte-identical after both --apply runs.</summary>
    [Test] procedure P5_ByteIdentical;
    /// <summary>F1: fresh dry run: fresh=true, no reasons.</summary>
    [Test] procedure F1_FreshDryRun;
    /// <summary>F2: fresh --apply: exit 0, ok=true, refused=false, converted.</summary>
    [Test] procedure F2_FreshApplyConverts;
    /// <summary>F3: fresh: the .dfm now holds the To type.</summary>
    [Test] procedure F3_DfmHoldsToType;
    /// <summary>T1: type unit edited: fresh=false, a reason names LibAB.pas, none names Frm.*.</summary>
    [Test] procedure T1_TypeUnitEditedStale;
    /// <summary>T2: type unit edited --apply: exit 1, freshness error, files untouched.</summary>
    [Test] procedure T2_TypeUnitApplyRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  SET_NAME = 'target_freshness';

function IsBool(pRoot: TJSONValue; const pPath, pWant: string): Boolean;
begin
  Result:= (TCA.Node(pRoot, pPath) is TJSONBool) and (TCA.Str(pRoot, pPath) = pWant);
end;

function CountRxIn(const pItems: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in pItems do
    if TCA.Rx(S, pPattern) then
      Inc(Result);
end;

function TDLT2c3TargetFreshnessTest.O(const pKey: string): string;
begin
  Result:= FRuns.Out(pKey).Replace(#13, '');
end;

function TDLT2c3TargetFreshnessTest.NewFixture(const pSub: string): string;
begin
  Result:= TPath.Combine(FWork, pSub);
  TDirectory.CreateDirectory(Result);
  TCA.Put(Result, SET_NAME, ['LibAB.pas', 'Frm.pas', 'Frm.dfm', 'b.rules']);
  var Db: string:= TPath.Combine(Result, 'fx.sqlite');
  var Ix: TDLRunResult:= TCA.Run(['index', Result, '--db', Db], FWork);
  Assert.IsTrue((Ix.ExitCode = 0) and TFile.Exists(Db), 'V ' + pSub + ' fixture index built: ' + Ix.Both);
end;

class function TDLT2c3TargetFreshnessTest.Hashes(const pDir: string): string;
begin
  Result:= TCA.Hash(TPath.Combine(pDir, 'Frm.pas')) + TCA.Hash(TPath.Combine(pDir, 'Frm.dfm'));
end;

class procedure TDLT2c3TargetFreshnessTest.Edit(const pPath, pOld, pNew: string);
begin
  var T: string:= TCA.Text(pPath);
  Assert.IsTrue(T.Contains(pOld), 'V edit anchor present in ' + pPath);
  TFile.WriteAllText(pPath, T.Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure TDLT2c3TargetFreshnessTest.Run(const pKey, pDir: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(pDir, 'Frm.pas'), '--rules', TPath.Combine(pDir, 'b.rules'),
    '--db', TPath.Combine(pDir, 'fx.sqlite')];
  for var E: string in pExtra do
    Args:= Args + [E];
  FRuns.Run(pKey, Args, FWork);
end;

procedure TDLT2c3TargetFreshnessTest.StaleScenario(pIdx: Integer; const pTag, pDir, pStale: string);
begin
  FStale[pIdx]:= pStale;
  Run(pTag + '1', pDir, ['--format', 'json']);
  Run(pTag + '2', pDir, []);
  var H: string:= Hashes(pDir);
  Run(pTag + '3', pDir, ['--apply', '--no-backup', '--format', 'json']);
  Run(pTag + '4', pDir, ['--apply', '--no-backup']);
  FSame[pIdx]:= Hashes(pDir) = H;
end;

function TDLT2c3TargetFreshnessTest.Pat(pIdx: Integer): string;
begin
  Result:= 'index is stale for ' + TRegEx.Escape(FStale[pIdx]) + '\b.* -- reindex';
end;

procedure TDLT2c3TargetFreshnessTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-targetfresh');
  FRuns:= TCARuns.Create;
  // D: the unit's .dfm edited in place (same line count)
  var D: string:= NewFixture('d');
  Edit(TPath.Combine(D, 'Frm.dfm'), 'Caption = ''Hi''', 'Caption = ''Ho''');
  StaleScenario(0, 'D', D, TPath.Combine(D, 'Frm.dfm'));
  // P: the unit's .pas edited
  D:= NewFixture('p');
  Edit(TPath.Combine(D, 'Frm.pas'), 'implementation'#13#10, 'implementation'#13#10#13#10'// edited after indexing'#13#10);
  StaleScenario(1, 'P', D, TPath.Combine(D, 'Frm.pas'));
  // F: positive control, unedited unit is fresh and converts
  D:= NewFixture('f');
  Run('F1', D, ['--format', 'json']);
  Run('F2', D, ['--apply', '--no-backup', '--format', 'json']);
  FFDfmHasTo:= TCA.Rx(TCA.Text(TPath.Combine(D, 'Frm.dfm')), 'TDstB');
  // T: positive control, the type check still catches an edited type unit
  D:= NewFixture('t');
  Edit(TPath.Combine(D, 'LibAB.pas'), 'implementation'#13#10, 'implementation'#13#10#13#10'// edited after indexing'#13#10);
  Run('T1', D, ['--format', 'json']);
  var H: string:= Hashes(D);
  Run('T2', D, ['--apply', '--no-backup', '--format', 'json']);
  FTSame:= Hashes(D) = H;
end;

procedure TDLT2c3TargetFreshnessTest.TearDownFixture;
begin
  FRuns.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3TargetFreshnessTest.AssertJsonDry(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '1';
  var J: TJSONValue:= FRuns.J(Key);
  Assert.IsNotNull(J, O(Key));
  Assert.IsTrue(IsBool(J, 'freshness.fresh', 'false'), O(Key));
  Assert.AreEqual(1, CountRxIn(TCA.Pluck(J, 'freshness.reasons', ''), Pat(pIdx)), O(Key));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O(Key));
end;

procedure TDLT2c3TargetFreshnessTest.AssertTextDry(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '2';
  Assert.IsTrue(TCA.Rx(O(Key), '(?m)^WARNING: freshness guard failed'), O(Key));
  Assert.IsTrue(TCA.Rx(O(Key), Pat(pIdx)), O(Key));
end;

procedure TDLT2c3TargetFreshnessTest.AssertJsonApply(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '3';
  var J: TJSONValue:= FRuns.J(Key);
  Assert.AreEqual(1, FRuns.Code(Key), O(Key));
  Assert.IsNotNull(J, O(Key));
  Assert.IsFalse(IsBool(J, 'ok', 'true'), O(Key));
  Assert.IsTrue(IsBool(J, 'refused', 'true'), O(Key));
  Assert.IsTrue(TCA.Rx(TCA.Str(J, 'reason'), Pat(pIdx)), O(Key));
end;

procedure TDLT2c3TargetFreshnessTest.AssertTextApply(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '4';
  var N: Integer:= 0;
  for var L: string in O(Key).Split([#10]) do
    if TCA.Rx(L, '^REFUSED: .*' + Pat(pIdx)) then
      Inc(N);
  Assert.AreEqual(1, FRuns.Code(Key), O(Key));
  Assert.AreEqual(1, N, O(Key));
end;

procedure TDLT2c3TargetFreshnessTest.D1_JsonDryRunStale;
begin
  AssertJsonDry(0, 'D');
end;

procedure TDLT2c3TargetFreshnessTest.D2_TextDryRunWarns;
begin
  AssertTextDry(0, 'D');
end;

procedure TDLT2c3TargetFreshnessTest.D3_JsonApplyRefused;
begin
  AssertJsonApply(0, 'D');
end;

procedure TDLT2c3TargetFreshnessTest.D4_TextApplyRefused;
begin
  AssertTextApply(0, 'D');
end;

procedure TDLT2c3TargetFreshnessTest.D5_ByteIdentical;
begin
  Assert.IsTrue(FSame[0], '.pas/.dfm changed by the refused --apply runs');
end;

procedure TDLT2c3TargetFreshnessTest.P1_JsonDryRunStale;
begin
  AssertJsonDry(1, 'P');
end;

procedure TDLT2c3TargetFreshnessTest.P2_TextDryRunWarns;
begin
  AssertTextDry(1, 'P');
end;

procedure TDLT2c3TargetFreshnessTest.P3_JsonApplyRefused;
begin
  AssertJsonApply(1, 'P');
end;

procedure TDLT2c3TargetFreshnessTest.P4_TextApplyRefused;
begin
  AssertTextApply(1, 'P');
end;

procedure TDLT2c3TargetFreshnessTest.P5_ByteIdentical;
begin
  Assert.IsTrue(FSame[1], '.pas/.dfm changed by the refused --apply runs');
end;

procedure TDLT2c3TargetFreshnessTest.F1_FreshDryRun;
begin
  var J: TJSONValue:= FRuns.J('F1');
  Assert.IsNotNull(J, O('F1'));
  Assert.IsTrue(IsBool(J, 'freshness.fresh', 'true'), O('F1'));
  Assert.AreEqual(0, TCA.Count(J, 'freshness.reasons'), O('F1'));
end;

procedure TDLT2c3TargetFreshnessTest.F2_FreshApplyConverts;
begin
  var J: TJSONValue:= FRuns.J('F2');
  Assert.AreEqual(0, FRuns.Code('F2'), O('F2'));
  Assert.IsNotNull(J, O('F2'));
  Assert.IsTrue(IsBool(J, 'ok', 'true'), O('F2'));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O('F2'));
  Assert.AreEqual(1, TCA.Count(J, 'converted'), O('F2'));
end;

procedure TDLT2c3TargetFreshnessTest.F3_DfmHoldsToType;
begin
  Assert.IsTrue(FFDfmHasTo, 'Frm.dfm does not hold TDstB');
end;

procedure TDLT2c3TargetFreshnessTest.T1_TypeUnitEditedStale;
begin
  var J: TJSONValue:= FRuns.J('T1');
  var Reasons: TArray<string>:= TCA.Pluck(J, 'freshness.reasons', '');
  Assert.IsNotNull(J, O('T1'));
  Assert.IsTrue(IsBool(J, 'freshness.fresh', 'false'), O('T1'));
  Assert.IsTrue(CountRxIn(Reasons, 'LibAB\.pas') >= 1, O('T1'));
  Assert.AreEqual(0, CountRxIn(Reasons, 'Frm\.(pas|dfm)'), O('T1'));
end;

procedure TDLT2c3TargetFreshnessTest.T2_TypeUnitApplyRefused;
begin
  var J: TJSONValue:= FRuns.J('T2');
  Assert.AreEqual(1, FRuns.Code('T2'), O('T2'));
  Assert.IsNotNull(J, O('T2'));
  Assert.IsTrue(TCA.Rx(TCA.Str(J, 'error'), 'freshness guard failed'), O('T2'));
  Assert.IsTrue(FTSame, 'files changed by the refused --apply');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3TargetFreshnessTest);

end.
