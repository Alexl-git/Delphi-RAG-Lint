unit DLT.T4fs19.Rcp;

/// <summary>Twin of run_v167_RCP.ps1 (lane RC-P, 1.67, PLAN-RULES-167 Part 3 PRO-GAPS): the four .scm rules type-name-suffix, inline-declaration-explicit-type, explicit-bitwise-not and cast-before-free ship OFF by default, report exactly the FIRE lines of their fixture with the fixture's config, report nothing without it, stay silent on the near rules' FIRE lines (overlap K1), and cast-before-free also holds in lint-all on an indexed copy of the fixture.</summary>
/// <remarks>Twin of run_v167_RCP.ps1, check for check, 25 checks: per rule A (rules --json lists it, default_enabled=false), B x2 (fixture has FIRE lines; reports exactly them), C (OFF by default), D per near rule (all ids enabled), and for cast-before-free E (fixture copy indexed; STEP-0 lint-all per near rule; FIRE and FIRE-DB lines). Fixtures tests\lint\&lt;rule&gt;.pas and .config.json are read from the tree; every lint runs on a scratch copy of the fixture; the engine is SPAWNED with --rules-dir the tree's rules\ (the runner's default -RulesDir). "// FIRE" and "// FIRE-DB" are read by the runner's regular expressions. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCP.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19RcpTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19RcpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>A rule of the runner's $Near table with its near rules.</summary>
  TRcpRule = record
    /// <summary>The rule id.</summary>
    Id: string;
    /// <summary>The near rules whose silence on a FIRE line is the overlap proof.</summary>
    Near: TArray<string>;
  end;

const
  Rules: array[0..3] of TRcpRule = (
    (Id: 'type-name-suffix'; Near: ['type-name-prefix']),
    (Id: 'inline-declaration-explicit-type'; Near: []),
    (Id: 'explicit-bitwise-not'; Near: []),
    (Id: 'cast-before-free'; Near: ['redundant-cast', 'unsafe-typecast-without-is', 'upcast-then-downcast']));

/// <summary>The runner's Lines-Of: the distinct start lines of one rule, ascending.</summary>
function LinesOf(const pFindings: TArray<TTwinFind>; const pRule: string): TArray<Integer>;
begin
  var Seen: TList<Integer>:= TList<Integer>.Create;
  try
    for var F: TTwinFind in pFindings do
      if SameText(F.Rule, pRule) and not Seen.Contains(F.Line) then
        Seen.Add(F.Line);
    Seen.Sort;
    Result:= Seen.ToArray;
  finally
    Seen.Free;
  end;
end;

/// <summary>The runner's Fire-Lines: lines of a file carrying "// FIRE" (plain) or "// FIRE" / "// FIRE-DB" (WithDb).</summary>
function FireLines(const pPath: string; pWithDb: Boolean): TArray<Integer>;
begin
  Result:= nil;
  var Rx: string:= (if pWithDb then '//\s*FIRE(-DB)?\b' else '//\s*FIRE(?!-)\b');
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.UTF8);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], Rx, [roIgnoreCase]) then
      Result:= Result + [I + 1];
end;

/// <summary>The runner's `-join ','`.</summary>
function Joined(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

/// <summary>Whether a line is in a list.</summary>
function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= TT3.Has(pLines, pLine);
end;

/// <summary>The lines of pLines that are also FIRE lines (the runner's `$nl | Where-Object { $want -contains $_ }`).</summary>
function OnFire(const pLines, pWant: TArray<Integer>): TArray<Integer>;
begin
  Result:= nil;
  for var L: Integer in pLines do
    if Has(pWant, L) then
      Result:= Result + [L];
end;

/// <summary>[bool] of the runner's `$row[0].default_enabled` (a missing member is $false).</summary>
function Truthy(pRow: TJSONValue): Boolean;
begin
  var V: TJSONValue:= pRow.FindValue('default_enabled');
  if (V = nil) or (V is TJSONNull) then
    Exit(False);
  if V is TJSONBool then
    Exit(TJSONBool(V).AsBoolean);
  if V is TJSONNumber then
    Exit(TJSONNumber(V).AsDouble <> 0);
  Result:= V.Value <> '';
end;

procedure TDLT4fs19RcpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19rcp');
  var Cat: TJSONValue:= nil;
  try
    var RulesDir: string:= TDLPaths.Repo('rules');
    var LintDir: string:= TDLPaths.Repo('tests\lint');
    Cat:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json', '--rules-dir', RulesDir]).StdOut);
    var CatRows: TJSONArray:= nil;
    if Cat is TJSONObject then
      CatRows:= TJSONObject(Cat).FindValue('rules') as TJSONArray
    else if Cat is TJSONArray then
      CatRows:= TJSONArray(Cat);
    var AllIds: string:= '';
    if CatRows <> nil then
      for var Row: TJSONValue in CatRows do
        if C4Str(Row, 'id') <> '' then
          AllIds:= AllIds + (if AllIds = '' then '' else ',') + C4Str(Row, 'id');

    for var R: TRcpRule in Rules do
    begin
      var Rule: string:= R.Id;
      var Cfg: string:= LintDir + '\' + Rule + '.config.json';
      var Pas: string:= Fx.P(Rule + '\' + Rule + '.pas');
      TDirectory.CreateDirectory(Fx.P(Rule));
      TFile.Copy(LintDir + '\' + Rule + '.pas', Pas, True);
      var Want: TArray<Integer>:= FireLines(Pas, False);

      var Hits: Integer:= 0;
      var First: TJSONValue:= nil;
      if CatRows <> nil then
        for var Row: TJSONValue in CatRows do
          if SameText(C4Str(Row, 'id'), Rule) then
          begin
            Inc(Hits);
            if First = nil then
              First:= Row;
          end;
      FRec.Add(Rule + ' A rules --json lists it, default_enabled=false', (Hits = 1) and not Truthy(First), (if First = nil then '' else First.ToJSON));

      var Got: TArray<Integer>:= LinesOf(TT3.Finds(Fx, ['lint', Pas, '--rules-dir', RulesDir, '--config', Cfg]), Rule);
      FRec.Add(Rule + ' B fixture has FIRE lines', Length(Want) > 0);
      FRec.Add(Rule + ' B reports exactly the FIRE lines (*)', Joined(Got) = Joined(Want), 'want: ' + Joined(Want) + ' got: ' + Joined(Got));

      var Off: TArray<Integer>:= LinesOf(TT3.Finds(Fx, ['lint', Pas, '--rules-dir', RulesDir]), Rule);
      FRec.Add(Rule + ' C OFF by default: nothing without --enable', Length(Off) = 0, 'got: ' + Joined(Off));

      if Length(R.Near) > 0 then
      begin
        var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Pas, '--rules-dir', RulesDir, '--enable', AllIds]);
        for var Nr: string in R.Near do
          FRec.Add(Rule + ' D near rule ' + Nr + ' silent on every FIRE line (all ids enabled)', Length(OnFire(LinesOf(All, Nr), Want)) = 0,
            'fires on: ' + Joined(OnFire(LinesOf(All, Nr), Want)));
      end;

      if Rule = 'cast-before-free' then
      begin
        var Db: string:= Fx.P(Rule + '\p.sqlite');
        var Rc: Integer:= TT3.Go(Fx, ['index', Fx.P(Rule), '--db', Db, '--library-db', 'none']).ExitCode;
        FRec.Add(Rule + ' E fixture copy indexed (exit *)', (Rc = 0) and TFile.Exists(Db), 'exit ' + IntToStr(Rc));
        var NrList: string:= string.Join(',', R.Near);
        var La: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--rules-dir', RulesDir, '--enable', NrList + ',' + Rule]);
        for var Nr: string in R.Near do
          FRec.Add(Rule + ' E STEP-0 lint-all: ' + Nr + ' silent on every FIRE line', Length(OnFire(LinesOf(La, Nr), Want)) = 0, 'fires on: ' + Joined(OnFire(LinesOf(La, Nr), Want)));
        var WantDb: TArray<Integer>:= FireLines(Pas, True);
        var Mine: TArray<Integer>:= LinesOf(La, Rule);
        FRec.Add(Rule + ' E lint-all reports the FIRE and FIRE-DB lines (*)', Joined(Mine) = Joined(WantDb), 'want: ' + Joined(WantDb) + ' got: ' + Joined(Mine));
      end;
    end;
  finally
    Cat.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19RcpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19RcpTest.T1S19RcpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= nil;
  for var R: TRcpRule in Rules do
  begin
    Ids:= Ids + [R.Id + ' A rules --json lists it, default_enabled=false', R.Id + ' B fixture has FIRE lines', R.Id + ' B reports exactly the FIRE lines (*)',
      R.Id + ' C OFF by default: nothing without --enable'];
    for var Nr: string in R.Near do
      Ids:= Ids + [R.Id + ' D near rule ' + Nr + ' silent on every FIRE line (all ids enabled)'];
    if R.Id = 'cast-before-free' then
    begin
      Ids:= Ids + [R.Id + ' E fixture copy indexed (exit *)'];
      for var Nr: string in R.Near do
        Ids:= Ids + [R.Id + ' E STEP-0 lint-all: ' + Nr + ' silent on every FIRE line'];
      Ids:= Ids + [R.Id + ' E lint-all reports the FIRE and FIRE-DB lines (*)'];
    end;
  end;
  TC4Registry.Add('T1S19RcpCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs19RcpTest);

end.
