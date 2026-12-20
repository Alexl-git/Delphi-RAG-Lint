unit DLT.V210rulemod.Common;

/// <summary>Shared helper of area v210rulemod: the hit lines of a rule (through the helper of the bug-shape area) and the
/// text a fix leaves behind.</summary>

interface

type
  /// <summary>Runs one rule, or its fix, over one fixture unit.</summary>
  /// <remarks>Stateless; every call works in its own folder and removes it.</remarks>
  TModernFixture = class
  public
    /// <summary>Asserts that exactly the lines ending in `// HIT` are reported for pRule, once each.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pLines">The unit uFx, one element per line.</param>
    /// <param name="pIndexed">True to index the fixture first and lint with --db.</param>
    /// <param name="pByDefault">True when the rule is ON by default; False also asserts that a plain run is silent.</param>
    class procedure Check(const pRule: string; const pLines: array of string; pIndexed, pByDefault: Boolean); static;
    /// <summary>Asserts the text `lint --rule pRule --fix --apply` leaves, and that a second run changes nothing.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pBefore">The unit uFx before the fix.</param>
    /// <param name="pAfter">The unit uFx after the fix.</param>
    /// <param name="pIndexed">True to index the fixture first and lint with --db.</param>
    class procedure CheckFix(const pRule: string; const pBefore, pAfter: array of string; pIndexed: Boolean); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.WorkDir,
  DLT.Engine,
  DLT.V210medbug1.Common;

const
  EOL = #13#10;

class procedure TModernFixture.Check(const pRule: string; const pLines: array of string; pIndexed, pByDefault: Boolean);
begin
  TShapeFixture.Check(pRule, '// HIT', pLines, pIndexed, pByDefault);
end;

class procedure TModernFixture.CheckFix(const pRule: string; const pBefore, pAfter: array of string; pIndexed: Boolean);
begin
  var LDir: string:= TDLWorkDir.New('v210rulemod');
  try
    var LFile: string:= TPath.Combine(LDir, 'uFx.pas');
    TFile.WriteAllText(LFile, string.Join(EOL, pBefore) + EOL, TEncoding.ASCII);
    var LArgs: TArray<string>:= ['lint', LFile, '--rule', pRule, '--fix', '--apply', '--no-backup', '--no-compile-gate'];
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    if pIndexed then LArgs:= LArgs + ['--db', LDb];
    for var LPass: Integer:= 1 to 2 do
    begin
      if pIndexed then
      begin
        var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
        Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
      end;
      var LRun: TDLRunResult:= TDLEngine.Run(LArgs, LDir);
      Assert.AreEqual(string.Join(EOL, pAfter) + EOL, TFile.ReadAllText(LFile, TEncoding.ASCII),
        Format('%s pass %d; engine said: %s', [pRule, LPass, LRun.Both]));
    end;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

end.
