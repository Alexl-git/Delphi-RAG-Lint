unit DLT.V312prec.HiddenNames;

/// <summary>A unit that only an IF directive or an include file needs stays in the uses clause.</summary>
/// <remarks>Delphi reports no error for an unknown name in an IF directive, it takes the other branch: until 2.11 the repair of
/// unused-unit-in-uses removed such a unit, the program was built and printed another word. Category v312prec.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The repair and the verbs around the uses clause, on tests\lint-project\p312_if.</summary>
  [TestFixture]
  [Category('v312prec')]
  TDLTV312HiddenNamesTest = class
  strict private
    FWork: string;
    FDb  : string;
    function UserUnit: string;
  public
    /// <summary>Copies and indexes the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint-all --fix removes the one unit nobody needs and keeps the units behind a directive and an include file.</summary>
    [Test] procedure TheRepairKeepsTheUnitsADirectiveNeeds;
    /// <summary>The repairs of unused-private-member and write-only-local leave the field and the variable an IF directive measures.</summary>
    [Test] procedure ADeclarationADirectiveNamesStays;
    /// <summary>With an include file that was not found the finding says possible, names the file, and nothing is removed.</summary>
    [Test] procedure AMissingIncludeMakesTheFindingPossible;
    /// <summary>uses-audit and the sweep of uses-fix call only that one unit unused, and do not move the unit the interface asks for.</summary>
    [Test] procedure TheVerbsKnowTheNamesToo;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  RULE = 'unused-unit-in-uses';
  NEEDED: array[0..4] of string = ('uTop', 'uKnobs', 'uSizes', 'uFlags', 'uBody');

function TDLTV312HiddenNamesTest.UserUnit: string;
begin
  Result:= TPath.Combine(FWork, 'src\uUser.pas');
end;

procedure TDLTV312HiddenNamesTest.Setup;
begin
  FWork:= TDLWorkDir.New('v312prec');
  FDb  := TPath.Combine(FWork, 'm.sqlite');
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\p312_if'), TPath.Combine(FWork, 'src'));
  { the repair leaves a uses entry alone that shares its line with a comment: with the marks on, nothing would ever be removed }
  for var Source: string in TDirectory.GetFiles(TPath.Combine(FWork, 'src'), '*.pas') do
    TFile.WriteAllText(Source, TRegEx.Replace(TFile.ReadAllText(Source), ' *// (HIT|OK) [^\r\n]*', ''));
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', FDb, '--library-db', 'none'], FWork);
end;

procedure TDLTV312HiddenNamesTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV312HiddenNamesTest.TheRepairKeepsTheUnitsADirectiveNeeds;
begin
  var Far: string:= TFile.ReadAllText(TPath.Combine(FWork, 'src\uFarUser.pas'));
  TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--no-reindex', '--fix', '--fix-rule', RULE, '--apply',
    '--no-compile-gate'], FWork);
  var Text: string:= TFile.ReadAllText(UserUnit);
  for var Name: string in NEEDED do
    Assert.IsTrue(Text.Contains('  ' + Name), Name + ' stays');
  Assert.IsFalse(Text.Contains('uIdle'), 'the unit nobody needs goes');
  Assert.AreEqual(Far, TFile.ReadAllText(TPath.Combine(FWork, 'src\uFarUser.pas')), 'the unit with the missing include file stays as it was');
  Assert.IsTrue(TFile.ReadAllText(TPath.Combine(FWork, 'src\uTwoWays.pas')).Contains('uFar;'), 'a unit that a left-out branch uses stays');
end;

procedure TDLTV312HiddenNamesTest.ADeclarationADirectiveNamesStays;
begin
  for var Id: string in ['unused-private-member', 'write-only-local'] do
    TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--fix', '--fix-rule', Id, '--apply', '--no-compile-gate'], FWork);
  var Text: string:= TFile.ReadAllText(TPath.Combine(FWork, 'src\uBox.pas'));
  Assert.IsTrue(Text.Contains('FRoom: Int64;'), 'the field stays');
  Assert.IsTrue(Text.Contains('  Room: Int64;'), 'the variable stays');
  Assert.IsFalse(Text.Contains('FSpare'), 'the field nobody names goes');
  Assert.IsFalse(Text.Contains('Rest'), 'the variable nobody names goes');
end;

procedure TDLTV312HiddenNamesTest.AMissingIncludeMakesTheFindingPossible;
begin
  var Said: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--library-db', 'none', '--no-reindex', '--json', '--quiet', '--rule', RULE], FWork).StdOut;
  Assert.IsTrue(Said.Contains('POSSIBLE dead import (include-not-found: ..\\nowhere\\missing.inc'), 'the reason stands in the finding: ' + Said);
  Assert.IsFalse(Said.Contains('other.inc'), 'an include this build leaves out is no doubt');
end;

procedure TDLTV312HiddenNamesTest.TheVerbsKnowTheNamesToo;
begin
  var Audit: string:= TDLEngine.Run(['uses-audit', UserUnit, '--db', FDb], FWork).StdOut;
  Assert.IsTrue(Audit.Contains('4 move candidate(s), 1 unused candidate(s)'), 'uses-audit: ' + Audit);
  Assert.IsFalse(Audit.Contains('uTop'), 'the interface asks for uTop');
  var Sweep: string:= TDLEngine.Run(['uses-fix', '--project', 'none.dproj', '--db', FDb, '--in', 'uUser.pas', '--remove-unused'], FWork).StdOut;
  Assert.IsTrue(Sweep.Contains('4 move(s), 1 unused candidate(s)'), 'uses-fix without a unit: ' + Sweep);
  Sweep:= TDLEngine.Run(['uses-fix', '--project', 'none.dproj', '--db', FDb, '--in', 'uTwoWays.pas', '--remove-unused'], FWork).StdOut;
  Assert.IsFalse(Sweep.Contains('uFar'), 'uses-fix and a unit that a left-out branch uses: ' + Sweep);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312HiddenNamesTest);

end.