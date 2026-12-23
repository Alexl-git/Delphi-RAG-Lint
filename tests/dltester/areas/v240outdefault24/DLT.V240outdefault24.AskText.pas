unit DLT.V240outdefault24.AskText;

/// <summary>2.4 OUTDEFAULT24: DLAskText(pPrompt, const pDefault: string; out pValue: string) must never be called with the
/// same variable for pDefault and pValue: the out string is cleared on entry, so the default arrives empty (the
/// "Allow this finding" box opened blank). The fix copies the variable to a local before the call.
/// c1 control: the pattern matches the known-bad shape; c2 control: it does not match a distinct-variable call;
/// c3 no call in the plugin sources passes one variable twice.</summary>
/// <remarks>3 checks -> 3 tests. Source-text pin on src\delphi-plugin\*.pas (the routine lives in the IDE plugin, which
/// no console test can load). Category v240outdefault24.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Source pins for the DLAskText aliasing bug.</summary>
  [TestFixture]
  [Category('v240outdefault24')]
  TDLTV240outdefault24AskTextTest = class
  public
    /// <summary>Control: the known-bad shape is detected.</summary>
    [Test] procedure PatternMatchesBadCall;
    /// <summary>Control: a call with distinct variables is not flagged.</summary>
    [Test] procedure PatternIgnoresGoodCall;
    /// <summary>No plugin call passes one variable as both default and out value.</summary>
    [Test] procedure NoAliasedCallInPlugin;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

const
  ALIAS_RX = 'DLAskText\s*\([^;]*,\s*(\w+)\s*,\s*\1\s*\)';

procedure TDLTV240outdefault24AskTextTest.PatternMatchesBadCall;
begin
  Assert.IsTrue(TRegEx.IsMatch('if not DLAskText(Format(''a %d'', [L]), LRule, LRule) then Exit;', ALIAS_RX));
end;

procedure TDLTV240outdefault24AskTextTest.PatternIgnoresGoodCall;
begin
  Assert.IsFalse(TRegEx.IsMatch('if not DLAskText(Format(''a %d'', [L]), LDefault, LRule) then Exit;', ALIAS_RX));
end;

procedure TDLTV240outdefault24AskTextTest.NoAliasedCallInPlugin;
begin
  var Hits: string:= '';
  for var F: string in TDirectory.GetFiles(TPath.Combine(TDLPaths.RepoRoot, 'src\delphi-plugin'), '*.pas') do
  begin
    var M: TMatch:= TRegEx.Match(TFile.ReadAllText(F), ALIAS_RX);
    if M.Success then
      Hits:= Hits + TPath.GetFileName(F) + ': ' + M.Value + sLineBreak;
  end;
  Assert.AreEqual('', Hits, 'DLAskText called with one variable as default and out value');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240outdefault24AskTextTest);

end.
