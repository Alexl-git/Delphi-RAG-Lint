unit DLT.T4fs5.RulesLoaderDedupe;

/// <summary>Twin of run_rules_loader_dedupe.ps1: the .scm rule loader (TQueryRuleLoader.LoadAll) must load each rule ONCE -- a nested rules\rules\ copy is skipped silently, a stray same-id same-name copy gives ONE RULE-DUPLICATE-ID warning (first sorted path wins), a genuinely new rule in a subfolder still fires, and the shipped rules carry no duplicate warning.</summary>
/// <remarks>Same 10 checks as the runner (1:1). Four private engine copies (exe + dlls + rules, scratch) -- the lane engine's rules dir is never touched. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rules_loader_dedupe.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5RulesLoaderDedupeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the four scenarios once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RulesLoaderDedupeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4fs1.Common;

type
  /// <summary>One lint run: the findings' rule ids and the RULE-DUPLICATE-ID warnings of stderr.</summary>
  TRun = record
    Rules: TArray<string>;
    Dups: TArray<string>;
    function Count(const pRule: string): Integer;
  end;

function TRun.Count(const pRule: string): Integer;
begin
  Result:= 0;
  for var R: string in Rules do
    if R = pRule then
      Inc(Result);
end;

function NewEngine(pFx: TC4Fx; const pName: string): string;
begin
  Result:= ExtractFileDir(TT4s1.EngineCopy(pFx.P(pName)));
end;

function RunLint(pFx: TC4Fx; const pEngineDir, pFix: string): TRun;
begin
  var Pr: TDLProcResult:= TDLProcess.Run(TPath.Combine(pEngineDir, 'drag-lint.exe'), ['lint', pFix, '--json'], pFx.Work, 180000);  // dl:ok large-magic-number@7d31 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms, as TT3.Go's own default
  var Lines: string:= '';
  for var L: string in Pr.StdOut.Replace(#13#10, #10).Split([#10]) do
    if not L.StartsWith('(loaded defaults') then
      Lines:= Lines + L + #10;
  Result.Rules:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Lines.Trim);
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        Result.Rules:= Result.Rules + [TT4s1.Str(V, 'rule')];
  finally
    J.Free;
  end;
  Result.Dups:= nil;
  var Err: string:= Pr.StdErr.Replace(#13#10, ' ').Replace(#10, ' ');
  for var P: string in TRegEx.Split(Err, '(?=RULE-DUPLICATE-ID)') do
    if P.Contains('RULE-DUPLICATE-ID') then
      Result.Dups:= Result.Dups + [P];
end;

procedure TDLT4fs5RulesLoaderDedupeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-dedupe');
  try
    Fx.Put('t.pas', 'unit T;'#10'interface'#10'implementation'#10'procedure P; begin'#10'  with X do Free;'#10'end;'#10'end.'#10);
    var Fix: string:= Fx.P('t.pas');
    var Shipped: string:= TPath.Combine(ExtractFileDir(TT3.Exe), 'rules');
    // A nested rules\rules\ copy
    var E: string:= NewEngine(Fx, 'a');
    TDirectory.CreateDirectory(TPath.Combine(E, 'rules\rules'));
    for var F: string in TDirectory.GetFiles(TPath.Combine(E, 'rules')) do
      TFile.Copy(F, TPath.Combine(E, 'rules\rules\' + ExtractFileName(F)), True);
    FRec.Add('SETUP: nested copy present', TFile.Exists(TPath.Combine(E, 'rules\rules\with-statement.scm')));
    var R: TRun:= RunLint(Fx, E, Fix);
    FRec.Add('A: 1 with-statement finding', R.Count('with-statement') = 1, 'got ' + IntToStr(Length(R.Rules)));
    FRec.Add('A: nested copy skipped silently (no warning)', Length(R.Dups) = 0, string.Join(' | ', R.Dups));
    // B stray same-id same-name copy
    E:= NewEngine(Fx, 'b');
    TDirectory.CreateDirectory(TPath.Combine(E, 'rules\stray'));
    for var Ext: string in ['.scm', '.json'] do
      TFile.Copy(TPath.Combine(Shipped, 'with-statement' + Ext), TPath.Combine(E, 'rules\stray\with-statement' + Ext), True);
    R:= RunLint(Fx, E, Fix);
    FRec.Add('B: exactly one RULE-DUPLICATE-ID warning', Length(R.Dups) = 1, 'got ' + IntToStr(Length(R.Dups)));
    FRec.Add('B: warning names the ignored path and the kept one', (Length(R.Dups) = 1) and TRegEx.IsMatch(R.Dups[0], 'with-statement\.scm\s+ignored\s+\(already\s+loaded\s+from\s+.*stray', [roIgnoreCase]),
      string.Join(' | ', R.Dups));
    FRec.Add('B: 1 with-statement finding', R.Count('with-statement') = 1);
    // C positive control
    E:= NewEngine(Fx, 'c');
    TDirectory.CreateDirectory(TPath.Combine(E, 'rules\extra'));
    TFile.WriteAllText(TPath.Combine(E, 'rules\extra\zz-new-with.scm'), TFile.ReadAllText(TPath.Combine(Shipped, 'with-statement.scm')));
    TFile.WriteAllText(TPath.Combine(E, 'rules\extra\zz-new-with.json'),
      TRegEx.Replace(TFile.ReadAllText(TPath.Combine(Shipped, 'with-statement.json')), '"id"\s*:\s*"with-statement"', '"id": "zz-new-with"').Replace(
        '"enabled": false', '"enabled": true'));  { with-statement is OFF since 2.12 }
    R:= RunLint(Fx, E, Fix);
    FRec.Add('C: the new rule fires', R.Count('zz-new-with') = 1, 'rules: ' + string.Join(',', R.Rules));
    FRec.Add('C: the original still fires', R.Count('with-statement') = 1);
    FRec.Add('C: no duplicate warning', Length(R.Dups) = 0, string.Join(' | ', R.Dups));
    // D unmodified
    R:= RunLint(Fx, NewEngine(Fx, 'd'), Fix);
    FRec.Add('D: no RULE-DUPLICATE-ID in the shipped rules (multi-form ids are not duplicates)', Length(R.Dups) = 0, string.Join(' | ', R.Dups));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5RulesLoaderDedupeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5RulesLoaderDedupeTest.T1RulesLoaderDedupeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RulesLoaderDedupeCheck', ['SETUP: nested copy present', 'A: 1 with-statement finding', 'A: nested copy skipped silently (no warning)',
    'B: exactly one RULE-DUPLICATE-ID warning', 'B: warning names the ignored path and the kept one', 'B: 1 with-statement finding', 'C: the new rule fires',
    'C: the original still fires', 'C: no duplicate warning', 'D: no RULE-DUPLICATE-ID in the shipped rules (multi-form ids are not duplicates)']);
  TDUnitX.RegisterTestFixture(TDLT4fs5RulesLoaderDedupeTest);

end.
