unit DLT.T3s7.FieldrepoLookupFilteredRule;

/// <summary>Twin of run_fieldrepo_lookup_filtered_rule.ps1: the rule `lookup-source-filtered` end to end (1.62 LOOKUP-LINT): a lookup field whose current dataset is filtered gives one warning anchored at the field declaration; the rule is OFF by default; a dl:ok marker (hash from `repo lookup-source`) suppresses it; a marker on a field that is no longer filtered is reported by review-marker-unused / -stale; an indexed DFM that is gone or locked is skipped without an exception.</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1 (ids = the runner's Check names). Fixtures tests\fixtures\fieldrepo\lookupsrc\current-filtered-warning and stored-filtered-accepted are copied into scratch folders (the tree is never written); every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout and stderr merged as the runner's 2&gt;&amp;1). The JSON array is cut at the first line that is exactly `[` and parsed; a parse failure gives no findings (the runner's Get-Findings). The locked-DFM arm holds the file with fmShareExclusive. Category t3s7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_lookup_filtered_rule.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s7')]
  TDLT3s7FieldrepoLookupFilteredRuleTest = class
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
    procedure T1LookupFilteredCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common;

type
  /// <summary>One prepared fixture of the runner's Initialize-Fixture: folder, DB, repo, unit and form paths.</summary>
  TLfFix = record
    Dir: string;
    Db: string;
    Repo: string;
    Pas: string;
    Dfm: string;
    Dpr: string;
  end;

/// <summary>Copies a lookupsrc fixture, writes the project config, runs repo init, read-dfm and the project index (the runner's Initialize-Fixture).</summary>
function InitFixture(pFx: TC4Fx; const pName, pAs: string): TLfFix;
begin
  Result.Dir:= pFx.P(pAs);
  pFx.CopyFixture('tests\fixtures\fieldrepo\lookupsrc\' + pName, pAs);
  TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
  TFile.WriteAllText(TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json'), '{"fieldRepository":"fix.dlrepo"}', TEncoding.ASCII);
  Result.Repo:= TPath.Combine(Result.Dir, 'fix.dlrepo');
  Result.Dfm:= TPath.Combine(Result.Dir, 'forms\uOrders.dfm');
  Result.Pas:= TPath.Combine(Result.Dir, 'forms\uOrders.pas');
  Result.Dpr:= TPath.Combine(Result.Dir, 'LookupFix.dpr');
  Result.Db:= TPath.Combine(Result.Dir, '_D-RAG\LookupFix.sqlite');
  TT3.Go(pFx, ['repo', 'init', '--repo', Result.Repo]);
  TT3.Go(pFx, ['repo', 'read-dfm', '--repo', Result.Repo, '--dfm', Result.Dfm, '--direction', 'dfm-to-repo', '--apply']);
  TT3.Go(pFx, ['index', '--project', Result.Dpr, '--db', Result.Db]);
end;

/// <summary>The merged output of `lint-project --db --rule lookup-source-filtered --json`.</summary>
function LintProjectOut(pFx: TC4Fx; const pDb: string; const pExtra: array of string): string;
begin
  var A: TArray<string>:= ['lint-project', '--db', pDb, '--rule', 'lookup-source-filtered', '--json'];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= TT3.Go(pFx, A).Both;
end;

/// <summary>The findings of the rule: the JSON array starting at the first line that is exactly `[` (the runner's Get-Findings); empty when none or unparsable.</summary>
function RuleFindings(const pOut: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\[\s*(\r?\n)');
  if not M.Success then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pOut, M.Index, MaxInt));
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        if (E is TJSONObject) and ((C4Str(E, 'rule_id') = 'lookup-source-filtered') or (C4Str(E, 'rule') = 'lookup-source-filtered')) then
          Result:= Result + [TJSONObject(E.Clone)];
  finally
    V.Free;
  end;
end;

/// <summary>Frees cloned finding objects.</summary>
procedure FreeFindings(const pList: TArray<TJSONObject>);
begin
  for var O: TJSONObject in pList do
    O.Free;
end;

procedure TDLT3s7FieldrepoLookupFilteredRuleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s7lookupfilt');
  try
    // ---- 1. the warning ----
    var A: TLfFix:= InitFixture(Fx, 'current-filtered-warning', 'current-filtered-warning');
    var One: TArray<TJSONObject>:= RuleFindings(LintProjectOut(Fx, A.Db, []));
    try
      FRec.Add('current filtered holder: exactly one finding', Length(One) = 1, 'count=' + IntToStr(Length(One)));
      if Length(One) = 1 then
      begin
        var Decl: Integer:= TT3.LineOfText(TFile.ReadAllText(A.Pas, TEncoding.ASCII), 'qryOrdersUNITNAME: TStringField');
        FRec.Add('anchored at the field declaration line (start_line)', C4Int(One[0], 'start_line') = Decl, 'start_line=' + IntToStr(C4Int(One[0], 'start_line')) + ' want ' + IntToStr(Decl));
        FRec.Add('message names dataset.field, holder and table', C4Rx(C4Str(One[0], 'message'),
          'lookup field qryOrders\.UNITNAME takes its values from qryLocal, which may not hold every row of UNITS'), C4Str(One[0], 'message'));
        FRec.Add('severity warning', C4Str(One[0], 'severity') = 'warning', C4Str(One[0], 'severity'));
      end;
    finally
      FreeFindings(One);
    end;
    // ---- 2. OFF by default: lint-project without --rule is silent ----
    var OutDefault: string:= TT3.Go(Fx, ['lint-project', '--db', A.Db, '--json']).Both;
    FRec.Add('OFF by default (no --rule, no --enable): no finding', not C4Rx(OutDefault, 'lookup-source-filtered'), '');
    // ---- 3. the marker suppresses it (hash from the resolver) ----
    var B: TLfFix:= InitFixture(Fx, 'stored-filtered-accepted', 'stored-filtered-accepted');
    var Res: string:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', B.Repo, '--form', B.Dfm, '--db', B.Db]).Both;
    var Mk: TMatch:= TRegEx.Match(Res, 'dl:ok lookup-source-filtered@([0-9a-f]+)');
    FRec.Add('repo lookup-source prints the marker text with a hash', Mk.Success, Res);
    if Mk.Success then
    begin
      // control (REVFIX-B S7): the same fixture WITHOUT the marker reports exactly one finding
      var F1: TArray<TJSONObject>:= RuleFindings(LintProjectOut(Fx, B.Db, []));
      FRec.Add('no marker: exactly one finding (control for the suppression check)', Length(F1) = 1, 'count=' + IntToStr(Length(F1)));
      FreeFindings(F1);
      var Lines: TArray<string>:= TFile.ReadAllText(B.Pas, TEncoding.ASCII).Replace(#13#10, #10).Split([#10]);
      // the runner's ReadAllLines drops the final empty piece after the last newline
      if (Length(Lines) > 0) and (Lines[High(Lines)] = '') then
        SetLength(Lines, Length(Lines) - 1);
      for var I: Integer:= 0 to High(Lines) do
        if Lines[I].Contains('qryOrdersUNITNAME: TStringField;') then
          Lines[I]:= Lines[I] + '  // dl:ok lookup-source-filtered@' + Mk.Groups[1].Value + ' -- REVIEWED 2026-12-01: active units only';
      TFile.WriteAllText(B.Pas, string.Join(#13#10, Lines) + #13#10, TEncoding.ASCII);
      TT3.Go(Fx, ['index', '--project', B.Dpr, '--db', B.Db]);
      var F2: TArray<TJSONObject>:= RuleFindings(LintProjectOut(Fx, B.Db, []));
      FRec.Add('marker on the declaration: finding suppressed', Length(F2) = 0, 'count=' + IntToStr(Length(F2)));
      FreeFindings(F2);
      // ---- 4. the marker goes unused once the holder is proved (qryLocal unfiltered) ----
      var Code: string:= TFile.ReadAllText(B.Pas, TEncoding.ASCII).Replace('  qryLocal.Filter := ''ID = 1'';'#13#10'  qryLocal.Filtered := True;'#13#10, '');
      TFile.WriteAllText(B.Pas, Code, TEncoding.ASCII);
      TT3.Go(Fx, ['index', '--project', B.Dpr, '--db', B.Db]);
      var Out4: string:= TT3.Go(Fx, ['lint', B.Pas, '--db', B.Db, '--enable', 'lookup-source-filtered,review-marker-unused,review-marker-stale', '--json']).Both;
      FRec.Add('holder no longer filtered: the marker is reported unused or stale', C4Rx(Out4, 'review-marker-(unused|stale)'), Out4);
    end;
    // ---- 5. (REVFIX-B S15) an indexed DFM that is gone from disk is skipped, the run does not abort ----
    var C: TLfFix:= InitFixture(Fx, 'current-filtered-warning', 'deleted-dfm');
    var Before: TArray<TJSONObject>:= RuleFindings(LintProjectOut(Fx, C.Db, []));
    FRec.Add('deleted-DFM control: the finding is there while the DFM exists', Length(Before) = 1, 'count=' + IntToStr(Length(Before)));
    FreeFindings(Before);
    TFile.Delete(C.Dfm);
    var Out5: string:= LintProjectOut(Fx, C.Db, []);
    FRec.Add('DFM deleted after indexing: no exception, a JSON array comes back',
      (not C4Rx(Out5, 'EFOpenError|EInOutError|Exception|Access violation')) and TRegEx.IsMatch(Out5, '(?m)^\['), Out5);
    // ---- 6. (REVFIX-B S15) a DFM that exists but cannot be opened (another process holds it) is skipped too ----
    var D: TLfFix:= InitFixture(Fx, 'current-filtered-warning', 'locked-dfm');
    var Lock: TFileStream:= TFileStream.Create(D.Dfm, fmOpenRead or fmShareExclusive);
    var Out6: string;
    try
      Out6:= LintProjectOut(Fx, D.Db, []);
    finally
      Lock.Free;
    end;
    FRec.Add('DFM locked by another process: no exception, a JSON array comes back',
      (not C4Rx(Out6, 'EFOpenError|EInOutError|Exception|Access violation')) and TRegEx.IsMatch(Out6, '(?m)^\['), Out6);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s7FieldrepoLookupFilteredRuleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s7FieldrepoLookupFilteredRuleTest.T1LookupFilteredCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LookupFilteredCheck', [
    'current filtered holder: exactly one finding', 'anchored at the field declaration line (start_line)',
    'message names dataset.field, holder and table', 'severity warning', 'OFF by default (no --rule, no --enable): no finding',
    'repo lookup-source prints the marker text with a hash', 'no marker: exactly one finding (control for the suppression check)',
    'marker on the declaration: finding suppressed', 'holder no longer filtered: the marker is reported unused or stale',
    'deleted-DFM control: the finding is there while the DFM exists', 'DFM deleted after indexing: no exception, a JSON array comes back',
    'DFM locked by another process: no exception, a JSON array comes back']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s7FieldrepoLookupFilteredRuleTest);

end.
