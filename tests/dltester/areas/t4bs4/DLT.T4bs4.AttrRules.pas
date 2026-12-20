unit DLT.T4bs4.AttrRules;

/// <summary>Twin of run_v152_BK-ATTRRULES.ps1: BK-ATTRRULES: debug-display-placeholder (OFF by default) and member-could-be-private fire on the (+) lines and stay silent on the (-) lines of the attributed fixtures, lint and lint-all agree, and --disable silences the rule.</summary>
/// <remarks>Same 22 checks as the runner (one test per Check line). The marker lines are read from the copied fixture at run time as the runner does ({ (+) } / { (-) } line endings); the engine is the lane engine (the runner defaults to dll-win64, the DTEST4B runs pass -Exe). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_BK-ATTRRULES.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4AttrRulesTest = class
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
    procedure T1AttrRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

function Markers(const pPath: string; pPlus: Boolean): TArray<Integer>;  // dl:ok boolean-flag-parameter@c277 -- REVIEWED 2026-12-06 DTEST4B: helper mirrors the runner switch (-AllRules / plus-minus marker); a split adds nothing
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Lines) do
    if pPlus and TRegEx.IsMatch(Lines[I], '\{ \(\+\) \}\s*$') then
      Result:= Result + [I + 1]
    else if (not pPlus) and TRegEx.IsMatch(Lines[I], '\{ \(-\) \}\s*$') then
      Result:= Result + [I + 1];
end;

function HasLine(const pAll: TArray<TS4Find>; const pName: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TS4Find in TT4s.InFile(pAll, pName) do
    if F.Line = pLine then
      Result:= True;
end;

function LinesOf(const pAll: TArray<TS4Find>; const pName: string): string;
begin
  var L: TArray<Integer>:= nil;
  for var F: TS4Find in TT4s.InFile(pAll, pName) do
    L:= L + [F.Line];
  TArray.Sort<Integer>(L);
  Result:= '';
  for var N: Integer in L do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

procedure TDLT4bs4AttrRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4atr');
  try
    TT4s.CopyTop(Fx, 'tests\autotest\fixtures\v152-BK-ATTRRULES', 'a');
    var Db: string:= Fx.P('a.sqlite');
    FRec.Add('fixture folder indexed', (TT3.Go(Fx, ['index', Fx.P('a'), '--db', Db]).ExitCode = 0) and TFile.Exists(Db));
    var Rule: string:= 'debug-display-placeholder';
    var Row: Integer:= 0;
    var Enabled: Boolean:= True;
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    try
      var Rs: TJSONValue:= (if Cat = nil then nil else Cat.FindValue('rules'));
      if Rs is TJSONArray then
        for var E: TJSONValue in TJSONArray(Rs) do
          if E.GetValue<string>('id', '') = Rule then
          begin
            Inc(Row);
            Enabled:= E.GetValue<Boolean>('default_enabled', True);
          end;
    finally
      Cat.Free;
    end;
    FRec.Add(Rule + ' is a catalog row', Row = 1);
    FRec.Add(Rule + ' is OFF by default', (Row = 1) and not Enabled);
    var Disp: string:= Fx.P('a\UDisplay.pas');
    var Plus: TArray<Integer>:= Markers(Disp, True);
    var Minus: TArray<Integer>:= Markers(Disp, False);
    FRec.Add('fixture carries (+) and (-) markers', (Length(Plus) >= 3) and (Length(Minus) >= 3));  // dl:ok magic-literal@165b -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var One: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Disp, '--db', Db, '--rule', Rule, '--json']).StdOut, Rule);
    var G: string:= LinesOf(One, 'UDisplay.pas');
    for var L: Integer in Plus do
      FRec.Add('lint: ' + Rule + ' fires at line ' + IntToStr(L), HasLine(One, 'UDisplay.pas', L), 'got: ' + G);
    for var L: Integer in Minus do
      FRec.Add('lint: ' + Rule + ' silent at line ' + IntToStr(L), not HasLine(One, 'UDisplay.pas', L), 'got: ' + G);
    var Msg: Integer:= 0;
    for var F: TS4Find in One do
      if (F.Rule = Rule) and TT4s.Rx(F.Msg, '\{Nmae\}') and TT4s.Rx(F.Msg, 'TTypo') then
        Inc(Msg);
    FRec.Add('message names the placeholder and the type', Msg = 1);
    var All: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint-all', '--db', Db, '--rule', Rule, '--json']).StdOut, Rule);
    FRec.Add('lint-all reports the same lines', LinesOf(All, 'UDisplay.pas') = G, 'lint-all ' + LinesOf(All, 'UDisplay.pas') + ' lint ' + G);
    var Def: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Disp, '--db', Db, '--json']).StdOut, Rule);
    FRec.Add('default OFF: no ' + Rule + ' finding without --rule', Length(Def) = 0);
    var Dis: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Disp, '--db', Db, '--rule', Rule, '--disable', Rule, '--json']).StdOut, Rule);
    FRec.Add('control: --disable ' + Rule + ' silences it', Length(Dis) = 0);
    Rule:= 'member-could-be-private';
    var Pf: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint-all', '--db', Db, '--rule', Rule, '--json']).StdOut, Rule);
    var Priv: string:= Fx.P('a\UPriv.pas');
    var PG: string:= LinesOf(Pf, 'UPriv.pas');
    for var L: Integer in Markers(Priv, True) do
      FRec.Add('UPriv: ' + Rule + ' fires at line ' + IntToStr(L), HasLine(Pf, 'UPriv.pas', L), 'got: ' + PG);
    for var L: Integer in Markers(Priv, False) do
      FRec.Add('UPriv: ' + Rule + ' silent at attributed line ' + IntToStr(L), not HasLine(Pf, 'UPriv.pas', L), 'got: ' + PG);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4AttrRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4AttrRulesTest.T1AttrRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: debug-display-placeholder

initialization
  TC4Registry.Add('T1AttrRulesCheck', ['fixture folder indexed',
    'debug-display-placeholder is a catalog row',
    'debug-display-placeholder is OFF by default',
    'fixture carries (+) and (-) markers',
    'lint: debug-display-placeholder fires at line 26',
    'lint: debug-display-placeholder fires at line 36',
    'lint: debug-display-placeholder fires at line 44',
    'lint: debug-display-placeholder fires at line 53',
    'lint: debug-display-placeholder silent at line 19',
    'lint: debug-display-placeholder silent at line 32',
    'lint: debug-display-placeholder silent at line 40',
    'lint: debug-display-placeholder silent at line 49',
    'lint: debug-display-placeholder silent at line 57',
    'message names the placeholder and the type',
    'lint-all reports the same lines',
    'default OFF: no debug-display-placeholder finding without --rule',
    'control: --disable debug-display-placeholder silences it',
    'UPriv: member-could-be-private fires at line 25',
    'UPriv: member-could-be-private fires at line 26',
    'UPriv: member-could-be-private fires at line 28',
    'UPriv: member-could-be-private silent at attributed line 21',
    'UPriv: member-could-be-private silent at attributed line 24']);
  TDUnitX.RegisterTestFixture(TDLT4bs4AttrRulesTest);

end.