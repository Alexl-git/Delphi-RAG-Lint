unit DLT.V169chartstail.SentParity;

/// <summary>1.69 CHARTS-TAIL row 1 (G-71): the chart question `ask sent-not-handled` and the lint rule sent-not-handled
/// (`lint-all --counterpart-db`) name the same commands on one pair of indexes.</summary>
/// <remarks>Fixture tests\fixtures\v169\chartstail\Near + Far. Never handled: cmdPurgeCt, cmdDropCt (two senders).
/// Controls: cmdSaveCt is handled by the far case; cmdRelayCt is named only in the far transport unit (its dispatcher),
/// which counts as handled; cmdNoteCt is named in a sending routine but not on a send line, so it is not sent.
/// The last two are where the chart's older definition differed. Category v169chartstail; spawned engine.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Chart and rule agree on sent / never handled.</summary>
  [TestFixture]
  [Category('v169chartstail')]
  TDLTV169ChartsTailSentParityTest = class
  strict private
    FFx: TC4Fx;
    FRule: string;
    FDot: string;
    function ChartNames(const pFill: string): string;
  public
    /// <summary>Indexes both sides, runs the rule and the chart once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control: the rule names exactly cmdDropCt and cmdPurgeCt.</summary>
    [Test] procedure S1_RuleNamesTheTwoUnhandled;
    /// <summary>The chart's never-handled (red) boxes are the rule's findings.</summary>
    [Test] procedure S2_ChartNeverHandledEqualsRule;
    /// <summary>The chart's handled (green) boxes: the handled command and the one dispatched in a transport unit.</summary>
    [Test] procedure S3_ChartHandled;
    /// <summary>Both count two sending routines for cmdDropCt.</summary>
    [Test] procedure S4_SenderCount;
    /// <summary>A one-command target (any case) charts that command alone.</summary>
    [Test] procedure S5_OneCommandTarget;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common,
  DLT.T4fs17.H3Common;

// positive-control: sent-not-handled
const
  QUESTION = 'sent-not-handled';
  FIXTURE = 'tests\fixtures\v169\chartstail\';
  NEVER_FILL = '#FDE8E8';
  HANDLED_FILL = '#E2F1EF';
  OPT_FAR = '--counterpart-db';
  DROP_TWICE = '2 sending routine(s)';

// The sorted, comma-joined names in pNames.
function Joined(const pNames: TArray<string>): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.AddStrings(pNames);
    L.Sort;
    Result:= string.Join(',', L.ToStringArray);
  finally
    L.Free;
  end;
end;

procedure TDLTV169ChartsTailSentParityTest.SetupFixture;
begin
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
  FFx:= TC4Fx.Create('v169chartstail');
  TT4s.CopyTop(FFx, FIXTURE + 'Near', 'near');
  TT4s.CopyTop(FFx, FIXTURE + 'Far', 'far');
  TT3.Go(FFx, ['index', FFx.P('near'), '--db', FFx.P('near.sqlite')]);
  TT3.Go(FFx, ['index', FFx.P('far'), '--db', FFx.P('far.sqlite')]);
  var Names: TArray<string>:= nil;
  for var F: TTwinFind in TT3.Finds(FFx, ['lint-all', '--db', FFx.P('near.sqlite'), OPT_FAR, FFx.P('far.sqlite'), '--quiet']) do
    if F.Rule = QUESTION then
      Names:= Names + [TRegEx.Match(F.Msg, 'cmd\w+').Value + (if F.Msg.Contains(DROP_TWICE) then '*2' else '')];
  FRule:= Joined(Names);
  TT17H3.Ask(FFx, QUESTION, 'project', FFx.P('near.sqlite'), FFx.P('out'), [OPT_FAR, FFx.P('far.sqlite')]);
  FDot:= TT17H3.DotText(FFx.P('out'), '*.dot');
end;

procedure TDLTV169ChartsTailSentParityTest.TearDownFixture;
begin
  FFx.Free;
  SetEnvironmentVariable('DRAGLINT_DOT', nil);
end;

function TDLTV169ChartsTailSentParityTest.ChartNames(const pFill: string): string;
begin
  var Names: TArray<string>:= nil;
  for var M: TMatch in TRegEx.Matches(FDot, 'label="(cmd\w+?)\\n(\d+) sending routine\(s\)", fillcolor="' + pFill + '"') do
    Names:= Names + [M.Groups[1].Value + (if M.Groups[2].Value = '2' then '*2' else '')];
  Result:= Joined(Names);
end;

procedure TDLTV169ChartsTailSentParityTest.S1_RuleNamesTheTwoUnhandled;
begin
  Assert.AreEqual('cmdDropCt*2,cmdPurgeCt', FRule, 'rule findings');
end;

procedure TDLTV169ChartsTailSentParityTest.S2_ChartNeverHandledEqualsRule;
begin
  Assert.AreNotEqual('', FRule, 'control: the rule found something to compare with');
  Assert.AreEqual(FRule, ChartNames(NEVER_FILL), 'chart never handled = rule findings');
end;

procedure TDLTV169ChartsTailSentParityTest.S3_ChartHandled;
begin
  Assert.AreEqual('cmdRelayCt,cmdSaveCt', ChartNames(HANDLED_FILL), 'chart handled');
end;

procedure TDLTV169ChartsTailSentParityTest.S4_SenderCount;
begin
  Assert.IsTrue(FRule.Contains('cmdDropCt*2'), 'rule: ' + FRule);
  Assert.IsTrue(ChartNames(NEVER_FILL).Contains('cmdDropCt*2'), 'chart: ' + ChartNames(NEVER_FILL));
end;

procedure TDLTV169ChartsTailSentParityTest.S5_OneCommandTarget;
begin
  TT17H3.Ask(FFx, QUESTION, 'CMDDROPCT', FFx.P('near.sqlite'), FFx.P('one'), [OPT_FAR, FFx.P('far.sqlite')]);
  var Dot: string:= TT17H3.DotText(FFx.P('one'), '*.dot');
  Assert.IsTrue(Dot.Contains('"cmdDropCt\n'), 'the target is charted: ' + Dot);
  Assert.IsFalse(Dot.Contains('cmdPurgeCt'), 'no other command: ' + Dot);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169ChartsTailSentParityTest);

end.