unit DLT.T2c3.Multiblock;

/// <summary>`convert-apply` validates EVERY #convert block of a rule book against that block's OWN
/// From/To property trees (not the first block's, not a union), and its freshness guard covers the
/// same blocks: M good two-block book, B block-1-only path in block 2, W free #mapping checked against
/// the applying block, O unapplied mapping not tree-checked, S every block validated by default,
/// T bare / unresolved headers, P mapping applied by two blocks, C shared type built once, I inherited
/// objects and refusal controls, G/F freshness over every block.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_multiblock.ps1 (42 checks -> 42 tests, same
/// fixtures [fixtures\multiblock], same arguments, same assertions; the runner output has no CR, so
/// the twin strips CR from engine output before matching). One scratch folder, one index, the runs are
/// made once in SetupFixture in the runner's order (the I/G/F arms mutate files). Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_multiblock.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3MultiblockTest = class
  strict private
    FWork: string;
    FDb: string;
    FRuns: TCARuns;
    FVCode: Integer;
    FVOut: string;
    FVDbExists: Boolean;
    FI3ClassesLeft: Boolean;
    FI4Same: Boolean;
    FG2Same: Boolean;
    FF3Same: Boolean;
    function P(const pName: string): string;
    procedure Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
    function O(const pKey: string): string;
    function ErrLines(const pKey: string): TArray<string>;
    class function CountRx(const pLines: TArray<string>; const pPattern: string): Integer;
  public
    /// <summary>Stages the fixture, indexes it and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the run recorder and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built (exit 0 and the db exists).</summary>
    [Test] procedure V_FixtureIndexBuilt;
    /// <summary>M1: two-block book dry run exits 0.</summary>
    [Test] procedure M1_TwoBlockDryRunExit0;
    /// <summary>M2: no "not found in" line anywhere.</summary>
    [Test] procedure M2_NoNotFoundLine;
    /// <summary>M3: both blocks' instances are converted (2 instance(s) converted).</summary>
    [Test] procedure M3_BothInstancesConverted;
    /// <summary>B1: bad block-2 link exits 1.</summary>
    [Test] procedure B1_BadBlock2LinkExit1;
    /// <summary>B2: exactly two rule errors, both on line 5, none on line 4.</summary>
    [Test] procedure B2_TwoErrorsBothOnLine5;
    /// <summary>B3: the FromPath error names Down.</summary>
    [Test] procedure B3_FromPathErrorNamesDown;
    /// <summary>B4: the ToPath error names Down.</summary>
    [Test] procedure B4_ToPathErrorNamesDown;
    /// <summary>W1: bad #when path in an applied mapping exits 1.</summary>
    [Test] procedure W1_BadWhenPathExit1;
    /// <summary>W2: exactly one rule error, on mapping line 2, naming NoKind and its block.</summary>
    [Test] procedure W2_OneErrorOnMappingLine;
    /// <summary>O1: book with an unapplied mapping exits 0.</summary>
    [Test] procedure O1_UnappliedMappingExit0;
    /// <summary>O2: no "not found in" line for the unapplied mapping.</summary>
    [Test] procedure O2_NoNotFoundLine;
    /// <summary>S1: the bogus link in a block with no instance fails (exit 1).</summary>
    [Test] procedure S1_BogusLinkInUnusedBlockExit1;
    /// <summary>S2: the bogus link on line 11 fails on both sides.</summary>
    [Test] procedure S2_Line11FailsBothSides;
    /// <summary>S3: unresolved types on line 12 REFUSE the unit as an index gap, before any rule error.</summary>
    [Test] procedure S3_UnresolvedTypesRefused;
    /// <summary>S4: nothing is listed as not validated.</summary>
    [Test] procedure S4_NothingNotValidated;
    /// <summary>S5: json ok=false, no blocks_not_validated key, the line-11 errors carried.</summary>
    [Test] procedure S5_JsonNoBlocksNotValidated;
    /// <summary>S6: --validate-all-blocks is an unknown option (exit 3).</summary>
    [Test] procedure S6_ValidateAllBlocksUnknown;
    /// <summary>T1: bare header + bogus link: exit 1, the link fails on line 2.</summary>
    [Test] procedure T1_BareHeaderBogusLink;
    /// <summary>T2: qualified type that does not exist: REFUSED naming it and its line 1.</summary>
    [Test] procedure T2_GhostTypeRefused;
    /// <summary>P1: exit 1 with exactly four errors.</summary>
    [Test] procedure P1_FourErrors;
    /// <summary>P2: line 2 fails twice against block line 4.</summary>
    [Test] procedure P2_Line2FailsTwice;
    /// <summary>P3: line 3 fails twice against block line 7.</summary>
    [Test] procedure P3_Line3FailsTwice;
    /// <summary>C1: shared-type book dry run ok.</summary>
    [Test] procedure C1_SharedDryRunOk;
    /// <summary>C2: classes_built = 3 across validation and plan.</summary>
    [Test] procedure C2_ClassesBuiltThree;
    /// <summary>C3: both instances converted.</summary>
    [Test] procedure C3_BothConverted;
    /// <summary>I1: json dry run exit 0, ok, refused=false, no R6 text.</summary>
    [Test] procedure I1_InheritedNotRefused;
    /// <summary>I2: inherited[] reports btn1 declared in MyForm, unconverted.</summary>
    [Test] procedure I2_InheritedReportsBtn1;
    /// <summary>I3a: default: Classes no --db knows is KEPT with unit-rule-unverified.</summary>
    [Test] procedure I3a_ClassesKeptUnverified;
    /// <summary>I3: --apply --no-reconcile-uses: exit 0, no REFUSED, Classes gone from InhForm.pas.</summary>
    [Test] procedure I3_ApplyNoReconcileUses;
    /// <summary>I4: InhForm.dfm is byte-identical.</summary>
    [Test] procedure I4_InhDfmByteIdentical;
    /// <summary>I6: control: rule failure is ok=false, refused=false (bool), reason ''.</summary>
    [Test] procedure I6_ControlFailureNotRefused;
    /// <summary>I7: control: text mode keeps the ERROR line and prints no REFUSED line.</summary>
    [Test] procedure I7_ControlTextMode;
    /// <summary>I8: control: a successful run has refused=false (bool) and reason ''.</summary>
    [Test] procedure I8_ControlSuccess;
    /// <summary>I9: control: an unreadable rules file is an ERROR (exit 2), never a refusal.</summary>
    [Test] procedure I9_ControlUnreadableRules;
    /// <summary>G1: a stale unit behind an unused block WARNS on a dry run naming LibG.pas.</summary>
    [Test] procedure G1_StaleUnusedBlockWarns;
    /// <summary>G2: a unit-rules-only --apply is REFUSED over that stale type; Plain.pas untouched.</summary>
    [Test] procedure G2_UnitRulesApplyRefused;
    /// <summary>F0: control: freshly indexed, no freshness warning.</summary>
    [Test] procedure F0_ControlFresh;
    /// <summary>F1: dry run warns that block 2's unit is stale.</summary>
    [Test] procedure F1_DryRunWarnsBlock2;
    /// <summary>F2: --apply refuses on block 2's stale unit.</summary>
    [Test] procedure F2_ApplyRefusesBlock2;
    /// <summary>F3: the refused --apply wrote nothing.</summary>
    [Test] procedure F3_RefusedWroteNothing;
    /// <summary>F4: block 1's fresh unit is not reported.</summary>
    [Test] procedure F4_Block1NotReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

function IsBool(pRoot: TJSONValue; const pPath, pWant: string): Boolean;
begin
  Result:= (TCA.Node(pRoot, pPath) is TJSONBool) and (TCA.Str(pRoot, pPath) = pWant);
end;

function IsEmptyString(pRoot: TJSONValue; const pPath: string): Boolean;
begin
  var N: TJSONValue:= TCA.Node(pRoot, pPath);
  Result:= (N is TJSONString) and (N.Value = '');
end;

function CountWhere(pRoot: TJSONValue; const pArray, pM1, pV1, pM2, pV2: string): Integer;
begin
  Result:= 0;
  var A: TJSONValue:= TCA.Node(pRoot, pArray);
  if A is TJSONArray then
    for var E: TJSONValue in TJSONArray(A) do
      if SameText(TCA.Str(E, pM1), pV1) and ((pM2 = '') or SameText(TCA.Str(E, pM2), pV2)) then
        Inc(Result);
end;

function TDLT2c3MultiblockTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3MultiblockTest.Go(const pKey, pUnit, pRules: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', P(pUnit), '--rules', P(pRules), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  FRuns.Run(pKey, Args, FWork);
end;

function TDLT2c3MultiblockTest.O(const pKey: string): string;
begin
  Result:= FRuns.Out(pKey).Replace(#13, '');
end;

function TDLT2c3MultiblockTest.ErrLines(const pKey: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in O(pKey).Split([#10]) do
    if TCA.Rx(L, '^\s+line \d+: ') then
      Result:= Result + [L];
end;

class function TDLT2c3MultiblockTest.CountRx(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TCA.Rx(L, pPattern) then
      Inc(Result);
end;

procedure TDLT2c3MultiblockTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-multiblock');
  FRuns:= TCARuns.Create;
  TCA.Put(FWork, 'multiblock', ['LibAB.pas', 'LibCD.pas', 'MyForm.pas', 'MyForm.dfm', 'good.rules', 'bad-link.rules',
    'bad-map.rules', 'orphan.rules', 'fresh.rules', 'LibG.pas', 'InhForm.pas', 'InhForm.dfm', 'Plain.pas', 'scope.rules',
    'gscope.rules', 'bare.rules', 'ghost.rules', 'map2.rules', 'shared.rules', 'inh.rules']);
  TCA.Write(P('scopeghost.rules'), TCA.Fixture('multiblock', 'scope.rules').TrimRight + #10 + '#convert LibX.TGhost -> LibX.TNone, LibX' + #10);
  FDb:= P('fx.sqlite');
  var Ix: TDLRunResult:= TCA.Run(['index', FWork, '--db', FDb], FWork);
  FVCode:= Ix.ExitCode;
  FVOut:= Ix.Both;
  FVDbExists:= TFile.Exists(FDb);
  Go('M', 'MyForm.pas', 'good.rules', []);
  Go('B', 'MyForm.pas', 'bad-link.rules', []);
  Go('W', 'MyForm.pas', 'bad-map.rules', []);
  Go('O', 'MyForm.pas', 'orphan.rules', []);
  Go('S', 'MyForm.pas', 'scope.rules', []);
  Go('S3', 'MyForm.pas', 'scopeghost.rules', []);
  Go('S5', 'MyForm.pas', 'scope.rules', ['--format', 'json']);
  Go('S6', 'MyForm.pas', 'scope.rules', ['--validate-all-blocks']);
  Go('T1', 'MyForm.pas', 'bare.rules', []);
  Go('T2', 'MyForm.pas', 'ghost.rules', []);
  Go('P', 'MyForm.pas', 'map2.rules', []);
  Go('C', 'MyForm.pas', 'shared.rules', ['--format', 'json']);
  var Hd: string:= TCA.Hash(P('InhForm.dfm'));
  Go('I1', 'InhForm.pas', 'inh.rules', ['--format', 'json']);
  Go('I3a', 'InhForm.pas', 'inh.rules', ['--format', 'json']);
  Go('I3', 'InhForm.pas', 'inh.rules', ['--apply', '--no-backup', '--no-reconcile-uses']);
  FI3ClassesLeft:= TCA.Rx(TCA.Text(P('InhForm.pas')), '\bClasses\b');
  FI4Same:= TCA.Hash(P('InhForm.dfm')) = Hd;
  Go('I6', 'MyForm.pas', 'bare.rules', ['--format', 'json']);
  Go('I7', 'MyForm.pas', 'bare.rules', []);
  Go('I8', 'MyForm.pas', 'shared.rules', ['--format', 'json']);
  var Lock: TFileStream:= TFileStream.Create(P('shared.rules'), fmOpenRead or fmShareExclusive);
  try
    Go('I9', 'MyForm.pas', 'shared.rules', ['--format', 'json']);
  finally
    Lock.Free;
  end;
  TFile.AppendAllText(P('LibG.pas'), '{ edited after indexing }'#13#10, TEncoding.ASCII);
  Go('G1', 'MyForm.pas', 'gscope.rules', []);
  var Hp: string:= TCA.Hash(P('Plain.pas'));
  Go('G2', 'Plain.pas', 'gscope.rules', ['--apply', '--no-backup']);
  FG2Same:= TCA.Hash(P('Plain.pas')) = Hp;
  Go('F0', 'MyForm.pas', 'fresh.rules', []);
  TFile.AppendAllText(P('LibCD.pas'), '{ edited after indexing }'#13#10, TEncoding.ASCII);
  var H0: string:= TCA.Hash(P('MyForm.pas'));
  Go('F1', 'MyForm.pas', 'fresh.rules', []);
  Go('F2', 'MyForm.pas', 'fresh.rules', ['--apply', '--no-backup']);
  FF3Same:= TCA.Hash(P('MyForm.pas')) = H0;
end;

procedure TDLT2c3MultiblockTest.TearDownFixture;
begin
  FRuns.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3MultiblockTest.V_FixtureIndexBuilt;
begin
  Assert.IsTrue((FVCode = 0) and FVDbExists, 'exit=' + IntToStr(FVCode) + '; ' + FVOut);
end;

procedure TDLT2c3MultiblockTest.M1_TwoBlockDryRunExit0;
begin
  Assert.AreEqual(0, FRuns.Code('M'), O('M'));
end;

procedure TDLT2c3MultiblockTest.M2_NoNotFoundLine;
begin
  Assert.IsFalse(TCA.Rx(O('M'), 'not found in'), O('M'));
end;

procedure TDLT2c3MultiblockTest.M3_BothInstancesConverted;
begin
  Assert.IsTrue(TCA.Rx(O('M'), TRegEx.Escape('2 instance(s) converted')), O('M'));
end;

procedure TDLT2c3MultiblockTest.B1_BadBlock2LinkExit1;
begin
  Assert.AreEqual(1, FRuns.Code('B'), O('B'));
end;

procedure TDLT2c3MultiblockTest.B2_TwoErrorsBothOnLine5;
begin
  var E: TArray<string>:= ErrLines('B');
  Assert.IsTrue((Length(E) = 2) and (CountRx(E, '^\s+line 5: ') = Length(E)), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.B3_FromPathErrorNamesDown;
begin
  var E: TArray<string>:= ErrLines('B');
  Assert.AreEqual(1, CountRx(E, 'link FromPath not found in --from tree: Down'), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.B4_ToPathErrorNamesDown;
begin
  var E: TArray<string>:= ErrLines('B');
  Assert.AreEqual(1, CountRx(E, 'link ToPath not found in --to tree: Down'), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.W1_BadWhenPathExit1;
begin
  Assert.AreEqual(1, FRuns.Code('W'), O('W'));
end;

procedure TDLT2c3MultiblockTest.W2_OneErrorOnMappingLine;
begin
  var E: TArray<string>:= ErrLines('W');
  Assert.AreEqual(1, Integer(Length(E)), TCA.Join(E, ' | '));
  Assert.IsTrue(TCA.Rx(E[0], '^\s+line 2: mapping KindMap #when path not found in --from tree: NoKind \(#convert line 6: LibCD\.TSrcC -> LibCD\.TDstD\)$'),
    TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.O1_UnappliedMappingExit0;
begin
  Assert.AreEqual(0, FRuns.Code('O'), O('O'));
end;

procedure TDLT2c3MultiblockTest.O2_NoNotFoundLine;
begin
  Assert.IsFalse(TCA.Rx(O('O'), 'not found in'), O('O'));
end;

procedure TDLT2c3MultiblockTest.S1_BogusLinkInUnusedBlockExit1;
begin
  Assert.AreEqual(1, FRuns.Code('S'), O('S'));
end;

procedure TDLT2c3MultiblockTest.S2_Line11FailsBothSides;
begin
  var E: TArray<string>:= ErrLines('S');
  Assert.AreEqual(2, CountRx(E, '^\s+line 11: link (To|From)Path not found'), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.S3_UnresolvedTypesRefused;
begin
  Assert.AreEqual(1, FRuns.Code('S3'), O('S3'));
  Assert.IsTrue(TCA.Rx(O('S3'), '(?m)^REFUSED: ' + TRegEx.Escape('LibX.TGhost (line 12), LibX.TNone (line 12) resolve in no --db -- index gap in the library or project index; reindex, or report it, before converting') + '\r?$'),
    O('S3'));
  Assert.IsFalse(TCA.Rx(O('S3'), 'failed validation'), O('S3'));
end;

procedure TDLT2c3MultiblockTest.S4_NothingNotValidated;
begin
  Assert.IsFalse(TCA.Rx(O('S'), 'not validated here'), O('S'));
end;

procedure TDLT2c3MultiblockTest.S5_JsonNoBlocksNotValidated;
begin
  var J: TJSONValue:= FRuns.J('S5');
  Assert.IsNotNull(J, O('S5'));
  Assert.IsFalse(IsBool(J, 'ok', 'true'), O('S5'));
  Assert.IsNull(TCA.Node(J, 'blocks_not_validated'), O('S5'));
  Assert.AreEqual(2, CountWhere(J, 'rule_errors', 'line', '11', '', ''), O('S5'));
end;

procedure TDLT2c3MultiblockTest.S6_ValidateAllBlocksUnknown;
begin
  Assert.AreEqual(3, FRuns.Code('S6'), O('S6')); // dl:ok magic-literal@5e42 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
  Assert.IsTrue(TCA.Rx(O('S6'), 'Unknown argument: --validate-all-blocks'), O('S6'));
end;

procedure TDLT2c3MultiblockTest.T1_BareHeaderBogusLink;
begin
  var E: TArray<string>:= ErrLines('T1');
  Assert.AreEqual(1, FRuns.Code('T1'), O('T1'));
  Assert.AreEqual(1, Integer(Length(E)), O('T1'));
  Assert.IsTrue(TCA.Rx(E[0], '^\s+line 2: link FromPath not found in --from tree: NoSuchProp'), O('T1'));
end;

procedure TDLT2c3MultiblockTest.T2_GhostTypeRefused;
begin
  var E: TArray<string>:= ErrLines('T2');
  Assert.AreEqual(1, FRuns.Code('T2'), O('T2'));
  Assert.AreEqual(0, Integer(Length(E)), O('T2'));
  Assert.IsTrue(TCA.Rx(O('T2'), '(?m)^REFUSED: LibAB\.TNowhere \(line 1\) resolves in no --db -- index gap'), O('T2'));
end;

procedure TDLT2c3MultiblockTest.P1_FourErrors;
begin
  var E: TArray<string>:= ErrLines('P');
  Assert.AreEqual(1, FRuns.Code('P'), TCA.Join(E, ' | '));
  Assert.AreEqual(4, Integer(Length(E)), TCA.Join(E, ' | '));  // dl:ok magic-literal@0e50 -- REVIEWED 2026-12-18 TESTCONVAD: expected count / fixture line number / exit code asserted in place; it reads clearly beside the assertion
end;

procedure TDLT2c3MultiblockTest.P2_Line2FailsTwice;
begin
  var E: TArray<string>:= ErrLines('P');
  Assert.AreEqual(2, CountRx(E, '^\s+line 2: .*\(#convert line 4: LibAB\.TSrcA -> LibAB\.TDstB\)$'), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.P3_Line3FailsTwice;
begin
  var E: TArray<string>:= ErrLines('P');
  Assert.AreEqual(2, CountRx(E, '^\s+line 3: .*\(#convert line 7: LibCD\.TSrcC -> LibCD\.TDstD\)$'), TCA.Join(E, ' | '));
end;

procedure TDLT2c3MultiblockTest.C1_SharedDryRunOk;
begin
  Assert.AreEqual(0, FRuns.Code('C'), O('C'));
  Assert.IsNotNull(FRuns.J('C'), O('C'));
  Assert.IsTrue(IsBool(FRuns.J('C'), 'ok', 'true'), O('C'));
end;

procedure TDLT2c3MultiblockTest.C2_ClassesBuiltThree;
begin
  Assert.IsNotNull(FRuns.J('C'), 'no json');
  Assert.AreEqual('3', TCA.Str(FRuns.J('C'), 'classes_built'), 'classes_built');
end;

procedure TDLT2c3MultiblockTest.C3_BothConverted;
begin
  Assert.IsNotNull(FRuns.J('C'), 'no json');
  Assert.AreEqual(2, TCA.Count(FRuns.J('C'), 'converted'), O('C'));
end;

procedure TDLT2c3MultiblockTest.I1_InheritedNotRefused;
begin
  var J: TJSONValue:= FRuns.J('I1');
  Assert.AreEqual(0, FRuns.Code('I1'), O('I1'));
  Assert.IsNotNull(J, O('I1'));
  Assert.IsTrue(IsBool(J, 'ok', 'true'), O('I1'));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O('I1'));
  Assert.IsFalse(TCA.Rx(O('I1'), 'are not converted yet'), O('I1'));
end;

procedure TDLT2c3MultiblockTest.I2_InheritedReportsBtn1;
begin
  var J: TJSONValue:= FRuns.J('I1');
  Assert.IsNotNull(J, O('I1'));
  Assert.AreEqual(1, TCA.Count(J, 'inherited'), O('I1'));
  Assert.IsTrue(SameText(TCA.Str(J, 'inherited[0].name'), 'btn1'), O('I1'));
  Assert.IsTrue(SameText(TCA.Str(J, 'inherited[0].ancestor_unit'), 'MyForm'), O('I1'));
  Assert.IsTrue(SameText(TCA.Str(J, 'inherited[0].ancestor_state'), 'unconverted'), O('I1'));
end;

procedure TDLT2c3MultiblockTest.I3a_ClassesKeptUnverified;
begin
  var J: TJSONValue:= FRuns.J('I3a');
  Assert.AreEqual(0, FRuns.Code('I3a'), O('I3a'));
  Assert.IsNotNull(J, O('I3a'));
  Assert.AreEqual(1, CountWhere(J, 'uses', 'action', 'kept', 'unit', 'Classes'), O('I3a'));
  Assert.AreEqual(1, CountWhere(J, 'items', 'kind', 'unit-rule-unverified', '', ''), O('I3a'));
end;

procedure TDLT2c3MultiblockTest.I3_ApplyNoReconcileUses;
begin
  Assert.AreEqual(0, FRuns.Code('I3'), O('I3'));
  Assert.IsFalse(TCA.Rx(O('I3'), '(?m)^REFUSED'), O('I3'));
  Assert.IsFalse(FI3ClassesLeft, 'Classes still in InhForm.pas');
end;

procedure TDLT2c3MultiblockTest.I4_InhDfmByteIdentical;
begin
  Assert.IsTrue(FI4Same, 'InhForm.dfm changed');
end;

procedure TDLT2c3MultiblockTest.I6_ControlFailureNotRefused;
begin
  var J: TJSONValue:= FRuns.J('I6');
  Assert.AreEqual(1, FRuns.Code('I6'), O('I6'));
  Assert.IsNotNull(J, O('I6'));
  Assert.IsFalse(IsBool(J, 'ok', 'true'), O('I6'));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O('I6'));
  Assert.IsTrue(IsEmptyString(J, 'reason'), O('I6'));
end;

procedure TDLT2c3MultiblockTest.I7_ControlTextMode;
begin
  Assert.AreEqual(1, FRuns.Code('I7'), O('I7'));
  Assert.IsTrue(TCA.Rx(O('I7'), '(?m)^ERROR: conversion rules failed validation:'), O('I7'));
  Assert.IsFalse(TCA.Rx(O('I7'), 'REFUSED'), O('I7'));
end;

procedure TDLT2c3MultiblockTest.I8_ControlSuccess;
begin
  var J: TJSONValue:= FRuns.J('I8');
  Assert.AreEqual(0, FRuns.Code('I8'), O('I8'));
  Assert.IsNotNull(J, O('I8'));
  Assert.IsTrue(IsBool(J, 'ok', 'true'), O('I8'));
  Assert.IsTrue(IsBool(J, 'refused', 'false'), O('I8'));
  Assert.IsTrue(IsEmptyString(J, 'reason'), O('I8'));
end;

procedure TDLT2c3MultiblockTest.I9_ControlUnreadableRules;
begin
  Assert.AreEqual(2, FRuns.Code('I9'), O('I9'));
  Assert.IsTrue(TCA.Rx(O('I9'), 'ERROR: cannot read rules file'), O('I9'));
  Assert.IsFalse(TCA.Rx(O('I9'), 'REFUSED'), O('I9'));
  Assert.IsFalse(TCA.Rx(O('I9'), '"refused"\s*:\s*true'), O('I9'));
end;

procedure TDLT2c3MultiblockTest.G1_StaleUnusedBlockWarns;
begin
  Assert.AreEqual(0, FRuns.Code('G1'), O('G1'));
  Assert.IsTrue(TCA.Rx(O('G1'), 'WARNING: freshness guard failed'), O('G1'));
  Assert.IsTrue(TCA.Rx(O('G1'), 'TSrcG: index is stale for .*LibG\.pas'), O('G1'));
end;

procedure TDLT2c3MultiblockTest.G2_UnitRulesApplyRefused;
begin
  Assert.AreEqual(1, FRuns.Code('G2'), O('G2'));
  Assert.IsTrue(TCA.Rx(O('G2'), 'refusing to --apply'), O('G2'));
  Assert.IsTrue(FG2Same, 'Plain.pas changed');
end;

procedure TDLT2c3MultiblockTest.F0_ControlFresh;
begin
  Assert.AreEqual(0, FRuns.Code('F0'), O('F0'));
  Assert.IsFalse(TCA.Rx(O('F0'), 'freshness guard failed'), O('F0'));
end;

procedure TDLT2c3MultiblockTest.F1_DryRunWarnsBlock2;
begin
  Assert.AreEqual(0, FRuns.Code('F1'), O('F1'));
  Assert.IsTrue(TCA.Rx(O('F1'), 'WARNING: freshness guard failed'), O('F1'));
  Assert.IsTrue(TCA.Rx(O('F1'), 'TSrcC: index is stale for .*LibCD\.pas'), O('F1'));
  Assert.IsTrue(TCA.Rx(O('F1'), 'TDstD: index is stale for .*LibCD\.pas'), O('F1'));
end;

procedure TDLT2c3MultiblockTest.F2_ApplyRefusesBlock2;
begin
  Assert.AreEqual(1, FRuns.Code('F2'), O('F2'));
  Assert.IsTrue(TCA.Rx(O('F2'), 'refusing to --apply'), O('F2'));
  Assert.IsTrue(TCA.Rx(O('F2'), 'LibCD\.pas'), O('F2'));
end;

procedure TDLT2c3MultiblockTest.F3_RefusedWroteNothing;
begin
  Assert.IsTrue(FF3Same, 'MyForm.pas changed');
end;

procedure TDLT2c3MultiblockTest.F4_Block1NotReported;
begin
  Assert.IsFalse(TCA.Rx(O('F2'), 'LibAB\.pas'), O('F2'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3MultiblockTest);

end.
