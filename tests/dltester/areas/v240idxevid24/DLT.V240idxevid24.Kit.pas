unit DLT.V240idxevid24.Kit;

/// <summary>Shared helper of area v240idxevid24: lints one fixture unit of tests\fixtures\v240\idxevid24 and
/// counts the findings of one rule on the lines that carry a marker comment.</summary>
/// <remarks>A marker is the text after `// ` on a fixture line (`HIT TP1`, `SILENT T1a`); it matches only
/// as a whole marker (followed by the line end or a blank), so `HIT C1a` does not count `HIT C1a2`.</remarks>

interface

type
  /// <summary>One finding: rule id, start line, message.</summary>
  TIdxFind = record
    Rule: string;
    Line: Integer;
    Msg: string;
  end;

  /// <summary>Runs the engine over a fixture and reads the result.</summary>
  TIdxEvidKit = class
  public
    /// <summary>Full path of a fixture unit.</summary>
    /// <param name="pUnit">File name, e.g. uIdxEvidReal.pas.</param>
    /// <returns>The path under the repository's tests\fixtures\v240\idxevid24.</returns>
    class function Fixture(const pUnit: string): string; static;
    /// <summary>Copies the fixture into a fresh work folder and runs `lint &lt;unit&gt; --json` plus pExtra there.</summary>
    /// <param name="pUnit">Fixture file name.</param>
    /// <param name="pExtra">Extra CLI arguments (`--rule X`, `--enable X`); empty = the default rule set.</param>
    /// <returns>Every finding of the run.</returns>
    /// <exception cref="ETestFailure">Raised (via Assert) when stdout is not a JSON array.</exception>
    class function Lint(const pUnit: string; const pExtra: array of string): TArray<TIdxFind>; static;
    /// <summary>How many pRule findings start on a fixture line that carries the marker.</summary>
    /// <param name="pUnit">Fixture file name (its lines are read again).</param>
    /// <param name="pMarker">Marker text without the `// ` prefix.</param>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pAll">Findings from Lint.</param>
    /// <returns>The count; 0 when no line carries the marker.</returns>
    class function CountAt(const pUnit, pMarker, pRule: string; const pAll: TArray<TIdxFind>): Integer; static;
    /// <summary>How many pRule findings there are in total.</summary>
    class function CountRule(const pRule: string; const pAll: TArray<TIdxFind>): Integer; static;
    /// <summary>The message of the first pRule finding on the marker's line, '' when there is none.</summary>
    class function MsgAt(const pUnit, pMarker, pRule: string; const pAll: TArray<TIdxFind>): string; static;
  end;

const
  /// <summary>The positive-evidence rule (ON by default from 2.4).</summary>
  RULE_EVID = 'fixed-array-counter-unchecked';
  /// <summary>The proof-failure sweep (OFF by default from 2.4).</summary>
  RULE_SWEEP = 'index-possibly-out-of-range';

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DUnitX.TestFramework,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  FIXTURE_DIR = 'tests\fixtures\v240\idxevid24\';
  MARKER_PREFIX = '// ';

class function TIdxEvidKit.Fixture(const pUnit: string): string;
begin
  Result:= TDLPaths.Repo(FIXTURE_DIR + pUnit);
end;

class function TIdxEvidKit.Lint(const pUnit: string; const pExtra: array of string): TArray<TIdxFind>;
begin
  Result:= nil;
  var LDir: string:= TDLWorkDir.New('v240idxevid24');
  try
    var LSrc: string:= TPath.Combine(LDir, pUnit);
    TFile.Copy(Fixture(pUnit), LSrc, True);
    var LArgs: TArray<string>:= ['lint', LSrc, '--json'];
    for var A: string in pExtra do
    begin
      LArgs:= LArgs + [A];
    end;
    var LRun: TDLRunResult:= TDLEngine.Run(LArgs, LDir);
    var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(LRun.StdOut);
    try
      Assert.IsTrue(LRoot is TJSONArray, 'lint --json printed an array; stderr: ' + LRun.StdErr);
      for var LItem: TJSONValue in TJSONArray(LRoot) do
      begin
        var F: TIdxFind;
        F.Rule:= LItem.GetValue<string>('rule', '');
        F.Line:= LItem.GetValue<Integer>('start_line', 0);
        F.Msg:= LItem.GetValue<string>('message', '');
        Result:= Result + [F];
      end;
    finally
      LRoot.Free;
    end;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

{ True when the line carries `// <pMarker>` as a whole marker. }
function HasMarker(const pLine, pMarker: string): Boolean;
begin
  var LAt: Integer:= pLine.IndexOf(MARKER_PREFIX + pMarker);
  if LAt < 0 then
  begin
    Exit(False);
  end;
  var LEnd: Integer:= LAt + Length(pMarker) + Length(MARKER_PREFIX);
  Result:= (LEnd >= Length(pLine)) or (pLine.Chars[LEnd] = ' ');
end;

class function TIdxEvidKit.CountAt(const pUnit, pMarker, pRule: string; const pAll: TArray<TIdxFind>): Integer;
begin
  Result:= 0;
  var LLines: TArray<string>:= TFile.ReadAllLines(Fixture(pUnit));
  for var F: TIdxFind in pAll do
  begin
    if SameText(F.Rule, pRule) and (F.Line >= 1) and (F.Line <= Length(LLines)) and HasMarker(LLines[F.Line - 1], pMarker) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TIdxEvidKit.CountRule(const pRule: string; const pAll: TArray<TIdxFind>): Integer;
begin
  Result:= 0;
  for var F: TIdxFind in pAll do
  begin
    if SameText(F.Rule, pRule) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TIdxEvidKit.MsgAt(const pUnit, pMarker, pRule: string; const pAll: TArray<TIdxFind>): string;
begin
  Result:= '';
  var LLines: TArray<string>:= TFile.ReadAllLines(Fixture(pUnit));
  for var F: TIdxFind in pAll do
  begin
    if SameText(F.Rule, pRule) and (F.Line >= 1) and (F.Line <= Length(LLines)) and HasMarker(LLines[F.Line - 1], pMarker) then
    begin
      Exit(F.Msg);
    end;
  end;
end;

end.
