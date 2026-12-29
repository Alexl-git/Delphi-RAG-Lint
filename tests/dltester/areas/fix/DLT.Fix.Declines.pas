unit DLT.Fix.Declines;

/// <summary>The NEGATIVE half of the autofix proof: a fixer DECLINES the shapes it cannot rewrite safely -- the rule
/// still fires, `--fix --apply` runs, and the file is untouched.</summary>
/// <remarks>Twin of tests\autofix\run_fix_declines.ps1 (one test case per tests\autofix\declines\&lt;rule&gt;\&lt;case&gt;.pas;
/// each case asserts the runner's three checks in order: the rule fires (positive control), the fix left the bytes
/// unchanged, the rule still fires with the same count). A .config.json beside the case is passed with --config.
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Parts;

type
  /// <summary>run_fix_declines.ps1 twin: one test case per decline case.</summary>
  [TestFixture]
  [DealTests]
  [Category('fix')]
  TDLFixDeclinesTest = class
  public
    /// <summary>Applies the fix to one case and checks it is declined.</summary>
    /// <param name="pCase">'rule-id/case' (folder and file base name).</param>
    [Test]
    [TestCaseProvider('DLTFixDeclines')]
    procedure DeclineCase(const pCase: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Rtti,
  DUnitX.Types,
  DUnitX.InternalDataProvider,
  DUnitX.TestDataProvider,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  ROOT = 'tests\autofix\declines';

type
  /// <summary>Supplies the case names ('rule-id/case') to DUnitX.</summary>
  TDLFixDeclineProvider = class(TTestDataProvider)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Scans the decline folders once, sorted by folder then file name.</summary>
    constructor Create; override;
    /// <summary>Number of cases.</summary>
    function GetCaseCount(const pMethodName: string): Integer; override;
    /// <summary>The case name.</summary>
    function GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string; override;
    /// <summary>The single parameter: the case name.</summary>
    function GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray; override;
  end;

constructor TDLFixDeclineProvider.Create;  // dl:ok missing-inherited-ctor@51bc -- REVIEWED 2026-12-03 DTEST1b: TTestDataProvider.Create is abstract; calling inherited raises EAbstractError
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
      var Srcs: TArray<string>:= TDirectory.GetFiles(D, '*.pas');
      TArray.Sort<string>(Srcs, TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareText(TPath.GetFileName(pA), TPath.GetFileName(pB));
        end));
      for var S: string in Srcs do
        Names.Add(TPath.GetFileName(D) + '/' + TPath.GetFileNameWithoutExtension(S));
    end;
    FNames:= Names.ToArray;
  finally
    Names.Free;
  end;
end;

function TDLFixDeclineProvider.GetCaseCount(const pMethodName: string): Integer;
begin
  Result:= Length(FNames);
end;

function TDLFixDeclineProvider.GetCaseName(const pMethodName: string; const pCaseNumber: Integer): string;
begin
  if (pCaseNumber < 0) or (pCaseNumber >= Length(FNames)) then
    raise EArgumentOutOfRangeException.Create('case number out of range: ' + IntToStr(pCaseNumber));
  Result:= FNames[pCaseNumber];
end;

function TDLFixDeclineProvider.GetCaseParams(const pMethodName: string; const pCaseNumber: Integer): TValueArray;
begin
  SetLength(Result, 1);
  Result[0]:= TValue.From<string>(GetCaseName(pMethodName, pCaseNumber));
end;

procedure TDLFixDeclinesTest.DeclineCase(const pCase: string);
begin
  var Id: string:= pCase.Substring(0, pCase.IndexOf('/'));
  var Name: string:= pCase.Substring(pCase.IndexOf('/') + 1);
  var Dir: string:= TDLPaths.Repo(TPath.Combine(ROOT, Id));
  var Work: string:= TDLWorkDir.New('fixdecl');
  try
    var Copy: string:= TPath.Combine(Work, Name + '.pas');
    TFile.Copy(TPath.Combine(Dir, Name + '.pas'), Copy, True);
    var Extra: TArray<string>:= nil;
    var Cfg: string:= TPath.Combine(Dir, Name + '.config.json');
    if TFile.Exists(Cfg) then
      Extra:= ['--config', Cfg];
    var Rows0: TFixRows:= TFix.Rows(TDLEngine.Run(TFix.Args(['lint', '--file', Copy, '--rule', Id, '--json'], Extra),
      Work).StdOut);
    var N: Integer:= Rows0.CountOf(Id);
    Assert.IsTrue(N >= 1, pCase + ': ''' + Id + ''' fires (positive control, got ' + IntToStr(N) + ')');
    var Before: TArray<Byte>:= TFix.Bytes(Copy);
    var Txt: string:= TDLEngine.Run(TFix.Args(['lint', '--file', Copy, '--fix', '--fix-rule', Id, '--apply', '--no-compile-gate', '--no-backup'],
      Extra), Work).Both;
    var After: TArray<Byte>:= TFix.Bytes(Copy);
    Assert.IsTrue((Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before)),
      pCase + ': --fix --apply left the file unchanged (declined): ' + Txt.Trim);
    var N2: Integer:= TFix.Rows(TDLEngine.Run(TFix.Args(['lint', '--file', Copy, '--rule', Id, '--json'], Extra),
      Work).StdOut).CountOf(Id);
    Assert.AreEqual(N, N2, pCase + ': ''' + Id + ''' still fires after the declined fix');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TestDataProviderManager.RegisterProvider('DLTFixDeclines', TDLFixDeclineProvider);
  TDUnitX.RegisterTestFixture(TDLFixDeclinesTest);

end.
