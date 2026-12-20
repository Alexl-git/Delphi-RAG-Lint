unit DLT.V210ruledata.Common;

/// <summary>Shared helper of area v210ruledata: lints a fixture written as lines and compares the finding lines with the
/// lines that end in the hit marker.</summary>

interface

type
  /// <summary>Runs one rule over one fixture unit.</summary>
  /// <remarks>Stateless; every call works in its own folder and removes it.</remarks>
  TDataFixture = class
  public
    const
      /// <summary>End of a line the rule must report.</summary>
      HIT = '// HIT';
    /// <summary>Asserts that exactly the lines ending in HIT are reported for pRule, once each.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLines">The unit uFx, one element per line.</param>
    /// <param name="pOther">A second unit uOther of the same folder; empty for none. It is indexed, not linted.</param>
    /// <param name="pByDefault">True to run without --rule, so the rule must be ON by default. False to run with --rule and
    /// to assert that a plain run reports nothing for it (OFF by default).</param>
    class procedure Check(const pRule: string; const pLines, pOther: array of string; pByDefault: Boolean = True); static;
    /// <summary>Asserts that pRule reports nothing.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLines">The unit uFx, one element per line.</param>
    class procedure Silent(const pRule: string; const pLines: array of string); static;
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

{ Writes the fixture, indexes its folder, lints uFx.pas and answers the finding lines of pRule. }
function LintLines(const pRule: string; const pLines, pOther: array of string; pNarrow: Boolean): string;
begin
  var LDir: string:= TDLWorkDir.New('v210ruledata');
  try
    var LFile: string:= TPath.Combine(LDir, 'uFx.pas');
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    TFile.WriteAllText(LFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
    if Length(pOther) > 0 then
      TFile.WriteAllText(TPath.Combine(LDir, 'uOther.pas'), string.Join(#13#10, pOther) + #13#10, TEncoding.ASCII);
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LArgs: TArray<string>:= ['lint', LFile, '--json', '--db', LDb];
    if pNarrow then LArgs:= LArgs + ['--rule', pRule];
    Result:= RuleLines(TDLEngine.Run(LArgs, LDir).StdOut, pRule);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

class procedure TDataFixture.Check(const pRule: string; const pLines, pOther: array of string; pByDefault: Boolean);
begin
  var LExpected: string:= '';
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].EndsWith(HIT) then LExpected:= LExpected + (I + 1).ToString + ' ';
  Assert.AreNotEqual('', LExpected, 'the fixture has hit lines');
  if not pByDefault then Assert.AreEqual('', LintLines(pRule, pLines, pOther, False), pRule + ' is OFF by default');
  Assert.AreEqual(LExpected, LintLines(pRule, pLines, pOther, not pByDefault), pRule + ' finding lines');
end;

class procedure TDataFixture.Silent(const pRule: string; const pLines: array of string);
begin
  Assert.AreEqual('', LintLines(pRule, pLines, [], True), pRule + ' finding lines');
end;

end.
