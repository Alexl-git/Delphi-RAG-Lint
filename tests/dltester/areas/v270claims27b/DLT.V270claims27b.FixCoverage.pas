unit DLT.V270claims27b.FixCoverage;

/// <summary>A rule may only say "fixable" when a test shows what its fix writes (2.7 CLAIMS27-B).</summary>
/// <remarks>Read from `rules --json`. A proof is a fixture folder with the text before and after (tests\autofix\fixtures,
/// store-fixes, v151-FIX-OLD-*, tests\fixtures\v166 and v167\autofix), a unit in tests\autofix\v270-linedel, or a row in
/// tests\autofix\fix-proof.tsv that names a DLTester unit which applies the fix. A fix whose fixture ends up with fewer lines
/// needs the v270-linedel unit: that one is compiled and run before and after.</remarks>

interface

uses
  System.Classes,
  DUnitX.TestFramework;

type
  /// <summary>The guard over the fixable rules, with its own controls.</summary>
  [TestFixture]
  [Category('v270claims27b')]
  TFixCoverageTest = class
  strict private
    FFixable: TStringList;
    FNamed  : TStringList;
    FRun    : TStringList;
    FShrinks: TStringList;
    FRows   : TStringList;
    function Unproven(pRules: TStrings): string;
  public
    /// <summary>Reads the rule list, the fixture folders and the table once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the lists.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every fixable rule has a proof.</summary>
    [Test] procedure EveryFixableRuleIsProven;
    /// <summary>Control: a made-up fixable rule is reported by name.</summary>
    [Test] procedure ARuleWithoutProofIsNamed;
    /// <summary>Every fix that deletes lines is compiled and run.</summary>
    [Test] procedure LineDeletingFixesAreRun;
    /// <summary>Every table row names a fixable rule and an existing unit that names the rule and applies a fix.</summary>
    [Test] procedure TableRowsHold;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T5as4.Common;

const
  AUTOFIX = 'tests\autofix\';
  OLD_PREFIX = 'v151-FIX-OLD-';
  AREAS = 'tests\dltester\areas\';
  { self-tests of the fix engine: no rules of the product }
  PROBE_PREFIX = 'zz-';

function NewSet: TStringList;
begin
  Result:= TStringList.Create(dupIgnore, True, False);
end;

{ The number of lines with text in file pPath. }
function TextLines(const pPath: string): Integer;
begin
  Result:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
    if L.Trim <> '' then Inc(Result);
end;

{ Adds the rule pRule to pNamed when folder pDir holds a unit with its fixed text, and to pShrinks when the fix made it shorter. }
procedure ReadFolder(const pDir, pRule: string; pNamed, pShrinks: TStrings);

  procedure Pair(const pBefore, pAfter: string);
  begin
    if not (TFile.Exists(pBefore) and TFile.Exists(pAfter)) then Exit;
    pNamed.Add(pRule);
    if TextLines(pAfter) < TextLines(pBefore) then pShrinks.Add(pRule);
  end;

begin
  if pRule.StartsWith(PROBE_PREFIX) then Exit;
  Pair(TPath.Combine(pDir, 'before.pas'), TPath.Combine(pDir, 'after.pas'));
  for var F: string in TDirectory.GetFiles(pDir, '*.pas') do
  begin
    Pair(F, TPath.ChangeExtension(F, '.fixed.pas'));
    Pair(F, TPath.ChangeExtension(F, '.expected.pas'));
  end;
end;

procedure TFixCoverageTest.SetupFixture;
begin
  FFixable:= NewSet;
  FNamed  := NewSet;
  FRun    := NewSet;
  FShrinks:= NewSet;
  FRows   := TStringList.Create;
  var Root: TJSONObject:= TT4.RulesJson('');
  try
    for var V: TJSONValue in Root.GetValue('rules') as TJSONArray do
      if TT4.FlagIs(V as TJSONObject, 'fixable', True) then FFixable.Add(V.GetValue<string>('id', ''));
  finally
    Root.Free;
  end;
  for var Base: string in [AUTOFIX + 'fixtures', AUTOFIX + 'store-fixes', 'tests\fixtures\v166\autofix', 'tests\fixtures\v167\autofix'] do
    for var D: string in TDirectory.GetDirectories(TDLPaths.Repo(Base)) do
      ReadFolder(D, TPath.GetFileName(D), FNamed, FShrinks);
  for var D: string in TDirectory.GetDirectories(TDLPaths.Repo(AUTOFIX), OLD_PREFIX + '*') do
    ReadFolder(D, TPath.GetFileName(D).Substring(OLD_PREFIX.Length), FNamed, FShrinks);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(AUTOFIX + 'v270-linedel'), '*.expected.pas') do
    FRun.Add(TPath.GetFileName(F).Replace('.expected.pas', '').Split(['~'])[0]);
  for var L: string in TFile.ReadAllLines(TDLPaths.Repo(AUTOFIX + 'fix-proof.tsv')) do
    if (L.Trim <> '') and not L.StartsWith('#') then FRows.AddPair(L.Split([#9])[0], L.Split([#9])[1]);
end;

procedure TFixCoverageTest.TearDownFixture;
begin
  FRows.Free;
  FShrinks.Free;
  FRun.Free;
  FNamed.Free;
  FFixable.Free;
end;

function TFixCoverageTest.Unproven(pRules: TStrings): string;
begin
  Result:= '';
  for var R: string in pRules do
    if (FNamed.IndexOf(R) < 0) and (FRun.IndexOf(R) < 0) and (FRows.IndexOfName(R) < 0) then Result:= Result + ' ' + R;
end;

procedure TFixCoverageTest.EveryFixableRuleIsProven;
const
  LEAST = 150;
begin
  Assert.IsTrue(FFixable.Count > LEAST, Format('control: %d fixable rules read', [FFixable.Count]));
  Assert.AreEqual('', Unproven(FFixable), 'fixable without a fixture (see tests\autofix\fix-proof.tsv)');
end;

procedure TFixCoverageTest.ARuleWithoutProofIsNamed;
begin
  var Rules: TStringList:= NewSet;
  try
    Rules.Assign(FFixable);
    Rules.Add('made-up-rule');
    Assert.AreEqual(' made-up-rule', Unproven(Rules));
  finally
    Rules.Free;
  end;
end;

procedure TFixCoverageTest.LineDeletingFixesAreRun;
begin
  Assert.IsTrue(FShrinks.IndexOf('collapsible-if') >= 0, 'control: a fixture that gets shorter is seen');
  var Missing: string:= '';
  for var R: string in FShrinks do
    if (FFixable.IndexOf(R) >= 0) and (FRun.IndexOf(R) < 0) then Missing:= Missing + ' ' + R;
  Assert.AreEqual('', Missing, 'the fix deletes lines, but tests\autofix\v270-linedel has no unit for it');
end;

procedure TFixCoverageTest.TableRowsHold;
begin
  var Bad: string:= '';
  for var I: Integer:= 0 to FRows.Count - 1 do
  begin
    var Rule: string:= FRows.Names[I];
    var Path: string:= TDLPaths.Repo(AREAS + FRows.ValueFromIndex[I]);
    if FFixable.IndexOf(Rule) < 0 then Bad:= Bad + ' ' + Rule + ' (not fixable)'
    else if not TFile.Exists(Path) then Bad:= Bad + ' ' + Rule + ' (no such unit)'
    else
    begin
      var Text: string:= TFile.ReadAllText(Path);
      if not Text.Contains(Rule) then Bad:= Bad + ' ' + Rule + ' (not named there)'
      else if not (Text.Contains('''--apply''') or Text.Contains('CheckFix(')) then Bad:= Bad + ' ' + Rule + ' (no fix applied there)';
    end;
  end;
  Assert.AreEqual('', Bad);
end;

initialization
  TDUnitX.RegisterTestFixture(TFixCoverageTest);

end.
