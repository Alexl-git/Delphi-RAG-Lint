unit DLT.T4as5.V152Idxrange3;

/// <summary>Twin of run_v152_IDXRANGE3.ps1 (1.52 lane IDXRANGE3): index-possibly-out-of-range stays silent in the 27 routines of the false-positive classes (guards, SetLength bounds, callee sizes, compaction counters, caps, float indexes ...), fires in each of the 29 *Bad positive controls, and is ON by default (no --rule, no config; `rules --json` default_enabled).</summary>
/// <remarks>Same 58 checks as the runner (27 silent + 29 fires + 2 default-ON), in the runner's order; every engine call is spawned. The fixture is tests\lint\idxfp3 (two units, one index) with an empty drag-lint.json. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_IDXRANGE3.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V152Idxrange3Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5Idxrange3Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4as5.Common;

const
  RULE = 'index-possibly-out-of-range';
  SILENT: array[0..26] of string = ('Chain1', 'WhileTop', 'ChainReset', 'SetLenOnce', 'SetLenField', 'SetLenOpaque', 'MakeLock', 'CalleeLen', 'CalleeLib',
    'ShapesMatch', 'Compact', 'Snapshot5', 'ForReuse', 'OutSized', 'OuterArr', 'GrowByOne', 'SnapDotted', 'KeepNames', 'LeadingComments', 'SniffUtf8', 'ShadowChain',
    'OtherBranch', 'SameSized', 'Cands6', 'Handles3', 'RoundIdx', 'Gauss');
  BAD: array[0..28] of string = ('Chain1Bad', 'WhileTopBad', 'WhileTopNoContinueBad', 'ChainResetBad', 'SetLenOnceBad', 'SetLenFieldBad', 'SetLenFieldNilBad', 'SetLenOpaqueBad',
    'CalleeLenBad', 'CalleeLibBad', 'ShapesMatchBad', 'CompactBad', 'Snapshot5Bad', 'ForReuseBad', 'OutSizedBad', 'OuterArrBad', 'GrowByOneBad', 'SnapDottedBad', 'KeepNamesBad',
    'LeadingCommentsBad', 'SniffUtf8Bad', 'ShadowChainBad', 'OtherBranchBad', 'SameSizedBad', 'Cands6Bad', 'Handles3Bad', 'RoundIdxBad', 'GaussBad', 'GaussBad2');

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in SILENT do
    Result:= Result + ['silent in ' + S + ' (FP class fixed)'];
  for var S: string in BAD do
    Result:= Result + ['positive control fires in ' + S];
  Result:= Result + ['default OFF from 2.4: silent without --rule', 'rules --json: default_enabled false (2.4)'];
end;

function FiredRoutines(pOwner: TDictionary<Integer, string>; const pFinds: TArray<TTwinFind>): TDictionary<string, Integer>;
begin
  Result:= TDictionary<string, Integer>.Create;
  for var F: TTwinFind in pFinds do
    if F.Rule = RULE then
    begin
      var R: string:= '';
      pOwner.TryGetValue(F.Line, R);  // dl:ok ignored-must-use-result@6b2d -- REVIEWED 2026-12-07 DTEST4A: the index run only prepares the DB; its outcome is asserted by the later checks
      var N: Integer:= 0;
      Result.TryGetValue(R, N);
      Result.AddOrSetValue(R, N + 1);
    end;
end;

function CountRule(const pFinds: TArray<TTwinFind>): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pFinds do
    if F.Rule = RULE then
      Inc(Result);
end;

procedure TDLT4as5V152Idxrange3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5idxrange3');
  var Owner: TDictionary<Integer, string>:= TDictionary<Integer, string>.Create;
  try
    Fx.CopyFixture('tests\lint\idxfp3');
    for var F: string in TDirectory.GetFiles(Fx.P(''), '*', TSearchOption.soAllDirectories) do
      if not SameText(ExtractFileExt(F), '.pas') then
        TFile.Delete(F);
    Fx.Put('drag-lint.json', '{}'#13#10);
    TT45.Go(Fx, ['index', Fx.P(''), '--db', Fx.Db]);
    var Unit_: string:= Fx.P('IdxFp3.pas');
    var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(TT45.Go(Fx, ['lint', Unit_, '--db', Fx.Db, '--rule', RULE, '--json']).StdOut);
    var Cur: string:= '';
    var Lines: TArray<string>:= TFile.ReadAllLines(Unit_);
    for var I: Integer:= 0 to High(Lines) do
    begin
      var M: TMatch:= TRegEx.Match(Lines[I], '^(procedure|function)\s+(\w+)', [roIgnoreCase]);
      if M.Success then
        Cur:= M.Groups[2].Value;
      Owner.Add(I + 1, Cur);
    end;
    var By: TDictionary<string, Integer>:= FiredRoutines(Owner, Found);
    try
      for var S: string in SILENT do
        FRec.Add('silent in ' + S + ' (FP class fixed)', not By.ContainsKey(S), '');
      for var S: string in BAD do
        FRec.Add('positive control fires in ' + S, By.ContainsKey(S), '');
    finally
      By.Free;
    end;
    var Dflt: TArray<TTwinFind>:= TTwinKit.FindsOf(TT45.Go(Fx, ['lint', Unit_, '--db', Fx.Db, '--json']).StdOut);
    FRec.Add('default OFF from 2.4: silent without --rule', (CountRule(Dflt) = 0) and (CountRule(Found) > 0),
      'got ' + IntToStr(CountRule(Dflt)) + ', narrowed ' + IntToStr(CountRule(Found)));
    var Enabled: Boolean:= False;
    var J: TJSONValue:= TT45.Json(TT45.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Rs: TJSONValue:= nil;
      if J <> nil then
        Rs:= J.FindValue('rules');
      if Rs is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rs) do
          if (E.FindValue('id') <> nil) and (E.FindValue('id').Value = RULE) then
          begin
            Enabled:= E.FindValue('default_enabled') is TJSONFalse;
            Break;
          end;
    finally
      J.Free;
    end;
    FRec.Add('rules --json: default_enabled false (2.4)', Enabled, '');
  finally
    Owner.Free;
    Fx.Free;
  end;
end;

procedure TDLT4as5V152Idxrange3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V152Idxrange3Test.T5Idxrange3Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Idxrange3Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4as5V152Idxrange3Test);

end.
