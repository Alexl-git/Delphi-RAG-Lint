unit DLT.V210r22.Guards;

/// <summary>White-box guards of the DL Console: the "always run writes" memory in the state file, and the per-flag help
/// coverage guard over features\generated\console-commands.json.</summary>
/// <remarks>The help guard is a ratchet: help-gaps.txt (beside this unit) lists every flag that has no help text
/// today, one line per "verb [entry]|flag". A flag without help that is NOT listed fails (a new flag needs its help line);
/// a listed flag that now has help fails too (remove the line, the gap is closed). Category v210r22.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>State file memory and help coverage.</summary>
  [TestFixture]
  [Category('v210r22')]
  TDLTV210R22GuardsTest = class
  public
    /// <summary>Nothing remembered means ask; setting it persists, keeps the other state, and revoking restores asking.</summary>
    [Test] procedure Always_DefaultSetRevoke;
    /// <summary>A damaged state file means ask.</summary>
    [Test] procedure Always_DamagedAsks;
    /// <summary>Positive control: a flag without help and not in the baseline is reported; one with help is not.</summary>
    [Test] procedure HelpGuard_ReportsNewGap;
    /// <summary>Positive control: a baseline line whose flag now has help is reported as stale.</summary>
    [Test] procedure HelpGuard_ReportsStaleBaseline;
    /// <summary>The real console-commands.json against help-gaps.txt: no new gap, no stale line.</summary>
    [Test] procedure HelpGuard_RealRegistry;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DRagLint.Console.History,
  DLT.Paths;

{ Keys "verb [entry]|flag" of every parameter that carries no help text. }
function GapKeys(const pJson: string): TArray<string>;
var
  Root: TJSONObject;
  Verb, Prm: TJSONValue;
  Key, Name, Entry, Text: string;
  Seen: TDictionary<string, Boolean>;
begin
  Seen := TDictionary<string, Boolean>.Create;
  try
    Root := TJSONObject.ParseJSONValue(pJson) as TJSONObject;
    try
      for Verb in Root.GetValue<TJSONArray>('verbs') do
      begin
        Key := Verb.GetValue<string>('verb');
        if Verb.TryGetValue<string>('entry', Entry) and (Entry <> '') then
          Key := Key + ' [' + Entry + ']';
        if Verb.FindValue('params') is TJSONArray then
          for Prm in Verb.GetValue<TJSONArray>('params') do
          begin
            if (not Prm.TryGetValue<string>('name', Name)) or (Name = '') then
              Name := Prm.GetValue<string>('arg');
            if (not Prm.TryGetValue<string>('help', Text)) or (Text = '') then
              Seen.AddOrSetValue(Key + '|' + Name, True);
          end;
      end;
    finally
      Root.Free;
    end;
    Result := Seen.Keys.ToArray;
  finally
    Seen.Free;
  end;
end;

{ What fails: 'new: <key>' for a gap not in the baseline, 'stale: <key>' for a baseline line with no gap. }
function GuardFindings(const pJson: string; const pBaseline: TArray<string>): TArray<string>;
var
  Gaps, Base: TDictionary<string, Boolean>;
  K: string;
begin
  Result := nil;
  Gaps := TDictionary<string, Boolean>.Create;
  Base := TDictionary<string, Boolean>.Create;
  try
    for K in GapKeys(pJson) do
      Gaps.AddOrSetValue(K, True);
    for K in pBaseline do
      if Trim(K) <> '' then
        Base.AddOrSetValue(Trim(K), True);
    for K in Gaps.Keys do
      if not Base.ContainsKey(K) then
        Result := Result + ['new: ' + K];
    for K in Base.Keys do
      if not Gaps.ContainsKey(K) then
        Result := Result + ['stale: ' + K];
  finally
    Base.Free;
    Gaps.Free;
  end;
end;

const
  TWO_FLAGS = '{"verbs":[{"verb":"zap","entry":"zap","params":[{"name":"--apply","help":"Writes."},{"name":"--quiet"}]}]}';

procedure TDLTV210R22GuardsTest.Always_DefaultSetRevoke;
var
  S: string;
begin
  Assert.IsFalse(AlwaysRunWrites(''), 'nothing remembered: ask');
  S := SetLastProject('', 'a.dproj');
  S := SetAlwaysRunWrites(S, True);
  Assert.IsTrue(AlwaysRunWrites(S), 'remembered');
  Assert.AreEqual('a.dproj', LastProject(S), 'the other state stays');
  S := SetAlwaysRunWrites(S, False);
  Assert.IsFalse(AlwaysRunWrites(S), 'revoked: ask again');
  Assert.AreEqual('a.dproj', LastProject(S), 'the other state stays');
end;

procedure TDLTV210R22GuardsTest.Always_DamagedAsks;
begin
  Assert.IsFalse(AlwaysRunWrites('{not json'));
  Assert.IsFalse(AlwaysRunWrites('{"alwaysRunWrites":"yes please"}'), 'only a JSON true is a yes');
end;

procedure TDLTV210R22GuardsTest.HelpGuard_ReportsNewGap;
var
  F: TArray<string>;
begin
  F := GuardFindings(TWO_FLAGS, []);
  Assert.AreEqual<Integer>(1, Length(F));
  Assert.AreEqual('new: zap [zap]|--quiet', F[0]);
  Assert.AreEqual<Integer>(0, Length(GuardFindings(TWO_FLAGS, ['zap [zap]|--quiet'])), 'a listed gap is tolerated');
end;

procedure TDLTV210R22GuardsTest.HelpGuard_ReportsStaleBaseline;
var
  F: TArray<string>;
begin
  F := GuardFindings(TWO_FLAGS, ['zap [zap]|--quiet', 'zap [zap]|--apply']);
  Assert.AreEqual<Integer>(1, Length(F));
  Assert.AreEqual('stale: zap [zap]|--apply', F[0]);
end;

procedure TDLTV210R22GuardsTest.HelpGuard_RealRegistry;
var
  F: TArray<string>;
begin
  F := GuardFindings(TFile.ReadAllText(TDLPaths.Repo('features\generated\console-commands.json'), TEncoding.UTF8),
    TFile.ReadAllLines(TDLPaths.Repo('tests\dltester\areas\v210r22\help-gaps.txt')));
  Assert.AreEqual<Integer>(0, Length(F), 'help coverage drifted; first: ' + (if Length(F) > 0 then F[0] else ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210R22GuardsTest);

end.
