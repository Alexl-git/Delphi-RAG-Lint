unit DLT.RunFilter;

/// <summary>Exact `--run:` name matching for the DLTester exes (SMALL171, 1.70.1).</summary>
/// <remarks>DUnitX's own TNameFilter takes every `--run` name as a raw PREFIX of the fixture name, so
/// `--run:DLT.T4fs17.GrammarShapeAudit` also ran every fixture of `DLT.T4fs17.GrammarShapeAudit149`.
/// TDLRunNameFilter matches a name whole or at a dot boundary -- a namespace, a unit or a fixture class
/// selects everything below it, `DLT.T4fs17` still runs the whole area -- and a trailing `*` asks for the
/// old raw prefix (`--run:DLT.T4fs17.GrammarShapeAudit*` runs both units). The DUnitX test-case hack
/// (a bare test-case method name) is kept. Install replaces TDUnitX.Filter after CheckCommandLine and
/// keeps the --include / --exclude part DUnitX built.</remarks>

interface

uses
  DUnitX.Extensibility,
  DUnitX.Filters;

type
  /// <summary>An ITestFilter over `--run` names: exact or dot-boundary match, `*` = prefix.</summary>
  TDLRunNameFilter = class(TInterfacedObject, ITestFilter)
  strict private
    FNames: TArray<string>;
  public
    /// <summary>Keeps the names to match.</summary>
    /// <param name="pNames">The `--run` names, already split on commas; an empty entry matches nothing.</param>
    constructor Create(const pNames: TArray<string>);
    /// <summary>False: this filter always selects by name.</summary>
    /// <returns>False.</returns>
    function IsEmpty: Boolean;
    /// <summary>True when one of the names selects the test (NameSelects on the fixture's or the test's
    /// full name, or the DUnitX test-case method-name hack).</summary>
    /// <param name="test">The test DUnitX asks about.</param>
    /// <returns>True to run the test.</returns>
    function Match(const test: ITest): Boolean;
    /// <summary>True when one --run name selects the test: by the name of its fixture, its own full name, or (a test
    /// case) its bare method name.</summary>
    /// <param name="pPattern">One `--run` name.</param>
    /// <param name="pTest">The test.</param>
    /// <returns>True on a match.</returns>
    class function Selects(const pPattern: string; const pTest: ITest): Boolean; static;
    /// <summary>True when pPattern selects pName: the same name, or pName below pPattern at a dot
    /// boundary, or -- when pPattern ends with `*` -- pName starts with the rest (case-insensitive).</summary>
    /// <param name="pPattern">One `--run` name.</param>
    /// <param name="pName">A fixture or test full name.</param>
    /// <returns>True on a match.</returns>
    class function NameSelects(const pPattern, pName: string): Boolean; static;
    /// <summary>Replaces TDUnitX.Filter with a TDLRunNameFilter when `--run` names were given, AND-ed with
    /// the filter DUnitX builds from the rest of the options. Call after TDUnitX.CheckCommandLine.</summary>
    /// <remarks>No `--run` -> nothing changes. A `--runlist` file is left to DUnitX (prefix semantics).</remarks>
    class procedure Install; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DUnitX.TestFramework,
  DUnitX.TestNameParser,
  DUnitX.FilterBuilder;

const
  PREFIX_MARK = '*';

constructor TDLRunNameFilter.Create(const pNames: TArray<string>);
begin
  inherited Create;
  FNames:= pNames;
end;

function TDLRunNameFilter.IsEmpty: Boolean;
begin
  Result:= False;
end;

class function TDLRunNameFilter.NameSelects(const pPattern, pName: string): Boolean;
begin
  var P: string:= Trim(pPattern);
  if P = '' then Exit(False);
  if P.EndsWith(PREFIX_MARK) then Exit(StartsText(P.Substring(0, P.Length - 1), pName));
  Result:= SameText(P, pName) or StartsText(P + '.', pName);
end;

function TDLRunNameFilter.Match(const test: ITest): Boolean;
begin
  for var N: string in FNames do
    if Selects(N, test) then Exit(True);
  Result:= False;
end;

class function TDLRunNameFilter.Selects(const pPattern: string; const pTest: ITest): Boolean;
begin
  Result:= NameSelects(pPattern, pTest.Fixture.FullName) or NameSelects(pPattern, pTest.FullName)
    or (pTest.IsTestCase and SameText(pPattern, pTest.MethodName));
end;

class procedure TDLRunNameFilter.Install;
begin
  var Opts: TDUnitXOptions:= TDUnitX.Options;
  if Opts.Run.Count = 0 then Exit;
  var Names: TArray<string>:= nil;
  for var I: Integer:= 0 to Opts.Run.Count - 1 do
    Names:= Names + TTestNameParser.Parse(Opts.Run[I]);
  var Saved: string:= Opts.Run.Text;
  Opts.Run.Clear;
  try
    var Rest: ITestFilter:= TDUnitXFilterBuilder.BuildFilter(Opts);
    var Mine: ITestFilter:= TDLRunNameFilter.Create(Names);
    if Rest.IsEmpty then TDUnitX.Filter:= Mine
    else
    begin
      var NotF: INotFilter;
      if Supports(Rest, INotFilter, NotF) then NotF.TopLevel:= False;
      TDUnitX.Filter:= TAndFilter.Create(TArray<ITestFilter>.Create(Mine, Rest));
    end;
  finally
    Opts.Run.Text:= Saved;
  end;
end;

end.
