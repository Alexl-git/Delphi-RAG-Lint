unit DLT.V270claims27a.Claims;

/// <summary>What the rules are said to find, proven on code: the project tests\lint-project\claims.</summary>
/// <remarks><para>claims.tsv lists the claims (caught, partly or missed). The fixture units carry one mark per line, at its end:
/// HIT claim rule (the rule reports the line, with and without an index), HITX claim rule (it needs the index),
/// OK claim (a correct line: no rule of the claim may report it), SILENT claim rule (a known miss).
/// claims-form.tsv holds the same for a .dfm, which cannot carry comments. The claim that controls
/// overlap needs a library index and is proven in area v300formv7.</para>
/// <para>A rule that goes silent, starts to report a correct line, or learns to find a known miss turns a test red. In the last
/// case change the mark to HIT and the state in claims.tsv. The marks are removed before the units are linted, because a comment
/// in an empty block is a reason to stay silent. Rules are ON or OFF by default; the claims run enables every OFF rule.
/// Category v270claims27a.</para></remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Lints the claims project once and compares the findings with the marks.</summary>
  [TestFixture]
  [Category('v270claims27a')]
  TDLTV270ClaimsTest = class
  strict private
    type
      TClaimKind = (ckHit, ckHitIndex, ckOk, ckSilent);
      TClaimMark = record
        Kind : TClaimKind;
        Claim: string;
        Rule : string;
        Spot : string;  { lower-case file name, colon, line }
        Text : string;
      end;
    var
      FWork      : string;
      FMarks     : TList<TClaimMark>;
      FRules     : TDictionary<string, TArray<string>>;  { claim -> the rules its marks name }
      FFileRun   : TDictionary<string, Boolean>;         { rule at spot, lint of each unit, no index }
      FIndexRun  : TDictionary<string, Boolean>;         { the same of lint-all }
      FInProject : TDictionary<string, Boolean>;         { file names the project lists }
      FOffRules  : string;
      FOnRules   : string;
    procedure AddMark(const pMark: TClaimMark);
    procedure ReadMarks;
    procedure ReadFormTable;
    procedure ReadRuleDefaults;
    function LintAll(const pEnable: string): string;
    class procedure AddFindings(const pJson: string; pInto: TDictionary<string, Boolean>); static;
    class function Reports(pRun: TDictionary<string, Boolean>; const pMark: TClaimMark): Boolean; static;
  public
    /// <summary>Copies the project without its marks, lints each unit alone, indexes the project and runs lint-all.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>Every HIT line is reported by its rule in both runs, every HITX line in the run with an index.</summary>
    [Test]
    procedure EveryClaimIsReported;
    /// <summary>No correct line is reported by a rule of its claim, in either run.</summary>
    [Test]
    procedure CorrectCodeStaysSilent;
    /// <summary>The known misses are still misses.</summary>
    [Test]
    procedure KnownMissesAreUpToDate;
    /// <summary>claims.tsv and the marks name the same claims, with a state that agrees; each claim has a correct line.</summary>
    [Test]
    procedure TableAgreesWithTheMarks;
    /// <summary>A rule that the catalogue shows as ON reports the same with and without being named.</summary>
    [Test]
    procedure RulesThatAreOnRunUnasked;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE      = 'tests\lint-project\claims';
  TABLE_CLAIMS = 'claims.tsv';
  TABLE_FORM   = 'claims-form.tsv';
  PROJECT_NAME = 'Claims.dproj';
  DB_NAME      = 'claims.sqlite';
  MARK_PATTERN = '(HITX|HIT|OK|SILENT) ([a-z0-9-]+)(?: ([a-z0-9-]+))?';
  MARK_TAIL    = ' *// ((HITX|HIT|OK|SILENT) .*)$';
  GROUP_KIND   = 1;
  GROUP_CLAIM  = 2;
  GROUP_RULE   = 3;
  MARK_GROUPS  = 4;  { group 0 and the three above }
  STATE_CAUGHT = 'caught';
  STATE_PARTLY = 'partly';
  STATE_MISSED = 'missed';
  CLAIM_FIELDS = 3;
  FORM_FIELDS  = 5;
  MIN_CLAIMS   = 70;
  SHOWN_CHARS  = 300;
  { ON for locals and parameters; the names it reads from the index (700 on a project of 600 units) are reported on request
    only. The catalogue title says so. }
  RULE_HALF_NAMED = 'identifier-case-mismatch';

/// <summary>The key of one finding: rule, '@', lower-case file name, ':', line.</summary>
function FindingKey(const pRule, pSpot: string): string;
begin
  Result:= pRule + '@' + pSpot;
end;

/// <summary>The lines of a tab-separated table without its head line and empty lines.</summary>
function TableRows(const pName: string): TArray<string>;
begin
  Result:= nil;
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pName));
  for var I: Integer:= 1 to High(Lines) do
    if Lines[I].Trim <> '' then Result:= Result + [Lines[I]];
end;

procedure TDLTV270ClaimsTest.SetupFixture;
begin
  FMarks    := TList<TClaimMark>.Create;
  FRules    := TDictionary<string, TArray<string>>.Create;
  FFileRun  := TDictionary<string, Boolean>.Create;
  FIndexRun := TDictionary<string, Boolean>.Create;
  FInProject:= TDictionary<string, Boolean>.Create;
  FWork:= TDLWorkDir.New('v270claims27a');
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  { layering-violation, when it is named, fails without a layers file }
  TFile.WriteAllText(TPath.Combine(FWork, 'drag-lint-layers.json'), '{"layers":[{"name":"None","match":["NoUnitOfTheFixture"]}]}', TEncoding.ASCII);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FWork, 'src'));
  ReadMarks;
  ReadFormTable;
  ReadRuleDefaults;
  for var UnitFile: string in TDirectory.GetFiles(TPath.Combine(FWork, 'src'), '*.pas') do
    AddFindings(TDLEngine.Run(['lint', UnitFile, '--json', '--enable', FOffRules, '--library-db', 'none', '--config', TPath.Combine(FWork, 'empty.json'),
      '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut, FFileRun);
  TDLEngine.Run(['index', '--project', TPath.Combine(FWork, 'src\' + PROJECT_NAME), '--db', TPath.Combine(FWork, DB_NAME)], FWork);
  AddFindings(LintAll(FOffRules + ',' + RULE_HALF_NAMED), FIndexRun);
end;

procedure TDLTV270ClaimsTest.TearDownFixture;
begin
  FMarks.Free;
  FRules.Free;
  FFileRun.Free;
  FIndexRun.Free;
  FInProject.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV270ClaimsTest.AddMark(const pMark: TClaimMark);
begin
  FMarks.Add(pMark);
  if pMark.Rule = '' then Exit;
  var Rules: TArray<string>;
  if not FRules.TryGetValue(pMark.Claim, Rules) then Rules:= nil;
  FRules.AddOrSetValue(pMark.Claim, Rules + [pMark.Rule]);
end;

/// <summary>Collects the marks of the copied units and writes the units back without them.</summary>
procedure TDLTV270ClaimsTest.ReadMarks;
begin
  var Project: string:= TFile.ReadAllText(TPath.Combine(FWork, 'src\' + PROJECT_NAME)).ToLower;
  for var UnitFile: string in TDirectory.GetFiles(TPath.Combine(FWork, 'src'), '*.pas') do
  begin
    var Name: string:= TPath.GetFileName(UnitFile).ToLower;
    if Project.Contains('"' + Name + '"') then FInProject.Add(Name, True);
    var Lines: TArray<string>:= TFile.ReadAllLines(UnitFile);
    for var I: Integer:= 0 to High(Lines) do
    begin
      var Tail: TMatch:= TRegEx.Match(Lines[I], MARK_TAIL);
      if not Tail.Success then Continue;
      Lines[I]:= Lines[I].Substring(0, Tail.Index - 1);
      for var Found: TMatch in TRegEx.Matches(Tail.Groups[1].Value, MARK_PATTERN) do
      begin
        var Mark: TClaimMark:= Default(TClaimMark);
        var Kind: string:= Found.Groups[GROUP_KIND].Value;
        Mark.Kind := if Kind = 'HIT' then ckHit else if Kind = 'HITX' then ckHitIndex else if Kind = 'OK' then ckOk else ckSilent;
        Mark.Claim:= Found.Groups[GROUP_CLAIM].Value;
        if Found.Groups.Count >= MARK_GROUPS then Mark.Rule:= Found.Groups[GROUP_RULE].Value;
        Mark.Spot := Name + ':' + IntToStr(I + 1);
        Mark.Text := Lines[I].Trim;
        AddMark(Mark);
      end;
    end;
    TFile.WriteAllText(UnitFile, string.Join(#13#10, Lines) + #13#10, TEncoding.ASCII);
  end;
end;

procedure TDLTV270ClaimsTest.ReadFormTable;
begin
  for var Row: string in TableRows(TABLE_FORM) do
  begin
    var Cells: TArray<string>:= Row.Split([#9]);
    Assert.AreEqual<Integer>(FORM_FIELDS, Length(Cells), TABLE_FORM + ': ' + Row);
    FInProject.AddOrSetValue(Cells[3].ToLower, True);
    for var Line: string in Cells[4].Split([',']) do
    begin
      var Mark: TClaimMark:= Default(TClaimMark);
      Mark.Kind := if Cells[1] = 'HIT' then ckHit else ckOk;
      Mark.Claim:= Cells[0];
      Mark.Rule := Cells[2];
      Mark.Spot := Cells[3].ToLower + ':' + Line;
      Mark.Text := TABLE_FORM;
      AddMark(Mark);
    end;
  end;
end;

/// <summary>Reads which rules the catalogue shows as ON and OFF.</summary>
procedure TDLTV270ClaimsTest.ReadRuleDefaults;
begin
  var Answer: string:= TDLEngine.Run(['rules', '--json', '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Answer);
  try
    Assert.IsTrue(Doc is TJSONObject, 'rules --json parsed: ' + Answer.Substring(0, SHOWN_CHARS));
    var OnIds : TArray<string>:= nil;
    var OffIds: TArray<string>:= nil;
    for var Rule: TJSONValue in Doc.GetValue<TJSONArray>('rules') do
      if Rule.GetValue<Boolean>('default_enabled') then OnIds:= OnIds + [Rule.GetValue<string>('id')]
      else OffIds:= OffIds + [Rule.GetValue<string>('id')];
    FOnRules := string.Join(',', OnIds);
    FOffRules:= string.Join(',', OffIds);
  finally
    Doc.Free;
  end;
end;

function TDLTV270ClaimsTest.LintAll(const pEnable: string): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', TPath.Combine(FWork, DB_NAME), '--json', '--quiet', '--library-db', 'none', '--config',
    TPath.Combine(FWork, 'empty.json'), '--rules-dir', TDLPaths.Repo('rules')];
  if pEnable <> '' then Args:= Args + ['--enable', pEnable];
  Result:= TDLEngine.Run(Args, FWork).StdOut;
end;

class procedure TDLTV270ClaimsTest.AddFindings(const pJson: string; pInto: TDictionary<string, Boolean>);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var Item: TJSONValue in TJSONArray(Doc) do
      pInto.AddOrSetValue(FindingKey(Item.GetValue<string>('rule', ''),
        TPath.GetFileName(Item.GetValue<string>('file_path', '')).ToLower + ':' + IntToStr(Item.GetValue<Integer>('start_line', 0))), True);
  finally
    Doc.Free;
  end;
end;

class function TDLTV270ClaimsTest.Reports(pRun: TDictionary<string, Boolean>; const pMark: TClaimMark): Boolean;
begin
  Result:= pRun.ContainsKey(FindingKey(pMark.Rule, pMark.Spot));
end;

procedure TDLTV270ClaimsTest.EveryClaimIsReported;
begin
  var Lost: TArray<string>:= nil;
  for var Mark: TClaimMark in FMarks do
  begin
    if Mark.Kind not in [ckHit, ckHitIndex] then Continue;
    var InProject: Boolean:= FInProject.ContainsKey(Mark.Spot.Substring(0, Mark.Spot.IndexOf(':')));
    if (Mark.Kind = ckHit) and not Reports(FFileRun, Mark) then
      Lost:= Lost + [Format('lint: %s silent at %s (%s): %s', [Mark.Rule, Mark.Spot, Mark.Claim, Mark.Text])];
    if InProject and not Reports(FIndexRun, Mark) then
      Lost:= Lost + [Format('lint-all: %s silent at %s (%s): %s', [Mark.Rule, Mark.Spot, Mark.Claim, Mark.Text])];
  end;
  Assert.AreEqual('', string.Join(#13#10, Lost), 'claims whose rule is silent');
end;

// positive-control: EveryClaimIsReported asserts that the same rules do report in the same two runs
procedure TDLTV270ClaimsTest.CorrectCodeStaysSilent;
begin
  var Wrong: TArray<string>:= nil;
  for var Mark: TClaimMark in FMarks do
  begin
    if Mark.Kind <> ckOk then Continue;
    var Rules: TArray<string>;
    Assert.IsTrue(FRules.TryGetValue(Mark.Claim, Rules), Mark.Claim + ': no mark of this claim names a rule');
    for var Rule: string in Rules do
      if FFileRun.ContainsKey(FindingKey(Rule, Mark.Spot)) or FIndexRun.ContainsKey(FindingKey(Rule, Mark.Spot)) then
        Wrong:= Wrong + [Format('%s reports the correct line %s (%s): %s', [Rule, Mark.Spot, Mark.Claim, Mark.Text])];
  end;
  Assert.AreEqual('', string.Join(#13#10, Wrong), 'correct lines that are reported');
end;

// positive-control: EveryClaimIsReported
procedure TDLTV270ClaimsTest.KnownMissesAreUpToDate;
begin
  var Better: TArray<string>:= nil;
  for var Mark: TClaimMark in FMarks do
    if (Mark.Kind = ckSilent) and (Reports(FFileRun, Mark) or Reports(FIndexRun, Mark)) then
      Better:= Better + [Format('%s now finds %s (%s): change its mark to HIT or HITX, and the state in %s', [Mark.Rule, Mark.Spot, Mark.Claim, TABLE_CLAIMS])];
  Assert.AreEqual('', string.Join(#13#10, Better), 'known misses that are found now');
end;

procedure TDLTV270ClaimsTest.TableAgreesWithTheMarks;
begin
  var Wrong: TArray<string>:= nil;
  var States: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var Row: string in TableRows(TABLE_CLAIMS) do
    begin
      var Cells: TArray<string>:= Row.Split([#9]);
      Assert.AreEqual<Integer>(CLAIM_FIELDS, Length(Cells), TABLE_CLAIMS + ': ' + Row);
      States.Add(Cells[0], Cells[1]);
      var Kinds: set of TClaimKind:= [];
      for var Mark: TClaimMark in FMarks do
        if Mark.Claim = Cells[0] then Include(Kinds, Mark.Kind);
      var State: string:= if Kinds * [ckHit, ckHitIndex] = [] then STATE_MISSED else if ckSilent in Kinds then STATE_PARTLY else STATE_CAUGHT;
      if State <> Cells[1] then Wrong:= Wrong + [Cells[0] + ': the table says ' + Cells[1] + ', the marks say ' + State];
      if ckOk not in Kinds then Wrong:= Wrong + [Cells[0] + ': no correct line'];
    end;
    for var Mark: TClaimMark in FMarks do
      if not States.ContainsKey(Mark.Claim) then Wrong:= Wrong + [Mark.Claim + ' at ' + Mark.Spot + ' is not in ' + TABLE_CLAIMS];
    Assert.IsTrue(States.Count >= MIN_CLAIMS, Format('%d claims in the table', [States.Count]));
  finally
    States.Free;
  end;
  Assert.AreEqual('', string.Join(#13#10, Wrong), TABLE_CLAIMS + ' against the marks');
end;

/// <remarks>Before 2.7 four rules were ON in the catalogue and in the documentation, while a second default inside the check
/// still held them OFF: a normal run never reported them. Naming all ON rules must not add a finding.</remarks>
procedure TDLTV270ClaimsTest.RulesThatAreOnRunUnasked;
begin
  var Unasked: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Named  : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  try
    AddFindings(LintAll(''), Unasked);
    AddFindings(LintAll(FOnRules), Named);
    Assert.IsTrue(Unasked.Count > 0, 'the default run reports something');
    var Dead: TArray<string>:= nil;
    for var Key: string in Named.Keys do
      if not Unasked.ContainsKey(Key) and not Key.StartsWith(RULE_HALF_NAMED + '@') then Dead:= Dead + [Key];
    TArray.Sort<string>(Dead);
    Assert.AreEqual('', string.Join(#13#10, Dead), 'findings of ON rules that appear only when the rule is named');
  finally
    Named.Free;
    Unasked.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270ClaimsTest);

end.
