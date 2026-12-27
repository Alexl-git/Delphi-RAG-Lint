unit DLT.EmptyRun;

/// <summary>A run that selects nothing is an error: names the --run names and --include categories no test has.</summary>
/// <remarks>Why (2.9): DUnitX answers "all passed" for zero tests, so a wrong name, a wrong category or a fixture unit
/// without RegisterTestFixture ended with exit code 0. DLTester1.dpr calls Install after the name filters and
/// Problems after the run; any answer makes the exit code 5 (DLB_EXIT_NO_MATCH). Main thread only. Pure RTL + DUnitX.</remarks>

interface

uses
  DUnitX.Extensibility,
  DUnitX.Filters;

type
  /// <summary>Wraps the filter of the run and notes which of the asked names and categories exist.</summary>
  TDLEmptyRun = class(TInterfacedObject, ITestFilter)
  strict private
    class var FNames: TArray<string>;
    class var FCategories: TArray<string>;
  strict private
    FInner: ITestFilter;
  public
    /// <summary>Keeps the filter that decides.</summary>
    /// <param name="pInner">The filter of the run; must not be nil.</param>
    constructor Create(const pInner: ITestFilter);
    /// <summary>False: the wrapper only stands in front of a real filter.</summary>
    /// <returns>False.</returns>
    function IsEmpty: Boolean;
    /// <summary>The answer of the wrapped filter; notes the names and categories the test has.</summary>
    /// <param name="pTest">The test DUnitX asks about.</param>
    /// <returns>True to run the test.</returns>
    function Match(const pTest: ITest): Boolean;
    /// <summary>Puts the wrapper in front of TDUnitX.Filter. Call after the name filters are installed.</summary>
    /// <remarks>Only a plain list of categories is checked one by one; an expression with operators and a --runlist
    /// file are covered by the count of tests alone.</remarks>
    class procedure Install; static;
    /// <summary>Why the run is no pass although no test failed.</summary>
    /// <param name="pTests">Number of tests the run found.</param>
    /// <returns>One line per name or category without a test, or one line for a run of no test; empty = nothing to say.</returns>
    class function Problems(pTests: Integer): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DUnitX.TestFramework,
  DUnitX.TestNameParser,
  DLT.RunFilter;

const
  PLAIN_CATEGORIES = '^\s*\w+(\s*,\s*\w+)*\s*$';

constructor TDLEmptyRun.Create(const pInner: ITestFilter);
begin
  inherited Create;
  FInner:= pInner;
end;

function TDLEmptyRun.IsEmpty: Boolean;
begin
  Result:= False;
end;

{ What is left in both lists at the end was asked for and does not exist. }
function TDLEmptyRun.Match(const pTest: ITest): Boolean;
begin
  for var I: Integer:= High(FNames) downto 0 do
    if TDLRunNameFilter.Selects(FNames[I], pTest) then Delete(FNames, I, 1);
  for var I: Integer:= High(FCategories) downto 0 do
    if pTest.Categories.Contains(FCategories[I]) then Delete(FCategories, I, 1);
  Result:= FInner.Match(pTest);
end;

class procedure TDLEmptyRun.Install;
begin
  FNames:= nil;
  FCategories:= nil;
  if TDUnitX.Filter = nil then Exit;
  var Options: TDUnitXOptions:= TDUnitX.Options;
  for var I: Integer:= 0 to Options.Run.Count - 1 do
    FNames:= FNames + TTestNameParser.Parse(Options.Run[I]);
  if TRegEx.IsMatch(Options.Include, PLAIN_CATEGORIES) then
    for var C: string in Options.Include.Split([',']) do
      FCategories:= FCategories + [C.Trim];
  TDUnitX.Filter:= TDLEmptyRun.Create(TDUnitX.Filter);
end;

class function TDLEmptyRun.Problems(pTests: Integer): TArray<string>;
begin
  Result:= nil;
  for var N: string in FNames do
    Result:= Result + [Format('--run:%s selects no test (wrong name, or a fixture that is not registered)', [N])];
  for var C: string in FCategories do
    Result:= Result + [Format('--include:%s selects no test (no registered fixture has this category)', [C])];
  if (Result = nil) and (pTests = 0) then
    Result:= [Format('no test ran (--run:%s --include:%s --exclude:%s)', [TDUnitX.Options.Run.CommaText, TDUnitX.Options.Include, TDUnitX.Options.Exclude])];
end;

end.
