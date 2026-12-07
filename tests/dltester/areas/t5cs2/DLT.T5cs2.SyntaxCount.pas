unit DLT.T5cs2.SyntaxCount;

/// <summary>Twin of tests\query\run_syntaxcount_unit_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (27 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\query\run_syntaxcount_unit_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2SyntaxCountTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure SyntaxCountCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  System.IOUtils,
  System.JSON,
  TreeSitterLib,
  TreeSitter,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Query.SyntaxCount;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;



const
  CFixture =
    'unit Fx;'#13#10 +
    'interface'#13#10 +
    'implementation'#13#10 +
    'procedure X;'#13#10 +
    'var a: Integer; o: TObject;'#13#10 +                       // 5: var SECTION, not inline
    'begin'#13#10 +
    '  a := if a > 1 then 2 else 3;'#13#10 +                     // 7: if-expr
    '  a := if a > 1 then (if a > 2 then 4 else 5) else 6;'#13#10 + // 8: if-expr x2
    '  a := IfThen(a > 1, 2, 3);'#13#10 +                        // 9: decoy
    '  if o is not TList then a := 1;'#13#10 +                   // 10: is-not
    '  if not (o is TList) then a := 1;'#13#10 +                 // 11: decoy
    '  if a not in [1, 2] then a := 2;'#13#10 +                  // 12: not-in
    '  if not (a in [1, 2]) then a := 2;'#13#10 +                // 13: decoy
    '  var b := 5;'#13#10 +                                      // 14: inline-var
    '  for var i := 0 to 2 do a := i;'#13#10 +                   // 15: inline-var
    '  var c: Integer;'#13#10 +                                  // 16: inline-var
    '  const k = 3;'#13#10 +                                     // 17: inline-const
    '  var f: TFunc<Integer> := function: Integer begin Result := 1; end;'#13#10 + // 18: inline-var + anon-method
    '  var s := '''''''#13#10 +                                  // 19: inline-var + multiline-string
    '    multi'#13#10 +
    '    ''''''; '#13#10 +
    '  s := '''''''';'#13#10 +                                   // 22: decoy (one quote char)
    'end;'#13#10 +
    'end.'#13#10;

var
  GDir: string;


function WriteFixture(const pName, pText: string): string;
begin
  Result:= TPath.Combine(GDir, pName);
  TFile.WriteAllText(Result, pText, TEncoding.ANSI);
end;

procedure TestNames;
var
  LSet: TSyntaxFeatures;
  LBad: string;
begin
  Check('name if-expr', SyntaxFeatureName(sfIfExpr) = 'if-expr');
  Check('name multiline-string', SyntaxFeatureName(sfMultilineString) = 'multiline-string');
  Check('since is-not = Delphi 13', SyntaxFeatureSince(sfIsNot) = 'Delphi 13');
  Check('parse all', TryParseSyntaxFeatures('all', LSet, LBad) and (LSet = [Low(TSyntaxFeature)..High(TSyntaxFeature)]));
  Check('parse empty = all', TryParseSyntaxFeatures('', LSet, LBad) and (LSet = [Low(TSyntaxFeature)..High(TSyntaxFeature)]));
  Check('parse two, any case', TryParseSyntaxFeatures('IS-NOT, if-expr', LSet, LBad) and (LSet = [sfIsNot, sfIfExpr]));
  Check('parse bogus fails', not TryParseSyntaxFeatures('if-expr,bogus', LSet, LBad) and (LBad = 'bogus') and (LSet = []));
end;

procedure TestCounts;
var
  LFile: string;
  R: TSyntaxCountReport;
begin
  LFile:= WriteFixture('Fx.pas', CFixture);
  R:= CountSyntaxFeatures([LFile], [Low(TSyntaxFeature)..High(TSyntaxFeature)], True);
  Check('scanned 1', R.FilesScanned = 1);
  Check('no parse errors', R.FilesWithParseErrors = 0);
  Check('if-expr = 3 (nested counts, IfThen does not)', R.Totals[sfIfExpr] = 3);  // dl:ok magic-literal@24d8 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('is-not = 1 (not (X is T) does not)', R.Totals[sfIsNot] = 1);
  Check('not-in = 1 (not (a in S) does not)', R.Totals[sfNotIn] = 1);
  Check('inline-var = 5 (var section does not)', R.Totals[sfInlineVar] = 5);  // dl:ok magic-literal@717e -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('inline-const = 1', R.Totals[sfInlineConst] = 1);
  Check('anon-method = 1', R.Totals[sfAnonMethod] = 1);
  Check('multiline-string = 1 ('''''''' does not)', R.Totals[sfMultilineString] = 1);
  Check('one file row', (Length(R.Files) = 1) and SameText(R.Files[0].FilePath, LFile));
  Check('hits = sum of totals', Length(R.Hits) = 13);  // dl:ok magic-literal@4fb0 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('is-not hit line 10', (function: Boolean
    var H: TSyntaxHit;
    begin
      Result:= False;
      for H in R.Hits do
        if H.Feature = sfIsNot then Exit((H.Line = 10) and (H.Col > 1));  // dl:ok magic-literal@c6b1 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    end)());
end;

procedure TestFilterAndMissing;
var
  LFile, LMissing: string;
  R: TSyntaxCountReport;
begin
  LFile:= TPath.Combine(GDir, 'Fx.pas');
  LMissing:= TPath.Combine(GDir, 'NoSuchUnit.pas');
  R:= CountSyntaxFeatures([LMissing, LFile], [sfIsNot], False);
  Check('filter: is-not only', (R.Totals[sfIsNot] = 1) and (R.Totals[sfIfExpr] = 0) and (R.Totals[sfInlineVar] = 0));
  Check('filter: no hits when not asked', Length(R.Hits) = 0);
  Check('missing file tallied, not raised', (R.FilesUnreadable = 1) and (R.FilesScanned = 1));
end;

procedure TestJson;
var
  R: TSyntaxCountReport;
  J: TJSONObject;
begin
  R:= CountSyntaxFeatures([TPath.Combine(GDir, 'Fx.pas')], [sfIfExpr, sfNotIn], True);
  J:= SyntaxCountToJson(R, True, True);
  try
    Check('json totals.if-expr = 3', (J.GetValue('totals') is TJSONObject) and
      (TJSONObject(J.GetValue('totals')).GetValue<Integer>('if-expr') = 3));  // dl:ok magic-literal@85cc -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('json totals has only selected', TJSONObject(J.GetValue('totals')).Count = 2);
    Check('json files_scanned = 1', J.GetValue<Integer>('files_scanned') = 1);
    Check('json hits = 4', (J.GetValue('hits') is TJSONArray) and (TJSONArray(J.GetValue('hits')).Count = 4));  // dl:ok magic-literal@95d7 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('json files[0].counts.not-in = 1',
      TJSONObject(TJSONObject(TJSONArray(J.GetValue('files')).Items[0]).GetValue('counts')).GetValue<Integer>('not-in') = 1);
  finally
    J.Free;
  end;
end;

procedure RunScript;
begin
  GDir:= TPath.Combine(GTmp, 'syntaxcount_' + TPath.GetGUIDFileName);
  TDirectory.CreateDirectory(GDir);
  try
    try
      TestNames;
      TestCounts;
      TestFilterAndMissing;
      TestJson;
    except
      on Ex: Exception do
      begin
        Writeln('EXCEPTION ', Ex.ClassName, ': ', Ex.Message);
        Inc(GExc);
      end;
    end;
  finally
    TDirectory.Delete(GDir, True);
  end;
end;

procedure TDLT5cs2SyntaxCountTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2SyntaxCountTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2SyntaxCountTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2SyntaxCountTest.SyntaxCountCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('SyntaxCountCheck', [
    'name if-expr',
    'name multiline-string',
    'since is-not = Delphi 13',
    'parse all',
    'parse empty = all',
    'parse two, any case',
    'parse bogus fails',
    'scanned 1',
    'no parse errors',
    'if-expr = 3 (nested counts, IfThen does not)',
    'is-not = 1 (not (X is T) does not)',
    'not-in = 1 (not (a in S) does not)',
    'inline-var = 5 (var section does not)',
    'inline-const = 1',
    'anon-method = 1',
    'multiline-string = 1 ('''''''' does not)',
    'one file row',
    'hits = sum of totals',
    'is-not hit line 10',
    'filter: is-not only',
    'filter: no hits when not asked',
    'missing file tallied, not raised',
    'json totals.if-expr = 3',
    'json totals has only selected',
    'json files_scanned = 1',
    'json hits = 4',
    'json files[0].counts.not-in = 1',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2SyntaxCountTest);

end.
