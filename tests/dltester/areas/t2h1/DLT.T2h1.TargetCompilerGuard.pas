unit DLT.T2h1.TargetCompilerGuard;

/// <summary>The --target-compiler switch (two-way modernize): product versions (13, 12, 10.4, XE7, "Delphi 11"), CompilerVersion numbers and an unknown token (exit 2, names the accepted set, never guesses); auto from a .dproj ProjectVersion (an unmapped one and a missing .dproj refuse); `rules --json` rows carry needs_compiler / compat_since / target_active and at 36 exactly the ids with needs_compiler > 36 go inactive (pinned against the plan table); lint gating in BOTH directions with the stderr status line only off the default target; the config key, a profile override and the command line beating the config; a compat_since sidecar (temp --rules-dir) off at 37 and on at 33 and a modernize rule and its compat twin never both active.</summary>
/// <remarks>Twin of tests\autotest\run_target_compiler_guard.ps1 (26 tests, same expectations). NOT twinned: T7 (byte-identity against a pre-D0 base exe): it needs the -BaseExe parameter, which the runner itself skips when absent. Token loops are one test per group (the detail lists every mismatch). Engine runs are in-process, stdout and stderr apart. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_target_compiler_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TargetCompilerGuardTest = class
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
    procedure H1TargetCompilerGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.T2h1.Common;

function Lns(const pL: array of string): string;
begin
  Result:= '';
  for var L: string in pL do
    Result:= Result + L + #10;
end;

function RulesRoot(pFx: TC4Fx; const pExtra: array of string): TJSONValue;
begin
  var Args: TArray<string>:= ['rules', '--json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TT2h.Eng(pFx, Args);
  var B: Integer:= R.StdOut.IndexOf('{');
  Result:= (if B >= 0 then TJSONObject.ParseJSONValue(R.StdOut.Substring(B)) else nil);
end;

function TargetOfRoot(pFx: TC4Fx; const pExtra: array of string): string;
begin
  var J: TJSONValue:= RulesRoot(pFx, pExtra);
  try
    Result:= (if J = nil then '<no json>' else C4Str(J, 'target_compiler'));
  finally
    J.Free;
  end;
end;

function TokenMisses(pFx: TC4Fx; const pTokens, pWants: array of string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pTokens) do  // dl:ok index-possibly-out-of-range@2e80 -- REVIEWED 2026-12-03 DTEST2h: parallel arrays of equal length by construction
  begin
    var Got: string:= TargetOfRoot(pFx, ['--target-compiler', pTokens[I]]);
    if Got <> pWants[I] then
      Result:= Result + '''' + pTokens[I] + ''' -> ' + Got + ' (want ' + pWants[I] + '); ';
  end;
end;

function RuleRow(pRoot: TJSONValue; const pId: string): TJSONObject;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pRoot, 'rules') do
    if C4Str(O, 'id') = pId then
      Exit(O);
end;

function HasKey(pO: TJSONObject; const pKey: string): Boolean;
begin
  var V: TJSONValue:= pO.GetValue(pKey);
  Result:= (V <> nil) and (V is not TJSONNull);
end;

function Pairs(pFx: TC4Fx; const pFile: string; const pExtra: array of string; out pErr: string; out pCode: Integer): string;
begin
  var Args: TArray<string>:= ['lint', pFile, '--json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TT2h.Eng(pFx, Args);
  pErr:= R.StdErr;
  pCode:= R.ExitCode;
  Result:= ' ';
  for var F: TFinding in TT2h.Findings(R.StdOut) do
    Result:= Result + F.Rule + ':' + IntToStr(F.Line) + ' ';
end;

function Fires(const pPairs, pPair: string): Boolean;
begin
  Result:= pPairs.Contains(' ' + pPair + ' ');
end;

procedure TDLT2h1TargetCompilerGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htcg');
  try
    var Misses: string:= TokenMisses(Fx, ['13', '37', '12', '12.2', '36', 'Delphi 11', '10.4', '10.3', 'XE7', 'xe2', '2009', '6', '5'],
      ['37', '37', '36', '36', '36', '35', '34', '33', '28', '23', '20', '14', '13']);
    FRec.Add('T1_tokens', Misses = '', Misses);
    var Unk: string:= '';
    for var Bad: string in ['14.5', '0', '38', 'XE9', 'florence2'] do  // dl:ok duplicate-code@ba56 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
    begin
      var R: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', Bad]);
      if not ((R.ExitCode = 2) and C4Rx(R.StdErr, 'unknown version') and C4Rx(R.StdErr, 'accepted:')) then
        Unk:= Unk + '''' + Bad + ''' exit=' + IntToStr(R.ExitCode) + ' ' + R.StdErr.Trim + '; ';
    end;
    FRec.Add('T1_unknown', Unk = '', 'unknown tokens that did not refuse with the accepted list: ' + Unk);

    var AutoMiss: string:= '';
    for var PV: TArray<string> in [['20.2', '36'], ['20.4', '37'], ['18.8', '33']] do
    begin
      Fx.Put('auto' + PV[0] + '.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    <ProjectVersion>' + PV[0] +
        '</ProjectVersion>'#10'  </PropertyGroup>'#10'</Project>'#10);
      var Got: string:= TargetOfRoot(Fx, ['--target-compiler', 'auto', '--project', Fx.P('auto' + PV[0] + '.dproj')]);
      if Got <> PV[1] then
        AutoMiss:= AutoMiss + 'ProjectVersion ' + PV[0] + ' -> ' + Got + ' (want ' + PV[1] + '); ';
    end;
    FRec.Add('T2_auto', AutoMiss = '', AutoMiss);
    Fx.Put('autobad.dproj', '<Project><PropertyGroup><ProjectVersion>99.9</ProjectVersion></PropertyGroup></Project>'#10);
    var RB: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', 'auto', '--project', Fx.P('autobad.dproj')]);
    FRec.Add('T2_unmapped', (RB.ExitCode = 2) and RB.StdErr.Contains('99.9'), 'unmapped ProjectVersion: exit=' + IntToStr(RB.ExitCode) + ' ' + RB.StdErr.Trim);
    var RN: TDLRunResult:= TT2h.Eng(Fx, ['rules', '--json', '--target-compiler', 'auto']);
    FRec.Add('T2_nodproj', (RN.ExitCode = 2) and C4Rx(RN.StdErr, 'needs the owning \.dproj'), 'auto without a .dproj: exit=' + IntToStr(RN.ExitCode) + ' ' + RN.StdErr.Trim);

    var J37: TJSONValue:= RulesRoot(Fx, []);
    var J36: TJSONValue:= RulesRoot(Fx, ['--target-compiler', '36']);
    try
      var Rows: TArray<TJSONObject>:= C4Objs(J37, 'rules');
      FRec.Add('T3_rows', Length(Rows) > 100, 'rules --json rows: ' + IntToStr(Length(Rows)));  // dl:ok magic-literal@9918 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
      var Missing: string:= '';
      for var O: TJSONObject in Rows do
        if not (HasKey(O, 'needs_compiler') and HasKey(O, 'compat_since') and HasKey(O, 'target_active')) then
          Missing:= Missing + C4Str(O, 'id') + ' ';
      FRec.Add('T3_columns', Missing = '', 'rows lacking needs_compiler / compat_since / target_active: ' + Missing);
      FRec.Add('T3_root37', C4Int(J37, 'target_compiler') = 37, 'root target_compiler=' + C4Str(J37, 'target_compiler'));  // dl:ok large-magic-number@5e22, magic-literal@5e22 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
      var Diff: string:= '';
      for var O: TJSONObject in Rows do
        if C4IsTrue(O, 'target_active') <> C4IsTrue(O, 'default_enabled') then
          Diff:= Diff + C4Str(O, 'id') + ' ';
      FRec.Add('T3_active37', Diff = '', 'at 37 target_active differs from default_enabled on: ' + Diff);
      var Want36: TList<string>:= TList<string>.Create;
      var Got36: TList<string>:= TList<string>.Create;
      try
        for var O: TJSONObject in Rows do
          if C4Int(O, 'needs_compiler') > 36 then  // dl:ok large-magic-number@101d, magic-literal@101d -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
            Want36.Add(C4Str(O, 'id'));
        for var O: TJSONObject in C4Objs(J36, 'rules') do
          if C4IsTrue(O, 'default_enabled') and not C4IsTrue(O, 'target_active') then
            Got36.Add(C4Str(O, 'id'));
        Want36.Sort;
        Got36.Sort;
        var WantS: string:= string.Join(',', Want36.ToArray);
        var GotS: string:= string.Join(',', Got36.ToArray);
        FRec.Add('T3_at36', (Want36.Count >= 2) and (WantS = GotS), 'at 36 want [' + WantS + '] got [' + GotS + ']');
      finally
        Got36.Free;
        Want36.Free;
      end;
      var PinMiss: string:= '';
      var PinIds: TArray<string>:= ['ifthen-to-if-expression', 'is-not-operator', 'unreadable-literal', 'pos-for-contains', 'manual-inrange', 'nonminimal-bool'];
      var PinVals: TArray<Integer>:= [37, 37, 35, 0, 14, 0];  // dl:ok large-magic-number@89c4, magic-literal@89c4 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
      for var I: Integer:= 0 to High(PinIds) do
      begin
        var Row: TJSONObject:= RuleRow(J37, PinIds[I]);
        if (Row = nil) or (C4Int(Row, 'needs_compiler') <> PinVals[I]) then
          PinMiss:= PinMiss + PinIds[I] + ' want ' + IntToStr(PinVals[I]) + ' got ' + (if Row = nil then 'no row' else C4Str(Row, 'needs_compiler')) + '; ';
      end;
      FRec.Add('T3_pins', PinMiss = '', PinMiss);
    finally
      J36.Free;
      J37.Free;
    end;

    Fx.Put('TcProbe.pas', Lns(['unit TcProbe;', '', 'interface', '', 'implementation', '', 'uses Classes;', '', 'procedure P(O: TObject; A, B: Integer);',
      'var', '  X: Integer;', 'begin', '  if not (O is TStrings) then', '    Exit;', '  if A > B then X := A else X := B;', '  if not (A in [1, 2]) then',
      '    Exit;', '  if not (A = B) then', '    Exit;', '  if X = 0 then', '    Exit;', 'end;', '', 'end.']));
    var Probe: string:= Fx.P('TcProbe.pas');
    var E37, E36, E3, ECfg, EProf, ECli: string;
    var C37, C36, C3, CCfg, CProf, CCli: Integer;
    var L37: string:= Pairs(Fx, Probe, [], E37, C37);
    var L36: string:= Pairs(Fx, Probe, ['--target-compiler', '36'], E36, C36);
    var Pos: string:= '';
    for var Pr: string in ['is-not-operator:13', 'ifthen-to-if-expression:15', 'nonminimal-bool:16', 'nonminimal-bool:18'] do
      if not Fires(L37, Pr) then
        Pos:= Pos + Pr + ' ';
    FRec.Add('T4_positive', Pos = '', 'not firing at the default target: ' + Pos + '; fired:' + L37);
    var Sil: string:= '';
    for var Pr: string in ['is-not-operator:13', 'ifthen-to-if-expression:15', 'nonminimal-bool:16'] do
      if Fires(L36, Pr) then
        Sil:= Sil + Pr + ' ';
    FRec.Add('T4_silenced', (Sil = '') and (L36.Trim <> ''), 'still firing at 36: ' + Sil + '; fired:' + L36);
    FRec.Add('T4_nonminimal18', Fires(L36, 'nonminimal-bool:18'), 'nonminimal-bool:18 does not fire at 36; fired:' + L36);
    FRec.Add('T4_status36', C4Rx(E36, 'target-compiler: 36 \(Delphi 12\) -- \d+ modernize rule\(s\) gated, \d+ compat rule\(s\) on'), 'stderr at 36: ' + E36.Trim);
    FRec.Add('T4_nostatus', not C4Rx(E37, 'target-compiler:'), 'status line at the default target: ' + E37.Trim);
    var L3: string:= Pairs(Fx, Probe, ['--target-compiler', '37'], E3, C3);
    FRec.Add('T4_explicit37', L3 = L37, 'explicit 37 [' + L3 + '] differs from the default [' + L37 + ']');

    var Cfg: string:= Fx.P('cfg.json');
    TFile.WriteAllText(Cfg, '{ "target_compiler": "12", "profiles": { "modern": { "target_compiler": "13" } } }', TEncoding.ASCII);
    var C1: string:= Pairs(Fx, Probe, ['--config', Cfg], ECfg, CCfg);
    FRec.Add('T5_config', not Fires(C1, 'is-not-operator:13'), 'config target_compiler 12 did not silence is-not-operator; fired:' + C1);
    var C2: string:= Pairs(Fx, Probe, ['--config', Cfg, '--profile', 'modern'], EProf, CProf);
    FRec.Add('T5_profile', Fires(C2, 'is-not-operator:13'), 'profile override back to 13 did not report it; fired:' + C2);
    var C3L: string:= Pairs(Fx, Probe, ['--config', Cfg, '--target-compiler', '13'], ECli, CCli);
    FRec.Add('T5_cli', Fires(C3L, 'is-not-operator:13'), 'the command line did not beat the config; fired:' + C3L);
    var CfgBad: string:= Fx.P('cfgbad.json');
    TFile.WriteAllText(CfgBad, '{ "target_compiler": "Delphi 99" }', TEncoding.ASCII);
    var C4: TDLRunResult:= TT2h.Eng(Fx, ['lint', Probe, '--json', '--config', CfgBad]);
    FRec.Add('T5_badtoken', (C4.ExitCode = 2) and C4Rx(C4.StdErr, 'config target_compiler'), 'unknown config token: exit=' + IntToStr(C4.ExitCode) + ' ' + C4.StdErr.Trim);

    var Rd: string:= Fx.P('rules');
    Fx.Put('rules\zz-compat-probe.scm', '((exprBinary lhs: (_) operator: (kIs) rhs: (_)) @warn)'#10);
    Fx.Put('rules\zz-compat-probe.json', '{ "id": "zz-compat-probe", "category": "compat", "severity": "hint", "message": "probe", "warn_capture": "warn", "enabled": false, "compat_since": 34 }');
    var P37: string:= Pairs(Fx, Probe, ['--rules-dir', Rd], E3, C3);
    var P33: string:= Pairs(Fx, Probe, ['--rules-dir', Rd, '--target-compiler', '33'], E3, C3);
    FRec.Add('T6_off37', not Fires(P37, 'zz-compat-probe:13'), 'the compat_since 34 rule is ON at 37; fired:' + P37);
    FRec.Add('T6_on33', Fires(P33, 'zz-compat-probe:13'), 'the compat_since 34 rule is OFF at 33; fired:' + P33);
    var JR: TJSONValue:= RulesRoot(Fx, ['--rules-dir', Rd]);
    try
      var ZR: TJSONObject:= RuleRow(JR, 'zz-compat-probe');
      FRec.Add('T6_json', (ZR <> nil) and (C4Int(ZR, 'compat_since') = 34) and (C4Str(ZR, 'category') = 'compat'), 'rules --json compat row: ' + (if ZR = nil then 'no row' else ZR.ToJSON));  // dl:ok large-magic-number@e1de, magic-literal@e1de -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    finally
      JR.Free;
    end;
    TFile.Copy(TDLPaths.Repo('rules\is-not-operator.scm'), TPath.Combine(Rd, 'is-not-operator.scm'));
    TFile.Copy(TDLPaths.Repo('rules\is-not-operator.json'), TPath.Combine(Rd, 'is-not-operator.json'));
    Fx.Put('rules\zz-compat-twin.scm', '((exprBinary lhs: (_) operator: (kIs) rhs: (_)) @warn)'#10);
    Fx.Put('rules\zz-compat-twin.json', '{ "id": "zz-compat-twin", "category": "compat", "severity": "hint", "message": "twin", "warn_capture": "warn", "enabled": false, "compat_since": 37 }');
    var Both: string:= '';
    var Neither: string:= '';
    for var T: Integer in [14, 20, 24, 28, 33, 35, 36, 37] do  // dl:ok large-magic-number@a9e8, magic-literal@a9e8 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    begin
      var JT: TJSONValue:= RulesRoot(Fx, ['--rules-dir', Rd, '--target-compiler', IntToStr(T)]);
      try
        var M: Boolean:= C4IsTrue(RuleRow(JT, 'is-not-operator'), 'target_active');
        var Cx: Boolean:= C4IsTrue(RuleRow(JT, 'zz-compat-twin'), 'target_active');
        if M and Cx then
          Both:= Both + IntToStr(T) + ' ';
        if not M and not Cx then
          Neither:= Neither + IntToStr(T) + ' ';
      finally
        JT.Free;
      end;
    end;
    FRec.Add('T6_never_both', Both = '', 'a modernize rule and its compat twin are both active at: ' + Both);
    FRec.Add('T6_one_active', Neither = '', 'neither of the pair is active at: ' + Neither);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TargetCompilerGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TargetCompilerGuardTest.H1TargetCompilerGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TargetCompilerGuardCheck', ['T1_tokens', 'T1_unknown', 'T2_auto', 'T2_unmapped', 'T2_nodproj', 'T3_rows', 'T3_columns', 'T3_root37', 'T3_active37', 'T3_at36', 'T3_pins', 'T4_positive', 'T4_silenced', 'T4_nonminimal18', 'T4_status36', 'T4_nostatus', 'T4_explicit37', 'T5_config', 'T5_profile', 'T5_cli', 'T5_badtoken', 'T6_off37', 'T6_on33', 'T6_json', 'T6_never_both', 'T6_one_active']);
  TDUnitX.RegisterTestFixture(TDLT2h1TargetCompilerGuardTest);

end.
