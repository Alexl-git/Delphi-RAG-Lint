unit DLT.T2c3.StaleDfm;

/// <summary>`convert-apply` refuses to splice a re-emitted object over .dfm lines that no longer hold
/// the instance: a line added above (S) or inside (N) the block, a block that lost lines so its
/// recorded end line holds the next sibling's `end` (L), a .dfm cut short (T), and btn1 vs btn10 with
/// the blocks swapped (B); control F: a fresh index still converts. Each refusal scenario checks the
/// text --apply, the json --apply, byte identity and the json dry run (span-check reason).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_stale_dfm.ps1 (23 checks -> 23 tests: 5 scenarios x 4,
/// F1, F2 and L5; same fixtures [fixtures\stale_dfm], same arguments, same assertions; engine output is
/// CR-stripped before matching because the runner's output has no CR). The scenarios run once in
/// SetupFixture. The runner's failure-only index-built check ("V sub fixture index built") is an
/// assertion inside SetupFixture. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_stale_dfm.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3StaleDfmTest = class
  strict private
    FWork: string;
    FRuns: TCARuns;
    FDir: array[0..4] of string;
    FWhy: array[0..4] of string;
    FSame: array[0..4] of Boolean;
    FFDir: string;
    FL5: Boolean;
    FF2Converted: Boolean;
    function NewFixture(const pSub, pPasFix, pDfmFix: string): string;
    class function Hashes(const pDir: string): string;
    class procedure Edit(const pPath, pOld, pNew: string);
    procedure Refusal(pIdx: Integer; const pTag: string; const pOnly: array of string);
    function O(const pKey: string): string;
    procedure AssertText(pIdx: Integer; const pTag: string);
    procedure AssertJson(pIdx: Integer; const pTag: string);
    procedure AssertSame(pIdx: Integer);
    procedure AssertDry(pIdx: Integer; const pTag: string);
  public
    /// <summary>Builds the six fixtures, applies the post-index edits and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run recorder and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>S1: text --apply: exit 1, one REFUSED line naming the stale .dfm, no ERROR line.</summary>
    [Test] procedure S1_TextApplyRefused;
    /// <summary>S2: json --apply: exit 1, ok=false, refused=true, reason names the stale .dfm.</summary>
    [Test] procedure S2_JsonApplyRefused;
    /// <summary>S3: .pas and .dfm byte-identical.</summary>
    [Test] procedure S3_ByteIdentical;
    /// <summary>S4: json dry run is refused by the span check.</summary>
    [Test] procedure S4_DryRunSpanRefused;
    /// <summary>N1: text --apply refused (line added inside the block).</summary>
    [Test] procedure N1_TextApplyRefused;
    /// <summary>N2: json --apply refused.</summary>
    [Test] procedure N2_JsonApplyRefused;
    /// <summary>N3: .pas and .dfm byte-identical.</summary>
    [Test] procedure N3_ByteIdentical;
    /// <summary>N4: json dry run refused by the span check.</summary>
    [Test] procedure N4_DryRunSpanRefused;
    /// <summary>F1: fresh: exit 0, ok=true, refused=false, converted.</summary>
    [Test] procedure F1_FreshConverts;
    /// <summary>F2: fresh: the .dfm now holds the To type.</summary>
    [Test] procedure F2_DfmHoldsToType;
    /// <summary>L1: text --apply refused (block lost lines, end on sibling's end).</summary>
    [Test] procedure L1_TextApplyRefused;
    /// <summary>L2: json --apply refused.</summary>
    [Test] procedure L2_JsonApplyRefused;
    /// <summary>L3: .pas and .dfm byte-identical.</summary>
    [Test] procedure L3_ByteIdentical;
    /// <summary>L4: json dry run refused by the span check, reason names btnA.</summary>
    [Test] procedure L4_DryRunSpanRefused;
    /// <summary>L5: the sibling btnB block is still in the .dfm.</summary>
    [Test] procedure L5_SiblingStillThere;
    /// <summary>T1: text --apply refused (.dfm cut short).</summary>
    [Test] procedure T1_TextApplyRefused;
    /// <summary>T2: json --apply refused.</summary>
    [Test] procedure T2_JsonApplyRefused;
    /// <summary>T3: .pas and .dfm byte-identical.</summary>
    [Test] procedure T3_ByteIdentical;
    /// <summary>T4: json dry run refused by the span check.</summary>
    [Test] procedure T4_DryRunSpanRefused;
    /// <summary>B1: text --apply --only btn1 refused (btn1 vs btn10 swapped).</summary>
    [Test] procedure B1_TextApplyRefused;
    /// <summary>B2: json --apply --only btn1 refused.</summary>
    [Test] procedure B2_JsonApplyRefused;
    /// <summary>B3: .pas and .dfm byte-identical.</summary>
    [Test] procedure B3_ByteIdentical;
    /// <summary>B4: json dry run --only btn1 refused by the span check.</summary>
    [Test] procedure B4_DryRunSpanRefused;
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
  SET_NAME = 'stale_dfm';
  REASON_BTN1 = 'btn1: index is stale for this .dfm -- reindex';

function IsBool(pRoot: TJSONValue; const pPath, pWant: string): Boolean;
begin
  Result:= (TCA.Node(pRoot, pPath) is TJSONBool) and (TCA.Str(pRoot, pPath) = pWant);
end;

function TDLT2c3StaleDfmTest.O(const pKey: string): string;
begin
  Result:= FRuns.Out(pKey).Replace(#13, '');
end;

function TDLT2c3StaleDfmTest.NewFixture(const pSub, pPasFix, pDfmFix: string): string;
begin
  Result:= TPath.Combine(FWork, pSub);
  TDirectory.CreateDirectory(Result);
  TCA.Put(Result, SET_NAME, ['LibAB.pas']);
  TCA.PutAs(Result, SET_NAME, pPasFix, 'Frm.pas');
  TCA.PutAs(Result, SET_NAME, pDfmFix, 'Frm.dfm');
  TCA.Put(Result, SET_NAME, ['b.rules']);
  var Db: string:= TPath.Combine(Result, 'fx.sqlite');
  var Ix: TDLRunResult:= TCA.Run(['index', Result, '--db', Db], FWork);
  Assert.IsTrue((Ix.ExitCode = 0) and TFile.Exists(Db), 'V ' + pSub + ' fixture index built: ' + Ix.Both);
end;

class function TDLT2c3StaleDfmTest.Hashes(const pDir: string): string;
begin
  Result:= TCA.Hash(TPath.Combine(pDir, 'Frm.pas')) + TCA.Hash(TPath.Combine(pDir, 'Frm.dfm'));
end;

class procedure TDLT2c3StaleDfmTest.Edit(const pPath, pOld, pNew: string);
begin
  TFile.WriteAllText(pPath, TCA.Text(pPath).Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure TDLT2c3StaleDfmTest.Refusal(pIdx: Integer; const pTag: string; const pOnly: array of string);
begin
  var D: string:= FDir[pIdx];
  var Base: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(D, 'Frm.pas'), '--rules', TPath.Combine(D, 'b.rules'),
    '--db', TPath.Combine(D, 'fx.sqlite')];
  var Only: TArray<string>:= nil;
  for var X: string in pOnly do
    Only:= Only + [X];
  var H: string:= Hashes(D);
  FRuns.Run(pTag + '1', Base + ['--apply', '--no-backup'] + Only, FWork);
  FRuns.Run(pTag + '2', Base + ['--apply', '--no-backup', '--format', 'json'] + Only, FWork);
  FSame[pIdx]:= Hashes(D) = H;
  FRuns.Run(pTag + '4', Base + ['--format', 'json'] + Only, FWork);
end;

procedure TDLT2c3StaleDfmTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-staledfm');
  FRuns:= TCARuns.Create;
  var Why: string:= REASON_BTN1;
  // S: a line added ABOVE the instance after indexing
  FDir[0]:= NewFixture('s', 'Frm.pas', 'Frm.dfm');
  Edit(TPath.Combine(FDir[0], 'Frm.dfm'), 'object Frm: TFrm'#13#10, 'object Frm: TFrm'#13#10'  Left = 1'#13#10);
  FWhy[0]:= Why;
  Refusal(0, 'S', []);
  // N: a line added INSIDE the instance block
  FDir[1]:= NewFixture('n', 'Frm.pas', 'Frm.dfm');
  Edit(TPath.Combine(FDir[1], 'Frm.dfm'), '  object btn1: TSrcA'#13#10, '  object btn1: TSrcA'#13#10'    Tag = 1'#13#10);
  FWhy[1]:= Why;
  Refusal(1, 'N', []);
  // F: control, fresh index still converts
  FFDir:= NewFixture('f', 'Frm.pas', 'Frm.dfm');
  var FBase: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(FFDir, 'Frm.pas'), '--rules', TPath.Combine(FFDir, 'b.rules'),
    '--db', TPath.Combine(FFDir, 'fx.sqlite')];
  FRuns.Run('F', FBase + ['--apply', '--no-backup', '--format', 'json'], FWork);
  FF2Converted:= TCA.Rx(TCA.Text(TPath.Combine(FFDir, 'Frm.dfm')), 'TDstB');
  // L: a block that LOST lines, its recorded end now on the sibling's end
  FDir[2]:= NewFixture('l', 'FrmAB.pas', 'FrmAB.dfm');
  var Dfm: string:= TPath.Combine(FDir[2], 'Frm.dfm');
  Edit(Dfm, '    Caption = ''A'''#13#10'    Hint = ''h'''#13#10'    Tag = 1'#13#10, '');
  FWhy[2]:= 'btnA: index is stale for this .dfm -- reindex';
  Refusal(2, 'L', []);
  FL5:= TCA.Rx(TCA.Text(Dfm), '(?m)^  object btnB: TDstB\r?$');
  // T: the .dfm cut short after indexing
  FDir[3]:= NewFixture('t', 'Frm.pas', 'Frm.dfm');
  TCA.Write(TPath.Combine(FDir[3], 'Frm.dfm'), 'object Frm: TFrm'#10'  object btn1: TSrcA'#10);
  FWhy[3]:= Why;
  Refusal(3, 'T', []);
  // B: btn1 vs btn10, the name match is exact, not a prefix
  FDir[4]:= NewFixture('b', 'Frm110.pas', 'Frm110.dfm');
  TCA.PutAs(FDir[4], SET_NAME, 'Frm110Swapped.dfm', 'Frm.dfm');
  FWhy[4]:= Why;
  Refusal(4, 'B', ['--only', 'btn1']);
end;

procedure TDLT2c3StaleDfmTest.TearDownFixture;
begin
  FRuns.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3StaleDfmTest.AssertText(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '1';
  var ApplyWhy: string:= 'index is stale for ' + TRegEx.Escape(TPath.Combine(FDir[pIdx], 'Frm.dfm')) + ' .* -- reindex';
  var Refused: Integer:= 0;
  for var L: string in O(Key).Split([#10]) do
    if TCA.Rx(L, '^REFUSED: ') then
      Inc(Refused);
  Assert.AreEqual(1, FRuns.Code(Key), O(Key));
  Assert.AreEqual(1, Refused, O(Key));
  Assert.IsTrue(TCA.Rx(O(Key), '(?m)^REFUSED: ' + ApplyWhy + '\r?$'), O(Key));
  Assert.IsFalse(TCA.Rx(O(Key), '(?m)^ERROR:'), O(Key));
end;

procedure TDLT2c3StaleDfmTest.AssertJson(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '2';
  var J: TJSONValue:= FRuns.J(Key);
  var ApplyWhy: string:= 'index is stale for ' + TRegEx.Escape(TPath.Combine(FDir[pIdx], 'Frm.dfm')) + ' .* -- reindex';
  Assert.AreEqual(1, FRuns.Code(Key), O(Key));
  Assert.IsNotNull(J, O(Key));
  Assert.IsFalse(IsBool(J, 'ok', 'true'), O(Key));
  Assert.IsTrue(IsBool(J, 'refused', 'true'), O(Key));
  Assert.IsTrue(TCA.Rx(TCA.Str(J, 'reason'), '^' + ApplyWhy + '$'), O(Key));
end;

procedure TDLT2c3StaleDfmTest.AssertSame(pIdx: Integer);
begin
  Assert.IsTrue(FSame[pIdx], '.pas/.dfm changed by the refused --apply runs');
end;

procedure TDLT2c3StaleDfmTest.AssertDry(pIdx: Integer; const pTag: string);
begin
  var Key: string:= pTag + '4';
  var J: TJSONValue:= FRuns.J(Key);
  Assert.AreEqual(1, FRuns.Code(Key), O(Key));
  Assert.IsNotNull(J, O(Key));
  Assert.IsTrue(IsBool(J, 'refused', 'true'), O(Key));
  Assert.IsTrue(SameText(TCA.Str(J, 'reason'), FWhy[pIdx]), O(Key));
end;

procedure TDLT2c3StaleDfmTest.S1_TextApplyRefused;
begin
  AssertText(0, 'S');
end;

procedure TDLT2c3StaleDfmTest.S2_JsonApplyRefused;
begin
  AssertJson(0, 'S');
end;

procedure TDLT2c3StaleDfmTest.S3_ByteIdentical;
begin
  AssertSame(0);
end;

procedure TDLT2c3StaleDfmTest.S4_DryRunSpanRefused;
begin
  AssertDry(0, 'S');
end;

procedure TDLT2c3StaleDfmTest.N1_TextApplyRefused;
begin
  AssertText(1, 'N');
end;

procedure TDLT2c3StaleDfmTest.N2_JsonApplyRefused;
begin
  AssertJson(1, 'N');
end;

procedure TDLT2c3StaleDfmTest.N3_ByteIdentical;
begin
  AssertSame(1);
end;

procedure TDLT2c3StaleDfmTest.N4_DryRunSpanRefused;
begin
  AssertDry(1, 'N');
end;

procedure TDLT2c3StaleDfmTest.F1_FreshConverts;
begin
  var J: TJSONValue:= FRuns.J('F');
  Assert.AreEqual(0, FRuns.Code('F'), O('F'));
  Assert.IsNotNull(J, O('F'));
  Assert.IsTrue(IsBool(J, 'ok', 'true'), O('F'));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O('F'));
  Assert.AreEqual(1, TCA.Count(J, 'converted'), O('F'));
end;

procedure TDLT2c3StaleDfmTest.F2_DfmHoldsToType;
begin
  Assert.IsTrue(FF2Converted, 'Frm.dfm does not hold TDstB');
end;

procedure TDLT2c3StaleDfmTest.L1_TextApplyRefused;
begin
  AssertText(2, 'L');
end;

procedure TDLT2c3StaleDfmTest.L2_JsonApplyRefused;
begin
  AssertJson(2, 'L');
end;

procedure TDLT2c3StaleDfmTest.L3_ByteIdentical;
begin
  AssertSame(2);
end;

procedure TDLT2c3StaleDfmTest.L4_DryRunSpanRefused;
begin
  AssertDry(2, 'L');
end;

procedure TDLT2c3StaleDfmTest.L5_SiblingStillThere;
begin
  Assert.IsTrue(FL5, 'object btnB: TDstB no longer in Frm.dfm');
end;

procedure TDLT2c3StaleDfmTest.T1_TextApplyRefused;
begin
  AssertText(3, 'T');
end;

procedure TDLT2c3StaleDfmTest.T2_JsonApplyRefused;
begin
  AssertJson(3, 'T');
end;

procedure TDLT2c3StaleDfmTest.T3_ByteIdentical;
begin
  AssertSame(3);  // dl:ok magic-literal@be1b -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StaleDfmTest.T4_DryRunSpanRefused;
begin
  AssertDry(3, 'T');
end;

procedure TDLT2c3StaleDfmTest.B1_TextApplyRefused;
begin
  AssertText(4, 'B');
end;

procedure TDLT2c3StaleDfmTest.B2_JsonApplyRefused;
begin
  AssertJson(4, 'B');
end;

procedure TDLT2c3StaleDfmTest.B3_ByteIdentical;
begin
  AssertSame(4);  // dl:ok magic-literal@7028 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3StaleDfmTest.B4_DryRunSpanRefused;
begin
  AssertDry(4, 'B');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3StaleDfmTest);

end.
