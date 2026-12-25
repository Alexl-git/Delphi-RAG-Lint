unit DLT.V210autofixb.Common;

/// <summary>Shared helper of area v210autofixb: the text `lint --fix --apply` leaves in one fixture unit, and that the
/// result compiles.</summary>

interface

type
  /// <summary>Runs one rule's fix over one fixture unit and checks the result.</summary>
  /// <remarks>Stateless; every call works in its own folder and removes it.</remarks>
  TAutofixFixture = class
  public
    /// <summary>Asserts the text `lint --rule pRule --fix --apply` leaves in uFx.pas, that a second run changes
    /// nothing, and (when RAD Studio is installed) that the fixed unit compiles with dcc64.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pBefore">The unit uFx before the fix, one element per line.</param>
    /// <param name="pAfter">The unit uFx after the fix, one element per line.</param>
    class procedure CheckFix(const pRule: string; const pBefore, pAfter: array of string); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.WorkDir,
  DLT.Engine,
  DLT.Process,
  DLT.T5as5.Common;

const
  EOL = #13#10;

class procedure TAutofixFixture.CheckFix(const pRule: string; const pBefore, pAfter: array of string);
begin
  var LDir: string:= TDLWorkDir.New('v210autofixb');
  try
    var LFile: string:= TPath.Combine(LDir, 'uFx.pas');
    TFile.WriteAllText(LFile, string.Join(EOL, pBefore) + EOL, TEncoding.ASCII);
    for var LPass: Integer:= 1 to 2 do
    begin
      { --fix-rule: some of the rules here are possible (written on request only) }
      var LRun: TDLRunResult:= TDLEngine.Run(['lint', LFile, '--rule', pRule, '--fix', '--fix-rule', pRule, '--apply', '--no-backup',
        '--no-compile-gate'], LDir);
      Assert.AreEqual(string.Join(EOL, pAfter) + EOL, TFile.ReadAllText(LFile, TEncoding.ASCII),
        Format('%s pass %d; engine said: %s', [pRule, LPass, LRun.Both]));
    end;
    if not T5S5.HasDelphi then Exit;
    TFile.WriteAllText(TPath.Combine(LDir, 'pFx.dpr'), 'program pFx;' + EOL + 'uses uFx;' + EOL + 'begin' + EOL + 'end.' + EOL,
      TEncoding.ASCII);
    var LDcc: TDLProcResult:= T5S5.Dcc(LDir, 'pFx.dpr', 'dcc64', TPath.Combine(LDir, 'out'), '-NSSystem;Data;Winapi');
    Assert.IsTrue(LDcc.StdOut.Contains('BUILD_EXITCODE=0'), pRule + ': the fixed unit does not compile: ' + LDcc.StdOut);
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

end.
