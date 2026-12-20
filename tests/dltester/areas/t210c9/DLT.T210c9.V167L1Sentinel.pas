unit DLT.T210c9.V167L1Sentinel;

/// <summary>Twin of run_v167_L1_SENTINEL.ps1 (1.67 lane L1-HASHED-167, TAILS row H-01): MergeIncVariantV163Facts in src\core\DRagLint.Core.Indexer.pas presets NewOrd := -1 ("no merged expression"); a bare SeSeen.TryGetValue(..., NewOrd) statement would overwrite it with Default(Integer) = 0 on a miss, so the source shape is pinned: the detector flags a synthetic bare statement (positive control), the routine exists, it holds no bare TryGetValue statement, and its SeSeen lookup resets NewOrd to -1 on a miss.</summary>
/// <remarks>4 runner checks -> 4 tests, 1:1 (S1..S4). No engine and no process: the twin reads the one source file under the repo root (DLTESTER_REPO overrides it), exactly as the runner reads it under -Root. Category t210c9.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v167_L1_SENTINEL.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c9')]
  TDLT210c9V167L1SentinelTest = class
  strict private
    FBody: TArray<string>;
  public
    /// <summary>Reads the indexer unit once and cuts out the routine body.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>S1: the detector flags a bare TryGetValue on a sentinel-preset variable (positive control, synthetic lines).</summary>
    [Test] procedure S1_DetectorFlagsBareTryGetValue;
    /// <summary>S2: MergeIncVariantV163Facts is found (the detector looks at real code, not at nothing).</summary>
    [Test] procedure S2_RoutineFound;
    /// <summary>S3: no bare-statement TryGetValue inside MergeIncVariantV163Facts.</summary>
    [Test] procedure S3_NoBareTryGetValue;
    /// <summary>S4: the SeSeen lookup's miss branch sets NewOrd back to -1.</summary>
    [Test] procedure S4_SeSeenMissKeepsSentinel;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths;

const
  SRC_REL = 'src\core\DRagLint.Core.Indexer.pas';
  ROUTINE = 'MergeIncVariantV163Facts';
  RE_BARE = '^\s*[\w\.\[\]]+\.TryGetValue\(';
  RE_GUARDED = 'if\s+not\s+SeSeen\.TryGetValue\(.*NewOrd\)\s+then\s+NewOrd\s*:=\s*-1';
  MIN_BODY_LINES = 20;

/// <summary>The runner's Get-BareTryGetValue: the lines that start with a TryGetValue call statement.</summary>
/// <param name="pLines">Source lines.</param>
/// <returns>The matching lines.</returns>
function BareTryGetValue(const pLines: TArray<string>): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pLines do
      if TRegEx.IsMatch(S, RE_BARE, [roIgnoreCase]) then
        L.Add(S);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>The runner's Get-RoutineBody: from the procedure header line to the first column-0 "end;" after it.</summary>
/// <param name="pLines">Source lines.</param>
/// <param name="pName">Routine name.</param>
/// <returns>The body lines; empty when the routine is not found.</returns>
function RoutineBody(const pLines: TArray<string>; const pName: string): TArray<string>;
begin
  Result:= nil;
  var Start: Integer:= -1;
  var Header: string:= '^\s*procedure\s+' + TRegEx.Escape(pName) + '\s*\(';
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], Header, [roIgnoreCase]) then
    begin
      Start:= I;
      Break;
    end;
  if Start < 0 then
    Exit;
  for var I: Integer:= Start to High(pLines) do
  begin
    Result:= Result + [pLines[I]];
    if (I > Start) and TRegEx.IsMatch(pLines[I], '^end;', [roIgnoreCase]) then
      Break;
  end;
end;

procedure TDLT210c9V167L1SentinelTest.SetupFixture;
begin
  FBody:= RoutineBody(TFile.ReadAllLines(TDLPaths.Repo(SRC_REL)), ROUTINE);
end;

procedure TDLT210c9V167L1SentinelTest.S1_DetectorFlagsBareTryGetValue;
begin
  var Synthetic: TArray<string>:= ['  NewOrd:= -1;', '              SeSeen.TryGetValue(Key, NewOrd);'];
  Assert.IsTrue(Length(BareTryGetValue(Synthetic)) = 1, 'detector found nothing');
end;

procedure TDLT210c9V167L1SentinelTest.S2_RoutineFound;
begin
  Assert.IsTrue(Length(FBody) > MIN_BODY_LINES, 'body lines = ' + IntToStr(Length(FBody)));
end;

procedure TDLT210c9V167L1SentinelTest.S3_NoBareTryGetValue;
begin
  var Bare: TArray<string>:= BareTryGetValue(FBody);
  var Joined: string:= '';
  for var S: string in Bare do
    Joined:= Joined + (if Joined = '' then '' else ' || ') + Trim(S);
  Assert.IsTrue(Length(Bare) = 0, 'bare: ' + Joined);
end;

procedure TDLT210c9V167L1SentinelTest.S4_SeSeenMissKeepsSentinel;
begin
  var N: Integer:= 0;
  for var S: string in FBody do
    if TRegEx.IsMatch(S, RE_GUARDED, [roIgnoreCase]) then
      Inc(N);
  Assert.IsTrue(N = 1, 'guarded lookups = ' + IntToStr(N));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT210c9V167L1SentinelTest);

end.
