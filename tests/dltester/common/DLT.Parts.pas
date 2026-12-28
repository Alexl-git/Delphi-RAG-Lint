unit DLT.Parts;

/// <summary>Runs one part of the selected tests: `--part:2/5` takes the second of five parts, `--part:2/5:test` splits inside a fixture too.</summary>
/// <remarks>DLBattery.exe starts a long category as several processes side by side (battery\shard-plan.tsv). The parts are dealt in turn, by the order in
/// which DUnitX asks: every selected fixture (or test) belongs to exactly one part, also one that was added today, so no list can forget it. A part without
/// a test ends with exit code 5 (DLT.EmptyRun). Main thread only. Pure RTL + DUnitX.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.Extensibility,
  DUnitX.Filters;

type
  /// <summary>Which part of how many.</summary>
  TDLPart = record
    /// <summary>From 1 to Count.</summary>
    Index: Integer;
    /// <summary>Number of parts.</summary>
    Count: Integer;
    /// <summary>True: the tests are dealt one by one. False: a fixture stays whole, its set-up runs once.</summary>
    ByTest: Boolean;
    /// <summary>Reads `2/5` or `2/5:test`.</summary>
    /// <param name="pText">The option value.</param>
    /// <param name="pPart">The part; undefined when the answer is False.</param>
    /// <returns>False for anything else, also for part 0, part 6 of 5 and 1/0.</returns>
    class function TryParse(const pText: string; out pPart: TDLPart): Boolean; static;
    /// <summary>The option value of the part.</summary>
    /// <returns>What TryParse reads.</returns>
    function Text: string;
  end;

  /// <summary>On a fixture whose tests each do their own long work: --part:2/5 deals its tests one by one, the other fixtures of the category stay whole.</summary>
  /// <remarks>Not for a fixture whose work is its set-up: that would run in every part. A unit that does not use DLT.Parts gets a compiler warning only
  /// and stays whole.</remarks>
  DealTestsAttribute = class(TCustomAttribute)
  end;

  /// <summary>Deals names to parts in the order they come.</summary>
  /// <remarks>The same name always belongs to the same part.</remarks>
  TDLDealer = class
  strict private
    FSeen: TDictionary<string, Integer>;
    FPart: TDLPart;
  public
    /// <summary>A dealer that keeps the names of one part.</summary>
    /// <param name="pPart">The part.</param>
    constructor Create(const pPart: TDLPart);
    /// <summary>Frees the list of names.</summary>
    destructor Destroy; override;
    /// <summary>Whether a name belongs to the part.</summary>
    /// <param name="pName">Fixture or test, in any case.</param>
    /// <returns>True when it is mine.</returns>
    function Mine(const pName: string): Boolean;
  end;

  /// <summary>The filter of the run, narrowed to one part.</summary>
  TDLPartFilter = class(TInterfacedObject, ITestFilter)
  strict private
    class var FOption: string;
    class constructor Create;
  var
    FInner: ITestFilter;
    FDealer: TDLDealer;
    FByTest: Boolean;
  public
    /// <summary>Wraps a filter.</summary>
    /// <param name="pInner">The filter that selects; nil = all tests.</param>
    /// <param name="pPart">The part.</param>
    constructor Create(const pInner: ITestFilter; const pPart: TDLPart);
    /// <summary>Frees the dealer.</summary>
    destructor Destroy; override;
    /// <summary>False: it always narrows.</summary>
    /// <returns>False.</returns>
    function IsEmpty: Boolean;
    /// <summary>True when the wrapped filter takes the test and it belongs to the part.</summary>
    /// <param name="pTest">The test DUnitX asks about.</param>
    /// <returns>True to run the test.</returns>
    function Match(const pTest: ITest): Boolean;
    /// <summary>The name by which a test is dealt.</summary>
    /// <param name="pClass">Class of the fixture; nil is a fixture without DealTests.</param>
    /// <param name="pFixture">Full name of the fixture.</param>
    /// <param name="pTest">Name of the test.</param>
    /// <param name="pByTest">True: every fixture is dealt test by test.</param>
    /// <returns>The fixture, or fixture and test.</returns>
    class function DealtName(pClass: TClass; const pFixture, pTest: string; pByTest: Boolean): string; static;
    /// <summary>Wraps TDUnitX.Filter when `--part` was given. Call after the name filters and before TDLEmptyRun.Install.</summary>
    /// <exception cref="EArgumentException">The value of --part is no part.</exception>
    class procedure Install; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.Rtti,
  System.RegularExpressions,
  DUnitX.CommandLine.Options,
  DUnitX.TestFramework;

const
  OPTION_NAME = 'part';
  BY_TEST = ':test';

{ TDLPart }

class function TDLPart.TryParse(const pText: string; out pPart: TDLPart): Boolean;
begin
  pPart:= Default(TDLPart);
  var M: TMatch:= TRegEx.Match(pText, '^(\d{1,3})/(\d{1,3})(:test)?$');
  if not M.Success then Exit(False);
  pPart.Index:= M.Groups[1].Value.ToInteger;
  pPart.Count:= M.Groups[2].Value.ToInteger;
  pPart.ByTest:= pText.EndsWith(BY_TEST);
  Result:= InRange(pPart.Index, 1, pPart.Count);
end;

function TDLPart.Text: string;
begin
  Result:= Format('%d/%d%s', [Index, Count, if ByTest then BY_TEST else '']);
end;

{ TDLDealer }

constructor TDLDealer.Create(const pPart: TDLPart);
begin
  inherited Create;
  FSeen:= TDictionary<string, Integer>.Create;
  FPart:= pPart;
end;

destructor TDLDealer.Destroy;
begin
  FSeen.Free;
  inherited;
end;

function TDLDealer.Mine(const pName: string): Boolean;
begin
  var At: Integer;
  if not FSeen.TryGetValue(pName.ToLower, At) then
  begin
    At:= FSeen.Count;
    FSeen.Add(pName.ToLower, At);
  end;
  Result:= At mod FPart.Count = FPart.Index - 1;
end;

{ TDLPartFilter }

class constructor TDLPartFilter.Create;
begin
  TOptionsRegistry.RegisterOption<string>(OPTION_NAME, '', 'Run one part: 2/5, or 2/5:test to split inside fixtures',
    procedure(pValue: string)
    begin
      FOption:= pValue;
    end);
end;

constructor TDLPartFilter.Create(const pInner: ITestFilter; const pPart: TDLPart);
begin
  inherited Create;
  FInner:= pInner;
  FDealer:= TDLDealer.Create(pPart);
  FByTest:= pPart.ByTest;
end;

destructor TDLPartFilter.Destroy;
begin
  FDealer.Free;
  inherited;
end;

function TDLPartFilter.IsEmpty: Boolean;
begin
  Result:= False;
end;

class function TDLPartFilter.DealtName(pClass: TClass; const pFixture, pTest: string; pByTest: Boolean): string;
begin
  if not pByTest and (pClass <> nil) then
  begin
    var Rtti: TRttiContext:= TRttiContext.Create;
    pByTest:= Rtti.GetType(pClass).HasAttribute<DealTestsAttribute>;
  end;
  Result:= if pByTest then pFixture + '|' + pTest else pFixture;
end;

function TDLPartFilter.Match(const pTest: ITest): Boolean;
begin
  if Assigned(FInner) and not FInner.Match(pTest) then Exit(False);
  Result:= FDealer.Mine(DealtName(pTest.Fixture.TestClass, pTest.Fixture.FullName, pTest.Name, FByTest));
end;

class procedure TDLPartFilter.Install;
begin
  if FOption = '' then Exit;
  var Part: TDLPart;
  if not TDLPart.TryParse(FOption, Part) then raise EArgumentException.CreateFmt('--part:%s is no part; write --part:2/5 or --part:2/5:test', [FOption]);
  TDUnitX.Filter:= TDLPartFilter.Create(TDUnitX.Filter, Part);
end;

end.
