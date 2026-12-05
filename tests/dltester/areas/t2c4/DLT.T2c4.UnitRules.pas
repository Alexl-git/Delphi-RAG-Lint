unit DLT.T2c4.UnitRules;

/// <summary>`convert-apply` applies a rule book's UNIT rules (#unuse / #use / #useswap): per-unit remove/add keeping the section,
/// #use into the implementation uses, no edit when a swap's Old is absent, ADD wins, a conditional entry refuses the unit,
/// no sibling .dfm, R26 (a removal never strands an unconverted instance; --only skips instead), C13 (a From type in no --db
/// refuses the unit) and `info --json` advertising capabilities.apply_unit_rules.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_unit_rules.ps1 (every Check -> one test, same expectations; fixtures are
/// copied from tests\autotest\fixtures\unitrules into a scratch folder; the dcc64 compile goes through TC4Fx). The runs happen
/// once, in order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_unit_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4UnitRulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Copies and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure UnitRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2a1;

const
  GHOST_REASON = 'TGhostBtn (line 2) resolves in no --db -- index gap in the library or project index; reindex, or report it, before converting';

/// <summary>The lines joined, each ended by CRLF (the .pas fixtures are CRLF).</summary>
function L(const pLines: array of string): string;
begin
  Result:= '';
  for var S: string in pLines do
    Result:= Result + S + #13#10;
end;

/// <summary>Unit rules run on a fixture unit of the scratch folder with the fixture's rule book.</summary>
function Ap(pFx: TC4Fx; const pUnit, pRules: string; const pExtra: array of string): TC4Res;
begin
  Result:= pFx.Apply(pFx.P(pUnit), pFx.P(pRules), pExtra);
end;

/// <summary>True when the file still has the bytes it had when it was snapshotted.</summary>
function Same(pFx: TC4Fx; const pName: string): Boolean;
begin
  Result:= C4SameBytes(pFx.Bytes(pName), pFx.Orig(pName));
end;

/// <summary>An integer field of the result, -1 when the field is absent (so a count of 0 is not vacuous).</summary>
function JI(pJ: TJSONValue; const pKey: string): Integer;
begin
  Result:= (if (pJ <> nil) and (pJ.FindValue(pKey) <> nil) then C4Int(pJ, pKey) else -1);
end;

/// <summary>True when the field is the JSON literal false.</summary>
function IsFalse(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= TT2a1.Path(pJ, pPath) is TJSONFalse;
end;

/// <summary>The uses[] rows of one action.</summary>
function Rows(pJ: TJSONValue; const pAction: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, 'uses') do
    if C4Str(O, 'action') = pAction then
      Result:= Result + [O];
end;

/// <summary>Number of lines of a text that match a pattern.</summary>
function LinesRx(const pText, pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in pText.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(S, pPattern) then
      Inc(Result);
end;

/// <summary>Number of warnings/items strings of a field that match a pattern.</summary>
function StrsRx(pJ: TJSONValue; const pPath, pPattern: string): Integer;
begin
  Result:= 0;
  for var S: string in C4Strs(pJ, pPath) do
    if C4Rx(S, pPattern) then
      Inc(Result);
end;

procedure TDLT2c4UnitRulesTest.SetupFixture;  // dl:ok cognitive-complexity@146c, cyclomatic-complexity@338c, method-too-long@5ab8 -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4unitrules');
  try
    Fx.CopyFixture('tests\autotest\fixtures\unitrules');
    var R: TC4Res:= Fx.Index;
    FRec.Add('V', TFile.Exists(Fx.Db), R.Out);
    Fx.Snapshot(['SwapIntf.pas', 'Ifdef.pas', 'MixIfdef.pas', 'MixIfdef.dfm', 'NoOld.pas', 'AddWins.pas', 'Truncated.pas', 'R26Form.pas',
      'R26Form.dfm', 'R26Inh.pas', 'GhostForm.pas', 'GhostForm.dfm']);

    // ---- (h) info --json advertises the capability as JSON true
    R:= Fx.Run(['info', '--json']);
    var J: TJSONValue:= R.J;
    FRec.Add('H1', R.Code = 0, R.Out);
    FRec.Add('H2', (J <> nil) and C4IsTrue(J, 'capabilities.apply_unit_rules'), R.Out);

    // ---- (i) dry run: the plan is reported, nothing is written
    R:= Ap(Fx, 'SwapIntf.pas', 'swap.rules', ['--format', 'json']);
    J:= R.J;
    FRec.Add('I1', R.Code = 0, R.Out);
    FRec.Add('I2', Same(Fx, 'SwapIntf.pas'));
    FRec.Add('I3', (J <> nil) and C4IsTrue(J, 'ok') and (JI(J, 'uses_removed') = 1) and (JI(J, 'uses_added') = 2), R.Out);
    var Rm: TArray<TJSONObject>:= Rows(J, 'remove');
    var Ad: TArray<TJSONObject>:= Rows(J, 'add');
    FRec.Add('I4', (Length(Rm) = 1) and (C4Str(Rm[0], 'unit') = 'OldU') and (C4Str(Rm[0], 'section') = 'interface') and (C4Int(Rm[0], 'line') = 6) and  // dl:ok magic-literal@cedd -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      (C4Str(Rm[0], 'rule') = '#useswap OldU -> NewU1, NewU2'), R.Out);
    FRec.Add('I5', (Length(Ad) = 2) and (C4Str(Ad[0], 'unit') = 'NewU1') and (C4Str(Ad[1], 'unit') = 'NewU2') and (C4Str(Ad[0], 'section') = 'interface') and
      (C4Str(Ad[1], 'section') = 'interface'), R.Out);
    FRec.Add('I6', C4Str(J, 'component_part') = 'skipped-no-dfm', R.Out);
    R:= Ap(Fx, 'SwapIntf.pas', 'swap.rules', []);
    FRec.Add('I7', C4Rx(R.Out, '(?m)^\s+remove OldU \(interface, line 6\) -- #useswap OldU -> NewU1, NewU2\r?$') and
      C4Rx(R.Out, '(?m)^\s+add NewU1 \(interface, line 6\)') and C4Rx(R.Out, '(?m)^\s+add NewU2 \(interface, line 6\)') and C4Rx(R.Out, 'dfm: none'), R.Out);
    FRec.Add('I8', Same(Fx, 'SwapIntf.pas'));

    // ---- (a) Old in interface -> both News land in interface
    R:= Ap(Fx, 'SwapIntf.pas', 'swap.rules', ['--apply', '--no-backup']);
    var T: string:= Fx.Text('SwapIntf.pas');
    FRec.Add('A1', R.Code = 0, R.Out);
    FRec.Add('A2', T.Contains(L(['interface', '', 'uses', '  KeepU, NewU1, NewU2;'])), T);
    FRec.Add('A3', T.Contains(L(['implementation', '', 'uses', '  OtherU;'])), T);

    // ---- (b) Old in implementation -> News land in implementation
    R:= Ap(Fx, 'SwapImpl.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('SwapImpl.pas');
    FRec.Add('B1', R.Code = 0, R.Out);
    FRec.Add('B2', T.Contains(L(['uses', '  OtherU, NewU1, NewU2;'])), T);
    FRec.Add('B3', T.Contains(L(['interface', '', 'uses', '  KeepU;'])), T);

    // ---- (c) New already in the OTHER section -> not added again
    R:= Ap(Fx, 'AlreadyHas.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('AlreadyHas.pas');
    FRec.Add('C1', R.Code = 0, R.Out);
    FRec.Add('C2', T.Contains(L(['uses', '  KeepU, NewU2;'])), T);
    FRec.Add('C3', C4Cnt(T, '\bNewU1\b') = 1, T);

    // ---- (d) multi-line clause, a comment and an in '...' path
    R:= Ap(Fx, 'Multiline.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('Multiline.pas');
    FRec.Add('D1', R.Code = 0, R.Out);
    FRec.Add('D2', T.Contains(L(['uses', '  KeepU,     // keep me', '  { the old one }', '  OtherU, NewU1, NewU2;'])), T);
    FRec.Add('D3', T.Contains(L(['uses', '  Keep2U;'])), T);
    FRec.Add('D4', not C4Rx(T, ',\s*;') and not C4Rx(T, '(?i)\buses\s*;') and not C4Rx(T, '''OldU\.pas'''), T);

    // ---- (e) removing the only entry removes the whole clause
    R:= Ap(Fx, 'LastEntry.pas', 'unuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('LastEntry.pas');
    var Want: string:= L(['unit LastEntry;', '', 'interface', '', 'uses', '  KeepU;', '', 'implementation', '', 'const', '  LAST_C = 2;', '']) + 'end.';
    FRec.Add('E1', R.Code = 0, R.Out);
    FRec.Add('E2', T = Want, 'got:'#10 + T);

    // ---- (f) Old inside {$IFDEF} -> refused, file unchanged
    var Rf: TC4Res:= Ap(Fx, 'Ifdef.pas', 'swap.rules', ['--apply', '--no-backup']);
    FRec.Add('F1', Rf.Code = 1, Rf.Out);
    FRec.Add('F2', C4Rx(Rf.Out, '(?i)conditional'), Rf.Out);
    FRec.Add('F3', Same(Fx, 'Ifdef.pas'));
    R:= Ap(Fx, 'Ifdef.pas', 'swap.rules', ['--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    FRec.Add('F6', (J <> nil) and not C4IsTrue(J, 'ok') and C4IsTrue(J, 'refused') and C4Rx(C4Str(J, 'reason'), 'conditional') and
      (C4Str(J, 'reason') = C4Str(J, 'error')), R.Out);
    FRec.Add('F7', (J <> nil) and (LinesRx(Rf.Out, '^REFUSED: ' + TRegEx.Escape(C4Str(J, 'reason')) + '\r?$') = 1) and (LinesRx(Rf.Out, '^REFUSED: ') = 1) and
      (LinesRx(Rf.Out, '^ERROR:') = 0), Rf.Out);
    FRec.Add('F8', Same(Fx, 'Ifdef.pas'));
    R:= Ap(Fx, 'MixIfdef.pas', 'mixifdef.rules', ['--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    FRec.Add('F9', (R.Code = 1) and (J <> nil) and not C4IsTrue(J, 'ok') and C4IsTrue(J, 'refused') and C4Rx(C4Str(J, 'reason'), 'conditional'), R.Out);
    FRec.Add('F10', Same(Fx, 'MixIfdef.pas') and Same(Fx, 'MixIfdef.dfm'));
    R:= Ap(Fx, 'MixIfdef.pas', 'mixifdef.rules', ['--apply', '--no-backup']);
    FRec.Add('F11', (R.Code = 1) and C4Rx(R.Out, '(?m)^REFUSED: .*conditional'), R.Out);
    R:= Ap(Fx, 'NoOld.pas', 'swap.rules', ['--format', 'json']);
    J:= R.J;
    FRec.Add('F12', (J <> nil) and C4IsTrue(J, 'ok') and IsFalse(J, 'refused') and (TT2a1.Path(J, 'reason') <> nil) and (C4Str(J, 'reason') = ''), R.Out);

    // ---- an UNCONDITIONAL Old beside a conditional neighbour is removed safely
    R:= Ap(Fx, 'IfdefNeighbour.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('IfdefNeighbour.pas');
    FRec.Add('F4', R.Code = 0, R.Out);
    FRec.Add('F5', T.Contains(L(['uses', '  KeepU, NewU1, NewU2 {$IFDEF FOO}, OtherU{$ENDIF};'])), T);

    // ---- (g) no .dfm + a book WITHOUT unit rules keeps today's exit 1
    R:= Ap(Fx, 'NoOld.pas', 'convertonly.rules', []);
    FRec.Add('G1', R.Code = 1, R.Out);
    FRec.Add('G2', C4Rx(R.Out, 'sibling \.dfm not found'), R.Out);

    // ---- R4: Old absent -> the swap makes NO edit
    R:= Ap(Fx, 'NoOld.pas', 'swap.rules', ['--format', 'json']);
    J:= R.J;
    FRec.Add('N1', (J <> nil) and C4IsTrue(J, 'ok') and (JI(J, 'uses_added') = 0) and (JI(J, 'uses_removed') = 0) and (JI(J, 'edits_count') = 0), R.Out);
    R:= Ap(Fx, 'NoOld.pas', 'swap.rules', ['--apply', '--no-backup']);
    FRec.Add('N2', R.Code = 0, R.Out);
    FRec.Add('N3', Same(Fx, 'NoOld.pas'));

    // ---- #use on a unit with NO implementation uses creates the clause
    R:= Ap(Fx, 'UseNew.pas', 'use.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('UseNew.pas');
    FRec.Add('U1', R.Code = 0, R.Out);
    FRec.Add('U2', T.Contains(L(['implementation', '', 'uses NewU1;', '']) + 'end.'), T);
    FRec.Add('U3', T.Contains(L(['uses', '  KeepU;'])), T);

    // ---- I2: a whole-clause removal on a SHARED line is performed, not only reported
    var Shapes: TArray<TArray<string>>:= [['TrailComment.pas', 'unuse.rules'], ['OneLine.pas', 'unuse.rules'], ['SwapPresent.pas', 'swap.rules']];
    for var I: Integer:= 0 to High(Shapes) do
    begin
      R:= Ap(Fx, Shapes[I][0], Shapes[I][1], ['--format', 'json']);
      J:= R.J;
      FRec.Add('V1-' + Shapes[I][0], (J <> nil) and C4IsTrue(J, 'ok') and (JI(J, 'uses_removed') = 1) and (JI(J, 'edits_count') >= 1), R.Out);
    end;
    R:= Ap(Fx, 'TrailComment.pas', 'unuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('TrailComment.pas');
    FRec.Add('V2', (R.Code = 0) and not C4Rx(T, '\bOldU\b') and T.Contains(L(['implementation', '', ' // legacy'])), T);
    R:= Ap(Fx, 'OneLine.pas', 'unuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('OneLine.pas');
    FRec.Add('V3', (R.Code = 0) and T.Contains(L(['implementation', '']) + 'end.') and not C4Rx(T, '\bOldU\b'), T);
    R:= Ap(Fx, 'SwapPresent.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('SwapPresent.pas');
    FRec.Add('V4', (R.Code = 0) and not C4Rx(T, '\bOldU\b') and (C4Cnt(T, '\bNewU1\b') = 1) and T.Contains(L(['implementation', '', ' // retired'])), T);

    // ---- I3: quote literals and a multi-line string before the uses clause
    R:= Ap(Fx, 'Quotes.pas', 'unuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('Quotes.pas');
    FRec.Add('Q1', R.Code = 0, R.Out);
    FRec.Add('Q2', T.Contains(L(['uses', '  OtherU;'])) and T.Contains(L(['    implementation uses OldU;'])), T);
    R:= Ap(Fx, 'Quote1.pas', 'unuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('Quote1.pas');
    FRec.Add('Q3', (R.Code = 0) and T.Contains(L(['uses', '  OtherU;'])), R.Out + T);

    // ---- lexer / layout shapes
    R:= Ap(Fx, 'DotSpace.pas', 'dotunuse.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('DotSpace.pas');
    FRec.Add('S1', (R.Code = 0) and T.Contains(L(['uses', '  KeepU, OtherU;'])), T);
    R:= Ap(Fx, 'ParenComments.pas', 'swap.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('ParenComments.pas');
    FRec.Add('S2', (R.Code = 0) and T.Contains(L(['uses', '  KeepU (* a *),  (* b *)OtherU, NewU1, NewU2;'])), T);
    R:= Ap(Fx, 'Truncated.pas', 'unuse.rules', ['--apply', '--no-backup']);
    FRec.Add('S3', (R.Code = 1) and C4Rx(R.Out, 'could not read the interface uses clause') and Same(Fx, 'Truncated.pas'), R.Out);

    // ---- ADD wins: a unit both added and removed is kept, not duplicated
    R:= Ap(Fx, 'AddWins.pas', 'addwins.rules', ['--format', 'json']);
    J:= R.J;
    FRec.Add('W1', (R.Code = 0) and (J <> nil) and (JI(J, 'uses_removed') = 0) and (JI(J, 'uses_added') = 0), R.Out);
    FRec.Add('W2', Same(Fx, 'AddWins.pas'));

    // ---- mixed book (#convert + unit rules) on a unit WITH a .dfm
    R:= Ap(Fx, 'MixForm.pas', 'mixed.rules', ['--apply', '--no-backup']);
    T:= Fx.Text('MixForm.pas');
    FRec.Add('M1', (R.Code = 0) and C4Rx(R.Out, '1 instance\(s\) converted'), R.Out);
    FRec.Add('M2', (C4Cnt(T, '\bLibB\b') = 1) and not C4Rx(T, '\bLibA\b') and T.Contains(L(['uses', '  Classes, LibB;'])), T);
    FRec.Add('M3', C4Rx(T, 'btnTop: TDstBtn;'), T);

    // ---- R26: a removal never takes away a unit an UNCONVERTED instance needs
    R:= Ap(Fx, 'R26Form.pas', 'r26unuse.rules', ['--only', 'btnOne', '--format', 'json']);
    J:= R.J;
    var Sk: TArray<TJSONObject>:= Rows(J, 'skipped');
    FRec.Add('R1', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok') and IsFalse(J, 'refused') and (Length(Sk) = 1) and (C4Str(Sk[0], 'unit') = 'LibA') and  // dl:ok boolean-expression-complexity@83d9 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (C4Str(Sk[0], 'rule') = '#unuse LibA') and (C4Str(Sk[0], 'reason') = 'would leave 1 unconverted instance(s) of TSrcBtn') and (JI(J, 'uses_removed') = 0), R.Out);
    var NIt: Integer:= 0;
    for var O: TJSONObject in C4Objs(J, 'items') do
      if (C4Str(O, 'kind') = 'unit-rule-skipped') and (C4Str(O, 'field') = 'warnings') and (C4Int(O, 'rule_line') = 3) then  // dl:ok magic-literal@de1a -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
        Inc(NIt);
    FRec.Add('R1b', (J <> nil) and (C4Len(J, 'converted') = 1) and (StrsRx(J, 'warnings', '^line 3: warning: #unuse LibA skipped -- it would leave 1 unconverted instance\(s\) of TSrcBtn left out by --only; LibA kept in uses$') = 1) and
      (NIt = 1), R.Out);
    R:= Ap(Fx, 'R26Form.pas', 'r26unuse.rules', ['--only', 'btnOne']);
    FRec.Add('R2', (R.Code = 0) and not C4Rx(R.Out, '(?m)^REFUSED') and C4Rx(R.Out, '(?m)^Uses: 0 removed, 1 added, 1 removal\(s\) skipped \(--only\)\r?$') and
      C4Rx(R.Out, '(?m)^\s+add LibB \(interface, line 6\) -- #convert\r?$') and
      C4Rx(R.Out, '(?m)^\s+skipped LibA \(interface, line 6\) -- #unuse LibA \(would leave 1 unconverted instance\(s\) of TSrcBtn\)\r?$'), R.Out);
    R:= Ap(Fx, 'R26Form.pas', 'r26swap.rules', ['--only', 'btnOne', '--format', 'json']);
    J:= R.J;
    Sk:= Rows(J, 'skipped');
    FRec.Add('R3', (R.Code = 0) and (J <> nil) and IsFalse(J, 'refused') and (Length(Sk) = 1) and (C4Str(Sk[0], 'rule') = '#useswap LibA -> LibB') and  // dl:ok boolean-expression-complexity@ffcc -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (Length(Rows(J, 'remove')) = 0) and (JI(J, 'edits_count') >= 1), R.Out);
    R:= Ap(Fx, 'R26Form.pas', 'r26unuse.rules', ['--only', 'btnNone', '--format', 'json']);
    J:= R.J;
    var NSk: Integer:= 0;
    for var O: TJSONObject in Rows(J, 'skipped') do
      if C4Str(O, 'reason') = 'would leave 2 unconverted instance(s) of TSrcBtn' then
        Inc(NSk);
    FRec.Add('R4', (R.Code = 0) and (J <> nil) and IsFalse(J, 'refused') and (C4Str(J, 'component_part') = 'skipped-no-instances') and (NSk = 1) and  // dl:ok boolean-expression-complexity@edae -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (StrsRx(J, 'warnings', '^line 3: warning: #unuse LibA skipped') = 1), R.Out);
    FRec.Add('R5', Same(Fx, 'R26Form.pas') and Same(Fx, 'R26Form.dfm'));
    // 1.27.0 (C9): the default uses reconciliation KEEPS LibA for the inherited btnTwo; the 1.26 refusal is pinned under --no-reconcile-uses.
    R:= Ap(Fx, 'R26Inh.pas', 'r26unuse.rules', ['--only', 'btnThree', '--format', 'json']);
    J:= R.J;
    var NKept: Integer:= 0;
    for var O: TJSONObject in Rows(J, 'kept') do
      if C4Str(O, 'unit') = 'LibA' then
        Inc(NKept);
    FRec.Add('R5a', (R.Code = 0) and (J <> nil) and not C4IsTrue(J, 'refused') and (NKept = 1) and (Length(Rows(J, 'skipped')) = 0), R.Out);
    R:= Ap(Fx, 'R26Inh.pas', 'r26unuse.rules', ['--only', 'btnThree', '--apply', '--no-backup', '--no-reconcile-uses', '--format', 'json']);
    J:= R.J;
    FRec.Add('R5b', (R.Code = 1) and (J <> nil) and C4IsTrue(J, 'refused') and (C4Str(J, 'reason') = '#unuse LibA would leave 1 unconverted instance(s) of TSrcBtn -- unit not changed') and
      Same(Fx, 'R26Inh.pas'), R.Out);
    R:= Ap(Fx, 'R26Other.pas', 'r26other.rules', ['--only', 'btnOne', '--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    T:= Fx.Text('R26Other.pas');
    FRec.Add('R6', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok') and IsFalse(J, 'refused') and (JI(J, 'uses_removed') = 1) and not C4Rx(T, '\bOldU\b') and  // dl:ok boolean-expression-complexity@cade -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      C4Rx(T, '\bLibA\b') and C4Rx(T, 'btnTwo: TSrcBtn;'), R.Out);
    R:= Ap(Fx, 'R26Form.pas', 'r26unuse.rules', ['--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    T:= Fx.Text('R26Form.pas');
    FRec.Add('R7', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok') and (C4Len(J, 'converted') = 2) and not C4Rx(T, '\bLibA\b') and C4Rx(T, '\bLibB\b'), R.Out);  // dl:ok boolean-expression-complexity@cd17 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree

    // ---- (d) C13: a #convert type that resolves in NO --db refuses the unit
    R:= Ap(Fx, 'GhostForm.pas', 'ghost.rules', ['--format', 'json']);
    J:= R.J;
    FRec.Add('Z1', (R.Code = 1) and (J <> nil) and not C4IsTrue(J, 'ok') and C4IsTrue(J, 'refused') and (C4Str(J, 'reason') = GHOST_REASON), R.Out);
    R:= Ap(Fx, 'GhostForm.pas', 'ghost.rules', []);
    FRec.Add('Z2', (R.Code = 1) and (LinesRx(R.Out, '^REFUSED: ' + TRegEx.Escape(GHOST_REASON) + '\r?$') = 1) and (LinesRx(R.Out, '^REFUSED: ') = 1) and
      not C4Rx(R.Out, 'failed validation') and (LinesRx(R.Out, '^ERROR:') = 0), R.Out);
    R:= Ap(Fx, 'GhostForm.pas', 'ghost.rules', ['--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    FRec.Add('Z3', (R.Code = 1) and (J <> nil) and C4IsTrue(J, 'refused') and (C4Str(J, 'reason') = GHOST_REASON), R.Out);
    R:= Ap(Fx, 'GhostForm.pas', 'ghost.rules', ['--apply', '--no-backup']);
    FRec.Add('Z4', (R.Code = 1) and (LinesRx(R.Out, '^REFUSED: ' + TRegEx.Escape(GHOST_REASON) + '\r?$') = 1), R.Out);
    FRec.Add('Z5', Same(Fx, 'GhostForm.pas') and Same(Fx, 'GhostForm.dfm'));
    // positive control: close the index gap and the SAME book converts
    TFile.Copy(Fx.P('GhostLib.pas.txt'), Fx.P('GhostLib.pas'), True);
    Fx.Index;
    R:= Ap(Fx, 'GhostForm.pas', 'ghost.rules', ['--apply', '--no-backup', '--format', 'json']);
    J:= R.J;
    T:= Fx.Text('GhostForm.pas');
    FRec.Add('Z6', (R.Code = 0) and (J <> nil) and C4IsTrue(J, 'ok') and IsFalse(J, 'refused') and C4Rx(T, 'btnOne: TDstBtn;') and not C4Rx(T, '\bGhostLib\b'), R.Out);  // dl:ok boolean-expression-complexity@b4a6 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree

    // ---- the backup path (default --apply) still works on a unit-rules-only run
    R:= Ap(Fx, 'Keep2U.pas', 'use.rules', ['--apply']);
    FRec.Add('K1', R.Code = 0, R.Out);
    FRec.Add('K2', Length(TDirectory.GetFiles(Fx.Work, 'Keep2U.pas.BCK*')) >= 1);

    // ---- (j) the converted units compile against the stubs
    var Cl: string:= Fx.Compile('P', ['SwapIntf', 'SwapImpl', 'AlreadyHas', 'Multiline', 'LastEntry', 'NoOld', 'AddWins', 'Keep2U', 'IfdefNeighbour',
      'UseNew', 'TrailComment', 'OneLine', 'SwapPresent', 'Quotes', 'Quote1', 'DotSpace', 'ParenComments']);
    FRec.Add('J1', Cl.Contains('BUILD_EXITCODE=0') and (LinesRx(Cl, 'Error|Fatal') = 0), Cl);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4UnitRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4UnitRulesTest.UnitRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('UnitRulesCheck', ['V', 'H1', 'H2', 'I1', 'I2', 'I3', 'I4', 'I5', 'I6', 'I7', 'I8', 'A1', 'A2', 'A3', 'B1', 'B2', 'B3', 'C1', 'C2', 'C3',
    'D1', 'D2', 'D3', 'D4', 'E1', 'E2', 'F1', 'F2', 'F3', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12', 'F4', 'F5', 'G1', 'G2', 'N1', 'N2', 'N3',
    'U1', 'U2', 'U3', 'V1-TrailComment.pas', 'V1-OneLine.pas', 'V1-SwapPresent.pas', 'V2', 'V3', 'V4', 'Q1', 'Q2', 'Q3', 'S1', 'S2', 'S3', 'W1', 'W2',
    'M1', 'M2', 'M3', 'R1', 'R1b', 'R2', 'R3', 'R4', 'R5', 'R5a', 'R5b', 'R6', 'R7', 'Z1', 'Z2', 'Z3', 'Z4', 'Z5', 'Z6', 'K1', 'K2', 'J1']);
  TDUnitX.RegisterTestFixture(TDLT2c4UnitRulesTest);

end.
