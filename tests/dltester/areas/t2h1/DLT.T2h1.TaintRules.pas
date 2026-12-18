unit DLT.T2h1.TaintRules;

/// <summary>The three interprocedural taint rules (taint-sql-injection, taint-command-injection, taint-path-traversal) over the fixture project tests\lint-project\taint: every positive by rule, unit, line and severity (two-hop, override, cycle, weak receiver, fields, carriers, lambda, out parameter, record member), every negative (sanitised, parameterised, literal, re-assigned, trusted arguments, ParamStr as no path source), the cycle terminating with one finding, a path that runs source first and sink last, the GetEnvironmentVariable opt-out, `lint <file> --db` agreeing with lint-all, the stale-index note on a fresh index whose routines pass no values (and its absence on the fixture index), and the positive control that with every source disabled the count is 0.</summary>
/// <remarks>Twin of tests\autotest\run_taint_rules.ps1 (69 tests: the runner's 68 checks, hit and severity of every positive apart, plus fx_total17). The stale-index arm (a COPY with data_flows emptied) and the default fixture mode (data_flows cleared and the hand rows of fixture_rows.ps1 inserted, on copies) are twinned through FireDAC SQLite (DLT.T2h1.FlowRows); fx_total17 additionally pins that the hand rows alone give the same 17 findings. Fixtures tests\lint-project\taint and taint-lib\lib. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_taint_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TaintRulesTest = class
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
    procedure H1TaintRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Engine,
  DLT.Process,
  DLT.T2h1.Common,
  DLT.T2h1.FlowRows;

const
  STALE_NOTE = 'taint: no data_flows rows for the routines in scope';

type
  TPos = record
    Rule: string;
    UnitName: string;
    Line: Integer;
    Sev: string;
  end;

function P(const pRule, pUnit: string; pLine: Integer; const pSev: string): TPos;
begin
  Result.Rule:= pRule;
  Result.UnitName:= pUnit;
  Result.Line:= pLine;
  Result.Sev:= pSev;
end;

function TaintOnly(const pAll: TArray<TFinding>): TArray<TFinding>;
begin
  Result:= nil;
  for var F: TFinding in pAll do
    if F.Rule.StartsWith('taint-') then
      Result:= Result + [F];
end;

function Cnt(const pList: TArray<TFinding>; const pRule, pUnit: string; pLine: Integer): Integer;
begin
  var F: TFinding;
  Result:= TT2h.At(pList, pRule, pUnit, pLine, F);
end;

procedure TDLT2h1TaintRulesTest.SetupFixture;  // dl:ok duplicate-code@6342 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htrules');
  try
    Fx.CopyFixture('tests\lint-project\taint', 'fx');
    Fx.CopyFixture('tests\lint-project\taint-lib\lib', 'lib');
    var Db: string:= Fx.P('fx.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var Empty: string:= Fx.P('empty.json');
    TFile.WriteAllText(Empty, '{}');
    Fx.Index(Fx.P('fx'), Db);
    Fx.Index(Fx.P('lib'), Lib);
    var Fresh: TDLRunResult:= TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', Empty]);
    FRec.Add('fresh_nonote', not Fresh.StdErr.Contains(STALE_NOTE), 'the stale note fired on an index the extractor filled: ' + Fresh.StdErr);
    Fx.Put('tiny\A.pas', 'unit A;'#10'interface'#10'procedure P1;'#10'procedure P2;'#10'implementation'#10'procedure P1; begin end;'#10'procedure P2; begin end;'#10'end.'#10);
    Fx.Put('tiny\B.pas', 'unit B;'#10'interface'#10'procedure Q1;'#10'implementation'#10'procedure Q1; begin end;'#10'end.'#10);
    var TinyDb: string:= Fx.P('tiny.sqlite');
    Fx.Index(Fx.P('tiny'), TinyDb);
    var Tiny: TDLProcResult:= TT2h.Child(Fx, ['lint-all', '--db', TinyDb, '--json', '--quiet', '--config', Empty]);
    FRec.Add('tiny_note', Tiny.StdErr.Contains(STALE_NOTE), 'no note on a fresh index with empty data_flows; stderr: ' + Tiny.StdErr);
    FRec.Add('tiny_cause', Tiny.StdErr.Contains('none of them passes a value'), 'the note does not name the no-values cause; stderr: ' + Tiny.StdErr);

    // The runner's stale-index arm: a COPY of the fresh index with data_flows emptied (what every pre-1.26 index looks like after Migrate).
    var StaleDb: string:= Fx.P('stale.sqlite');
    if TFile.Exists(Db) then
      TFile.Copy(Db, StaleDb, True);
    var Cleared: string:= TT2hFlowRows.ClearFlows(StaleDb);
    FRec.Add('stale_emptied', Cleared = '0', 'stale copy: data_flows emptied, sqlite said: ' + Cleared);
    var Stale: TDLProcResult:= TT2h.Child(Fx, ['lint-all', '--db', StaleDb, '--db', Lib, '--json', '--quiet', '--config', Empty]);
    FRec.Add('stale_note', Stale.StdErr.Contains(STALE_NOTE), 'stale index: expected "' + STALE_NOTE + '" on stderr; stderr: ' + Stale.StdErr);
    FRec.Add('stale_nofinding', Length(TaintOnly(TT2h.Findings(Stale.StdOut))) = 0, 'stale index: taint findings ' + IntToStr(Length(TaintOnly(TT2h.Findings(Stale.StdOut)))) + ', expected 0');
    var F: TArray<TFinding>:= TaintOnly(TT2h.Findings(Fresh.StdOut));
    var Pos: TArray<TPos>:= [
      P('taint-sql-injection', 'uDal.pas', 32, 'error'), P('taint-sql-injection', 'uDal2.pas', 21, 'error'),  // dl:ok large-magic-number@31fb -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-sql-injection', 'uCycle.pas', 29, 'error'), P('taint-sql-injection', 'uWeak.pas', 20, 'warning'),  // dl:ok large-magic-number@e010 -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-sql-injection', 'uField.pas', 31, 'error'), P('taint-sql-injection', 'uField.pas', 36, 'error'),  // dl:ok large-magic-number@188e -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-sql-injection', 'uFieldUp.pas', 25, 'error'), P('taint-sql-injection', 'uList.pas', 19, 'error'),  // dl:ok large-magic-number@aae7 -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-sql-injection', 'uList.pas', 21, 'error'), P('taint-sql-injection', 'uLambda.pas', 20, 'error'),  // dl:ok large-magic-number@2ddb -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-command-injection', 'uOut.pas', 22, 'error'), P('taint-command-injection', 'uShellEx.pas', 18, 'error'),  // dl:ok large-magic-number@d95d -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-command-injection', 'uCmd.pas', 18, 'error'), P('taint-path-traversal', 'uGlobal.pas', 25, 'warning'),  // dl:ok large-magic-number@d51c -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-command-injection', 'uSelf.pas', 20, 'error'), P('taint-path-traversal', 'uSelf.pas', 40, 'warning'),  // dl:ok large-magic-number@87a2 -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
      P('taint-path-traversal', 'uGlobal.pas', 28, 'warning')];  // dl:ok large-magic-number@fbc8 -- REVIEWED 2026-12-04 DLINT: expected finding position (fixture source line) of a taint finding; the table is the oracle
    for var I: Integer:= 0 to High(Pos) do
    begin
      var First: TFinding;
      var N: Integer:= TT2h.At(F, Pos[I].Rule, Pos[I].UnitName, Pos[I].Line, First);
      FRec.Add('P' + Format('%.2d', [I + 1]), N >= 1, 'hit ' + Pos[I].Rule + ' ' + Pos[I].UnitName + ':' + IntToStr(Pos[I].Line) + ': no finding');
      FRec.Add('S' + Format('%.2d', [I + 1]), (N >= 1) and (First.Severity = Pos[I].Sev),
        'severity ' + Pos[I].UnitName + ':' + IntToStr(Pos[I].Line) + ': ' + (if N = 0 then 'no finding to take a severity from' else 'got ' + First.Severity + ', expected ' + Pos[I].Sev));
    end;
    var Weak: TFinding;
    var WN: Integer:= TT2h.At(F, 'taint-sql-injection', 'uWeak.pas', 20, Weak);
    FRec.Add('weak_says_weak', (WN >= 1) and C4Rx(Weak.Message, ', weak\)'), 'uWeak.pas:20 message: ' + Weak.Message);

    FRec.Add('N_uSafe', TT2h.InUnit(F, 'uSafe.pas') = 0, 'findings in uSafe.pas: ' + IntToStr(TT2h.InUnit(F, 'uSafe.pas')));
    FRec.Add('N_uList18', Cnt(F, 'taint-sql-injection', 'uList.pas', 18) = 0, 'L.Add on a plain TStringList reported at uList.pas:18');  // dl:ok large-magic-number@a14c -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('N_uGlobal26', Cnt(F, 'taint-path-traversal', 'uGlobal.pas', 26) = 0, 'ExtractFileName did not sanitise at uGlobal.pas:26');  // dl:ok large-magic-number@a402 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('N_uGlobal30', Cnt(F, 'taint-path-traversal', 'uGlobal.pas', 30) = 0, 'ParamStr treated as a path-traversal source at uGlobal.pas:30');
    FRec.Add('N_uGlobal32', Cnt(F, 'taint-path-traversal', 'uGlobal.pas', 32) = 0, 'ExpandFileName(ParamStr) reported at uGlobal.pas:32');
    var Self20: TFinding;
    var SN: Integer:= TT2h.At(F, 'taint-command-injection', 'uSelf.pas', 20, Self20);
    FRec.Add('N_uSelf20', (SN = 1) and (Self20.FirstLine = 30), 'uSelf.pas:20: ' + IntToStr(SN) + ' finding(s), first source line ' + IntToStr(Self20.FirstLine) + ', expected 1 from line 30');  // dl:ok magic-literal@9bd0 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('N_uSelf35', Cnt(F, 'taint-path-traversal', 'uSelf.pas', 35) = 0, 'GetEnvironmentVariable(LocalAppData) reported at uSelf.pas:35');  // dl:ok large-magic-number@784d -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('N_uInput', TT2h.InUnit(F, 'uInput.pas') = 0, 'findings in uInput.pas: ' + IntToStr(TT2h.InUnit(F, 'uInput.pas')));
    FRec.Add('one_uCycle', TT2h.InUnit(F, 'uCycle.pas') = 1, 'findings in uCycle.pas: ' + IntToStr(TT2h.InUnit(F, 'uCycle.pas')) + ', expected 1');
    FRec.Add('one_uCmd', TT2h.InUnit(F, 'uCmd.pas') = 1, 'findings in uCmd.pas: ' + IntToStr(TT2h.InUnit(F, 'uCmd.pas')) + ', expected 1');
    FRec.Add('total17', Length(F) = 17, 'total taint findings ' + IntToStr(Length(F)) + ', expected 17');  // dl:ok large-magic-number@8146, magic-literal@8146 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins

    var NoPath: Integer:= 0;
    var BadOrder: Integer:= 0;
    for var X: TFinding in F do
    begin
      if X.PathCount < 2 then
        Inc(NoPath)
      else if not X.FirstNote.StartsWith('source ') or not X.LastNote.StartsWith('sink ') then
        Inc(BadOrder);
    end;
    FRec.Add('path_present', NoPath = 0, IntToStr(NoPath) + ' taint findings carry fewer than 2 path hops');
    FRec.Add('path_order', BadOrder = 0, IntToStr(BadOrder) + ' paths do not run source first and sink last');
    var D2: TFinding;
    var D2N: Integer:= TT2h.At(F, 'taint-sql-injection', 'uDal2.pas', 21, D2);  // dl:ok large-magic-number@b8a8 -- REVIEWED 2026-12-04 DLINT: ordinal of the planted cycle / fixture entry this test inspects
    FRec.Add('path_routines', (D2N >= 1) and D2.PathRoutines.Contains('uInput.ReadArg') and D2.PathRoutines.Contains('uDal.RunArg'),
      'uDal2 path routines: ' + D2.PathRoutines);

    var EnvOff: string:= Fx.P('env-off.json');
    TFile.WriteAllText(EnvOff, '{"taint":{"disable":["getenvironmentvariable"]}}');
    var O: TArray<TFinding>:= TaintOnly(TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', EnvOff]).StdOut));
    FRec.Add('ctl_uSelf40', Cnt(F, 'taint-path-traversal', 'uSelf.pas', 40) = 1, 'uSelf.pas:40 does not fire with the default config');  // dl:ok large-magic-number@75f5 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('ctl_uGlobal28', Cnt(F, 'taint-path-traversal', 'uGlobal.pas', 28) = 1, 'uGlobal.pas:28 does not fire with the default config');  // dl:ok large-magic-number@e534 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('opt_uSelf40', Cnt(O, 'taint-path-traversal', 'uSelf.pas', 40) = 0, 'uSelf.pas:40 still fires with GetEnvironmentVariable disabled');  // dl:ok large-magic-number@3fd3 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('opt_uGlobal28', Cnt(O, 'taint-path-traversal', 'uGlobal.pas', 28) = 0, 'uGlobal.pas:28 still fires with GetEnvironmentVariable disabled');  // dl:ok large-magic-number@a4f0 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('opt_uGlobal25', Cnt(O, 'taint-path-traversal', 'uGlobal.pas', 25) = 0, 'uGlobal.pas:25 still fires with GetEnvironmentVariable disabled');  // dl:ok large-magic-number@ff27 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('opt_uCmd18', Cnt(O, 'taint-command-injection', 'uCmd.pas', 18) = 1, 'ParamStr -> CreateProcess (uCmd.pas:18) lost with the opt-out');  // dl:ok large-magic-number@b2cb -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins
    FRec.Add('opt_total14', Length(O) = 14, 'opt-out total taint findings ' + IntToStr(Length(O)) + ', expected 14');  // dl:ok magic-literal@1dda -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins

    var One: TArray<TFinding>:= TaintOnly(TT2h.Findings(TT2h.Eng(Fx, ['lint', Fx.P('fx\uDal2.pas'), '--db', Db, '--library-db', Lib, '--json', '--config', Empty]).StdOut));
    FRec.Add('lint_file', Cnt(One, 'taint-sql-injection', 'uDal2.pas', 21) = 1, 'lint uDal2.pas --db: ' + IntToStr(Length(One)) + ' taint findings, none at line 21');  // dl:ok large-magic-number@7b91 -- REVIEWED 2026-12-04 DLINT: expected count or fixture source line the recorded check pins

    // The runner's default fixture mode, on COPIES (the checks above keep the extractor's own rows): clear data_flows, insert the hand rows, and the hand rows alone must give the same 17 findings.
    var FxDb: string:= Fx.P('fx-hand.sqlite');
    var FxLib: string:= Fx.P('lib-hand.sqlite');
    if TFile.Exists(Db) then
      TFile.Copy(Db, FxDb, True);
    if TFile.Exists(Lib) then
      TFile.Copy(Lib, FxLib, True);
    var HandCleared: string:= TT2hFlowRows.ClearFlows(FxDb);
    FRec.Add('fx_cleared', HandCleared = '0', 'fixture: extractor rows cleared, sqlite said: ' + HandCleared);
    var HandRows: string:= TT2hFlowRows.Insert(FxDb, Fx.P('fx'), 'taint');
    FRec.Add('fx_rows50', HandRows = '50', 'fixture rows inserted: ' + HandRows + ', expected 50');
    var HandLib: string:= TT2hFlowRows.Insert(FxLib, Fx.P('lib'), 'minirtl');
    FRec.Add('fx_rows3', HandLib = '3', 'mini-library rows inserted: ' + HandLib + ', expected 3');
    var Hand: TArray<TFinding>:= TaintOnly(TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', FxDb, '--db', FxLib, '--json', '--quiet', '--config', Empty]).StdOut));
    FRec.Add('fx_total17', Length(Hand) = 17, 'with the hand rows alone the taint findings are ' + IntToStr(Length(Hand)) + ', expected 17');  // dl:ok large-magic-number@8428, magic-literal@8428 -- REVIEWED 2026-12-18 TESTCONVBL: expected count of the twinned runner check
    var Ids: TArray<string>:= nil;
    var Cfg: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo('rules\taint-sources.json')));
    try
      for var S: TJSONObject in C4Objs(Cfg, 'sources') do
        Ids:= Ids + [C4Str(S, 'id')];
    finally
      Cfg.Free;
    end;
    var Quoted: string:= '';
    for var Id: string in Ids do
      Quoted:= Quoted + (if Quoted = '' then '' else ',') + '"' + Id + '"';
    var NoSrc: string:= Fx.P('no-sources.json');
    TFile.WriteAllText(NoSrc, '{"taint":{"disable":[' + Quoted + '],"weak_receiver_regex":""}}');
    var None: TArray<TFinding>:= TaintOnly(TT2h.Findings(TT2h.Eng(Fx, ['lint-all', '--db', Db, '--db', Lib, '--json', '--quiet', '--config', NoSrc]).StdOut));
    FRec.Add('control_zero', Length(None) = 0, IntToStr(Length(Ids)) + ' sources disabled still leave ' + IntToStr(Length(None)) + ' taint findings');
    FRec.Add('control_live', Length(F) > 0, 'the run without the control found no taint finding');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TaintRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TaintRulesTest.H1TaintRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TaintRulesCheck', [
    'stale_emptied', 'stale_note', 'stale_nofinding', 'fx_cleared', 'fx_rows50', 'fx_rows3', 'fx_total17', 'fresh_nonote', 'tiny_note', 'tiny_cause',
    'P01', 'P02', 'P03', 'P04', 'P05', 'P06', 'P07', 'P08', 'P09', 'P10', 'P11', 'P12', 'P13', 'P14', 'P15', 'P16', 'P17', 'S01', 'S02', 'S03', 'S04',
    'S05', 'S06', 'S07', 'S08', 'S09', 'S10', 'S11', 'S12', 'S13', 'S14', 'S15', 'S16', 'S17', 'weak_says_weak', 'N_uSafe', 'N_uList18', 'N_uGlobal26',
    'N_uGlobal30', 'N_uGlobal32', 'N_uSelf20', 'N_uSelf35', 'N_uInput', 'one_uCycle', 'one_uCmd', 'total17', 'path_present', 'path_order',
    'path_routines', 'ctl_uSelf40', 'ctl_uGlobal28', 'opt_uSelf40', 'opt_uGlobal28', 'opt_uGlobal25', 'opt_uCmd18', 'opt_total14', 'lint_file',
    'control_zero', 'control_live']);
  TDUnitX.RegisterTestFixture(TDLT2h1TaintRulesTest);

end.
