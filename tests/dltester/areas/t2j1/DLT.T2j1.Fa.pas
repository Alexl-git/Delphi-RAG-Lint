unit DLT.T2j1.Fa;

/// <summary>Twins of the v156 FA runners: FA1 (noreturn-contract on tests\fixtures\v156-fa1), FA2 (taint through exceptions on tests\lint-project\taintexc) and FA2_cfg (the ELSE part of an except block is in the flow graph: data_flows rows of tests\fixtures\v156-fa2-cfg).</summary>
/// <remarks>Twins of tests\autotest\run_v156_FA1.ps1, run_v156_FA2.ps1, run_v156_FA2_cfg.ps1 (same expectations). Each fixture runs once in its set-up; category t2j1. The engine runs in-process through TDLEngine.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FA1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1Fa1Test = class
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
    procedure J1Fa1Check(const pId: string);
  end;

  /// <summary>run_v156_FA2.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1Fa2Test = class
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
    procedure J1Fa2Check(const pId: string);
  end;

  /// <summary>run_v156_FA2_cfg.ps1 twin.</summary>
  [TestFixture]
  [Category('t2j1')]
  TDLT2j1Fa2CfgTest = class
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
    procedure J1Fa2CfgCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  Fa1Rule = 'noreturn-contract';
  TaintRule = 'taint-sql-injection';

procedure CopyPas(const pRepoRel, pDst: string);
begin
  TDirectory.CreateDirectory(pDst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRepoRel), '*.pas') do
    TFile.Copy(F, TPath.Combine(pDst, TPath.GetFileName(F)), True);
end;

function SeverityOfLine(const pAll: TArray<TTwinFind>; pLine: Integer): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var F: TTwinFind in pAll do
    if F.Line = pLine then
    begin
      Inc(N);
      Result:= F.Severity;
    end;
  if N <> 1 then
    Result:= 'n=' + IntToStr(N);
end;

function LineHolding(const pFile, pText: string): Integer;
begin
  Result:= 0;
  var L: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(L) do
    if L[I].Contains(pText) then
      Exit(I + 1);
end;

const
  /// <summary>FIRE lines of the FA1 fixture: the runner prints one check per line, so does the twin.</summary>
  FA1_FIRE_LINES = 11;

procedure TDLT2j1Fa1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jfa1');
  try
    var Src: string:= Fx.P('src');
    CopyPas('tests\fixtures\v156-fa1', Src);
    Fx.Put('cfg.json', '{}');
    var Db: string:= Fx.P('p.sqlite');
    var Cfg: string:= Fx.P('cfg.json');
    FRec.Add('index', TTwinKit.Eng(Fx, ['index', Src, '--db', Db]).ExitCode = 0, 'index did not exit 0');
    var Want: TArray<string>:= TTwinKit.Wanted(Src, Fa1Rule);
    var Got: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Db, '--config', Cfg, '--rule', Fa1Rule]);
    var Keys: TArray<string>:= TTwinKit.Keys(Got);
    FRec.Add('eleven', Length(Want) = 11, 'the fixture has ' + IntToStr(Length(Want)) + ' firing controls');  // dl:ok magic-literal@520e -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    for var I: Integer:= 1 to FA1_FIRE_LINES do
      FRec.Add('fires #' + IntToStr(I), (Length(Want) >= I) and TTwinKit.Has(Keys, Want[I - 1]), 'FIRE line ' + IntToStr(I) + ' not reported (missing: ' + TTwinKit.Join(TTwinKit.Minus(Want, Keys)) + ')');
    FRec.Add('silent', Length(TTwinKit.Minus(Keys, Want)) = 0, 'extra: ' + TTwinKit.Join(TTwinKit.Minus(Keys, Want)));
    FRec.Add('once', Length(TTwinKit.Dups(Keys)) = 0, 'twice: ' + TTwinKit.Join(TTwinKit.Dups(Keys)));
    var Fa1Pas: string:= TPath.Combine(Src, 'uFa1.pas');
    var AfterLine: Integer:= LineHolding(Fa1Pas, 'Count := 1; // FIRE');
    FRec.Add('sevWarn', SeverityOfLine(Got, AfterLine) = 'warning', 'line ' + IntToStr(AfterLine) + ' severity ' + SeverityOfLine(Got, AfterLine));
    var ViaLine: Integer:= LineHolding(Fa1Pas, 'procedure ViaOther(');
    FRec.Add('sevHint', SeverityOfLine(Got, ViaLine) = 'hint', 'line ' + IntToStr(ViaLine) + ' severity ' + SeverityOfLine(Got, ViaLine));
    var One: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint', Fa1Pas, '--db', Db, '--config', Cfg, '--rule', Fa1Rule]));
    FRec.Add('lintFile', (Length(One) = Length(Keys)) and (Length(TTwinKit.Minus(One, Keys)) = 0) and (Length(TTwinKit.Minus(Keys, One)) = 0), IntToStr(Length(One)) + ' vs ' + IntToStr(Length(Keys)));
    // a file the index does not know
    Fx.Put('other\Lone.pas', 'unit Lone;' + #13#10 + 'interface' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10);
    var OtherDb: string:= Fx.P('other.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('other'), '--db', OtherDb]);
    var Lone: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint', Fa1Pas, '--db', OtherDb, '--config', Cfg, '--rule', Fa1Rule]));
    FRec.Add('lone', Length(Lone) = 0, 'reported: ' + TTwinKit.Join(Lone));
    // an RTL without the directive (before Delphi 13)
    var Old: string:= Fx.P('old');
    CopyPas('tests\fixtures\v156-fa1', Old);
    var Rtl: string:= TPath.Combine(Old, 'System.SysUtils.pas');
    TFile.WriteAllText(Rtl, TFile.ReadAllText(Rtl).Replace(' noreturn;', ''), TEncoding.ASCII);
    var OldDb: string:= Fx.P('old.sqlite');
    TTwinKit.Eng(Fx, ['index', Old, '--db', OldDb]);
    var OldGot: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', OldDb, '--config', Cfg, '--rule', Fa1Rule]);
    var Hints: Integer:= 0;
    var Warns: Integer:= 0;
    for var F: TTwinFind in OldGot do
    begin
      if F.Severity = 'hint' then
        Inc(Hints);
      if F.Severity = 'warning' then
        Inc(Warns);
    end;
    FRec.Add('oldHint', Hints = 0, IntToStr(Hints) + ' hint(s) without the RTL directive');
    FRec.Add('oldWarn', Warns = 6, IntToStr(Warns) + ' warnings');  // dl:ok magic-literal@9002 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
    // defaults
    var Def: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Db, '--config', Cfg]);
    var N: Integer:= 0;
    for var F: TTwinFind in Def do
      if F.Rule = Fa1Rule then
        Inc(N);
    FRec.Add('default', N = Length(Want), IntToStr(N) + ' findings');
    FRec.Add('rules', TTwinKit.Eng(Fx, ['rules', '--json']).StdOut.Contains('"' + Fa1Rule + '"'), 'rules --json does not list ' + Fa1Rule);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1Fa1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1Fa1Test.J1Fa1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2j1Fa2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jfa2');
  try
    Fx.CopyFixture('tests\lint-project\taintexc');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uTaintExc.pas'));
    var Db: string:= Fx.P('fx.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.Work, '--db', Db]);
    var All: TArray<TTwinFind>:= TTwinKit.RulePrefix(TTwinKit.Lint(Fx, ['lint-all', '--db', Db, '--quiet']), 'taint-');
    var Ctl: TArray<TTwinFind>:= TTwinKit.At(All, TaintRule, TTwinKit.LineOf(Src, 'M-CONTROL'));
    FRec.Add('control', Length(Ctl) = 1, 'the direct path ParamStr -> .SQL.Text did not fire once: ' + IntToStr(Length(Ctl)));
    FRec.Add('ctlOrdinary', (Length(Ctl) = 1) and not Ctl[0].Msg.Contains('through exception'), 'the control is an exception finding');
    var Pos: TArray<TArray<string>>:= [['M-POS-SAME', 'ETaint', 'RaiseTainted'], ['M-POS-HOPS', 'ETaint', 'RaiseTainted'], ['M-POS-ANCESTOR', 'ETaintChild', 'RaiseChild'], ['M-POS-PARAM', 'EParam', 'RaiseParam'], ['M-POS-LOCAL', 'ETaint', 'RaiseTainted']];
    for var P: TArray<string> in Pos do
    begin
      var H: TArray<TTwinFind>:= TTwinKit.At(All, TaintRule, TTwinKit.LineOf(Src, P[0]));
      var Id: string:= P[0].Substring(2);
      FRec.Add(Id, Length(H) = 1, 'positive ' + P[0] + ': got ' + IntToStr(Length(H)));
      FRec.Add(Id + '-msg', (Length(H) = 1) and H[0].Msg.StartsWith('Tainted data reaches Text through exception ' + P[1] + ': raised in ' + P[2] + ' '), 'message of ' + P[0] + ': ' + (if Length(H) = 1 then H[0].Msg else ''));
      FRec.Add(Id + '-sev', (Length(H) = 1) and (H[0].Severity = 'error'), 'severity of ' + P[0]);
    end;
    for var M: string in ['M-NEG-CLASS', 'M-NEG-UNREACHABLE', 'M-NEG-SANITISED', 'M-NEG-LITERAL', 'M-NEG-NOSINK'] do
    begin
      var Ln: Integer:= TTwinKit.LineOf(Src, M);
      var N: Integer:= 0;
      for var F: TTwinFind in All do
        if F.Line = Ln then
          Inc(N);
      FRec.Add(M.Substring(2), (Ln > 0) and (N = 0), 'negative ' + M + ': a finding fired (or no marker)');
    end;
    var Leak: Integer:= 0;
    for var F: TTwinFind in All do
      if (F.Line = TTwinKit.LineOf(Src, 'M-RAISE')) or (F.Line = TTwinKit.LineOf(Src, 'M-RAISE-CHILD')) or (F.Line = TTwinKit.LineOf(Src, 'M-RAISE-PARAM')) then
        Inc(Leak);
    FRec.Add('noRaise', Leak = 0, 'the inner walk leaked a finding at a raise site');
    FRec.Add('six', Length(All) = 6, 'taint findings: ' + IntToStr(Length(All)));  // dl:ok magic-literal@0152 -- REVIEWED 2026-12-03 DTEST2j: the literal is the runner expected value (count, line or column of its fixture), kept as written for 1:1 comparison with the .ps1
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1Fa2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1Fa2Test.J1Fa2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLT2j1Fa2CfgTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2jfa2cfg');
  try
    Fx.CopyFixture('tests\fixtures\v156-fa2-cfg');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('uExceptElse.pas'));
    var Db: string:= Fx.P('fx.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.Work, '--db', Db]);
    var Rows: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT dst_kind, dst_line, dst_name, src_kind, src_name FROM data_flows ORDER BY dst_line, dst_col');
    var Has: TFunc<string, string, string, Boolean>:=
      function(pMarker, pDstKind, pSrcName: string): Boolean
      begin
        var Ln: string:= IntToStr(TTwinKit.LineOf(Src, pMarker));
        Result:= Rows.CountWhere(['dst_line', Ln, 'dst_kind', pDstKind, 'src_kind', 'param', 'src_name', pSrcName]) = 1;
      end;
    FRec.Add('control', Has('M-ON', 'arg', 'P'), 'POSITIVE CONTROL: the on-handler argument row is missing (rows: ' + IntToStr(Rows.Count) + ')');
    FRec.Add('else', Has('M-ELSE', 'arg', 'P'), 'the else part call argument has no row');
    FRec.Add('elseFirst', Has('M-ELSE-FIRST', 'arg', 'P'), 'the first of two else statements has no row');
    FRec.Add('elseSecond', Has('M-ELSE-SECOND', 'arg', 'Q'), 'the second of two else statements has no row');
    FRec.Add('result', Rows.CountWhere(['dst_kind', 'result', 'src_kind', 'param', 'src_name', 'P']) = 1, 'a Result assignment in the else part has no row');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2j1Fa2CfgTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2j1Fa2CfgTest.J1Fa2CfgCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v156_FA1.ps1 was retired (1.71 POSCTLRETIRE).
// positive-control: noreturn-contract

initialization
  TC4Registry.Add('J1Fa1Check', ['index', 'eleven', 'fires #1', 'fires #2', 'fires #3', 'fires #4', 'fires #5', 'fires #6', 'fires #7', 'fires #8', 'fires #9', 'fires #10', 'fires #11', 'silent', 'once', 'sevWarn', 'sevHint', 'lintFile', 'lone', 'oldHint', 'oldWarn', 'default', 'rules']);
  TC4Registry.Add('J1Fa2Check', ['control', 'ctlOrdinary', 'POS-SAME', 'POS-SAME-msg', 'POS-SAME-sev', 'POS-HOPS', 'POS-HOPS-msg', 'POS-HOPS-sev', 'POS-ANCESTOR', 'POS-ANCESTOR-msg', 'POS-ANCESTOR-sev', 'POS-PARAM', 'POS-PARAM-msg', 'POS-PARAM-sev', 'POS-LOCAL', 'POS-LOCAL-msg', 'POS-LOCAL-sev', 'NEG-CLASS', 'NEG-UNREACHABLE', 'NEG-SANITISED', 'NEG-LITERAL', 'NEG-NOSINK', 'noRaise', 'six']);
  TC4Registry.Add('J1Fa2CfgCheck', ['control', 'else', 'elseFirst', 'elseSecond', 'result']);
  TDUnitX.RegisterTestFixture(TDLT2j1Fa1Test);
  TDUnitX.RegisterTestFixture(TDLT2j1Fa2Test);
  TDUnitX.RegisterTestFixture(TDLT2j1Fa2CfgTest);

end.
