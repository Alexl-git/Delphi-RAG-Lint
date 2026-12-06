unit DLT.T4bs1.FunctionResultNoreturnPaths;

/// <summary>Twin of run_function_result_noreturn_paths.ps1 (C14): `function-result-not-set` / `out-param-not-set` must not count a path that NEVER RETURNS (raise, Halt, Abort, Exit(x) guards) as a path returning an unassigned Result, while a real returning path (plain Exit, a fall-through arm, a partial assignment) still fires; a user-declared or unknowable Abort / Halt falls through (fires), a swallowed raise returns (fires), Halt leaks nothing but raise still does.</summary>
/// <remarks>Same 28 checks as the runner (fixture 1: headers, P1-P4, shape, G1-G8; fixture 2: headers, U1 U5 U6 U8, U2 x2, U3 U4 U7, S1 S2, L1 L2). Fixtures fixtures\NoReturnPaths.pas.txt and NoReturnEdges.pas.txt are the runner's here-strings verbatim; findings are bucketed into routine spans (header to the next header) by start_line as the runner does. `lint --rule .. --json` is SPAWNED (DLT.T3s1.Common) per rule. Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_function_result_noreturn_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1FunctionResultNoreturnPathsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FunctionResultNoreturnPathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

const
  FR = 'function-result-not-set';
  OP = 'out-param-not-set';
  OL = 'object-leak';
  WO = 'write-only-local';

type
  /// <summary>Routine spans of one fixture: [first line, last line] per routine name.</summary>
  TSpans = class
  strict private
    FLo: TDictionary<string, Integer>;
    FHi: TDictionary<string, Integer>;
    FAll: TArray<TTwinFind>;
  public
    /// <summary>Locates the routine headers (the LAST matching line, as the runner scans from the end) and buckets.</summary>
    /// <param name="pFile">The fixture file.</param>
    /// <param name="pNames">The routine names in file order.</param>
    /// <param name="pFindings">The findings to bucket.</param>
    constructor Create(const pFile: string; const pNames: array of string; const pFindings: TArray<TTwinFind>);
    destructor Destroy; override;
    /// <summary>Whether every routine header was found.</summary>
    /// <param name="pCount">The number of names looked for.</param>
    /// <returns>True when all names were located.</returns>
    function AllFound(pCount: Integer): Boolean;
    /// <summary>Findings of a rule inside a routine's span.</summary>
    /// <param name="pRoutine">The routine name.</param>
    /// <param name="pRule">The rule id.</param>
    /// <returns>The count.</returns>
    function CountIn(const pRoutine, pRule: string): Integer;
  end;

constructor TSpans.Create(const pFile: string; const pNames: array of string; const pFindings: TArray<TTwinFind>);
begin
  inherited Create;
  FLo:= TDictionary<string, Integer>.Create;
  FHi:= TDictionary<string, Integer>.Create;
  FAll:= pFindings;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var N: string in pNames do
    for var I: Integer:= High(Lines) downto 0 do
      if TRegEx.IsMatch(Lines[I], '^(function|procedure) (\w+\.)?' + N + '\(', [roIgnoreCase]) then
      begin
        FLo.AddOrSetValue(N, I + 1);
        Break;
      end;
  for var K: Integer:= 0 to High(pNames) do
    if FLo.ContainsKey(pNames[K]) then
      FHi.AddOrSetValue(pNames[K], (if (K < High(pNames)) and FLo.ContainsKey(pNames[K + 1]) then FLo[pNames[K + 1]] - 1 else Length(Lines)));
end;

destructor TSpans.Destroy;
begin
  FHi.Free;
  FLo.Free;
  inherited Destroy;
end;

function TSpans.AllFound(pCount: Integer): Boolean;
begin
  Result:= FLo.Count = pCount;
end;

function TSpans.CountIn(const pRoutine, pRule: string): Integer;
begin
  Result:= 0;
  var Lo, Hi: Integer;
  if FLo.TryGetValue(pRoutine, Lo) and FHi.TryGetValue(pRoutine, Hi) then
    Result:= TT4.CountSpan(FAll, pRule, Lo, Hi);
end;

/// <summary>Runs `lint &lt;file&gt; --rule &lt;r&gt; --json` per rule and concatenates the findings of those rules.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pFile">The fixture file.</param>
/// <param name="pRules">The rule ids.</param>
/// <returns>The findings.</returns>
function LintRules(pFx: TC4Fx; const pFile: string; const pRules: array of string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var R: string in pRules do
    for var F: TTwinFind in TT3.Finds(pFx, ['lint', pFile, '--rule', R]) do
      if F.Rule = R then
        Result:= Result + [F];
end;

procedure TDLT4bs1FunctionResultNoreturnPathsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1noreturn');
  try
    TT4.PutFix(Fx, 'NoReturnPaths.pas.txt', 'NoReturnPaths.pas');
    var Hits: TArray<TTwinFind>:= LintRules(Fx, Fx.P('NoReturnPaths.pas'), [FR, OP]);
    var Sp: TSpans:= TSpans.Create(Fx.P('NoReturnPaths.pas'), ['G1', 'G2', 'G3', 'G4', 'G5', 'G6', 'G7', 'G8', 'P1', 'P2', 'P3', 'P4'], Hits);
    try
      FRec.Add('all twelve routine headers located', Sp.AllFound(12));  // dl:ok magic-literal@fb0d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      FRec.Add('P1 plain Exit before assignment -> fires', Sp.CountIn('P1', FR) >= 1);
      FRec.Add('P2 raise arm + fall-through arm unassigned -> fires', Sp.CountIn('P2', FR) >= 1);
      FRec.Add('P3 guard raise then partial assignment -> fires', Sp.CountIn('P3', FR) >= 1);
      FRec.Add('P4 out param, plain Exit before assignment -> fires', Sp.CountIn('P4', OP) >= 1);
      var Shaped: Boolean:= True;
      for var H: TTwinFind in Hits do
        if H.Line <= 0 then
          Shaped:= False;
      FRec.Add('every finding carries a start_line (shape check)', Shaped);
      FRec.Add('G1 guard raise CreateFmt', Sp.CountIn('G1', FR) = 0);
      FRec.Add('G2 guard raise Exception.Create', Sp.CountIn('G2', FR) = 0);
      FRec.Add('G3 raise in nested begin/end', Sp.CountIn('G3', FR) = 0);
      FRec.Add('G4 except handler re-raises', Sp.CountIn('G4', FR) = 0);
      FRec.Add('G5 Halt(1) arm', Sp.CountIn('G5', FR) = 0);
      FRec.Add('G6 Abort arm', Sp.CountIn('G6', FR) = 0);
      FRec.Add('G7 Exit(0) guard', Sp.CountIn('G7', FR) = 0);
      FRec.Add('G8 out param guard raise', Sp.CountIn('G8', OP) = 0);
    finally
      Sp.Free;
    end;

    TT4.PutFix(Fx, 'NoReturnEdges.pas.txt', 'NoReturnEdges.pas');
    var All2: TArray<TTwinFind>:= LintRules(Fx, Fx.P('NoReturnEdges.pas'), [FR, OL, WO]);
    var Sp2: TSpans:= TSpans.Create(Fx.P('NoReturnEdges.pas'), ['U1', 'U2', 'U3', 'U4', 'U5', 'U6', 'U7', 'U8', 'S1', 'S2', 'L1', 'L2'], All2);
    try
      FRec.Add('all twelve edge-case routine headers located', Sp2.AllFound(12));  // dl:ok magic-literal@32ed -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      FRec.Add('U1 class declares its own Abort', Sp2.CountIn('U1', FR) >= 1);
      FRec.Add('U5 local routine named Halt', Sp2.CountIn('U5', FR) >= 1);
      FRec.Add('U6 ancestor outside the unit (cannot tell)', Sp2.CountIn('U6', FR) >= 1);
      FRec.Add('U8 Abort inside with (cannot tell)', Sp2.CountIn('U8', FR) >= 1);
      FRec.Add('U2 user Abort: no object-leak on L', Sp2.CountIn('U2', OL) = 0);
      FRec.Add('U2 user Abort: no write-only-local on L', Sp2.CountIn('U2', WO) = 0);
      FRec.Add('U3 qualified System.SysUtils.Abort', Sp2.CountIn('U3', FR) = 0);
      FRec.Add('U4 qualified System.Halt(1)', Sp2.CountIn('U4', FR) = 0);
      FRec.Add('U7 in-unit ancestor chain without Abort', Sp2.CountIn('U7', FR) = 0);
      FRec.Add('S1 empty except handler', Sp2.CountIn('S1', FR) >= 1);
      FRec.Add('S2 on E do Writeln handler', Sp2.CountIn('S2', FR) >= 1);
      FRec.Add('L1 Halt(1) with a live object -> no object-leak', Sp2.CountIn('L1', OL) = 0);
      FRec.Add('L2 raise with a live object -> object-leak (positive control)', Sp2.CountIn('L2', OL) >= 1);
    finally
      Sp2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1FunctionResultNoreturnPathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1FunctionResultNoreturnPathsTest.T1FunctionResultNoreturnPathsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FunctionResultNoreturnPathsCheck', ['all twelve routine headers located', 'P1 plain Exit before assignment -> fires',
    'P2 raise arm + fall-through arm unassigned -> fires', 'P3 guard raise then partial assignment -> fires', 'P4 out param, plain Exit before assignment -> fires',
    'every finding carries a start_line (shape check)', 'G1 guard raise CreateFmt', 'G2 guard raise Exception.Create', 'G3 raise in nested begin/end',
    'G4 except handler re-raises', 'G5 Halt(1) arm', 'G6 Abort arm', 'G7 Exit(0) guard', 'G8 out param guard raise',
    'all twelve edge-case routine headers located', 'U1 class declares its own Abort', 'U5 local routine named Halt', 'U6 ancestor outside the unit (cannot tell)',
    'U8 Abort inside with (cannot tell)', 'U2 user Abort: no object-leak on L', 'U2 user Abort: no write-only-local on L', 'U3 qualified System.SysUtils.Abort',
    'U4 qualified System.Halt(1)', 'U7 in-unit ancestor chain without Abort', 'S1 empty except handler', 'S2 on E do Writeln handler',
    'L1 Halt(1) with a live object -> no object-leak', 'L2 raise with a live object -> object-leak (positive control)']);
  TDUnitX.RegisterTestFixture(TDLT4bs1FunctionResultNoreturnPathsTest);

end.
