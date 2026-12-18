unit DLT.T3s9.V165Enumrules;

/// <summary>Twin of run_v165_enumrules.ps1 (1.65 lane ENUMRULES): the three hint rules enum-raw-literal, enum-explicit-values-no-rtti and const-group-enum, OFF by default, on tests\fixtures\v165\enumrules (EnumRules*.pas). A line that must report carries "// FIRE rule"; every other line must stay silent; the messages name the type / value / expression; the overlap control (enum-ordinal-cast still reports on its own shape); a plain run leaks none of the three; the catalogue lists them as hint, OFF; --enable turns one on without --rule.</summary>
/// <remarks>The runner's Check lines -> tests, 1:1 (ids = the runner's Check names; the FIRE ids come from the fixture folder, so a new FIRE line is a new test): per rule one "has N firing controls", one "fires FILE:LINE rule" per FIRE line, one "silent elsewhere", then the 3 message checks, the overlap control, the default-OFF check, the 3 catalogue checks and the --enable check. The runner lints every fixture file on its own (`lint FILE --db --config --rule`); every call is a SPAWNED engine (DLT.T3s1.Common TT3.Finds, stdout only). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_enumrules.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165EnumrulesTest = class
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
    procedure T1EnumrulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\enumrules';
  RULES: array[0..2] of string = ('enum-raw-literal', 'enum-explicit-values-no-rtti', 'const-group-enum');
  EXPECT: array[0..2] of Integer = (7, 3, 3);
  ID_E7 = 'E7 names the type, the first explicit value and RTTI';
  ID_CG = 'const-group-enum names the alias, the count and the range';
  ID_E6 = 'E6 quotes the offending expression';
  ID_ORD = 'positive control: Ord(AVerd) = 2 is enum-ordinal-cast territory and still reports there (E6 stays silent on it)';
  ID_OFF = 'no new rule fires without --rule / --enable (the plain run did report other rules)';
  ID_ENABLE = '--enable turns a rule on without --rule (enum-explicit-values-no-rtti: 3)';
  EXPLICIT_ENABLED = 3;

function RuleList: TArray<string>;
begin
  Result:= [RULES[0], RULES[1], RULES[2]];
end;

function IdControls(pI: Integer): string;
begin
  Result:= Format('%s has %d firing controls', [RULES[pI], EXPECT[pI]]);
end;

function IdSilent(pI: Integer): string;
begin
  Result:= RULES[pI] + ' is silent elsewhere (EnumRulesNeg near misses included)';
end;

function IdCatalog(pI: Integer): string;
begin
  Result:= 'rules lists ' + RULES[pI] + ' as a hint, OFF by default';
end;

/// <summary>The fixture sources of the scratch copy, in name order (the runner's Get-ChildItem -Filter *.pas).</summary>
function SourceFiles(const pSrc: string): TArray<string>;
begin
  Result:= TDirectory.GetFiles(pSrc, '*.pas');
  TArray.Sort<string>(Result);
end;

/// <summary>`lint FILE --db --config [extra]` over every fixture file, findings concatenated.</summary>
function LintEach(pFx: TC4Fx; const pSrc, pDb, pCfg: string; const pExtra: TArray<string>): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: string in SourceFiles(pSrc) do
  begin
    var A: TArray<string>:= ['lint', F, '--db', pDb, '--config', pCfg] + pExtra;
    Result:= Result + TT3.Finds(pFx, A);
  end;
end;

/// <summary>The first finding whose message matches a pattern.</summary>
function FirstMsg(const pAll: TArray<TTwinFind>; const pPattern: string; out pFound: TTwinFind): Boolean;
begin
  Result:= False;
  pFound:= Default(TTwinFind);
  for var F: TTwinFind in pAll do
    if C4Rx(F.Msg, pPattern) then
    begin
      pFound:= F;
      Exit(True);
    end;
end;

procedure TDLT3s9V165EnumrulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9enum');
  try
    var Src, Db, Cfg: string;
    TT9.PrepareSrc(Fx, FIXTURE_REL, Src, Db, Cfg);
    var All: array[0..2] of TArray<TTwinFind>;
    for var I: Integer:= 0 to High(RULES) do
    begin
      var Want: TArray<string>:= TT9.Fire(Src, RULES[I], False, False);
      All[I]:= LintEach(Fx, Src, Db, Cfg, ['--rule', RULES[I]]);
      var Got: TArray<string>:= TT9.Keys(All[I]);
      FRec.Add(IdControls(I), Length(Want) = EXPECT[I], Format('(%d)', [Length(Want)]));
      for var W: string in Want do
        FRec.Add('fires ' + W, TT9.Has(Got, W), '(got: ' + string.Join(', ', Got) + ')');
      var Extras: TArray<string>:= TT9.Extra(Got, Want);
      FRec.Add(IdSilent(I), Length(Extras) = 0, string.Join(', ', Extras));
    end;
    var M: TTwinFind;
    FRec.Add(ID_E7, FirstMsg(All[1], 'TTest', M) and C4Rx(M.Msg, 'Elem1 = -2') and C4Rx(M.Msg, 'RTTI') and (M.Severity = 'hint'), M.Msg);
    FRec.Add(ID_CG, FirstMsg(All[2], 'TInspLevel', M) and C4Rx(M.Msg, '4 consts') and C4Rx(M.Msg, '-1\.\.2'), M.Msg);
    FRec.Add(ID_E6, FirstMsg(All[0], 'Char\(AVerd\) = ''A''', M));
    var Ord: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', TPath.Combine(Src, 'EnumRulesNeg.pas'), '--db', Db, '--config', Cfg, '--rule', 'enum-ordinal-cast']);
    FRec.Add(ID_ORD, Length(Ord) >= 1, Format('(%d)', [Length(Ord)]));
    var Plain: TArray<TTwinFind>:= LintEach(Fx, Src, Db, Cfg, nil);
    var Leaked: Integer:= 0;
    for var F: TTwinFind in Plain do
      if TT9.Has(RuleList, F.Rule) then
        Inc(Leaked);
    FRec.Add(ID_OFF, (Leaked = 0) and (Length(Plain) > 0), Format('(%d findings, %d leaked)', [Length(Plain), Leaked]));
    for var I: Integer:= 0 to High(RULES) do
    begin
      var Cnt: Integer;
      var Cat, Sev, Raw: string;
      var En: Boolean;
      TT9.RuleRow(Fx, RULES[I], Cnt, Cat, Sev, En, Raw);
      FRec.Add(IdCatalog(I), (Cnt = 1) and (Sev = 'hint') and not En, Raw);
    end;
    var Enabled: TArray<TTwinFind>:= LintEach(Fx, Src, Db, Cfg, ['--enable', 'enum-explicit-values-no-rtti']);
    var EnCount: Integer:= 0;
    for var F: TTwinFind in Enabled do
      if F.Rule = 'enum-explicit-values-no-rtti' then
        Inc(EnCount);
    FRec.Add(ID_ENABLE, EnCount = EXPLICIT_ENABLED, Format('(%d)', [Length(Enabled)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165EnumrulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165EnumrulesTest.T1EnumrulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order, read from the fixture folder.</summary>
function Ids: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(RULES) do
  begin
    Result:= Result + [IdControls(I)];
    for var W: string in TT9.Fire(TDLPaths.Repo(FIXTURE_REL), RULES[I], False, False) do
      Result:= Result + ['fires ' + W];
    Result:= Result + [IdSilent(I)];
  end;
  Result:= Result + [ID_E7, ID_CG, ID_E6, ID_ORD, ID_OFF];
  for var I: Integer:= 0 to High(RULES) do
    Result:= Result + [IdCatalog(I)];
  Result:= Result + [ID_ENABLE];
end;

// Rule-fixture positive control (run_rule_fixture_positive_control.ps1 OwnRunner map): this twin owns the fixtures of these rules since its PS runner run_v165_enumrules.ps1 was retired (1.70 TESTCONVCD).
// positive-control: enum-raw-literal
// positive-control: enum-explicit-values-no-rtti
// positive-control: const-group-enum

initialization
  TC4Registry.Add('T1EnumrulesCheck', Ids);  // dl:ok heavy-initialization@07e6 -- REVIEWED 2026-12-06 DTEST3: the test ids are read from the fixture folder when the unit initialises (a small directory scan or one text file, no engine, no side effect), so a new FIRE / fixture line is a new test; same pattern as StoreTests in t3s8
  TDUnitX.RegisterTestFixture(TDLT3s9V165EnumrulesTest);

end.
