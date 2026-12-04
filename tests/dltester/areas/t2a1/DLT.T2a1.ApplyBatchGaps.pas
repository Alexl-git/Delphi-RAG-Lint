unit DLT.T2a1.ApplyBatchGaps;

/// <summary>`convert-apply` batch contract: info capability, unindexed units are refused (single and batch), exit_code
/// fields, `--progress` lines on stderr only, a bad castlib fails the whole batch with exit 6 and writes nothing, and
/// `--apply` writes the indexed unit while leaving the refused one byte-identical.</summary>
/// <remarks>Twin of tests\autotest\run_apply_batch_gaps.ps1 (23 checks -> 23 tests, same expectations; fixture folder
/// tests\autotest\fixtures\unitrules, stdout and stderr are captured apart by TDLEngine). The runs happen once, in order,
/// in the fixture set-up (the `--apply` run mutates the folder last). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  System.Generics.Collections;

type
  /// <summary>One convert-apply run: exit code, stdout, stderr and the parsed stdout JSON (nil when not JSON).</summary>
  TT2a1Run = record
    /// <summary>Exit code.</summary>
    Code: Integer;
    /// <summary>stdout.</summary>
    Out: string;
    /// <summary>stderr.</summary>
    Err: string;
    /// <summary>Parsed stdout (owned by the fixture).</summary>
    J: TJSONValue;
  end;

  /// <summary>run_apply_batch_gaps.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@fb67, high-response@fb67 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror; DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a1')]
  TDLT2a1ApplyBatchGapsTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexed: Boolean;
    FInfo: TJSONValue;
    FKeep: TObjectList<TJSONValue>;
    FPc, FS1, FB, FBp, FBb, FBs, FBg, FBa: TT2a1Run;
    FCl6bIdentical, FCl6cUntouched, FG2gIdentical, FP3Written: Boolean;
    FBackups: Integer;
    function P(const pName: string): string;
    function Run(const pUnits: array of string; const pExtra: array of string): TT2a1Run;
    function ProgressLines(const pErr: string): TArray<TJSONValue>;
  public
    /// <summary>Stages the fixture folder, indexes it and runs every convert-apply call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure V0FixtureIndexed;
    /// <summary>C1 info --json capabilities.batch_progress is JSON true.</summary>
    [Test] procedure C1BatchProgressCapability;
    /// <summary>P1 POSITIVE CONTROL an indexed unit converts.</summary>
    [Test] procedure P1IndexedUnitConverts;
    /// <summary>G2a single dry run: an unindexed unit is refused.</summary>
    [Test] procedure G2aSingleRefused;
    /// <summary>G2b the reason names the index precondition.</summary>
    [Test] procedure G2bReasonNamesPrecondition;
    /// <summary>G2c a refused unit plans nothing.</summary>
    [Test] procedure G2cRefusedPlansNothing;
    /// <summary>G2d batch: exit 1, ok false, counts 1/1/0.</summary>
    [Test] procedure G2dBatchCounts;
    /// <summary>G2e batch units[1] is the same refusal as the single run.</summary>
    [Test] procedure G2eBatchUnitSameRefusal;
    /// <summary>P2 POSITIVE CONTROL batch units[0] still converts.</summary>
    [Test] procedure P2BatchUnitZeroConverts;
    /// <summary>G3a single apply/1 carries exit_code.</summary>
    [Test] procedure G3aSingleExitCode;
    /// <summary>G3b batch units[i].exit_code.</summary>
    [Test] procedure G3bBatchUnitExitCodes;
    /// <summary>G1a without --progress: no progress line on stderr.</summary>
    [Test] procedure G1aNoProgressByDefault;
    /// <summary>G1b --progress: exactly one stderr line per unit.</summary>
    [Test] procedure G1bOneLinePerUnit;
    /// <summary>G1c lines name verb, unit_done, units, unit path.</summary>
    [Test] procedure G1cLineFields;
    /// <summary>G1d lines carry ok / refused / exit_code per unit.</summary>
    [Test] procedure G1dLineFlags;
    /// <summary>G1e stdout is identical with and without --progress.</summary>
    [Test] procedure G1eStdoutIdentical;
    /// <summary>G1f --progress never writes a progress line to stdout.</summary>
    [Test] procedure G1fNoProgressOnStdout;
    /// <summary>CL6a bad castlib batch: exit 6 on every unit.</summary>
    [Test] procedure CL6aBadCastlibBatch;
    /// <summary>CL6b bad castlib --apply: both units byte-identical, no backups.</summary>
    [Test] procedure CL6bBadCastlibWritesNothing;
    /// <summary>CL6c bad castlib single --unit: exit 6, unit untouched.</summary>
    [Test] procedure CL6cBadCastlibSingle;
    /// <summary>CL6d POSITIVE CONTROL a valid castlib batch still plans.</summary>
    [Test] procedure CL6dValidCastlibPlans;
    /// <summary>G2f batch --apply: exit 1, refused_count 1.</summary>
    [Test] procedure G2fBatchApply;
    /// <summary>G2g LooseForm.pas is byte-identical.</summary>
    [Test] procedure G2gRefusedUntouched;
    /// <summary>P3 POSITIVE CONTROL MixForm.pas was written.</summary>
    [Test] procedure P3IndexedWritten;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T2a1;

const
  PRECOND = 'not covered by any supplied --db';

function TDLT2a1ApplyBatchGapsTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

function TDLT2a1ApplyBatchGapsTest.Run(const pUnits: array of string; const pExtra: array of string): TT2a1Run;
begin
  var A: TArray<string>:= ['convert-apply'];
  for var U: string in pUnits do
    A:= A + ['--unit', P(U)];
  A:= A + ['--rules', P('mixed.rules'), '--db', FDb, '--format', 'json'];
  for var X: string in pExtra do
    A:= A + [X];
  var R: TDLRunResult:= TDLEngine.Run(A, FWork);
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
  Result.J:= TT2a1.ParseJson(R.StdOut);
end;

function TDLT2a1ApplyBatchGapsTest.ProgressLines(const pErr: string): TArray<TJSONValue>;
begin
  Result:= nil;
  for var L: string in pErr.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('{"progress":') then
    begin
      var V: TJSONValue:= TJSONObject.ParseJSONValue(L);
      if V <> nil then
      begin
        FKeep.Add(V);
        Result:= Result + [TT2a1.Path(V, 'progress')];
      end;
    end;
end;

procedure TDLT2a1ApplyBatchGapsTest.SetupFixture;
begin
  FKeep:= TObjectList<TJSONValue>.Create(True);
  FWork:= TDLWorkDir.New('t2a1applybatch');
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\unitrules')) do
    TDLWorkDir.CopyInto(F, FWork);
  FDb:= P('fx.sqlite');
  TDLEngine.Run(['index', FWork, '--db', FDb], FWork);
  FIndexed:= TFile.Exists(FDb);
  // LooseForm = MixForm renamed, written AFTER the index: on disk, in no --db
  for var E: string in ['pas', 'dfm'] do
    TT2a1.Put(P('LooseForm.' + E), TT2a1.Get(P('MixForm.' + E)).Replace('MixForm', 'LooseForm'));
  FInfo:= TT2a1.ParseJson(TDLEngine.Run(['info', '--json'], FWork).StdOut);
  FPc:= Run(['MixForm.pas'], []);
  FS1:= Run(['LooseForm.pas'], []);
  FB:= Run(['MixForm.pas', 'LooseForm.pas'], []);
  FBp:= Run(['MixForm.pas', 'LooseForm.pas'], ['--progress']);
  var BadCl: string:= P('bad.castlib');
  TFile.WriteAllText(BadCl, 'cast StripZip'#10'  value strip-zip'#10'end'#10, TEncoding.ASCII);
  var H1: string:= TT2a1.HashOf(P('MixForm.pas'));
  var H2: string:= TT2a1.HashOf(P('LooseForm.pas'));
  var D1: string:= TT2a1.HashOf(P('MixForm.dfm'));
  var D2: string:= TT2a1.HashOf(P('LooseForm.dfm'));
  FBb:= Run(['MixForm.pas', 'LooseForm.pas'], ['--castlib', BadCl, '--apply']);
  FCl6bIdentical:= (TT2a1.HashOf(P('MixForm.pas')) = H1) and (TT2a1.HashOf(P('LooseForm.pas')) = H2) and
    (TT2a1.HashOf(P('MixForm.dfm')) = D1) and (TT2a1.HashOf(P('LooseForm.dfm')) = D2);
  FBackups:= Length(TDirectory.GetFiles(FWork, '*.BCK*', TSearchOption.soAllDirectories));
  FBs:= Run(['MixForm.pas'], ['--castlib', BadCl, '--apply']);
  FCl6cUntouched:= TT2a1.HashOf(P('MixForm.pas')) = H1;
  FBg:= Run(['MixForm.pas', 'LooseForm.pas'], ['--castlib', TDLPaths.Repo('docs\examples\convrules\casts.castlib')]);
  var HM: string:= TT2a1.HashOf(P('MixForm.pas'));
  var HL: string:= TT2a1.HashOf(P('LooseForm.pas'));
  FBa:= Run(['MixForm.pas', 'LooseForm.pas'], ['--apply', '--no-backup', '--no-reindex']);
  FG2gIdentical:= TT2a1.HashOf(P('LooseForm.pas')) = HL;
  FP3Written:= TT2a1.HashOf(P('MixForm.pas')) <> HM;
end;

procedure TDLT2a1ApplyBatchGapsTest.TearDownFixture;
begin
  for var R: TT2a1Run in [FPc, FS1, FB, FBp, FBb, FBs, FBg, FBa] do
    R.J.Free;
  FInfo.Free;
  FKeep.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1ApplyBatchGapsTest.V0FixtureIndexed;
begin
  Assert.IsTrue(FIndexed, 'V the fixture index was built');
end;

procedure TDLT2a1ApplyBatchGapsTest.C1BatchProgressCapability;
begin
  Assert.AreEqual('true', TT2a1.PathStr(FInfo, 'capabilities.batch_progress'), 'C1 info --json: capabilities.batch_progress is JSON true');
end;

procedure TDLT2a1ApplyBatchGapsTest.P1IndexedUnitConverts;
begin
  Assert.IsTrue((FPc.Code = 0) and (TT2a1.PathStr(FPc.J, 'ok') = 'true') and (StrToIntDef(TT2a1.PathStr(FPc.J, 'edits_count'), 0) > 0),
    'P1 POSITIVE CONTROL an indexed unit converts (exit 0, ok, edits > 0): ' + FPc.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2aSingleRefused;
begin
  Assert.IsTrue((FS1.Code = 1) and (TT2a1.PathStr(FS1.J, 'ok') = 'false') and (TT2a1.PathStr(FS1.J, 'refused') = 'true'),
    'G2a single dry run: an unindexed unit is REFUSED (exit 1, ok=false, refused=true): ' + FS1.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2bReasonNamesPrecondition;
begin
  var R: string:= TT2a1.PathStr(FS1.J, 'reason');
  Assert.IsTrue(R.Contains(PRECOND) and R.Contains('LooseForm.pas'), 'G2b the reason names the index precondition: ' + R);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2cRefusedPlansNothing;
begin
  Assert.AreEqual('0', TT2a1.PathStr(FS1.J, 'edits_count'), 'G2c a refused unit plans nothing (edits_count 0)');
end;

procedure TDLT2a1ApplyBatchGapsTest.G2dBatchCounts;
begin
  Assert.IsTrue((FB.Code = 1) and (TT2a1.PathStr(FB.J, 'schema') = 'apply-batch/1') and (TT2a1.PathStr(FB.J, 'ok') = 'false') and  // dl:ok boolean-expression-complexity@c503 -- REVIEWED 2026-12-03 DTEST2a: one assertion mirrors the old runner single Check expression
    (TT2a1.PathStr(FB.J, 'exit_code') = '1') and (TT2a1.PathStr(FB.J, 'ok_count') = '1') and (TT2a1.PathStr(FB.J, 'refused_count') = '1') and
    (TT2a1.PathStr(FB.J, 'failed_count') = '0'), 'G2d batch: exit 1, ok=false, ok 1 / refused 1 / failed 0: ' + FB.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2eBatchUnitSameRefusal;
begin
  Assert.IsTrue((TT2a1.PathStr(FB.J, 'units[1].refused') = 'true') and (TT2a1.PathStr(FB.J, 'units[1].reason') = TT2a1.PathStr(FS1.J, 'reason')),
    'G2e batch units[1] is the same refusal as the single run: ' + FB.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.P2BatchUnitZeroConverts;
begin
  Assert.IsTrue((TT2a1.PathStr(FB.J, 'units[0].ok') = 'true') and (TT2a1.PathStr(FB.J, 'units[0].edits_count') = TT2a1.PathStr(FPc.J, 'edits_count')),
    'P2 POSITIVE CONTROL batch units[0] (indexed) still converts: ' + FB.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G3aSingleExitCode;
begin
  Assert.IsTrue((TT2a1.PathStr(FPc.J, 'exit_code') = '0') and (TT2a1.PathStr(FS1.J, 'exit_code') = '1'),
    'G3a single apply/1 carries exit_code = the process exit code (0 and 1): ok=' + TT2a1.PathStr(FPc.J, 'exit_code') + ' refused=' + TT2a1.PathStr(FS1.J, 'exit_code'));
end;

procedure TDLT2a1ApplyBatchGapsTest.G3bBatchUnitExitCodes;
begin
  Assert.IsTrue((TT2a1.PathStr(FB.J, 'units[0].exit_code') = '0') and (TT2a1.PathStr(FB.J, 'units[1].exit_code') = '1'),
    'G3b batch units[i].exit_code: 0 for the ok unit, 1 for the refusal: ' + FB.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G1aNoProgressByDefault;
begin
  Assert.AreEqual<Integer>(0, Length(ProgressLines(FB.Err)), 'G1a without --progress: no progress line on stderr: ' + FB.Err);
end;

procedure TDLT2a1ApplyBatchGapsTest.G1bOneLinePerUnit;
begin
  Assert.AreEqual<Integer>(2, Length(ProgressLines(FBp.Err)), 'G1b --progress: exactly one stderr line per unit (2): ' + FBp.Err);
end;

procedure TDLT2a1ApplyBatchGapsTest.G1cLineFields;
begin
  var Pl: TArray<TJSONValue>:= ProgressLines(FBp.Err);
  Assert.AreEqual<Integer>(2, Length(Pl), 'G1c precondition: two progress lines');
  Assert.IsTrue((TT2a1.PathStr(Pl[0], 'verb') = 'convert-apply') and (TT2a1.PathStr(Pl[0], 'unit_done') = '1') and (TT2a1.PathStr(Pl[1], 'unit_done') = '2') and  // dl:ok boolean-expression-complexity@9740 -- REVIEWED 2026-12-03 DTEST2a: one assertion mirrors the old runner single Check expression
    (TT2a1.PathStr(Pl[0], 'units') = '2') and (TT2a1.PathStr(Pl[0], 'unit') = P('MixForm.pas')) and (TT2a1.PathStr(Pl[1], 'unit') = P('LooseForm.pas')),
    'G1c lines name verb, unit_done 1..N, units N, unit path in --unit order: ' + FBp.Err);
end;

procedure TDLT2a1ApplyBatchGapsTest.G1dLineFlags;
begin
  var Pl: TArray<TJSONValue>:= ProgressLines(FBp.Err);
  Assert.AreEqual<Integer>(2, Length(Pl), 'G1d precondition: two progress lines');
  Assert.IsTrue((TT2a1.PathStr(Pl[0], 'ok') = 'true') and (TT2a1.PathStr(Pl[0], 'exit_code') = '0') and (TT2a1.PathStr(Pl[1], 'ok') = 'false') and
    (TT2a1.PathStr(Pl[1], 'refused') = 'true') and (TT2a1.PathStr(Pl[1], 'exit_code') = '1'), 'G1d lines carry ok / refused / exit_code per unit: ' + FBp.Err);
end;

procedure TDLT2a1ApplyBatchGapsTest.G1eStdoutIdentical;
begin
  Assert.IsTrue((FBp.Out = FB.Out) and (FBp.Code = FB.Code), 'G1e stdout is byte-identical with and without --progress (exit identical): with=' + IntToStr(Length(FBp.Out)) + ' without=' + IntToStr(Length(FB.Out)));
end;

procedure TDLT2a1ApplyBatchGapsTest.G1fNoProgressOnStdout;
begin
  Assert.IsFalse(FBp.Out.Contains('"progress"'), 'G1f --progress never writes a progress line to stdout: ' + FBp.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.CL6aBadCastlibBatch;
begin
  Assert.IsTrue((FBb.Code = 6) and (TT2a1.PathStr(FBb.J, 'schema') = 'apply-batch/1') and (TT2a1.PathStr(FBb.J, 'exit_code') = '6') and  // dl:ok boolean-expression-complexity@1c92, magic-literal@1c92 -- REVIEWED 2026-12-03 DTEST2a: one assertion mirrors the old runner single Check expression; REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
    (TT2a1.PathStr(FBb.J, 'units[0].exit_code') = '6') and (TT2a1.PathStr(FBb.J, 'units[1].exit_code') = '6') and
    TT2a1.PathStr(FBb.J, 'units[0].error').Contains('bad.castlib') and TT2a1.PathStr(FBb.J, 'units[1].error').Contains('strip-zip'),
    'CL6a bad castlib batch: exit 6, apply-batch/1 with 2 units each exit_code 6 naming the castlib: ' + FBb.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.CL6bBadCastlibWritesNothing;
begin
  Assert.IsTrue(FCl6bIdentical and (FBackups = 0), 'CL6b bad castlib --apply: both units (.pas and .dfm) byte-identical, no backups; identical=' + BoolToStr(FCl6bIdentical, True) + ' backups=' + IntToStr(FBackups));
end;

procedure TDLT2a1ApplyBatchGapsTest.CL6cBadCastlibSingle;
begin
  Assert.IsTrue((FBs.Code = 6) and (TT2a1.PathStr(FBs.J, 'exit_code') = '6') and (TT2a1.PathStr(FBs.J, 'ok') = 'false') and FCl6cUntouched,  // dl:ok magic-literal@8534 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
    'CL6c bad castlib single --unit: exit 6, bare apply/1 exit_code 6, unit untouched: ' + FBs.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.CL6dValidCastlibPlans;
begin
  Assert.IsTrue((FBg.Code <> 6) and (TT2a1.PathStr(FBg.J, 'units[0].ok') = 'true') and (StrToIntDef(TT2a1.PathStr(FBg.J, 'units[0].edits_count'), 0) > 0),  // dl:ok magic-literal@538b -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
    'CL6d POSITIVE CONTROL a valid castlib batch still plans (units[0] ok, edits > 0, exit != 6): ' + FBg.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2fBatchApply;
begin
  Assert.IsTrue((FBa.Code = 1) and (TT2a1.PathStr(FBa.J, 'refused_count') = '1'), 'G2f batch --apply: exit 1, refused_count 1: ' + FBa.Out);
end;

procedure TDLT2a1ApplyBatchGapsTest.G2gRefusedUntouched;
begin
  Assert.IsTrue(FG2gIdentical, 'G2g LooseForm.pas is byte-identical (refused, nothing written)');
end;

procedure TDLT2a1ApplyBatchGapsTest.P3IndexedWritten;
begin
  Assert.IsTrue(FP3Written, 'P3 POSITIVE CONTROL MixForm.pas WAS written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1ApplyBatchGapsTest);

end.
