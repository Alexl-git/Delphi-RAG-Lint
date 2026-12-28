unit DLT.T2i1.OwnFilter;

/// <summary>A project lint-all drops the findings located in third-party code the project compiles (vendored folder names, manifest Library include folders, registry library paths, excludeRoots / exclude_paths), says how many and why (text, report file, a third-party-skipped JSON row), never drops the owner's own shared units, honours ownRoots / own_paths / vendored_folders, keeps --fix inside the own roots, says so about a malformed drag-lint-project.json, and counts only the files of --project on a shared index.</summary>
/// <remarks>Twin of tests\autotest\run_v154_OWNFILTER.ps1 (sections A-L, same check ids). Section L spawns pwsh on the product script tools\measure\capture_rule_baseline.ps1 with a fake .cmd engine (PWSH-ALLOW SUBJECT row). The registry-library seam is the environment variable DRAGLINT_TEST_BDS_REGISTRY, set around a run and cleared after. The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v154_OWNFILTER.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@7016 -- REVIEWED 2026-12-03 DTEST2i: one fixture class holding the whole sequential runner script (sections A-K)
  [Category('t2i1')]
  TDLT2i1OwnFilterTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDb: string;
    FCfg: string;
    FRep: string;
    FDecl: string;
    FRepo: string;
    FApp: string;
    FKeepJson: TObjectList<TJSONValue>;
    function Run(const pArgs: array of string): string;
    function LintAll(const pMore: array of string): string;
    function LintAll0: string;
    function Json(const pMore: array of string): TArray<TJSONObject>;
    function Hits(const pOut, pUnit: string): Integer;
    function OwnSrc(const pName: string): string;
    procedure W(const pRel, pBody: string);
    procedure Ck(const pId: string; pOk: Boolean; const pDetail: string = '');
    procedure SectionA;
    procedure SectionB;
    procedure SectionC;
    procedure SectionD;
    procedure SectionE;
    procedure SectionFG;
    procedure SectionH;
    procedure SectionI;
    procedure SectionJ;
    procedure SectionK;
    procedure SectionL;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure I1OwnFilterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T2i1.Common;

const
  UnitsAll: array[0..6] of string = ('UApp', 'UCommon', 'UTp', 'UTpIn', 'UVend', 'ULib', 'URegListed');
  TwoFindings = 2;
  NoEntry = -1;
  NoNumber = -2;
  RowsA = 13;
  RowsC = 8;
  RowsD = 15;
  RowsG = 9;
  RowsK = 5;
  RowsL = 3;
  CsvRule = 2;
  CsvCount = 3;
  SkippedFiles = 3;
  DroppedFindings = 6;
  RulePublic = 3;
  AUmlaut = $E4;
  RegVar = 'DRAGLINT_TEST_BDS_REGISTRY';
  FixArgs: array[0..4] of string = ('--fix', '--apply', '--no-compile-gate', '--rule', 'unused-local');

function CountOf(pDict: TDictionary<string, Integer>; const pKey: string; pDefault: Integer): Integer;
begin
  if not pDict.TryGetValue(pKey, Result) then
    Result:= pDefault;
end;

function TDLT2i1OwnFilterTest.OwnSrc(const pName: string): string;
begin
  Result:= 'unit ' + pName + ';'#10#10'interface'#10#10'procedure Do' + pName + ';'#10#10'implementation'#10#10'procedure Do' + pName +
    ';'#10'var'#10'  Idle: Integer;'#10'begin'#10'end;'#10#10'end.'#10;
end;

procedure TDLT2i1OwnFilterTest.W(const pRel, pBody: string);
begin
  FFx.Put(pRel, pBody);
end;

procedure TDLT2i1OwnFilterTest.Ck(const pId: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(pId, pOk, pDetail);
end;

function TDLT2i1OwnFilterTest.Run(const pArgs: array of string): string;
begin
  Result:= TT2i.Lf(TT2i.Eng(FFx, pArgs).Both);
end;

function TDLT2i1OwnFilterTest.LintAll(const pMore: array of string): string;
begin
  var A: TArray<string>:= ['lint-all', '--db', FDb, '--config', FCfg, '--output', FRep, '--quiet'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= Run(A);
end;

function TDLT2i1OwnFilterTest.LintAll0: string;
begin
  Result:= LintAll([]);
end;

function TDLT2i1OwnFilterTest.Json(const pMore: array of string): TArray<TJSONObject>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint-all', '--db', FDb, '--config', FCfg, '--quiet', '--json', '--notices-in-findings'];
  for var S: string in pMore do
    A:= A + [S];
  var Txt: string:= TT2i.Eng(FFx, A).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  if J is not TJSONArray then
  begin
    J.Free;
    Exit;
  end;
  FKeepJson.Add(J);
  for var V: TJSONValue in TJSONArray(J) do
    if V is TJSONObject then
      Result:= Result + [TJSONObject(V)];
end;

function TDLT2i1OwnFilterTest.Hits(const pOut, pUnit: string): Integer;
begin
  Result:= 0;
  for var L: string in pOut.Split([#10]) do
    if C4Rx(L, '\\' + pUnit + '\.pas:\d+:\d+\s+\[\w+\]\s+(unused-local|unused-public-symbol)') then
      Inc(Result);
end;

procedure TDLT2i1OwnFilterTest.SectionA;
begin
  var A: string:= LintAll0;
  Ck('A1', Hits(A, 'UApp') = TwoFindings, 'n=' + IntToStr(Hits(A, 'UApp')));
  Ck('A2', Hits(A, 'UCommon') = TwoFindings, 'n=' + IntToStr(Hits(A, 'UCommon')));
  Ck('A3', Hits(A, 'UTp') = 0, A);
  Ck('A4', Hits(A, 'UTpIn') = 0, A);
  Ck('A5', Hits(A, 'UVend') = TwoFindings, 'n=' + IntToStr(Hits(A, 'UVend')));
  Ck('A6', Hits(A, 'ULib') = 0, A);
  Ck('A7', C4Rx(A, 'third-party: 3 file\(s\) not scanned, 6 project-wide finding\(s\) dropped'), A);
  Ck('A8', C4Rx(A, 'vendored folder ''third_party'': 1 file\(s\), 2 finding\(s\)') and C4Rx(A, 'vendored folder ''thirdparty'': 1 file\(s\), 2 finding\(s\)') and
    C4Rx(A, 'library path .*\\lib: 1 file\(s\), 2 finding\(s\)'), A);
  Ck('A9', C4Rx(A, 'unused-public-symbol 3'), A);
  Ck('A10', C4Rx(A, 'lint-all: \d+ finding\(s\) .*; 3 third-party file\(s\) skipped'), A);
  Ck('A11', C4Rx(A, '--lint-third-party'), A);
  var Rt: string:= (if TFile.Exists(FRep) then TFile.ReadAllText(FRep) else '');
  Ck('A12', C4Rx(Rt, 'third-party: 3 file\(s\) not scanned') and C4Rx(Rt, 'vendored folder ''third_party'''), Rt);
  Ck('A13', C4Rx(A, 'NOTE: .*drag-lint-project\.json does not exist.*ARE linted'), A);
end;

procedure TDLT2i1OwnFilterTest.SectionB;
begin
  var A: string:= LintAll0;
  var B: string:= LintAll(['--lint-third-party']);
  for var U: string in UnitsAll do
    Ck('B1:' + U, Hits(B, U) = TwoFindings, 'n=' + IntToStr(Hits(B, U)));
  // the dropped count is what --lint-third-party then reports for those rules
  var Shown: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var L: string in B.Split([#10]) do
      if C4Rx(L, '\\(UTp|UTpIn|ULib)\.pas:\d+:\d+\s+\[\w+\]\s+(\S+):') then
      begin
        var R: string:= TT2i.RegexGroup(L, '\]\s+(\S+):');
        Shown.AddOrSetValue(R, CountOf(Shown, R, 0) + 1);
      end;
    var SaidTxt: string:= TT2i.RegexGroup(A, 'dropped by rule: ([^\r\n]+)');
    var Said: TArray<string>:= SaidTxt.Split([', ']);
    var Ok: Boolean:= SaidTxt <> '';
    for var S: string in Said do
    begin
      var P: Integer:= S.LastIndexOf(' ');
      if (P < 0) or (CountOf(Shown, S.Substring(0, P), NoEntry) <> StrToIntDef(S.Substring(P + 1), NoNumber)) then
        Ok:= False;
    end;
    Ck('B3', Ok, SaidTxt);
  finally
    Shown.Free;
  end;
  Ck('B2', not C4Rx(B, 'third-party: \d+ file'), B);
end;

procedure TDLT2i1OwnFilterTest.SectionC;
begin
  var Skipped: TArray<TJSONObject>:= nil;
  var Plain: TArray<TJSONObject>:= nil;
  for var O: TJSONObject in Json([]) do
    if C4Str(O, 'rule') = 'third-party-skipped' then
      Skipped:= Skipped + [O]
    else
      Plain:= Plain + [O];
  Ck('C1', Length(Skipped) = 1, 'n=' + IntToStr(Length(Skipped)));
  Ck('C2', (Length(Skipped) = 1) and (C4Int(Skipped[0], 'files_skipped') = SkippedFiles) and (C4Int(Skipped[0], 'findings_dropped') = DroppedFindings), (if Length(Skipped) = 1 then Skipped[0].ToString else 'no third-party-skipped row'));
  var Rs: string:= '';
  var Rules: TJSONObject:= nil;
  if Length(Skipped) = 1 then
  begin
    for var R: TJSONObject in C4Objs(Skipped[0], 'reasons') do
      Rs:= Rs + ';' + C4Str(R, 'reason') + '|' + IntToStr(C4Int(R, 'files')) + '|' + IntToStr(C4Int(R, 'findings')) + ';';
    if Skipped[0].GetValue('rules') is TJSONObject then
      Rules:= TJSONObject(Skipped[0].GetValue('rules'));
  end;
  Ck('C3', Rs.Contains(';vendored-folder|1|2;') and Rs.Contains(';library-path|1|2;'), Rs);
  Ck('C4', (Rules <> nil) and (C4Int(Rules, 'unused-public-symbol') = RulePublic), 'rules');
  var Bad: Integer:= 0;
  var Own: Integer:= 0;
  for var O: TJSONObject in Plain do
  begin
    if C4Rx(C4Str(O, 'file_path'), 'third_?party\\|repo\\lib\\') then
      Inc(Bad);
    if C4Rx(C4Str(O, 'file_path'), 'UCommon') then
      Inc(Own);
  end;
  Ck('C5', Bad = 0, 'findings in third-party code: ' + IntToStr(Bad));
  Ck('C6', Own >= TwoFindings, 'findings of own code: ' + IntToStr(Own));
  var Other: Integer:= 0;
  for var O: TJSONObject in Json(['--lint-third-party']) do
    if C4Str(O, 'rule') = 'third-party-skipped' then
      Inc(Other);
  Ck('C7', Other = 0, 'rows with --lint-third-party: ' + IntToStr(Other));
  var One: Integer:= 0;
  for var O: TJSONObject in Json(['--rule', 'unused-local']) do
    if (C4Str(O, 'rule') = 'third-party-skipped') and (C4Int(O, 'findings_dropped') = 0) and (C4Int(O, 'files_skipped') = SkippedFiles) then
      Inc(One);
  Ck('C8', One = 1, 'one-rule run rows: ' + IntToStr(One));
end;

procedure TDLT2i1OwnFilterTest.SectionD;
begin
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".."] }');
  var D: string:= LintAll0;
  Ck('D1', Hits(D, 'UTp') = 0, D);
  Ck('D2', Hits(D, 'ULib') = TwoFindings, 'n=' + IntToStr(Hits(D, 'ULib')));
  Ck('D3', Hits(D, 'UCommon') = TwoFindings, D);
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["..", "../third_party"] }');
  Ck('D4', Hits(LintAll0, 'UTp') = TwoFindings);
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["."] }');
  var D5: string:= LintAll0;
  Ck('D5', Hits(D5, 'UCommon') = 0, D5);
  Ck('D6', C4Rx(D5, 'outside the declared ownRoots: \d+ file\(s\)'), D5);
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "excludeRoots": ["../COMMON"] }');
  var D7: string:= LintAll0;
  Ck('D7', Hits(D7, 'UCommon') = 0, D7);
  Ck('D8', C4Rx(D7, 'excludeRoots .*COMMON: 1 file\(s\), 2 finding\(s\)'), D7);
  TFile.Delete(FDecl);
  W('lint.json', '{ "vendored_folders": ["vendor", "-thirdparty"] }');
  var D9: string:= LintAll0;
  Ck('D9', Hits(D9, 'UVend') = 0, D9);
  Ck('D10', Hits(D9, 'UTpIn') = TwoFindings, 'n=' + IntToStr(Hits(D9, 'UTpIn')));
  W('lint.json', '{ "own_paths": ["*\\third_party\\*", "*\\lib\\*"] }');
  var D11: string:= LintAll0;
  Ck('D11', Hits(D11, 'UTp') = TwoFindings, D11);
  Ck('D12', Hits(D11, 'ULib') = TwoFindings, D11);
  Ck('D13', Hits(D11, 'UTpIn') = 0, D11);
  W('lint.json', '{ "own_paths": ["*\\third_party\\*"], "exclude_paths": ["*\\third_party\\*"] }');
  var D14: string:= LintAll0;
  Ck('D14', Hits(D14, 'UTp') = 0, D14);
  Ck('D15', C4Rx(D14, 'exclude_paths: 1 file\(s\), 2 finding\(s\)'), D14);
  W('lint.json', '{}');
end;

{ A .dproj beside the .dpr: without one every file outside the folder of the .dpr is left out (2.10, area v300legacy). }
function DprojOf(const pName: string): string;
begin
  Result:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + pName + '.dpr</MainSource></PropertyGroup></Project>';
end;

procedure TDLT2i1OwnFilterTest.SectionE;
begin
  var E1: string:= 'third_party\mine';
  W(E1 + '\UMine.pas', OwnSrc('UMine'));
  W(E1 + '\Mine.dpr', 'program Mine;'#10#10'uses'#10'  UMine in ''UMine.pas'','#10'  UBeside in ''..\beside\UBeside.pas'';'#10#10'begin'#10'end.'#10);
  W(E1 + '\Mine.dproj', DprojOf('Mine'));
  W('third_party\beside\UBeside.pas', OwnSrc('UBeside'));
  var DbE: string:= FFx.P(E1 + '\_D-RAG\Mine.sqlite');
  Run(['index', '--project', FFx.P(E1 + '\Mine.dpr'), '--db', DbE]);
  var Eo: string:= Run(['lint-all', '--db', DbE, '--config', FCfg, '--output', FRep, '--quiet']);
  Ck('E1', Hits(Eo, 'UMine') = TwoFindings, Eo);
  Ck('E2', Hits(Eo, 'UBeside') = TwoFindings, Eo);
end;

procedure TDLT2i1OwnFilterTest.SectionFG;
begin
  for var F: string in [FRepo + '\third_party\UTp.pas', FRepo + '\lib\ULib.pas'] do
  begin
    var Fo: string:= Run(['lint', F, '--db', FDb, '--config', FCfg]);
    Ck('F1:' + TPath.GetFileName(F), Fo.Contains('unused-local'), Fo);
  end;
  var Common: string:= FRepo + '\COMMON\UCommon.pas';
  var Before: string:= TFile.ReadAllText(Common);
  var G: string:= LintAll(FixArgs);
  Ck('G1', (not G.Contains('UCommon.pas')) and G.Contains('outside the own roots (a --fix run'), G);
  Ck('G2', TFile.ReadAllText(Common) = Before, 'UCommon.pas changed');
  var AfterG: string:= TFile.ReadAllText(FApp + '\UApp.pas');
  Ck('G3', not AfterG.Contains('Idle: Integer'), AfterG);
  W('lint.json', '{ "own_paths": ["*\\COMMON\\*"] }');
  var G4: string:= LintAll(FixArgs);
  Ck('G4', TFile.ReadAllText(Common) = Before, G4);
  Ck('G5', Hits(LintAll0, 'UCommon') = TwoFindings);
  W('lint.json', '{}');
  var G6: string:= LintAll(['--lint-third-party', '--fix', '--apply', '--no-compile-gate', '--rule', 'unused-local']);
  Ck('G6', TFile.ReadAllText(Common) = Before, G6);
  Ck('G7', G6.Contains('outside the own roots (a --fix run'), G6);
  Ck('G8', TFile.ReadAllText(FRepo + '\third_party\UTp.pas').Contains('Idle: Integer'), G6);
  Ck('G9', Hits(LintAll(['--lint-third-party']), 'UCommon') = TwoFindings);
end;

procedure TDLT2i1OwnFilterTest.SectionH;
begin
  // a project of its own: UReg comes in over the .dproj search path (unlisted), URegListed is listed
  var App2: string:= FRepo + '\app2';
  W('repo\app2\Reg.dpr', 'program Reg;'#10#10'uses'#10'  UReg,'#10'  URegListed in ''..\reglib\URegListed.pas'';'#10#10'begin'#10'end.'#10);
  W('repo\app2\Reg.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Reg.dpr</MainSource>' +
    '<DCC_UnitSearchPath>..\reglib</DCC_UnitSearchPath></PropertyGroup><ItemGroup><DelphiCompile Include="Reg.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="..\reglib\URegListed.pas"/></ItemGroup></Project>');
  FDb:= FFx.P('repo\app2\_D-RAG\Reg.sqlite');
  var Wi: string:= Run(['index', '--project', App2 + '\Reg.dproj', '--db', FDb]);
  Ck('H0', Hits(LintAll(['--lint-third-party']), 'UReg') = TwoFindings, Wi);
  Ck('H1', Hits(LintAll0, 'UReg') = TwoFindings);
  var RegFix: string:= FFx.P('bds.json');
  W('bds.json', TT2i.RegistryJson(FRepo + '\reglib'));
  TT2i.SetEnv(RegVar, RegFix);
  var H: string;
  try
    H := LintAll0;
  finally
    TT2i.SetEnv(RegVar, '');
  end;
  Ck('H2', (Hits(H, 'UReg') = 0) and C4Rx(H, 'library path .*reglib: 1 file'), H);
  Ck('H3', Hits(H, 'URegListed') = TwoFindings, 'n=' + IntToStr(Hits(H, 'URegListed')));
  Ck('H5', C4Rx(H, 'RegInc\.inc:\d+:\d+\s+\[\w+\]\s+unused-local'), H);
  W('bds.json', TT2i.RegistryJson(FRepo));
  TT2i.SetEnv(RegVar, RegFix);
  var H2: string;
  try
    H2 := LintAll0;
  finally
    TT2i.SetEnv(RegVar, '');
  end;
  Ck('H4', Hits(H2, 'UReg') = TwoFindings, H2);
end;

procedure TDLT2i1OwnFilterTest.SectionI;
begin
  FDb:= FFx.P('repo\app\_D-RAG\App.sqlite');
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": [ ".." ');
  var I1: string:= LintAll0;
  Ck('I1', C4Rx(I1, 'drag-lint-project\.json .*malformed|malformed .*drag-lint-project\.json'), I1);
  Ck('I2', C4Rx(I1, 'defaulted to the project folder'), I1);
  var Rows: TArray<TJSONObject>:= nil;
  for var O: TJSONObject in Json([]) do
    if C4Str(O, 'rule') = 'own-roots-malformed' then
      Rows:= Rows + [O];
  Ck('I3', Length(Rows) = 1, 'n=' + IntToStr(Length(Rows)));
  Ck('I4', (Length(Rows) = 1) and (C4Str(Rows[0], 'severity') = 'info') and C4Str(Rows[0], 'file_path').EndsWith('drag-lint-project.json', True) and (C4Str(Rows[0], 'message') <> ''), 'row');
  W('repo\app\_D-RAG\drag-lint-project.json', '["a"]');
  Ck('I5', C4Rx(LintAll0, 'defaulted to the project folder'));
  W('repo\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".."] }');
  var Ic: string:= LintAll0;
  var Mal: Integer:= 0;
  for var O: TJSONObject in Json([]) do
    if C4Str(O, 'rule') = 'own-roots-malformed' then
      Inc(Mal);
  Ck('I6', (not C4Rx(Ic, 'malformed')) and (Mal = 0), Ic);
  TT2i.WriteUtf8(FDecl, '{ "excludeRoots": ["../COMMON"] }', True);
  var Ib: string:= LintAll0;
  Ck('I8', not C4Rx(Ib, 'malformed'), Ib);
  Ck('I9', C4Rx(Ib, 'excludeRoots .*COMMON: 1 file'), Ib);
  TFile.Delete(FDecl);
  Ck('I7', not C4Rx(LintAll0, 'malformed'));
end;

procedure TDLT2i1OwnFilterTest.SectionJ;
begin
  var Nm: string:= 'UReg' + Char(AUmlaut) + 'b';
  var App3: string:= FRepo + '\app3';
  TT2i.WriteUtf8(FRepo + '\reglib\' + Nm + '.pas', OwnSrc(Nm).Replace(#10, #13#10), True);
  var JRe: string:= 'UReg.{1,8}b\.pas:\d+:\d+\s+\[\w+\]\s+unused-local';
  for var Bom: Boolean in [True, False] do
  begin
    var Tag: string:= (if Bom then 'bom' else 'nobom');
    if TDirectory.Exists(App3) then
      TDirectory.Delete(App3, True);
    TDirectory.CreateDirectory(App3);
    TT2i.WriteUtf8(App3 + '\Uni.dpr', 'program Uni;'#13#10#13#10'uses'#13#10'  ' + Nm + ' in ''..\reglib\' + Nm + '.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10, Bom);
    W('repo\app3\Uni.dproj', DprojOf('Uni'));
    FDb:= App3 + '\_D-RAG\Uni.sqlite';
    var Ji: string:= Run(['index', '--project', App3 + '\Uni.dpr', '--db', FDb]);
    var Lib: string:= FFx.P('bds.json');
    W('bds.json', TT2i.RegistryJson(FRepo + '\reglib'));
    var CtlJ: string:= LintAll0;
    TT2i.SetEnv(RegVar, Lib);
    var J: string;
    try
      J := LintAll0;
    finally
      TT2i.SetEnv(RegVar, '');
    end;
    Ck('J1:' + Tag, C4Rx(CtlJ, JRe), Ji + ' ' + CtlJ);
    Ck('J2:' + Tag, C4Rx(J, JRe), J);
  end;
end;

procedure TDLT2i1OwnFilterTest.SectionK;
begin
  var Shared: string:= FFx.P('shared');
  W('shared\one\UOne.pas', OwnSrc('UOne'));
  W('shared\third_party\UVendored.pas', OwnSrc('UVendored'));
  W('shared\one\One.dpr', 'program One;'#10#10'uses'#10'  UOne in ''UOne.pas'';'#10#10'begin'#10'end.'#10);
  W('shared\two\UTwo.pas', OwnSrc('UTwo'));
  W('shared\two\Two.dpr', 'program Two;'#10#10'uses'#10'  UTwo in ''UTwo.pas'','#10'  UVendored in ''..\third_party\UVendored.pas'';'#10#10'begin'#10'end.'#10);
  W('shared\two\Two.dproj', DprojOf('Two'));
  FDb:= FFx.P('sharedidx\All.sqlite');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FDb));
  var Ki: string:= Run(['index', Shared, '--db', FDb]);
  var K1: string:= LintAll(['--project', Shared + '\one\One.dpr']);
  Ck('K1', Hits(K1, 'UOne') = TwoFindings, Ki + ' ' + K1);
  Ck('K2', (not C4Rx(K1, 'third-party: ')) and (not C4Rx(K1, 'third-party file\(s\) skipped')) and (not C4Rx(K1, 'own roots skipped')), K1);
  var K2: string:= LintAll(['--project', Shared + '\two\Two.dpr']);
  Ck('K3', C4Rx(K2, 'third-party: 1 file\(s\) not scanned, 1 project-wide finding\(s\) dropped|third-party: 1 file\(s\) not scanned, 2 project-wide finding\(s\) dropped'), K2);
  W('lint.json', '{ "exclude_paths": ["*\\two\\*", "*\\third_party\\*"] }');
  var K4: string:= LintAll(['--project', Shared + '\one\One.dpr']);
  Ck('K4', (not C4Rx(K4, 'skipped by exclude_paths')) and (not C4Rx(K4, 'exclude_paths: \d+ file')), K4);
  Ck('K5', C4Rx(LintAll(['--project', Shared + '\two\Two.dpr']), '2 file\(s\) skipped by exclude_paths|3 file\(s\) skipped by exclude_paths'));
  W('lint.json', '{}');
end;

procedure TDLT2i1OwnFilterTest.SectionL;
begin
  // capture_rule_baseline.ps1 counts findings, not note rows: a fake engine (a .cmd) answers lint-all with one finding and two note rows
  var Fake: string:= FFx.P('fake-engine.cmd');
  TFile.WriteAllText(Fake, '@echo off'#13#10'if "%~1"=="lint-all" goto la'#13#10'if "%~1"=="sql" goto sq'#13#10'echo []'#13#10'exit /b 0'#13#10':sq'#13#10'echo v=1;schema=1'#13#10'exit /b 0'#13#10':la'#13#10 +
    'echo [{"rule":"unused-local","severity":"warning","file_path":"C:\\x.pas","start_line":3},{"rule":"third-party-skipped","severity":"info","file_path":"C:\\x","start_line":0},{"rule":"own-roots-malformed","severity":"info","file_path":"C:\\x","start_line":0}]'#13#10, TEncoding.ASCII);
  var CapOut: string:= FFx.P('cap');
  W('fake.sqlite', 'x');
  var Cap: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\measure\capture_rule_baseline.ps1'), '-Tag', 'before', '-Exe', Fake, '-OutDir', CapOut, '-CorpusDb', FFx.P('fake.sqlite')], FFx.Work);
  var Csv: string:= CapOut + '\rule_counts_before.csv';
  var Rows: TArray<string>:= [];
  if TFile.Exists(Csv) then
    Rows:= TFile.ReadAllText(Csv).Replace('"', '').Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty);
  var Ctl: Boolean:= False;
  var Tot: Boolean:= False;
  var Notes: Boolean:= False;
  // the CSV columns: corpus,pass,rule,count,fingerprint
  for var R: string in Rows do
  begin
    var F: TArray<string>:= R.Split([',']);
    if Length(F) < CsvCount + 1 then
      Continue;
    Ctl:= Ctl or ((F[CsvRule] = 'unused-local') and (F[CsvCount] = '1'));
    Tot:= Tot or ((F[CsvRule] = '__TOTAL__') and (F[CsvCount] = '1'));
    Notes:= Notes or (F[CsvRule] = 'third-party-skipped') or (F[CsvRule] = 'own-roots-malformed');
  end;
  var Det: string:= Cap.Both + ' ' + string.Join(' | ', Rows);
  Ck('L1', Ctl, Det);
  Ck('L2', (Length(Rows) > 0) and (not Notes), Det);
  Ck('L3', Tot, Det);
end;
procedure TDLT2i1OwnFilterTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FKeepJson:= TObjectList<TJSONValue>.Create(True);
  FFx:= TC4Fx.Create('t2iown');
  try
    FRepo:= FFx.P('repo');
    FApp:= FRepo + '\app';
    W('repo\app\UApp.pas', OwnSrc('UApp'));
    W('repo\COMMON\UCommon.pas', OwnSrc('UCommon'));
    W('repo\third_party\UTp.pas', OwnSrc('UTp'));
    W('repo\app\thirdparty\UTpIn.pas', OwnSrc('UTpIn'));
    W('repo\app\vendor\UVend.pas', OwnSrc('UVend'));
    W('repo\lib\ULib.pas', OwnSrc('ULib'));
    W('repo\reglib\UReg.pas', OwnSrc('UReg'));
    // the include beside a listed unit carries its own unused local
    W('repo\reglib\RegInc.inc', 'procedure IncludedDead;'#10'var'#10'  IdleInInc: Integer;'#10'begin'#10'end;'#10);
    W('repo\reglib\URegListed.pas', OwnSrc('URegListed').Replace('implementation'#10, 'implementation'#10#10'{$I RegInc.inc}'#10));
    W('repo\app\App.dpr', 'program App;'#10'uses'#10'  UApp in ''UApp.pas'','#10'  UCommon in ''..\COMMON\UCommon.pas'','#10'  UTp in ''..\third_party\UTp.pas'','#10 +
      '  UTpIn in ''thirdparty\UTpIn.pas'','#10'  UVend in ''vendor\UVend.pas'','#10'  ULib in ''..\lib\ULib.pas'','#10'  URegListed in ''..\reglib\URegListed.pas'';'#10'begin'#10'end.'#10);
    W('repo\app\App.dproj', DprojOf('App'));
    FDb:= FFx.P('repo\app\_D-RAG\App.sqlite');
    FDecl:= FFx.P('repo\app\_D-RAG\drag-lint-project.json');
    FCfg:= FFx.P('lint.json');
    FRep:= FFx.P('rep.txt');
    W('lint.json', '{}');
    W('.drag-lint.json', '{ "indexes": { "sections": [ { "name": "Library", "source": "registry-libraries", "platforms": ["Win64"], "include": ["repo\\lib"] } ] } }');
    var Idx: string:= Run(['index', '--project', FApp + '\App.dpr', '--db', FDb]);
    FRec.Add('index', TFile.Exists(FDb), 'no index: ' + Idx);
    SectionA;
    SectionB;
    SectionC;
    SectionD;
    SectionE;
    FDb:= FFx.P('repo\app\_D-RAG\App.sqlite');
    SectionFG;
    SectionH;
    SectionI;
    SectionJ;
    SectionK;
    SectionL;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT2i1OwnFilterTest.TearDownFixture;
begin
  FKeepJson.Free;
  FRec.Free;
end;

procedure TDLT2i1OwnFilterTest.I1OwnFilterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function OwnIds: TArray<string>;
begin
  Result:= ['index'];
  for var N: Integer:= 1 to RowsA do
    Result:= Result + ['A' + IntToStr(N)];
  for var U: string in UnitsAll do
    Result:= Result + ['B1:' + U];
  Result:= Result + ['B3', 'B2'];
  for var N: Integer:= 1 to RowsC do
    Result:= Result + ['C' + IntToStr(N)];
  for var N: Integer:= 1 to RowsD do
    Result:= Result + ['D' + IntToStr(N)];
  Result:= Result + ['E1', 'E2', 'F1:UTp.pas', 'F1:ULib.pas'];
  for var N: Integer:= 1 to RowsG do
    Result:= Result + ['G' + IntToStr(N)];
  Result:= Result + ['H0', 'H1', 'H2', 'H3', 'H5', 'H4', 'I1', 'I2', 'I3', 'I4', 'I5', 'I6', 'I8', 'I9', 'I7', 'J1:bom', 'J2:bom', 'J1:nobom', 'J2:nobom'];
  for var N: Integer:= 1 to RowsK do
    Result:= Result + ['K' + IntToStr(N)];
  for var N: Integer:= 1 to RowsL do
    Result:= Result + ['L' + IntToStr(N)];
end;

initialization
  TC4Registry.Add('I1OwnFilterCheck', OwnIds);
  TDUnitX.RegisterTestFixture(TDLT2i1OwnFilterTest);

end.
