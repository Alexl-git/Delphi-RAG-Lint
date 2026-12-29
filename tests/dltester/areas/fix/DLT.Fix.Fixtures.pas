unit DLT.Fix.Fixtures;

/// <summary>Table-driven proof of every autofix: each tests\autofix\fixtures\&lt;rule&gt;\&lt;case&gt;.pas with a
/// .fixed.pas sibling is fixed in place and must equal the hand-written result, be idempotent and resolve its own
/// finding.</summary>
/// <remarks>Twin of tests\autofix\run_fix_fixtures.ps1 (one test case per fixture case; each case asserts the five
/// runner checks: applied >= 1 row, byte-identical result, second run is a no-op, second run left the bytes, the
/// rule fires on the fixed file exactly .leaves times). Optional per-case files are honoured as in the runner:
/// .config.json (--config), _rules\ (--rules-dir), .db-needed (index + --db), .extra-args. The -Compile switch of the
/// runner (off by default) is not twinned. Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Parts;

type
  /// <summary>run_fix_fixtures.ps1 twin: one test case per fixture case.</summary>
  [TestFixture]
  [DealTests]
  [Category('fix')]
  TDLFixFixturesTest = class
  public
    /// <summary>Sets the engine's ungated-rename test switch the runner sets.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Clears the switch again.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixes one case and checks the five runner assertions.</summary>
    /// <param name="pCase">'rule-id/case' (folder and file base name).</param>
    [Test]
    [TestCaseProvider('DLTFixFixtures')]
    procedure FixCase(const pCase: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Rtti,
  Winapi.Windows,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  ROOT = 'tests\autofix\fixtures';
  UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';

type
  /// <summary>Supplies the case names ('rule-id/case') to DUnitX.</summary>
  TDLFixFixtureProvider = class(TTestDataProvider)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Scans the fixture folders once (those with a .fixed.pas sibling), sorted by folder then file name.</summary>
    constructor Create; override;
    /// <summary>Number of cases.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The case name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the case name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

constructor TDLFixFixtureProvider.Create;  // dl:ok missing-inherited-ctor@9c9d, duplicate-code@9c9d -- REVIEWED 2026-12-03 DTEST1b: TTestDataProvider.Create is abstract; calling inherited raises EAbstractError; REVIEWED 2026-12-04 INT-166: the twin arrange block of the fixtures and declines fixtures, kept parallel to their source runners
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    var Dirs: TArray<string>:= TDirectory.GetDirectories(TDLPaths.Repo(ROOT));
    TArray.Sort<string>(Dirs, TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
      end));
    for var D: string in Dirs do
    begin
      if Length(TDirectory.GetFiles(D, '*.fixed.pas')) = 0 then
        Continue;
      var Srcs: TArray<string>:= TDirectory.GetFiles(D, '*.pas');
      TArray.Sort<string>(Srcs, TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
        end));
      for var S: string in Srcs do
        if not TPath.GetFileName(S).EndsWith('.fixed.pas') and TFile.Exists(TPath.ChangeExtension(S, '.fixed.pas')) then
          Names.Add(TPath.GetFileName(D) + '/' + TPath.GetFileNameWithoutExtension(S));
    end;
    FNames:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

function TDLFixFixtureProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TDLFixFixtureProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  if (pCaseNumber < 0) or (pCaseNumber >= Length(FNames)) then
    raise EArgumentOutOfRangeException.Create('case number out of range: ' + IntToStr(pCaseNumber));
  Result:= FNames[pCaseNumber];
end;

function TDLFixFixtureProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  SetLength(Result, 1);
  Result[0]:= TValue.From<string>(GetCaseName(pMethodName, pCaseNumber));
end;

procedure TDLFixFixturesTest.SetupFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLFixFixturesTest.TearDownFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, nil);
end;

procedure TDLFixFixturesTest.FixCase(const pCase: string);  // dl:ok duplicate-code@9009 -- REVIEWED 2026-12-04 INT-166: the twin arrange block of the fixtures and declines fixtures, kept parallel to their source runners
begin
  var Id: string:= pCase.Substring(0, pCase.IndexOf('/'));
  var Name: string:= pCase.Substring(pCase.IndexOf('/') + 1);
  var Dir: string:= TDLPaths.Repo(TPath.Combine(ROOT, Id));
  var Work: string:= TDLWorkDir.New('fixfx');
  try
    var Copy: string:= TPath.Combine(Work, Name + '.pas');
    TFile.Copy(TPath.Combine(Dir, Name + '.pas'), Copy, True);
    var Fixed: string:= TPath.Combine(Dir, Name + '.fixed.pas');
    var Extra: TArray<string>:= nil;
    var Cfg: string:= TPath.Combine(Dir, Name + '.config.json');
    if TFile.Exists(Cfg) then
      Extra:= Extra + ['--config', Cfg];
    var Rules: string:= TPath.Combine(Dir, '_rules');
    if TDirectory.Exists(Rules) then
      Extra:= Extra + ['--rules-dir', Rules];
    var Db: string:= TPath.Combine(Work, '_case.sqlite');
    var NeedsDb: Boolean:= TFile.Exists(TPath.Combine(Dir, Name + '.db-needed'));
    if NeedsDb then
    begin
      TDLEngine.Run(['index', Work, '--db', Db], Work);
      Extra:= Extra + ['--db', Db];
    end;
    var XaPath: string:= TPath.Combine(Dir, Name + '.extra-args');
    if TFile.Exists(XaPath) then
      for var Tok: string in TFile.ReadAllText(XaPath).Trim.Split([' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty) do
        Extra:= Extra + [Tok];

    var Raw: string:= TDLEngine.Run(TFix.Args(['lint', '--file', Copy, '--fix', '--fix-rule', Id, '--json', '--apply', '--no-compile-gate',
      '--no-backup'], Extra), Work).StdOut;
    var Rows: TFixRows:= TFix.Rows(Raw);
    var Applied: Integer:= 0;
    for var R: TFixRow in Rows.Items do
      if (R.Rule = Id) and (R.Applied = ftTrue) then
        Inc(Applied);
    Assert.IsTrue(Applied >= 1, pCase + ': --fix --apply applied >= 1 row: ' + Raw.Trim);
    Assert.IsTrue(TFix.SameFile(Copy, Fixed), pCase + ': result is byte-identical to ' + Name + '.fixed.pas: ' +
      TFix.FirstDiff(Copy, Fixed));
    if NeedsDb then
      TDLEngine.Run(['index', Work, '--db', Db], Work);
    // the idempotence and re-lint checks run on the SAME path, in the same process (1.66 INPROC removed the
    // fresh-path copy DTEST1b needed while the in-process engine held state from the first fix)
    var Again: string:= Copy;
    var Before: TArray<Byte>:= TFix.Bytes(Again);
    var Txt: string:= TDLEngine.Run(TFix.Args(['lint', '--file', Again, '--fix', '--fix-rule', Id, '--apply', '--no-compile-gate', '--no-backup'], Extra),
      Work).Both;
    Assert.IsTrue(Txt.Contains('autofix: no fixable findings'), pCase + ': second run is a no-op: ' + Txt.Trim);
    var After: TArray<Byte>:= TFix.Bytes(Again);
    Assert.IsTrue((Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before)),
      pCase + ': second run left the bytes unchanged');
    var Raw3: string:= TDLEngine.Run(TFix.Args(['lint', '--file', Again, '--rule', Id, '--json'], Extra), Work).StdOut;
    var Rows3: TFixRows:= TFix.Rows(Raw3);
    var Want: Integer:= 0;
    var Leaves: string:= TPath.Combine(Dir, Name + '.leaves');
    if TFile.Exists(Leaves) then
      Want:= StrToInt(TFile.ReadAllText(Leaves).Trim);
    Assert.IsTrue(Rows3.Parsed, pCase + ': positive control: the re-lint output is a JSON array: ' + Raw3.Trim);
    Assert.AreEqual(Want, Rows3.CountOf(Id), pCase + ': ''' + Id + ''' fires on the fixed file');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TestDataProviderManager.RegisterProvider('DLTFixFixtures', TDLFixFixtureProvider);
  TDUnitX.RegisterTestFixture(TDLFixFixturesTest);

end.
