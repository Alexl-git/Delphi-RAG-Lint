unit DLT.T2i1.Dfm;

/// <summary>The 1.54 DFM rules (dfm-duplicate-tab-order, dfm-conflicting-accelerator, dfm-conflicting-shortcut, dfm-action-and-onclick, db-component-on-form, dfm-default-component-name, dfm-hint-inactive, and the shipped default policy of disallowed-dfm-property) fire on EXACTLY the listed "form file:line" of tests\fixtures\v154\DFM (form + unit pairs); a project policy takes over a default; six rules are ON by default (dfm-default-component-name since 1.67, DEFAULTS167) and two OFF.</summary>
/// <remarks>Twin of tests\autotest\run_v154_DFM.ps1 (8 x 2 + 3 + 8 + 1 = 28 tests, same expectations). Each .pas of the fixture is linted on its own with --config (no index). The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_DFM.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1DfmTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FSrc: string;
    function GetFound(const pRule, pCfg: string): TArray<string>;
    procedure CompareRule(const pRule, pCfg: string; const pWant: array of string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1DfmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.T2i1.Common;

const
  OnByDefault: array[0..4] of string = ('dfm-duplicate-tab-order', 'dfm-conflicting-accelerator', 'dfm-conflicting-shortcut', 'dfm-action-and-onclick', 'disallowed-dfm-property');
  OffByDefault: array[0..2] of string = ('db-component-on-form', 'dfm-hint-inactive', 'dfm-default-component-name'); { the last one: on in 1.67 to 2.10, off since 2.11 }
  NameRule = 'dfm-default-component-name';
  PolicyRule = 'disallowed-dfm-property';
  PolicyFindings = 2;

function TDLT2i1DfmTest.GetFound(const pRule, pCfg: string): TArray<string>;
begin
  Result:= nil;
  var Files: TArray<string>:= TDirectory.GetFiles(FSrc, '*.pas');
  TArray.Sort<string>(Files);
  for var F: string in Files do
  begin
    var A: TArray<string>:= ['lint', F, '--config', pCfg];
    if pRule <> '' then
      A:= A + ['--rule', pRule];
    var Got: TArray<string>:= TT2i.Found(FFx, A);
    if pRule <> '' then
      Got:= TT2i.OfRule(Got, pRule);
    Result:= Result + Got;
  end;
  Result:= TT2i.Uniq(Result);
end;

procedure TDLT2i1DfmTest.CompareRule(const pRule, pCfg: string; const pWant: array of string);
begin
  var Got: TArray<string>:= GetFound(pRule, pCfg);
  var Want: TArray<string>:= nil;
  for var W: string in pWant do
    Want:= Want + [W + ' ' + pRule];
  FRec.Add(pRule + ':n', Length(Want) > 0, pRule + ' has no firing controls');
  var Missed: TArray<string>:= TT2i.Minus(Want, Got);
  var Extra: TArray<string>:= TT2i.Minus(Got, Want);
  FRec.Add(pRule + ':exact', (Length(Missed) = 0) and (Length(Extra) = 0), 'missed: ' + TT2i.Join(Missed) + ' extra: ' + TT2i.Join(Extra));
end;

procedure TDLT2i1DfmTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2idfm');
  try
    FFx.CopyFixture('tests\fixtures\v154\DFM', 'src');
    FSrc:= FFx.P('src');
    var OnCfg: string:= FFx.P('on.json');
    var PolCfg: string:= FFx.P('policy.json');
    var OffCfg: string:= FFx.P('off.json');
    FFx.Put('on.json', '{"enabled":["db-component-on-form","dfm-default-component-name","dfm-hint-inactive"]}');
    FFx.Put('policy.json', '{"disallowed":{"names":[{"name":"dfm:TFDConnection.Connected=True","reason":"project"}]}}');
    FFx.Put('off.json', '{}');
    CompareRule('dfm-duplicate-tab-order', OnCfg, ['TabForm.dfm:11']);
    CompareRule('dfm-conflicting-accelerator', OnCfg, ['AccelForm.dfm:9', 'AccelForm.dfm:17', 'AccelForm.dfm:56']);
    CompareRule('dfm-conflicting-shortcut', OnCfg, ['ShortcutForm.dfm:10', 'ShortcutForm.dfm:43', 'ShortcutForm.dfm:55']);
    CompareRule('dfm-action-and-onclick', OnCfg, ['ActionForm.dfm:12', 'ActionForm.dfm:27']);
    CompareRule('db-component-on-form', OnCfg, ['DbForm.dfm:3', 'DbForm.dfm:6', 'PolicyForm.dfm:3', 'PolicyForm.dfm:6', 'PolicyForm.dfm:9', 'PolicyForm.dfm:13']);
    CompareRule('dfm-default-component-name', OnCfg, ['NameForm.dfm:3', 'NameForm.dfm:12', 'NameForm.dfm:18', 'HintCode.dfm:3']);
    CompareRule('dfm-hint-inactive', OnCfg, ['HintForm.dfm:4', 'HintForm.dfm:23']);
    CompareRule(PolicyRule, OffCfg, ['PolicyForm.dfm:4', 'PolicyForm.dfm:10']);
    var Pol: TArray<string>:= GetFound(PolicyRule, PolCfg);
    // the project names Connected: the connection is judged by ITS entry (still reported, with the reason), Active keeps the default
    var PolText: string:= TT2i.Eng(FFx, ['lint', TPath.Combine(FSrc, 'PolicyForm.pas'), '--config', PolCfg, '--rule', PolicyRule, '--json']).StdOut;
    FRec.Add('pol1', PolText.ToLower.Contains('by project policy -- project') and (C4Cnt(PolText, 'default policy') = 1), 'the project entry is not the one that judges Connected: ' + PolText);
    FRec.Add('pol2', Length(TT2i.WithPrefix(Pol, 'PolicyForm.dfm:10 ')) = 1, 'Active: the default does not fire: ' + TT2i.Join(Pol));
    FRec.Add('pol3', Length(Pol) = PolicyFindings, 'a line is reported twice or missing: ' + TT2i.Join(Pol));
    var All: TArray<string>:= GetFound('', OffCfg);
    var Ids: TArray<string>:= nil;
    for var A: string in All do
      Ids:= Ids + [A.Substring(A.IndexOf(' ') + 1)];
    // dataset-active-in-form (ON) takes the places of the default policy; without it the policy reports them
    for var A: string in TT2i.Found(FFx, ['lint', TPath.Combine(FSrc, 'PolicyForm.pas'), '--config', OffCfg, '--disable', 'dataset-active-in-form']) do
      Ids:= Ids + [A.Substring(A.IndexOf(' ') + 1)];
    for var R: string in OnByDefault do
      FRec.Add('on:' + R, TT2i.Has(Ids, R), R + ' is not ON by default: ' + TT2i.Join(TT2i.Uniq(Ids)));
    // dfm-default-component-name (off since 2.11): a run of all rules that switches it on in the config reports exactly these lines
    var WantName: TArray<string>:= nil;
    for var W: string in ['NameForm.dfm:3', 'NameForm.dfm:12', 'NameForm.dfm:18', 'HintCode.dfm:3'] do
      WantName:= WantName + [W + ' ' + NameRule];
    var GotName: TArray<string>:= TT2i.OfRule(GetFound('', OnCfg), NameRule);
    FRec.Add('name:plain', (Length(TT2i.Minus(WantName, GotName)) = 0) and (Length(TT2i.Minus(GotName, WantName)) = 0),
      'plain run of ' + NameRule + ': got ' + TT2i.Join(GotName));
    for var R: string in OffByDefault do
      FRec.Add('off:' + R, not TT2i.Has(Ids, R), R + ' is not OFF by default: ' + TT2i.Join(TT2i.Uniq(Ids)));
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1DfmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1DfmTest.I1DfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function DfmIds: TArray<string>;
begin
  Result:= nil;
  for var R: string in ['dfm-duplicate-tab-order', 'dfm-conflicting-accelerator', 'dfm-conflicting-shortcut', 'dfm-action-and-onclick', 'db-component-on-form',
    'dfm-default-component-name', 'dfm-hint-inactive', PolicyRule] do
    Result:= Result + [R + ':n', R + ':exact'];
  Result:= Result + ['pol1', 'pol2', 'pol3', 'name:plain'];
  for var R: string in OnByDefault do
    Result:= Result + ['on:' + R];
  for var R: string in OffByDefault do
    Result:= Result + ['off:' + R];
end;

// positive-control: dfm-duplicate-tab-order
// positive-control: dfm-conflicting-accelerator
// positive-control: dfm-conflicting-shortcut
// positive-control: dfm-action-and-onclick
// positive-control: db-component-on-form
// positive-control: dfm-default-component-name
// positive-control: dfm-hint-inactive

initialization
  TC4Registry.Add('I1DfmCheck', DfmIds);
  TDUnitX.RegisterTestFixture(TDLT2i1DfmTest);

end.
