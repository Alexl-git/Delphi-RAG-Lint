unit DLT.T4e8.RefactNarrowParam;

/// <summary>Twin of run_refact_narrow_param.ps1 (lane 144 refact1, item 2): `narrow-param` retypes a class-typed parameter
/// only when the static proof holds, names every refusal and writes through the compile gate. The fixture
/// tests\fixtures\refactor\narrowparam\NpUse.pas marks each routine NARROW type / REFUSE kind / NONE; the plan half compares
/// every marked routine with the plan, the surface half checks the exit-2 refusals, the apply half runs the real gate
/// (headers retyped, uses extended, backup, CRLF, fixed point, rollback via DRAGLINT_GATE_TEST_BREAK=1).</summary>
/// <remarks>Plan and surface halves are compile-free; the apply half runs the engine's compile gate under one TT4eDcc slot in
/// the scratch folder and, like the runner, is skipped (checks pass with a SKIP text) when rsvars.bat is missing. The runner's
/// 27 checks -> 27 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refact_narrow_param.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RefactNarrowParamTest = class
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
    procedure TT4e8RefactNarrowParamCheck(const pId: string);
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
  DLT.T4e.Dcc,
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

const
  FIXTURE = 'tests\fixtures\refactor\narrowparam';
  MIN_NARROW = 4;
  MIN_REFUSE = 12;
  EXIT_USAGE = 2;
  EXIT_REFUSED = 1;
  HEADERS_PER_METHOD = 2;
  GATE_ENV = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the apply half: no rsvars.bat';
  VIA_BASE = 'NpUse.THost.ViaBase';
  IDS_ALL: array[0..26] of string = ('D1 the plan exits 0', 'D2 the document is narrow-param/1',
    'C1 control: the markers hold every outcome', 'D3 every routine gets its marked outcome',
    'P1 control: the comparer sees a wrong type', 'H1 hidden non-virtual: narrows to the class that hides, never past it',
    'D4 uses are told: TRoot lives in a unit NpUse does not use', 'D5 every refusal has a name and a reason',
    'D6 the plan wrote nothing', 'D7 --routine narrows the scope', 'D8 the text form names counts and refusals',
    'S1 no scope exits 2', 'S2 --apply without --project exits 2', 'S3 --apply --no-compile exits 2',
    'S4 an unknown routine exits 2', 'S5 none of them wrote anything', 'A1 --all --apply exits 0, applied',
    'A2 both headers of a method are retyped', 'A3 hidden: TMid in both headers', 'A4 a free routine: declaration and body',
    'A5 the unit of TRoot joined the interface uses', 'A6 refused routines keep their type', 'A7 a backup and recovery.txt',
    'A8 CRLF kept', 'A9 fixed point: nothing left to narrow after a re-index',
    'R1 a failed after build exits 1, refusal compile-error, rolled back', 'R2 the tree is byte- and time-identical');

type
  TMap = TDictionary<string, string>;

function Ids: TArray<string>;
begin
  SetLength(Result, Length(IDS_ALL));
  for var I: Integer:= 0 to High(IDS_ALL) do
    Result[I]:= IDS_ALL[I];
end;

function NewMap: TMap;
begin
  Result:= TMap.Create(TIStringComparer.Ordinal);
end;

function ReadMarkers(const pPath: string): TMap;
begin
  Result:= NewMap;
  var Host: string:= '';
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    if TRegEx.IsMatch(L, '^\s*implementation\s*$', [roIgnoreCase]) then
      Break;
    var C: TMatch:= TRegEx.Match(L, '^\s*(T\w+)\s*=\s*class', [roIgnoreCase]);
    if C.Success then
      Host:= C.Groups[1].Value;
    var M: TMatch:= TRegEx.Match(L, '^\s*(?:procedure|function)\s+(\w+)\(.*//\s*(NARROW \w+|REFUSE [a-z-]+|NONE)\s*$', [roIgnoreCase]);
    if M.Success then
    begin
      var K: string:= (if TRegEx.IsMatch(L, '^\s\s') then 'NpUse.' + Host + '.' + M.Groups[1].Value else 'NpUse.' + M.Groups[1].Value);
      if not Result.ContainsKey(K) then
        Result.Add(K, M.Groups[2].Value);
    end;
  end;
end;

function Outcomes(pPlan: TJSONValue): TMap;
begin
  Result:= NewMap;
  var A: TJSONArray:= TT4e8Refact.Arr(pPlan, 'fixes');
  if A <> nil then
    for var E: TJSONValue in A do
      if SameText(E.GetValue<string>('param', ''), 'pP') then
        Result.AddOrSetValue(E.GetValue<string>('routine', ''), 'NARROW ' + E.GetValue<string>('to', ''));
  A:= TT4e8Refact.Arr(pPlan, 'refused');
  if A <> nil then
    for var E: TJSONValue in A do
      if SameText(E.GetValue<string>('param', ''), 'pP') and not Result.ContainsKey(E.GetValue<string>('routine', '')) then
        Result.Add(E.GetValue<string>('routine', ''), 'REFUSE ' + E.GetValue<string>('kind', ''));
end;

function CompareMap(pWant, pGot: TMap): TArray<string>;  // dl:ok duplicate-code@ca32 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  Result:= [];
  for var K: string in pWant.Keys do
  begin
    var W: string:= (if pWant[K] = 'NONE' then '' else pWant[K]);
    var G: string;
    if not pGot.TryGetValue(K, G) then
      G:= '';
    if not (W = G) then  // dl:ok nonminimal-bool@e9af -- REVIEWED 2026-12-08 DTEST4E-LINT: test condition mirrors the runner expression one-to-one
      Result:= Result + [K + ': want [' + W + '] got [' + G + ']'];
  end;
end;

function Count(const pText, pRx: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pRx, [roIgnoreCase]).Count;
end;

procedure RunAll(pRec: TC4Rec);
begin
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8narrow');
  try
    var R: TT4e8Refact:= TT4e8Refact.Create(Fx, FIXTURE, 'NarrowParam.dproj');
    try
      var A: TT4e8Proj:= R.NewProject('plan');
      var Use: string:= TPath.Combine(A.Dir, 'NpUse.pas');
      var Before: string:= TT4e8Refact.TreeHash(A.Dir);
      var Plan: TC4Res:= R.RunJson(['narrow-param', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json', '--all',
        '--plan']);
      pRec.Add(IDS_ALL[0], Plan.Code = 0, 'exit ' + Plan.Code.ToString);
      pRec.Add(IDS_ALL[1], SameText(TT4e8Refact.Str(Plan.J, 'schema'), 'narrow-param/1'), TT4e8Refact.Str(Plan.J, 'schema'));
      var Want: TMap:= ReadMarkers(Use);
      var Got: TMap:= Outcomes(Plan.J);
      try
        var Narrow, Refuse, None: Integer;
        Narrow:= 0;
        Refuse:= 0;
        None:= 0;
        for var V: string in Want.Values do
        begin
          if V.StartsWith('NARROW') then
            Inc(Narrow);
          if V.StartsWith('REFUSE') then
            Inc(Refuse);
          if V = 'NONE' then
            Inc(None);
        end;
        pRec.Add(IDS_ALL[2], (Narrow >= MIN_NARROW) and (None > 0) and (Refuse >= MIN_REFUSE),
          'narrow=' + Narrow.ToString + ' none=' + None.ToString + ' refuse=' + Refuse.ToString);
        var Bad: TArray<string>:= CompareMap(Want, Got);
        pRec.Add(IDS_ALL[3], Length(Bad) = 0, #10'    ' + string.Join(#10'    ', Bad));
        var Wrong: TMap:= NewMap;
        try  // dl:ok nested-try-depth@0ce8 -- REVIEWED 2026-12-08 DTEST4E-LINT: test cleanup nesting mirrors the runner resource scopes
          for var Pair: TPair<string, string> in Got do
            Wrong.Add(Pair.Key, Pair.Value);
          Wrong.AddOrSetValue('NpUse.THost.ViaHidden', 'NARROW TBase');
          pRec.Add(IDS_ALL[4], Length(CompareMap(Want, Wrong)) > 0, 'a wrong type went unnoticed');
        finally
          Wrong.Free;
        end;
        var Hid: string;
        if not Got.TryGetValue('NpUse.THost.ViaHidden', Hid) then
          Hid:= '';
        pRec.Add(IDS_ALL[5], Hid = 'NARROW TMid', Hid);
      finally
        Got.Free;
        Want.Free;
      end;
      var UsesHits: Integer:= 0;
      var Fxs: TJSONArray:= TT4e8Refact.Arr(Plan.J, 'fixes');
      if Fxs <> nil then
        for var E: TJSONValue in Fxs do
          if SameText(E.GetValue<string>('routine', ''), 'NpUse.THost.ViaRoot') and SameText(E.GetValue<string>('adds_uses', ''), 'NpRoot') then
            Inc(UsesHits);
      pRec.Add(IDS_ALL[6], UsesHits = 1, 'matching fixes: ' + UsesHits.ToString);
      var Reasonless: Integer:= 0;
      var Ref: TJSONArray:= TT4e8Refact.Arr(Plan.J, 'refused');
      if Ref <> nil then
        for var E: TJSONValue in Ref do
          if (Trim(E.GetValue<string>('reason', '')) = '') or (Trim(E.GetValue<string>('kind', '')) = '') then
            Inc(Reasonless);
      pRec.Add(IDS_ALL[7], Reasonless = 0, 'refusals without name or reason: ' + Reasonless.ToString);
      pRec.Add(IDS_ALL[8], TT4e8Refact.TreeHash(A.Dir) = Before, 'the plan changed the tree');
      var One: TC4Res:= R.RunJson(['narrow-param', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json', '--routine',
        VIA_BASE, '--param', 'pP', '--plan']);
      var OneFix: TJSONArray:= TT4e8Refact.Arr(One.J, 'fixes');
      pRec.Add(IDS_ALL[9], (TT4e8Refact.ArrLen(One.J, 'fixes') = 1) and SameText(OneFix.Items[0].GetValue<string>('to', ''), 'TBase') and
        (TT4e8Refact.ArrLen(One.J, 'refused') = 0), 'fixes=' + TT4e8Refact.ArrLen(One.J, 'fixes').ToString);
      var Txt: TC4Res:= Fx.Run(['narrow-param', '--db', A.Db, '--library-db', 'none', '--all', '--plan']);
      pRec.Add(IDS_ALL[10], C4Rx(Txt.Out, 'can narrow') and C4Rx(Txt.Out, 'refused\s+\S*NpUse\.pas:\d+.*with-body --'),
        TT4e8.OneLine(Copy(Txt.Out, 1, 300)));  // dl:ok magic-literal@f327, large-magic-number@f327 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      var S1: TC4Res:= Fx.Run(['narrow-param', '--db', A.Db, '--library-db', 'none']);
      pRec.Add(IDS_ALL[11], S1.Code = EXIT_USAGE, 'exit ' + S1.Code.ToString);
      var S2: TC4Res:= Fx.Run(['narrow-param', '--db', A.Db, '--library-db', 'none', '--routine', VIA_BASE, '--apply']);
      pRec.Add(IDS_ALL[12], S2.Code = EXIT_USAGE, 'exit ' + S2.Code.ToString);
      var S3: TC4Res:= R.RunJson(['narrow-param', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json', '--routine',
        VIA_BASE, '--apply', '--no-compile']);
      pRec.Add(IDS_ALL[13], S3.Code = EXIT_USAGE, 'exit ' + S3.Code.ToString);
      var S4: TC4Res:= R.RunJson(['narrow-param', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json', '--routine',
        'NpUse.THost.NoSuchRoutine', '--plan']);
      pRec.Add(IDS_ALL[14], S4.Code = EXIT_USAGE, 'exit ' + S4.Code.ToString);
      pRec.Add(IDS_ALL[15], TT4e8Refact.TreeHash(A.Dir) = Before, 'a refused command changed the tree');
      if not TT4eDcc.Available then
      begin
        for var I: Integer:= 16 to High(IDS_ALL) do  // dl:ok magic-literal@f026 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          pRec.Add(IDS_ALL[I], True, SKIP_TEXT);
        Exit;
      end;
      var B: TT4e8Proj:= R.NewProject('apply');
      var BUse: string:= TPath.Combine(B.Dir, 'NpUse.pas');
      var Ap: TC4Res:= R.RunJson(['narrow-param', '--db', B.Db, '--project', B.Proj, '--library-db', 'none', '--format', 'json', '--all',
        '--apply'], True);
      pRec.Add(IDS_ALL[16], (Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' +
        TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' + TT4e8Refact.Str(Ap.J, 'gate.detail'));
      var T: string:= TFile.ReadAllText(BUse);
      pRec.Add(IDS_ALL[17], (Count(T, 'ViaBase\(pP: TBase\)') = HEADERS_PER_METHOD) and (Count(T, 'ViaBase\(pP: TLeaf\)') = 0), 'ViaBase headers');
      pRec.Add(IDS_ALL[18], Count(T, 'ViaHidden\(pP: TMid\)') = HEADERS_PER_METHOD, 'ViaHidden headers');
      pRec.Add(IDS_ALL[19], Count(T, 'FreeRoutine\(pP: TMid\)') = HEADERS_PER_METHOD, 'FreeRoutine headers');
      pRec.Add(IDS_ALL[20], C4Rx(T, '(?m)^\s*uses\s*\r?\n\s*NpRoot,') or C4Rx(T, 'uses NpRoot,'), 'interface uses');
      pRec.Add(IDS_ALL[21], C4Rx(T, 'ViaWith\(pP: TLeaf\)') and C4Rx(T, 'ViaOver\(pP: TLeaf\)') and C4Rx(T, 'ViaGrouped\(pP, pQ: TLeaf\)'),
        'refused routines');
      pRec.Add(IDS_ALL[22], TFile.Exists(BUse + '.BCK1') and TFile.Exists(TPath.Combine(B.Dir, 'recovery.txt')), 'backup / recovery.txt');
      pRec.Add(IDS_ALL[23], TT4e8Refact.BareLf(BUse) = 0, TT4e8Refact.BareLf(BUse).ToString + ' bare LF');
      R.Reindex(B);
      var Again: TC4Res:= R.RunJson(['narrow-param', '--db', B.Db, '--project', B.Proj, '--library-db', 'none', '--format', 'json', '--all',
        '--plan']);
      pRec.Add(IDS_ALL[24], TT4e8Refact.ArrLen(Again.J, 'fixes') = 0, 'fixes left: ' + TT4e8Refact.ArrLen(Again.J, 'fixes').ToString);
      var C: TT4e8Proj:= R.NewProject('broken');
      var CBefore: string:= TT4e8Refact.TreeHash(C.Dir);
      SetEnvironmentVariable(GATE_ENV, '1');
      var Rb: TC4Res;
      try
        Rb:= R.RunJson(['narrow-param', '--db', C.Db, '--project', C.Proj, '--library-db', 'none', '--format', 'json', '--all', '--apply'], True);
      finally
        SetEnvironmentVariable(GATE_ENV, nil);
      end;
      pRec.Add(IDS_ALL[25], (Rb.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Rb.J, 'gate.refusal') = 'compile-error') and
        TT4e8Refact.IsTrue(Rb.J, 'gate.rolled_back'), 'exit ' + Rb.Code.ToString + '; ' + TT4e8Refact.Str(Rb.J, 'gate.refusal'));
      pRec.Add(IDS_ALL[26], TT4e8Refact.TreeHash(C.Dir) = CBefore, 'the rollback left a change');
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RefactNarrowParamTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  try
    RunAll(FRec);
  except
    on E: Exception do
      TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT4e8RefactNarrowParamTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RefactNarrowParamTest.TT4e8RefactNarrowParamCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RefactNarrowParamCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RefactNarrowParamTest);

end.
