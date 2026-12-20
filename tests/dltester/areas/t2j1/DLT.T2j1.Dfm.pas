unit DLT.T2j1.Dfm;

/// <summary>Twin of run_v156_DFMR.ps1: dfm-god-handler (G-35) and dfm-control-overlap (G-36) on tests\fixtures\v156\DFMR, compared as EXACT sets of "form file:line"; both rules are OFF by default and the god-handler threshold option lowers the bar.</summary>
/// <remarks>Same expectations as the runner (positive controls: the Dispatch handler and the BtnB-over-BtnA overlap fire; the silent neighbours stay silent). The engine runs in-process; category t2j1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_DFMR.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1DfmrTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure J1DfmrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit;

/// <summary>The sorted-unique "file:line rule" findings of every .pas of pSrc linted one by one with a config; pRule filters (empty = all rules).</summary>
function FoundSet(pFx: TC4Fx; const pSrc, pCfg, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Files: TArray<string>:= TDirectory.GetFiles(pSrc, '*.pas');
  TArray.Sort<string>(Files);
  for var F: string in Files do
  begin
    var A: TArray<string>:= ['lint', F, '--config', pCfg, '--json'];
    if pRule <> '' then
      A:= A + ['--rule', pRule];
    for var X: TTwinFind in TTwinKit.FindsOf(TTwinKit.Eng(pFx, A).StdOut) do
      if ((pRule = '') or (X.Rule = pRule)) and not TTwinKit.Has(Result, X.Key) then
        Result:= Result + [X.Key];
  end;
end;

procedure CompareRule(pRec: TC4Rec; pFx: TC4Fx; const pId, pSrc, pRule, pCfg: string; const pWant: array of string);
begin
  var Got: TArray<string>:= FoundSet(pFx, pSrc, pCfg, pRule);
  var W: TArray<string>:= nil;
  for var S: string in pWant do
    W:= W + [S + ' ' + pRule];
  pRec.Add(pId + '-ctl', Length(W) > 0, 'no firing controls');
  var Missed: TArray<string>:= TTwinKit.Minus(W, Got);
  var Extra: TArray<string>:= TTwinKit.Minus(Got, W);
  pRec.Add(pId, (Length(Missed) = 0) and (Length(Extra) = 0), 'missed: ' + TTwinKit.Join(Missed) + ' extra: ' + TTwinKit.Join(Extra));
end;

procedure TDLT2j1DfmrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jdfmr');
  try
    var Src: string:= Fx.P('src');
    Fx.CopyFixture('tests\fixtures\v156\DFMR', 'src');
    Fx.Put('on.json', '{"enabled":["dfm-god-handler","dfm-control-overlap"]}');
    Fx.Put('thr3.json', '{"enabled":["dfm-god-handler"],"thresholds":{"dfm-god-handler":3}}');
    Fx.Put('off.json', '{}');
    CompareRule(FRec, Fx, 'god', Src, 'dfm-god-handler', Fx.P('on.json'), ['GodForm.dfm:4']);
    CompareRule(FRec, Fx, 'thr3', Src, 'dfm-god-handler', Fx.P('thr3.json'), ['GodForm.dfm:4', 'GodForm.dfm:39']);
    CompareRule(FRec, Fx, 'overlap', Src, 'dfm-control-overlap', Fx.P('on.json'), ['OverlapForm.dfm:10', 'OverlapForm.dfm:77', 'OverlapForm.dfm:112', 'OverlapForm.dfm:125']);
    var All: TArray<string>:= FoundSet(Fx, Src, Fx.P('off.json'), '');
    var Ids: TArray<string>:= nil;
    for var K: string in All do
      Ids:= Ids + [K.Substring(K.IndexOf(' ') + 1)];
    FRec.Add('off-god', not TTwinKit.Has(Ids, 'dfm-god-handler'), 'dfm-god-handler is ON by default: ' + TTwinKit.Join(Ids));
    FRec.Add('off-overlap', not TTwinKit.Has(Ids, 'dfm-control-overlap'), 'dfm-control-overlap is ON by default: ' + TTwinKit.Join(Ids));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1DfmrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1DfmrTest.J1DfmrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v156_DFMR.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: dfm-god-handler
// positive-control: dfm-control-overlap

initialization
  TC4Registry.Add('J1DfmrCheck', ['god-ctl', 'god', 'thr3-ctl', 'thr3', 'overlap-ctl', 'overlap', 'off-god', 'off-overlap']);
  TDUnitX.RegisterTestFixture(TDLT2j1DfmrTest);

end.
