unit DLT.T4ds3.LintFileScopedLoopParity;

/// <summary>Twin of run_lint_file_scoped_loop_parity.ps1 (single-file lint scoping, step 1): for every fixture file the loop rules' findings (unused-unit-in-uses, god-class, unused-public-symbol, unused-private-member) from `lint &lt;file&gt; --db` equal lint-all's for that file on rule|severity|line|col|message (P1); lint-all reports each of the four rules at least once (P2 positive control); under DRAGLINT_PROFILE the single-file run's per-file loop visits exactly 1 file and lint-all's visits them all (P3); --rule composes with the scoping (P4).</summary>
/// <remarks>All 13 checks (1:1; the P1 names leave the runner's per-file count out of the id). Fixtures file_scoped_loop_parity\*.txt; uGod is generated (21 methods, 16 fields) as in the runner. Spawned engine; DRAGLINT_PROFILE set for the two profiled runs only. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_file_scoped_loop_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintFileScopedLoopParityTest = class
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
    procedure T1LintFileScopedLoopParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

const
  LOOP_RULES: array[0..3] of string = ('unused-unit-in-uses', 'god-class', 'unused-public-symbol', 'unused-private-member');

/// <summary>The loop-rule findings of one file (all files when the path is empty) in a --json answer as rule|severity|line|col|message, sorted.</summary>
function Tuples(const pJson, pFileAbs: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    var B: Integer:= pJson.IndexOf('[');
    var J: TJSONValue:= (if B < 0 then nil else TJSONObject.ParseJSONValue(pJson.Substring(B)));
    try
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
        begin
          var Rule: string:= C4Str(V, 'rule');
          var Known: Boolean:= False;
          for var R: string in LOOP_RULES do
            Known:= Known or (R = Rule);
          if Known and ((pFileAbs = '') or SameText(C4Str(V, 'file_path'), pFileAbs)) then
            L.Add(Format('%s|%s|%s|%s|%s', [Rule, C4Str(V, 'severity'), C4Str(V, 'start_line'), C4Str(V, 'start_col'), C4Str(V, 'message')]));
        end;
    finally
      J.Free;
    end;
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>Number after "per-file loop N file(s)" in a profile, -1 when the line is absent.</summary>
function LoopVisits(const pProfile: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pProfile, 'per-file loop\s+(\d+) file\(s\)', [roIgnoreCase]);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure TDLT4ds3LintFileScopedLoopParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3loopparity');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var Proj: string:= Fx.P('proj');
    for var N: string in ['uLib.pas', 'uMain.pas', 'uUser.pas', 'Proj.dpr'] do
      Fx.Put('proj\' + N, TT43.Fix('file_scoped_loop_parity\' + N + '.txt'));
    var God: string:= 'unit uGod;'#10'interface'#10'type'#10'  TGod = class'#10'  public'#10;
    for var I: Integer:= 1 to 16 do  // dl:ok magic-literal@75c2 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      God:= God + '    F' + IntToStr(I) + ': Integer;'#10;
    for var I: Integer:= 1 to 21 do  // dl:ok large-magic-number@e148, magic-literal@e148 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      God:= God + '    procedure M' + IntToStr(I) + ';'#10;
    God:= God + '  end;'#10'implementation'#10;
    for var I: Integer:= 1 to 21 do  // dl:ok large-magic-number@e148, magic-literal@e148 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      God:= God + 'procedure TGod.M' + IntToStr(I) + ';'#10'begin'#10'end;'#10 + (if I < 21 then #10 else '');  // dl:ok large-magic-number@e528, magic-literal@e528 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Fx.Put('proj\uGod.pas', God + 'end.'#10);
    var Db: string:= Fx.P('loop.sqlite');
    var Idx:= TT3.Go(Fx, ['index', Proj, '--db', Db]);
    FRec.Add('SANITY: fixture indexed with no errors', (Idx.ExitCode = 0) and not TT43.Rx(Idx.Both, '\b[1-9]\d* errors\b'), Idx.Both);
    var All:= TT43.GoEnv(Fx, 'DRAGLINT_PROFILE', '1', ['lint-all', '--db', Db, '--rules-dir', Rules, '--json']);
    for var R: string in LOOP_RULES do
    begin
      var Seen: Boolean:= False;
      for var V: string in Tuples(All.StdOut, '') do
        Seen:= Seen or V.StartsWith(R + '|');
      FRec.Add('P2  CONTROL: lint-all reports ' + R + ' on the fixture', Seen, 'if lint-all does not report it, P1 compares empty sets for it and proves nothing');
    end;
    for var Leaf: string in ['uLib.pas', 'uGod.pas', 'uMain.pas', 'uUser.pas', 'Proj.dpr'] do
    begin
      var Abs: string:= Fx.P('proj\' + Leaf);
      var One:= TT3.Go(Fx, ['lint', Abs, '--db', Db, '--rules-dir', Rules, '--json']);
      var Want: string:= string.Join(#10, Tuples(All.StdOut, Abs));
      var Got: string:= string.Join(#10, Tuples(One.StdOut, Abs));
      FRec.Add('P1  ' + Leaf + ' -- per-file loop findings == lint-all''s, full tuples', Want = Got, 'lint-all:' + #10 + Want + #10 + 'per-file:' + #10 + Got);
    end;
    var MainAbs: string:= Fx.P('proj\uMain.pas');
    var OneProf:= TT43.GoEnv(Fx, 'DRAGLINT_PROFILE', '1', ['lint', MainAbs, '--db', Db, '--rules-dir', Rules, '--json']);
    var OneN: Integer:= LoopVisits(OneProf.StdErr);
    var AllN: Integer:= LoopVisits(All.StdErr);
    FRec.Add('P3  single-file lint visits exactly 1 file in the per-file loop', OneN = 1, Format('visited: %d (-1 = profile line absent)', [OneN]));
    FRec.Add('P3b CONTROL: lint-all still visits every file', AllN >= 5, Format('visited: %d (fixture has 5 files)', [AllN]));  // dl:ok magic-literal@f774 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var RuleOne:= TT3.Go(Fx, ['lint', MainAbs, '--db', Db, '--rules-dir', Rules, '--rule', 'unused-unit-in-uses', '--json']);
    var Got4: TArray<string>:= Tuples(RuleOne.StdOut, MainAbs);
    var Want4: TArray<string>:= nil;
    for var V: string in Tuples(All.StdOut, MainAbs) do
      if V.StartsWith('unused-unit-in-uses|') then
        Want4:= Want4 + [V];
    FRec.Add('P4  --rule unused-unit-in-uses composes with the scoping (uGod only, not uLib)',
      (Length(Want4) = 1) and Want4[0].Contains('''uGod''') and (string.Join(#10, Want4) = string.Join(#10, Got4)),
      'want: ' + string.Join(' ; ', Want4) + ' || got: ' + string.Join(' ; ', Got4));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintFileScopedLoopParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintFileScopedLoopParityTest.T1LintFileScopedLoopParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintFileScopedLoopParityCheck', ['SANITY: fixture indexed with no errors',
    'P2  CONTROL: lint-all reports unused-unit-in-uses on the fixture', 'P2  CONTROL: lint-all reports god-class on the fixture',
    'P2  CONTROL: lint-all reports unused-public-symbol on the fixture', 'P2  CONTROL: lint-all reports unused-private-member on the fixture',
    'P1  uLib.pas -- per-file loop findings == lint-all''s, full tuples', 'P1  uGod.pas -- per-file loop findings == lint-all''s, full tuples',
    'P1  uMain.pas -- per-file loop findings == lint-all''s, full tuples', 'P1  uUser.pas -- per-file loop findings == lint-all''s, full tuples',
    'P1  Proj.dpr -- per-file loop findings == lint-all''s, full tuples', 'P3  single-file lint visits exactly 1 file in the per-file loop',
    'P3b CONTROL: lint-all still visits every file', 'P4  --rule unused-unit-in-uses composes with the scoping (uGod only, not uLib)']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintFileScopedLoopParityTest);

end.
