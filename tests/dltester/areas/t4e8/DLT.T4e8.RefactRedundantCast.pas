unit DLT.T4e8.RefactRedundantCast;

/// <summary>Twin of run_refact_redundant_cast.ps1 (lane 144 refact1): `lint --fix --fix-rule redundant-cast` removes identity
/// casts only, names every refusal and writes through the compile gate. The fixture tests\fixtures\refactor\redcast\RcUse.pas
/// marks each cast line FIX / REFUSE kind / NONE; the plan half compares every marked line with the plan, the surface half
/// checks the exit-2 refusals, the apply half runs the real gate (backup, CRLF, fixed point, the IDE command, rollback on a
/// forced failed after-build, dirty baseline).</summary>
/// <remarks>Plan and surface halves are compile-free; the apply half runs the engine's compile gate under one TT4eDcc slot in
/// the scratch folder and, like the runner, is skipped (checks pass with a SKIP text) when rsvars.bat is missing. The runner's
/// 33 checks -> 33 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refact_redundant_cast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RefactRedundantCastTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RefactRedundantCastCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

const
  FIXTURE = 'tests\fixtures\refactor\redcast';
  FIRST_MARKER_LINE = 8;
  MIN_REFUSE_MARKERS = 15;
  MIN_NOT_IDENTITY = 2;
  EXIT_USAGE = 2;
  EXIT_REFUSED = 1;
  GATE_ENV = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the apply half: no rsvars.bat';
  IDS_ALL: array[0..32] of string = ('D1 the dry run exits 0', 'D2 the document is redundant-cast/1',
    'C1 control: the markers hold every outcome', 'D3 every cast line gets the marked outcome, in column order',
    'P1 control: the comparer sees a dropped fix', 'D4 the real conversions are counted, not listed',
    'D4b not_identity_by adds up to not_identity, one example each', 'D4c an upcast and a downcast are named',
    'D5 every refusal has a name and a reason', 'D6 the dry run wrote nothing',
    'D7 the text form names the counts and each refusal', 'D8 --fix-line narrows to the line',
    'S1 --apply without --project exits 2', 'S2 --apply --no-compile exits 2', 'S3 neither wrote anything',
    'S4 a batch lint --fix leaves the casts to the gated path, and says so', 'A1 --apply exits 0',
    'A2 applied = true, the gate reports no refusal', 'A3 line count unchanged', 'A4 the identity forms are gone',
    'A5 a nested cast loses its inner half', 'A6 every refused line is byte-identical',
    'A7 a backup per changed file, and recovery.txt', 'A8 CRLF kept',
    'A9 after a re-index the nested outer half is a fix', 'A10 the third pass finds nothing left to fix (fixed point)',
    'I1 control: the old command, no --project, exits 2 and writes nothing',
    'I2 with --project it exits 0 and removes that cast', 'I3 the plugin sends --project for this rule',
    'R1 a failed after build exits 1, refusal compile-error', 'R2 the tree is byte- and time-identical, no backup, no recovery.txt',
    'B1 a project that does not build refuses: exit 1, dirty-baseline', 'B2 nothing was written');

type
  TMarks = TDictionary<Integer, TArray<string>>;
  TOutcomes = TDictionary<Integer, string>;

function Ids: TArray<string>;
begin
  SetLength(Result, Length(IDS_ALL));
  for var I: Integer:= 0 to High(IDS_ALL) do
    Result[I]:= IDS_ALL[I];
end;

function Join(const pA: TArray<string>): string;
begin
  Result:= string.Join(',', pA);
end;

function ReadMarkers(const pPath: string): TMarks;
begin
  Result:= TMarks.Create;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    Inc(N);
    var M: TMatch:= TRegEx.Match(L, '//\s*((FIX|NONE|REFUSE\s+[a-z-]+)(\s+(FIX|REFUSE\s+[a-z-]+))*)\s*$', [roIgnoreCase]);
    if M.Success and (N > FIRST_MARKER_LINE) then
    begin
      var Toks: TArray<string>:= [];
      for var T: TMatch in TRegEx.Matches(M.Groups[1].Value, 'FIX|NONE|REFUSE\s+[a-z-]+', [roIgnoreCase]) do
        Toks:= Toks + [TRegEx.Replace(T.Value, '\s+', ' ')];
      Result.AddOrSetValue(N, Toks);
    end;
  end;
end;

/// <summary>Outcome per line from a plan: fixes (FIX) and refusals (REFUSE kind) of the file, ordered by column.</summary>
function Outcomes(pPlan: TJSONValue; const pLeaf: string): TOutcomes;
begin
  var Rows: TList<TArray<string>>:= TList<TArray<string>>.Create;
  try
    for var Pass: Integer:= 0 to 1 do
    begin
      var A: TJSONArray:= TT4e8Refact.Arr(pPlan, (if Pass = 0 then 'fixes' else 'refused'));
      if A = nil then
        Continue;
      for var E: TJSONValue in A do
        if SameText(TPath.GetFileName(E.GetValue<string>('file', '')), pLeaf) then
          Rows.Add([E.GetValue<Integer>('line', 0).ToString, E.GetValue<Integer>('col', 0).ToString,
            (if Pass = 0 then 'FIX' else 'REFUSE ' + E.GetValue<string>('kind', ''))]);
    end;
    Rows.Sort(TComparer<TArray<string>>.Construct(
      function(const pL, pR: TArray<string>): Integer
      begin
        Result:= StrToInt(pL[0]) - StrToInt(pR[0]);
        if Result = 0 then
          Result:= StrToInt(pL[1]) - StrToInt(pR[1]);
      end));
    Result:= TOutcomes.Create;
    for var R: TArray<string> in Rows do
    begin
      var Line: Integer:= StrToInt(R[0]);
      var Cur: string;
      Result.AddOrSetValue(Line, (if Result.TryGetValue(Line, Cur) then Cur + ',' else '') + R[2]);
    end;
  finally
    Rows.Free;
  end;
end;

function Wanted(pMarks: TMarks; pLine: Integer): string;
begin
  Result:= '';
  var Toks: TArray<string>;
  if pMarks.TryGetValue(pLine, Toks) then
    for var T: string in Toks do
      if T <> 'NONE' then
        Result:= Result + (if Result = '' then '' else ',') + T;
end;

function CompareMap(pWant: TMarks; pGot: TOutcomes): TArray<string>;
begin
  Result:= [];
  for var K: Integer in pWant.Keys do
  begin
    var G: string;
    if not pGot.TryGetValue(K, G) then
      G:= '';
    if not (Wanted(pWant, K) = G) then  // dl:ok nonminimal-bool@06b4 -- REVIEWED 2026-12-08 DTEST4E-LINT: test condition mirrors the runner expression one-to-one
      Result:= Result + ['line ' + K.ToString + ': want [' + Wanted(pWant, K) + '] got [' + G + ']'];
  end;
  for var K: Integer in pGot.Keys do
    if not pWant.ContainsKey(K) then
      Result:= Result + ['line ' + K.ToString + ': unmarked [' + pGot[K] + ']'];
end;

function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pLine) then
      Exit(True);
end;

function IndexOfLine(const pLines: TArray<string>; const pLine: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I] = pLine then
      Exit(I);
end;

procedure RunAll(pRec: TC4Rec);  // dl:ok cyclomatic-complexity@f063 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8redcast');
  try
    var R: TT4e8Refact:= TT4e8Refact.Create(Fx, FIXTURE, 'RedCast.dproj');
    try
      var LintBase: TArray<string>:= ['lint', '--fix', '--fix-rule', 'redundant-cast', '--library-db', 'none'];
      var A: TT4e8Proj:= R.NewProject('plan');
      var Use: string:= TPath.Combine(A.Dir, 'RcUse.pas');
      var Before: string:= TT4e8Refact.TreeHash(A.Dir);
      var Plan: TC4Res:= R.RunJson(LintBase + ['--db', A.Db, '--project', A.Proj, '--format', 'json']);
      pRec.Add(IDS_ALL[0], Plan.Code = 0, 'exit ' + Plan.Code.ToString);
      pRec.Add(IDS_ALL[1], SameText(TT4e8Refact.Str(Plan.J, 'schema'), 'redundant-cast/1'), TT4e8Refact.Str(Plan.J, 'schema'));
      var Want: TMarks:= ReadMarkers(Use);
      try
        var Fixes, Nones, Refuses: Integer;
        Fixes:= 0;
        Nones:= 0;
        Refuses:= 0;
        var First: Integer:= MaxInt;
        for var Pair: TPair<Integer, TArray<string>> in Want do
          for var T: string in Pair.Value do
          begin
            if T = 'FIX' then
            begin
              Inc(Fixes);
              if Pair.Key < First then
                First:= Pair.Key;
            end;
            if T = 'NONE' then
              Inc(Nones);
            if T.StartsWith('REFUSE') then
              Inc(Refuses);
          end;
        pRec.Add(IDS_ALL[2], (Fixes > 0) and (Nones > 0) and (Refuses >= MIN_REFUSE_MARKERS),
          'fix=' + Fixes.ToString + ' none=' + Nones.ToString + ' refuse=' + Refuses.ToString);
        var Got: TOutcomes:= Outcomes(Plan.J, 'RcUse.pas');
        try  // dl:ok nested-try-depth@6573 -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
          var Bad: TArray<string>:= CompareMap(Want, Got);
          pRec.Add(IDS_ALL[3], Length(Bad) = 0, #10'    ' + string.Join(#10'    ', Bad));
          var Dropped: TOutcomes:= TOutcomes.Create(Got);
          try
            Dropped.Remove(First);
            pRec.Add(IDS_ALL[4], Length(CompareMap(Want, Dropped)) > 0, 'a plan without line ' + First.ToString + ' went unnoticed');
          finally
            Dropped.Free;
          end;
        finally
          Got.Free;
        end;
        var NotId: Integer:= TT4e8Refact.Int(Plan.J, 'not_identity');
        pRec.Add(IDS_ALL[5], NotId >= MIN_NOT_IDENTITY, 'not_identity=' + NotId.ToString);
        var By: TJSONArray:= TT4e8Refact.Arr(Plan.J, 'not_identity_by');
        var Sum, NoExample, Up, Down: Integer;
        Sum:= 0;
        NoExample:= 0;
        Up:= 0;
        Down:= 0;
        var Classes: string:= '';
        if By <> nil then
          for var E: TJSONValue in By do
          begin
            Inc(Sum, E.GetValue<Integer>('count', 0));
            if Trim(E.GetValue<string>('example', '')) = '' then
              Inc(NoExample);
            if SameText(E.GetValue<string>('class', ''), 'upcast') then
              Inc(Up);
            if SameText(E.GetValue<string>('class', ''), 'downcast') then
              Inc(Down);
            Classes:= Classes + E.GetValue<string>('class', '') + '=' + E.GetValue<Integer>('count', 0).ToString + ' ';
          end;
        pRec.Add(IDS_ALL[6], (By <> nil) and (By.Count >= 1) and (Sum = NotId) and (NoExample = 0), 'sum ' + Sum.ToString + ' of ' + NotId.ToString);
        pRec.Add(IDS_ALL[7], (Up = 1) and (Down = 1), Classes);  // dl:ok duplicate-code@534e -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
        var Reasonless: Integer:= 0;
        var Ref: TJSONArray:= TT4e8Refact.Arr(Plan.J, 'refused');
        if Ref <> nil then
          for var E: TJSONValue in Ref do
            if (Trim(E.GetValue<string>('reason', '')) = '') or (Trim(E.GetValue<string>('kind', '')) = '') then
              Inc(Reasonless);
        pRec.Add(IDS_ALL[8], Reasonless = 0, 'refusals without name or reason: ' + Reasonless.ToString);
        pRec.Add(IDS_ALL[9], TT4e8Refact.TreeHash(A.Dir) = Before, 'the dry run changed the tree');
        Fx.OutOnly:= False;
        var Txt: TC4Res:= Fx.Run(LintBase + ['--db', A.Db, '--project', A.Proj]);
        pRec.Add(IDS_ALL[10], C4Rx(Txt.Out, 'identity cast\(s\) to remove') and C4Rx(Txt.Out, 'refused\s+\S*RcUse\.pas:\d+:\d+.*with-body --'),
          TT4e8.OneLine(Copy(Txt.Out, 1, 300)));  // dl:ok magic-literal@f327, large-magic-number@f327 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        var One: TC4Res:= R.RunJson(LintBase + ['--db', A.Db, '--project', A.Proj, '--format', 'json', '--fix-line', First.ToString]);
        pRec.Add(IDS_ALL[11], (TT4e8Refact.ArrLen(One.J, 'fixes') = 1) and (TT4e8Refact.ArrLen(One.J, 'refused') = 0),
          'fixes=' + TT4e8Refact.ArrLen(One.J, 'fixes').ToString + ' refused=' + TT4e8Refact.ArrLen(One.J, 'refused').ToString);
      finally
        Want.Free;
      end;
      var S1: TC4Res:= Fx.Run(LintBase + ['--db', A.Db, '--apply']);
      pRec.Add(IDS_ALL[12], S1.Code = EXIT_USAGE, 'exit ' + S1.Code.ToString);
      var S2: TC4Res:= Fx.Run(LintBase + ['--db', A.Db, '--project', A.Proj, '--apply', '--no-compile']);
      pRec.Add(IDS_ALL[13], S2.Code = EXIT_USAGE, 'exit ' + S2.Code.ToString);
      pRec.Add(IDS_ALL[14], TT4e8Refact.TreeHash(A.Dir) = Before, 'a refused command changed the tree');
      var Batch: TC4Res:= Fx.Run(['lint', Use, '--db', A.Db, '--library-db', 'none', '--fix', '--apply', '--no-backup']);
      pRec.Add(IDS_ALL[15], C4Rx(TFile.ReadAllText(Use), 'B:= TBase\(B\); // FIX') and C4Rx(Batch.Out, 'compile gate'),
        Copy(Batch.Out, 1, 300));  // dl:ok magic-literal@1b24, large-magic-number@1b24 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      if not TT4eDcc.Available then
      begin
        for var I: Integer:= 16 to High(IDS_ALL) do  // dl:ok magic-literal@f026 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          pRec.Add(IDS_ALL[I], True, SKIP_TEXT);
        Exit;
      end;
      // ---- apply through the gate
      var B: TT4e8Proj:= R.NewProject('apply');
      var BUse: string:= TPath.Combine(B.Dir, 'RcUse.pas');
      var SrcBefore: TArray<string>:= TFile.ReadAllLines(BUse);
      var Ap: TC4Res:= R.RunJson(LintBase + ['--db', B.Db, '--project', B.Proj, '--format', 'json', '--apply'], True);
      pRec.Add(IDS_ALL[16], Ap.Code = 0, 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.detail'));
      pRec.Add(IDS_ALL[17], TT4e8Refact.IsTrue(Ap.J, 'applied') and (TT4e8Refact.Str(Ap.J, 'gate.refusal') = ''),
        TT4e8Refact.Str(Ap.J, 'gate.refusal'));
      var After: TArray<string>:= TFile.ReadAllLines(BUse);
      pRec.Add(IDS_ALL[18], Length(After) = Length(SrcBefore), 'lines ' + Length(After).ToString + ' vs ' + Length(SrcBefore).ToString);
      pRec.Add(IDS_ALL[19], HasLine(After, '  B:= B; // FIX') and not HasLine(After, '  TBase(B).Foo; // FIX') and
        HasLine(After, '  B.Foo; // FIX') and HasLine(After, '  B:= Hold.GetAt(N + 1); // FIX') and HasLine(After, '  E:= eB; // FIX'),
        'identity forms');
      pRec.Add(IDS_ALL[20], HasLine(After, '  B:= TBase(B); // REFUSE nested-cast FIX'), 'nested cast line');
      var Changed: string:= '';
      for var I: Integer:= 0 to High(SrcBefore) do
        if TRegEx.IsMatch(SrcBefore[I], '// REFUSE [a-z-]+$', [roIgnoreCase]) and not TRegEx.IsMatch(SrcBefore[I], 'nested-cast', [roIgnoreCase]) and
          ((I > High(After)) or not (SrcBefore[I] = After[I])) then  // dl:ok nonminimal-bool@1b77 -- REVIEWED 2026-12-08 DTEST4E-LINT: test condition mirrors the runner expression one-to-one
          Changed:= Changed + (I + 1).ToString + ',';
      pRec.Add(IDS_ALL[21], Changed = '', Changed);
      pRec.Add(IDS_ALL[22], TFile.Exists(BUse + '.BCK1') and TFile.Exists(TPath.Combine(B.Dir, 'recovery.txt')), 'backup / recovery.txt');
      pRec.Add(IDS_ALL[23], TT4e8Refact.BareLf(BUse) = 0, TT4e8Refact.BareLf(BUse).ToString + ' bare LF');
      R.Reindex(B);
      var Second: TC4Res:= R.RunJson(LintBase + ['--db', B.Db, '--project', B.Proj, '--format', 'json']);
      var Outer: Integer:= 0;
      var Casts: string:= '';
      var Fxs: TJSONArray:= TT4e8Refact.Arr(Second.J, 'fixes');
      if Fxs <> nil then
        for var E: TJSONValue in Fxs do
        begin
          Casts:= Casts + E.GetValue<string>('cast', '') + ' ';
          if SameText(E.GetValue<string>('cast', ''), 'TBase(B)') then
            Inc(Outer);
        end;
      pRec.Add(IDS_ALL[24], Outer >= 1, Casts);
      var R2: TC4Res:= R.RunJson(LintBase + ['--db', B.Db, '--project', B.Proj, '--format', 'json', '--apply'], True);
      R.Reindex(B);
      var Third: TC4Res:= R.RunJson(LintBase + ['--db', B.Db, '--project', B.Proj, '--format', 'json']);
      pRec.Add(IDS_ALL[25], TT4e8Refact.IsTrue(R2.J, 'applied') and (TT4e8Refact.ArrLen(Third.J, 'fixes') = 0),
        'fixes left: ' + TT4e8Refact.ArrLen(Third.J, 'fixes').ToString);
      // ---- the IDE command
      var Ide: TT4e8Proj:= R.NewProject('ide');
      var IUse: string:= TPath.Combine(Ide.Dir, 'RcUse.pas');
      var ISrc: TArray<string>:= TFile.ReadAllLines(IUse);
      var ILine: Integer:= IndexOfLine(ISrc, '  B:= TBase(B); // FIX') + 1;
      var IBase: TArray<string>:= ['lint', '--file', IUse, '--fix', '--fix-line', ILine.ToString, '--fix-rule', 'redundant-cast',
        '--library-db', 'none', '--db', Ide.Db, '--apply'];
      var I1: TC4Res:= Fx.Run(IBase);
      pRec.Add(IDS_ALL[26], (I1.Code = EXIT_USAGE) and (TFile.ReadAllLines(IUse)[ILine - 1] = ISrc[ILine - 1]), 'exit ' + I1.Code.ToString);
      var Held: IT4eSlot:= TT4eDcc.Slot(False); // dl:ok write-only-local@478f -- REVIEWED 2026-12-08 DTEST4E-LINT: the reference IS the held gate slot of the engine's compile gate
      var I2: TC4Res:= Fx.Run(IBase + ['--project', Ide.Proj, '--platform', 'win64']);
      Held:= nil;
      pRec.Add(IDS_ALL[27], (I2.Code = 0) and (TFile.ReadAllLines(IUse)[ILine - 1] = '  B:= B; // FIX'), 'exit ' + I2.Code.ToString);
      var Form: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.StructureForm.pas'));
      pRec.Add(IDS_ALL[28], C4Rx(Form, 'CRedundantCastRule\)( then| or FixRuleNeedsProject)') and
        Form.Contains('--fix-rule "%s" --project "%s" --db "%s" --platform %s --apply'), 'StructureForm.pas');
      // ---- rollback
      var C: TT4e8Proj:= R.NewProject('broken');
      var CBefore: string:= TT4e8Refact.TreeHash(C.Dir);
      SetEnvironmentVariable(GATE_ENV, '1');
      var Rb: TC4Res;
      try
        Rb:= R.RunJson(LintBase + ['--db', C.Db, '--project', C.Proj, '--format', 'json', '--apply'], True);
      finally
        SetEnvironmentVariable(GATE_ENV, nil);
      end;
      pRec.Add(IDS_ALL[29], (Rb.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Rb.J, 'gate.refusal') = 'compile-error') and
        TT4e8Refact.IsTrue(Rb.J, 'gate.rolled_back'), 'exit ' + Rb.Code.ToString + '; ' + TT4e8Refact.Str(Rb.J, 'gate.refusal') + '; ' +
        TT4e8Refact.Str(Rb.J, 'gate.detail'));
      pRec.Add(IDS_ALL[30], TT4e8Refact.TreeHash(C.Dir) = CBefore, 'the rollback left a change');
      // ---- dirty baseline
      var D: TT4e8Proj:= R.NewProject('dirty');
      var Other: string:= TPath.Combine(D.Dir, 'RcOther.pas');
      TFile.WriteAllText(Other, TFile.ReadAllText(Other, TEncoding.ASCII).Replace('Result:= pValue;', 'Result:= pValueX;'), TEncoding.ASCII);
      R.Reindex(D);
      var DBefore: string:= TT4e8Refact.TreeHash(D.Dir);
      var Rd: TC4Res:= R.RunJson(LintBase + ['--db', D.Db, '--project', D.Proj, '--format', 'json', '--apply'], True);
      pRec.Add(IDS_ALL[31], (Rd.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Rd.J, 'gate.refusal') = 'dirty-baseline'),
        'exit ' + Rd.Code.ToString + '; ' + TT4e8Refact.Str(Rd.J, 'gate.refusal'));
      pRec.Add(IDS_ALL[32], TT4e8Refact.TreeHash(D.Dir) = DBefore, 'the refusal left a change');
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RefactRedundantCastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  try
    RunAll(FRec);
  except
    on E: Exception do
      TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT4e8RefactRedundantCastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RefactRedundantCastTest.TT4e8RefactRedundantCastCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RefactRedundantCastCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RefactRedundantCastTest);

end.
