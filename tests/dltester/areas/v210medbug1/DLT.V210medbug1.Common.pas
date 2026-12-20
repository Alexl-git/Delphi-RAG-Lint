unit DLT.V210medbug1.Common;

/// <summary>Shared helper of area v210medbug1: lints a fixture written as lines and compares the finding lines with the
/// lines that end in the rule's marker.</summary>

interface

type
  /// <summary>Runs one rule over one fixture unit.</summary>
  /// <remarks>Stateless; every call works in its own folder and removes it.</remarks>
  TShapeFixture = class
  public
    /// <summary>Asserts that exactly the lines ending in pMark are reported for pRule, once each.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pMark">End of a hit line, e.g. `// HIT`.</param>
    /// <param name="pLines">The unit uFx, one element per line.</param>
    /// <param name="pIndexed">True to index the fixture folder first and lint with --db.</param>
    /// <param name="pByDefault">True to run without --rule, so the rule must be ON by default. False to run with --rule and
    /// to assert that a plain run reports nothing for it (OFF by default).</param>
    class procedure Check(const pRule, pMark: string; const pLines: array of string; pIndexed: Boolean = False;
      pByDefault: Boolean = True); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.WorkDir,
  DLT.Engine;

{ The sorted start lines of the pRule findings in a `lint --json` array, blank separated. }
function RuleLines(const pJson, pRule: string): string;
begin
  Result:= '';
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  var LLines: TList<Integer>:= TList<Integer>.Create;
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint --json printed an array: ' + pJson);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = pRule then LLines.Add(LItem.GetValue<Integer>('start_line', 0));
    LLines.Sort;
    for var N: Integer in LLines do Result:= Result + N.ToString + ' ';
  finally
    LLines.Free;
    LRoot.Free;
  end;
end;

class procedure TShapeFixture.Check(const pRule, pMark: string; const pLines: array of string; pIndexed, pByDefault: Boolean);
begin
  var LDir: string:= TDLWorkDir.New('v210medbug1');
  try
    var LFile: string:= TPath.Combine(LDir, 'uFx.pas');
    var LExpected: string:= '';
    for var I: Integer:= 0 to High(pLines) do
      if pLines[I].EndsWith(pMark) then LExpected:= LExpected + (I + 1).ToString + ' ';
    Assert.AreNotEqual('', LExpected, 'the fixture has hit lines');
    TFile.WriteAllText(LFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
    var LArgs: TArray<string>:= ['lint', LFile, '--json'];
    if pIndexed then
    begin
      var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
      var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
      Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
      LArgs:= LArgs + ['--db', LDb];
    end;
    if not pByDefault then
    begin
      Assert.AreEqual('', RuleLines(TDLEngine.Run(LArgs, LDir).StdOut, pRule), pRule + ' is OFF by default');
      LArgs:= LArgs + ['--rule', pRule];
    end;
    var LRun: TDLRunResult:= TDLEngine.Run(LArgs, LDir);
    Assert.AreEqual(LExpected, RuleLines(LRun.StdOut, pRule), pRule + ' finding lines; engine said: ' + LRun.StdErr);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

end.
