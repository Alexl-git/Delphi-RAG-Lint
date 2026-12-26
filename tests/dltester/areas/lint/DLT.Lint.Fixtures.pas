unit DLT.Lint.Fixtures;

/// <summary>Lint rule fixtures: every tests\lint\*.pas / *.dfm that has an .expected sibling is
/// linted in-process and its findings are compared with the .expected directives.</summary>
/// <remarks>Twin of tests\lint\run_lint_tests.ps1 (one check per fixture -> one test case per
/// fixture, same directive grammar: "rule line" must be present, "!rule" / "!rule line" must be
/// absent, "none" = zero findings). The per-fixture .config.json is passed with --config exactly
/// as the runner does. Route W: one `lint` per fixture through TDLEngine (compiled rule queries
/// shared, so ~0.15 s per fixture after the first). Category lint.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_lint_tests.ps1 twin: one test case per fixture file.</summary>
  [TestFixture]
  [Category('lint')]
  TDLLintFixturesTest = class
  public
    /// <summary>Lints one fixture and checks its .expected directives.</summary>
    /// <param name="pFixture">File name inside tests\lint (e.g. empty-block.pas).</param>
    [Test]
    [TestCaseProvider('DLTLintFixtures')]
    procedure Fixture(const pFixture: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Rtti,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.Process,
  DLT.RuleCounts;

const
  LINT_DIR = 'tests\lint';

type
  /// <summary>Supplies the fixture names (those with an .expected sibling) to DUnitX.</summary>
  TDLLintFixtureProvider = class(TTestDataProvider)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Scans tests\lint once, sorted by name (ordinal, as the runner's Get-ChildItem order).</summary>
    constructor Create; override;
    /// <summary>Number of fixtures.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The fixture file name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the fixture file name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

/// <summary>The .expected file of a fixture: the full-name sibling first, then the base-name one.</summary>
function ExpectedFor(const pFixturePath: string): string;
begin
  Result:= pFixturePath + '.expected';
  if not TFile.Exists(Result) then
    Result:= TPath.ChangeExtension(pFixturePath, '.expected');
end;

constructor TDLLintFixtureProvider.Create;  // dl:ok missing-inherited-ctor@ccc8 -- REVIEWED 2026-12-03 DTEST1a: TTestDataProvider.Create is abstract; calling inherited raises EAbstractError
begin
  var Names: TList<string>:= TList<string>.Create;
  try
    var Dir: string:= TDLPaths.Repo(LINT_DIR);
    for var Ext: string in ['*.pas', '*.dfm', '*.ini'] do
      for var F: string in TDirectory.GetFiles(Dir, Ext) do
        if TFile.Exists(ExpectedFor(F)) then
          Names.Add(TPath.GetFileName(F));
    Names.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareStr(pA, pB);
      end));
    FNames:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

function TDLLintFixtureProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TDLLintFixtureProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  if (pCaseNumber < 0) or (pCaseNumber >= Length(FNames)) then
    raise EArgumentOutOfRangeException.Create('case number out of range: ' + IntToStr(pCaseNumber));
  Result:= FNames[pCaseNumber];
end;

function TDLLintFixtureProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  SetLength(Result, 1);
  Result[0]:= TValue.From<string>(GetCaseName(pMethodName, pCaseNumber));
end;

procedure TDLLintFixturesTest.Fixture(const pFixture: string);
begin
  var Path: string:= TPath.Combine(TDLPaths.Repo(LINT_DIR), pFixture);
  var Cfg: string:= TPath.ChangeExtension(Path, '.config.json');
  var Res: TDLRunResult;
  { the subject of a maybe- fixture is which of the two ids of a split rule reports; its config switches the rule on }
  TDLProcess.PlainDefaults:= pFixture.StartsWith(UNSURE_PREFIX);
  try
    Res:= if TFile.Exists(Cfg)
      then TDLEngine.Run(['lint', Path, '--config', Cfg, '--json'], TDLPaths.RepoRoot)
      else TDLEngine.Run(['lint', Path, '--json'], TDLPaths.RepoRoot);
  finally
    TDLProcess.PlainDefaults:= False;
  end;
  var Found: TDLFindings:= TDLJson.Findings(Res.StdOut);   // unparseable output = no findings, as the runner
  var Problems: TStringList:= TStringList.Create;
  try
    var Directives: Integer:= 0;
    for var Raw: string in TFile.ReadAllLines(ExpectedFor(Path)) do
    begin
      var T: string:= Raw.Trim;
      if (T = '') or T.StartsWith('#') then Continue;
      Inc(Directives);
      if T = 'none' then
      begin
        if Length(Found.Items) > 0 then
          Problems.Add(Format('expected NO findings, got %d: %s', [Length(Found.Items), Found.Summary]));
      end
      else if T.StartsWith('!') then
      begin
        var Parts: TArray<string>:= T.Substring(1).Trim.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        if Length(Parts) >= 2 then
        begin
          if Found.Has(Parts[0], StrToIntDef(Parts[1], -1)) then
            Problems.Add(Format('rule ''%s'' should NOT fire at line %s but did', [Parts[0], Parts[1]]));
        end
        else if (Length(Parts) = 1) and (Found.CountOf(Parts[0]) > 0) then
          Problems.Add(Format('rule ''%s'' should NOT fire but did', [Parts[0]]));
      end
      else
      begin
        var Parts: TArray<string>:= T.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        if (Length(Parts) < 2) or not Found.Has(Parts[0], StrToIntDef(Parts[1], -1)) then
          Problems.Add(Format('missing expected ''%s''', [T]));
      end;
    end;
    Assert.AreEqual(0, Problems.Count,
      pFixture + ': ' + Problems.CommaText + ' | actual: ' + Found.Summary);
    Assert.IsTrue(Directives > 0, pFixture + ': .expected holds no directive (vacuous fixture)');
  finally
    Problems.Free;
  end;
end;

initialization
  TestDataProviderManager.RegisterProvider('DLTLintFixtures', TDLLintFixtureProvider);
  TDUnitX.RegisterTestFixture(TDLLintFixturesTest);

end.
