unit DLT.NameFilter;

/// <summary>The tester's own --run filter: a name selects what it names whole (a namespace, a fixture, a test
/// or the cases of a test), never a longer sibling that merely starts with the same letters.</summary>
/// <remarks>Why: the DUnitX that ships with Delphi 13 matches --run:&lt;name&gt; by a plain prefix of the fixture
/// name, so --run:DLT.Parity.Gat ran every DLT.Parity.Gate fixture and a short test name ran its neighbours.
/// Upstream fixed this (DUnitX #562) after that source snapshot. DLTester1.dpr calls
/// TDLNameFilter.Install right after TDUnitX.CheckCommandLine; the include / exclude category filters are
/// kept and combined with it. Pure RTL + DUnitX; no engine, no process.</remarks>

interface

uses
  DUnitX.Extensibility,
  DUnitX.Filters;

type
  /// <summary>ITestFilter that matches a test whose full name, or whose fixture's full name, equals a given
  /// name or continues it at a segment boundary ('.', '(' or '&lt;').</summary>
  TDLNameFilter = class(TTestFilter)
  strict private
    FNames: TArray<string>;
  protected
    /// <summary>True when the test or its fixture is selected by one of the names.</summary>
    /// <param name="pTest">The test the runner is about to enable or skip.</param>
    /// <returns>True when selected.</returns>
    function Match(const pTest: ITest): Boolean; override;
  public
    /// <summary>Creates a filter over the names (case-insensitive).</summary>
    /// <param name="pNames">Whole names: unit, Unit.Fixture, Unit.Fixture.Test.</param>
    constructor Create(const pNames: TArray<string>);
    /// <summary>Does pName select pFullName whole?</summary>
    /// <param name="pName">The --run name.</param>
    /// <param name="pFullName">A fixture or test full name.</param>
    /// <returns>True when equal, or when pFullName continues pName with '.', '(' or '&lt;' (case-insensitive).</returns>
    class function SelectsWhole(const pName, pFullName: string): Boolean;
    /// <summary>Replaces TDUnitX.Filter: the --run names by whole-segment matching, AND the category filter the
    /// command line asked for. Nothing changes when --run was not given.</summary>
    /// <remarks>Call after TDUnitX.CheckCommandLine and before the runner executes. The --runlist file is not
    /// rewritten (the battery does not use it).</remarks>
    class procedure Install;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  DUnitX.TestFramework,
  DUnitX.FilterBuilder,
  DUnitX.TestNameParser;

constructor TDLNameFilter.Create(const pNames: TArray<string>);
begin
  inherited Create;
  FNames:= pNames;
end;

class function TDLNameFilter.SelectsWhole(const pName, pFullName: string): Boolean;
begin
  Result:= (pName <> '') and pFullName.StartsWith(pName, True)
    and ((Length(pFullName) = Length(pName)) or CharInSet(pFullName[Length(pName) + 1], ['.', '(', '<']));
end;

function TDLNameFilter.Match(const pTest: ITest): Boolean;
begin
  for var N: string in FNames do
    if SelectsWhole(N, pTest.FullName) or ((pTest.Fixture <> nil) and SelectsWhole(N, pTest.Fixture.FullName)) then
      Exit(True);
  Result:= False;
end;

class procedure TDLNameFilter.Install;
begin
  if TDUnitX.Options.Run.Count = 0 then Exit;
  var Names: TArray<string>:= nil;
  for var I: Integer:= 0 to TDUnitX.Options.Run.Count - 1 do
    Names:= Names + TTestNameParser.Parse(TDUnitX.Options.Run[I]);
  var Saved: string:= TDUnitX.Options.Run.Text;
  var Base: ITestFilter;
  TDUnitX.Options.Run.Clear;
  try
    Base:= TDUnitXFilterBuilder.BuildFilter(TDUnitX.Options);
  finally
    TDUnitX.Options.Run.Text:= Saved;
  end;
  var Mine: ITestFilter:= TDLNameFilter.Create(Names);
  if Base.IsEmpty then TDUnitX.Filter:= Mine
  else TDUnitX.Filter:= TAndFilter.Create(TArray<ITestFilter>.Create(Mine, Base));
end;

end.
