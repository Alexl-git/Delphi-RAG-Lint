unit DLT.T4ds4.RuleFixturePositiveControl;

/// <summary>Twin of run_rule_fixture_positive_control.ps1: A6: every rule of `rules --json` has a tests\lint fixture with >= 1 hit and >= 1 non-hit directive (or an own runner holding a positive-control marker), or is allowlisted; the allowlist only shrinks (P4), names real rules (P5), every mapped own-runner exists / names its id / carries the marker and names a real rule (P6); fake-id and missing-runner / missing-marker controls prove the predicates can fail.</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1 (ids = the runner Check names). The Allowlist (85 ids) and OwnRunner map (195 pairs) are data copied at twin time from the runner by its own AST into fixtures\fpc_allowlist.txt / fpc_ownrunner.txt (the runner keeps its copy until retired; the two lists evolve together). Pending is empty as in the runner. One spawned `rules --json --rules-dir`; the rest is file reads of this tree. The marker-less control points at the twin fixture fpc_allowlist.txt (names the id, no marker line), so it stays meaningful when the runner is retired. Category t4ds4. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rule_fixture_positive_control.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4RuleFixturePositiveControlTest = class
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
    procedure T1FixtureCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..11] of string = (
    'P0 CONTROL: rule catalogue parsed',
    'P0 CONTROL: fixtures parsed',
    'P1 POSITIVE CONTROL: a fake id without a fixture is rejected',
    'P1 POSITIVE CONTROL: a fake id is neither allowlisted nor pending',
    'P2 POSITIVE CONTROL: the loop flags a fake catalogue id',
    'P3 every rule has a fixture with >= 1 hit and >= 1 non-hit (or is allowlisted/pending)',
    'P4 no allowlisted id has a fixture any more (the list only shrinks)',
    'P5 every allowlisted id is a real catalogue rule',
    'P6 every mapped own-runner exists, names its id and has a positive-control marker',
    'P6 every mapped id is a real catalogue rule',
    'P6 POSITIVE CONTROL: a mapping to a missing runner is rejected',
    'P6 POSITIVE CONTROL: a runner without the marker is rejected');
  FAKE = 'zz-fake-rule-without-fixture';
  MIN_RULES = 100;
  MIN_HITS = 50;

type
  /// <summary>The runner's state: hit / non-hit counts per rule id, the allowlist and the own-runner map (case-insensitive like a PowerShell hashtable).</summary>
  TFixtureWorld = class
  strict private
    FHits: TDictionary<string, Integer>;
    FNegs: TDictionary<string, Integer>;
    FAllow: TStringList;
    FOwn: TDictionary<string, string>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure ReadExpected;
    function HitCount: Integer;
    class function HasOwnRunner(const pId: string; pMap: TDictionary<string, string>): Boolean;
    property Allow: TStringList read FAllow;
    property Own: TDictionary<string, string> read FOwn;
    function HasFixture(const pId: string): Boolean;
    function Unfixtured(const pId: string): Boolean;
  end;

constructor TFixtureWorld.Create;
begin
  inherited Create;
  FHits:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  FNegs:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
  FOwn:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FAllow:= TStringList.Create;
  FAllow.CaseSensitive:= False;
  for var L: string in TT4s4.FixText('fpc_allowlist.txt').Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
    FAllow.Add(L);
  for var L: string in TT4s4.FixText('fpc_ownrunner.txt').Split([#13#10], TStringSplitOptions.ExcludeEmpty) do
    FOwn.AddOrSetValue(L.Split([#9])[0], L.Split([#9])[1]);
end;

destructor TFixtureWorld.Destroy;
begin
  FHits.Free;
  FNegs.Free;
  FOwn.Free;
  FAllow.Free;
  inherited Destroy;
end;

procedure TFixtureWorld.ReadExpected;
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint'), '*.expected') do
    for var Line: string in TFile.ReadAllLines(F) do
    begin
      var L: string:= Line.Trim;
      if (L = '') or L.StartsWith('#') or SameText(L, 'none') then
        Continue;
      var Parts: TArray<string>:= TRegEx.Split(L, '\s+');
      if L.StartsWith('!') then
      begin
        var Id: string:= TRegEx.Split(L.Substring(1), '\s+')[0];
        var N: Integer:= 0;
        FNegs.TryGetValue(Id, N);
        FNegs.AddOrSetValue(Id, N + 1);
      end
      else if (Length(Parts) >= 2) and TRegEx.IsMatch(Parts[1], '^\d+$') then
      begin
        var N: Integer:= 0;
        FHits.TryGetValue(Parts[0], N);
        FHits.AddOrSetValue(Parts[0], N + 1);
      end;
    end;
end;

function TFixtureWorld.HitCount: Integer;
begin
  Result:= FHits.Count;
end;

class function TFixtureWorld.HasOwnRunner(const pId: string; pMap: TDictionary<string, string>): Boolean;
begin
  Result:= False;
  var Rel: string;
  if not pMap.TryGetValue(pId, Rel) then
    Exit;
  var Path: string:= TDLPaths.Repo(Rel);
  if not TFile.Exists(Path) then
    Exit;
  var Txt: string:= TFile.ReadAllText(Path);
  Result:= Txt.Contains(pId) and TT4s4.RxM(Txt, '^\s*(?:#|//)\s*positive-control:\s*' + TRegEx.Escape(pId) + '\s*$');
end;

function TFixtureWorld.HasFixture(const pId: string): Boolean;
begin
  var H: Integer:= 0;
  var N: Integer:= 0;
  FHits.TryGetValue(pId, H);
  FNegs.TryGetValue(pId, N);
  Result:= ((H >= 1) and (N >= 1)) or HasOwnRunner(pId, Own);
end;

/// <summary>`-not (HasFixture $_) -and ($Allowlist -notcontains $_) -and ($Pending -notcontains $_)` (Pending is empty).</summary>
function TFixtureWorld.Unfixtured(const pId: string): Boolean;
begin
  Result:= not HasFixture(pId) and (Allow.IndexOf(pId) < 0);
end;

procedure TDLT4ds4RuleFixturePositiveControlTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4fixturepos');
  var W: TFixtureWorld:= TFixtureWorld.Create;
  var Catalog: TStringList:= TStringList.Create;
  var Ctl: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var NoMarker: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  try
    Catalog.CaseSensitive:= False;
    W.ReadExpected;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')]).StdOut);
    try
      var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('rules'));
      if Arr is TJSONArray then
        for var R: TJSONValue in TJSONArray(Arr) do
          if R.FindValue('id') <> nil then
            Catalog.Add(R.FindValue('id').Value);
    finally
      J.Free;
    end;
    FRec.Add(IDS[0], Catalog.Count > MIN_RULES, '(' + IntToStr(Catalog.Count) + ' id(s))');
    FRec.Add(IDS[1], W.HitCount > MIN_HITS, '(' + IntToStr(W.HitCount) + ' id(s) with hits)');
    FRec.Add(IDS[2], not W.HasFixture(FAKE), 'the predicate accepts everything -- the guard is vacuous');
    FRec.Add(IDS[3], W.Allow.IndexOf(FAKE) < 0, '');
    var Flagged: Boolean:= W.Unfixtured(FAKE);
    FRec.Add(IDS[4], Flagged, '');
    var Missing: string:= '';
    for var Id: string in Catalog do
      if W.Unfixtured(Id) then
        Missing:= Missing + ' ' + Id;
    // An empty catalogue proves nothing: the runner's @($null) of a failed `rules --json` is one id with no fixture, so P3 is red there too (stub engine).
    FRec.Add(IDS[5], (Missing = '') and (Catalog.Count > 0), 'no fixture:' + Missing + ' (' + IntToStr(Catalog.Count) + ' id(s))');
    var Stale: string:= '';
    for var Id: string in W.Allow do
      if W.HasFixture(Id) then
        Stale:= Stale + ' ' + Id;
    FRec.Add(IDS[6], Stale = '', 'remove from allowlist:' + Stale);
    var Ghost: string:= '';
    for var Id: string in W.Allow do
      if Catalog.IndexOf(Id) < 0 then
        Ghost:= Ghost + ' ' + Id;
    FRec.Add(IDS[7], Ghost = '', 'not in rules --json:' + Ghost);
    var Broken: string:= '';
    var GhostMap: string:= '';
    for var Id: string in W.Own.Keys do
    begin
      if not W.HasOwnRunner(Id, W.Own) then
        Broken:= Broken + ' ' + Id;
      if Catalog.IndexOf(Id) < 0 then
        GhostMap:= GhostMap + ' ' + Id;
    end;
    FRec.Add(IDS[8], Broken = '', 'broken:' + Broken);
    FRec.Add(IDS[9], GhostMap = '', 'not in rules --json:' + GhostMap);
    Ctl.Add('zz-fake', 'tests\autotest\no-such-runner.ps1');
    FRec.Add(IDS[10], not W.HasOwnRunner('zz-fake', Ctl), 'the own-runner predicate accepts a missing file');
    NoMarker.Add('taint-sql-injection', 'tests\dltester\areas\t4ds4\fixtures\fpc_allowlist.txt');
    FRec.Add(IDS[11], not W.HasOwnRunner('taint-sql-injection', NoMarker), 'the predicate ignores the marker');
  finally
    NoMarker.Free;
    Ctl.Free;
    Catalog.Free;
    W.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds4RuleFixturePositiveControlTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4RuleFixturePositiveControlTest.T1FixtureCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FixtureCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4RuleFixturePositiveControlTest);

end.
