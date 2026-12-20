unit DLT.V210ruletext.Common;

/// <summary>Shared helper of area v210ruletext: lints a fixture written as lines and compares the finding lines with the
/// lines that end in the marker.</summary>

interface

type
  /// <summary>Runs one rule over one fixture unit.</summary>
  /// <remarks>Stateless; every call works in its own folder and removes it. The rule runs with --rule, so the test does not
  /// depend on its default.</remarks>
  TRuleTextFixture = class
  strict private
    class procedure Run(const pRule, pExpected: string; const pLines, pOther: array of string); static;
    class function Marked(const pMark: string; const pLines: array of string; pExtraLine: Integer): string; static;
  public
    /// <summary>Asserts that exactly the lines ending in pMark are reported, once each.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pMark">End of a hit line, e.g. `// HIT`.</param>
    /// <param name="pLines">The unit uFx, one element per line.</param>
    /// <param name="pExtraLine">One more hit line that cannot carry the marker; 0 for none. It is the last hit.</param>
    class procedure Check(const pRule, pMark: string; const pLines: array of string; pExtraLine: Integer = 0); overload; static;
    /// <summary>The same with a second unit and an index over both.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pMark">End of a hit line.</param>
    /// <param name="pLines">The unit uFx.</param>
    /// <param name="pOther">The unit uOther.</param>
    class procedure Check(const pRule, pMark: string; const pLines, pOther: array of string); overload; static;
    /// <summary>Asserts that nothing is reported.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLines">The unit uFx.</param>
    class procedure CheckSilent(const pRule: string; const pLines: array of string); static;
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

procedure WriteUnit(const pDir, pName: string; const pLines: array of string);
begin
  TFile.WriteAllText(TPath.Combine(pDir, pName), string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

class function TRuleTextFixture.Marked(const pMark: string; const pLines: array of string; pExtraLine: Integer): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].EndsWith(pMark) then Result:= Result + (I + 1).ToString + ' ';
  Assert.AreNotEqual('', Result, 'the fixture has hit lines');
  if pExtraLine > 0 then Result:= Result + pExtraLine.ToString + ' ';
end;

class procedure TRuleTextFixture.Run(const pRule, pExpected: string; const pLines, pOther: array of string);
begin
  var LDir: string:= TDLWorkDir.New('v210ruletext');
  try
    WriteUnit(LDir, 'uFx.pas', pLines);
    var LArgs: TArray<string>:= ['lint', TPath.Combine(LDir, 'uFx.pas'), '--json', '--rule', pRule];
    if Length(pOther) > 0 then
    begin
      WriteUnit(LDir, 'uOther.pas', pOther);
      var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
      var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
      Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
      LArgs:= LArgs + ['--db', LDb];
    end;
    var LRun: TDLRunResult:= TDLEngine.Run(LArgs, LDir);
    Assert.AreEqual(pExpected, RuleLines(LRun.StdOut, pRule), pRule + ' finding lines; engine said: ' + LRun.StdErr);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

class procedure TRuleTextFixture.Check(const pRule, pMark: string; const pLines: array of string; pExtraLine: Integer);
begin
  Run(pRule, Marked(pMark, pLines, pExtraLine), pLines, []);
end;

class procedure TRuleTextFixture.Check(const pRule, pMark: string; const pLines, pOther: array of string);
begin
  Run(pRule, Marked(pMark, pLines, 0), pLines, pOther);
end;

class procedure TRuleTextFixture.CheckSilent(const pRule: string; const pLines: array of string);
begin
  Run(pRule, '', pLines, []);
end;

end.
