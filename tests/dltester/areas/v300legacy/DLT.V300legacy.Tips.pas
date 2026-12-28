unit DLT.V300legacy.Tips;

/// <summary>The advice line at the end of a lint-all report with more than 1,000 findings.</summary>
/// <remarks>Category v300legacy. The big unit has 1,100 lines with a blank at the end, or 1,100 with statements.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index of one big unit per test.</summary>
  [TestFixture]
  [Category('v300legacy')]
  TDLTV300LegacyTipsTest = class
  strict private
    FWork: TC4Fx;
    procedure MakeUnit(const pLine: string; pCount: Integer);
    function LintAll(const pMore: TArray<string>): string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The line names the biggest style rule with its count, the command with the profile, and the baseline.</summary>
    [Test] procedure ManyStyleFindings;
    /// <summary>The command of the line, run as printed, leaves the style findings out and gives no such advice again.</summary>
    [Test] procedure TheCommandWorks;
    /// <summary>The report file ends with the line too.</summary>
    [Test] procedure ReportFileHasIt;
    /// <summary>Counter example: many findings that are no style get the baseline way only.</summary>
    [Test] procedure NoStyleNoProfile;
    /// <summary>Counter example: up to 1,000 findings print no line.</summary>
    [Test] procedure SmallReportHasNone;
    /// <summary>Counter examples: these options print no line.</summary>
    /// <param name="pOptions">The options, separated by blanks.</param>
    [Test]
    [TestCase('switched off', '--no-tips')]
    [TestCase('quiet', '--quiet')]
    [TestCase('json', '--json')]
    [TestCase('sarif', '--format sarif')]
    [TestCase('one rule', '--rule trailing-whitespace')]
    procedure NoLineWith(const pOptions: string);
    /// <summary>With a baseline the line does not propose one.</summary>
    [Test] procedure BaselineIsNotProposedAgain;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils;

const
  TIP = 'lint-all: tip:';
  STYLE_LINE = '  Inc(A); ';
  WITH_LINE = '  with A do Free;';
  MANY = 1100;
  FEW = 500;

procedure TDLTV300LegacyTipsTest.Setup;
begin
  FWork:= TC4Fx.Create('v300legacytips');
end;

procedure TDLTV300LegacyTipsTest.TearDown;
begin
  FWork.Free;
end;

procedure TDLTV300LegacyTipsTest.MakeUnit(const pLine: string; pCount: Integer);
begin
  var ParamType: string:= if pLine = WITH_LINE then 'TObject' else 'Integer';
  FWork.Put('src\uBig.pas', 'unit uBig;'#10'interface'#10'procedure Run(A: ' + ParamType + ');'#10'implementation'#10 +
    'procedure Run(A: ' + ParamType + ');'#10'begin'#10 + DupeString(pLine + #10, pCount) + 'end;'#10'end.'#10);
  FWork.Index(FWork.P('src'), '');
end;

function TDLTV300LegacyTipsTest.LintAll(const pMore: TArray<string>): string;
begin
  { the rule of STYLE_LINE is off by default since 2.11 }
  Result:= FWork.Run(TArray<string>.Create('lint-all', '--db', FWork.Db, '--library-db', 'none', '--enable', 'trailing-whitespace',
    '--output', FWork.P('r.txt')) + pMore).Out;
end;

{ The line of pText that starts with TIP, '' without one. }
function TipOf(const pText: string): string;
begin
  Result:= '';
  for var Line: string in pText.Split([#10]) do
    if Line.StartsWith(TIP) then Result:= Result + Line.TrimRight;
end;

procedure TDLTV300LegacyTipsTest.ManyStyleFindings;
begin
  MakeUnit(STYLE_LINE, MANY);
  var Tip: string:= TipOf(LintAll([]));
  Assert.Contains(Tip, 'trailing-whitespace 1100');
  Assert.Contains(Tip, 'lint-all --db ' + FWork.Db);
  Assert.Contains(Tip, '--profile legacy');
  Assert.Contains(Tip, '--write-baseline lint-baseline.json, then with --baseline lint-baseline.json');
  Assert.Contains(Tip, '--no-tips');
end;

procedure TDLTV300LegacyTipsTest.TheCommandWorks;
begin
  MakeUnit(STYLE_LINE, MANY);
  var Tip: string:= TipOf(LintAll([]));
  var First: Integer:= Tip.IndexOf('lint-all --db');
  var Last: Integer:= Tip.IndexOf('--profile legacy') + Length('--profile legacy');
  var Args: string:= Tip.Substring(First, Last - First);
  Assert.IsFalse(Args.Contains('"'), 'the scratch folder has no blank: ' + Args);
  var Again: string:= FWork.Run(Args.Split([' '])).Out;
  Assert.IsFalse(Again.Contains('trailing-whitespace'), Again.Substring(0, FEW));
  Assert.Contains(Again, 'finding(s)');
  Assert.AreEqual('', TipOf(Again));
end;

procedure TDLTV300LegacyTipsTest.ReportFileHasIt;
begin
  MakeUnit(STYLE_LINE, MANY);
  LintAll([]);
  Assert.Contains(TipOf(FWork.Text('r.txt')), '--profile legacy');
end;

procedure TDLTV300LegacyTipsTest.NoStyleNoProfile;
begin
  MakeUnit(WITH_LINE, MANY);
  var Tip: string:= TipOf(LintAll([]));
  Assert.Contains(Tip, '--write-baseline');
  Assert.IsFalse(Tip.Contains('--profile'), Tip);
end;

procedure TDLTV300LegacyTipsTest.SmallReportHasNone;
begin
  MakeUnit(STYLE_LINE, FEW);
  var Text: string:= LintAll([]);
  Assert.Contains(Text, 'trailing-whitespace');
  Assert.AreEqual('', TipOf(Text));
end;

procedure TDLTV300LegacyTipsTest.NoLineWith(const pOptions: string);
begin
  MakeUnit(STYLE_LINE, MANY);
  Assert.AreEqual('', TipOf(LintAll(pOptions.Split([' ']))));
  Assert.IsFalse(FWork.Text('r.txt').Contains(TIP));
end;

procedure TDLTV300LegacyTipsTest.BaselineIsNotProposedAgain;
begin
  MakeUnit(STYLE_LINE, MANY);
  var Tip: string:= TipOf(LintAll(['--baseline', FWork.P('missing.json')]));
  Assert.Contains(Tip, '--profile legacy');
  Assert.IsFalse(Tip.Contains('--write-baseline'), Tip);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300LegacyTipsTest);

end.