unit DLT.T4ds2.LintFileClassMetricsParity;

/// <summary>Twin of run_lint_file_class_metrics_parity.ps1 (single-file lint scoping, step 2): TClassMetrics.Run visits only the file's classes when linting one file and skips a metric the verb's own filter would drop (ComputeAllFanIn for the OFF rules fan-in / instability); both are only acceptable if the answers do not move. P1 parity: the class-metric findings (full tuples rule|severity|line|col|message) of `lint &lt;file&gt;` equal lint-all's for that file, for every file, on defaults and with `--enable fan-in`; P2 positive controls (deep-inheritance and too-many-children fire on defaults, fan-in is OFF by default and fires under --enable); P3 the DRAGLINT_PROFILE `per-class loop N class(es)` is the file's own class count (lint-all: all 43); P3b `ComputeAllFanIn skipped` on defaults and not when fan-in is enabled; P4 `--rule fan-in` still computes it; M a `dl:ok fan-in` marker on a metric the filter drops is still accounted for (no unused/stale marker, no skip, fan-in still not reported).</summary>
/// <remarks>35 runner checks -> 35 tests, 1:1 (ids = the runner's Check names; the P1 tuple count is not part of the id). The fixture (uBase, uKids, uHub, uUsers, uEmpty) is generated in a scratch folder and indexed into a scratch DB; every engine call is a SPAWNED engine with DRAGLINT_PROFILE=1 set for that call (stdout = JSON rows, stderr = profile) and --rules-dir = the tree's rules folder. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_file_class_metrics_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintFileClassMetricsParityTest = class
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
    procedure T1MetricsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Winapi.Windows,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

type
  /// <summary>One leaf file of the fixture and its class count.</summary>
  TLeaf = record
    Name: string;
    Classes: Integer;
  end;

const
  CM: array[0..9] of string = ('too-many-children', 'deep-inheritance', 'high-response', 'high-coupling', 'low-cohesion',
    'middle-man', 'fan-out', 'fan-in', 'instability', 'feature-envy');
  LEAVES: array[0..4] of TLeaf = ((Name: 'uBase.pas'; Classes: 10), (Name: 'uKids.pas'; Classes: 11), (Name: 'uHub.pas'; Classes: 1),
    (Name: 'uUsers.pas'; Classes: 21), (Name: 'uEmpty.pas'; Classes: 0));
  MODES: array[0..1] of string = ('defaults', '--enable fan-in');
  ID_P2_DEEP = 'P2  CONTROL [defaults]: lint-all reports deep-inheritance';
  ID_P2_KIDS = 'P2  CONTROL [defaults]: lint-all reports too-many-children (children in another unit)';
  ID_P2_FAN_OFF = 'P2  CONTROL [defaults]: fan-in is NOT reported (it ships OFF)';
  ID_P3B_SKIP = 'P3b [defaults]: lint-all skips ComputeAllFanIn';
  ID_P2_FAN_ON = 'P2  CONTROL [--enable fan-in]: lint-all reports fan-in on THub';
  ID_P3B_NO_SKIP = 'P3b [--enable fan-in]: lint-all does NOT skip ComputeAllFanIn when fan-in is enabled';
  ID_SANITY = 'SANITY: fixture indexed with no errors';
  ID_P4 = 'P4  --rule fan-in (OFF by default) still computes it: THub reported, Ca 21';
  ID_SANITY2 = 'SANITY: marker fixture re-indexed';
  ID_M1 = 'M1  lint-all: `dl:ok fan-in` on THub is NOT reported unused/stale on defaults';
  ID_M2 = 'M2  lint uHub.pas: the same marker is NOT reported unused/stale';
  ID_M3 = 'M3  the marker pins the metric: neither verb skips ComputeAllFanIn';
  ID_M3B = 'M3b CONTROL: fan-in itself is still NOT reported (the filter still drops it)';
  HUB_MARKED = 'unit uHub;'#10'interface'#10'type'#10'  THub = class // dl:ok fan-in@a95e -- hub by design, referenced everywhere'#10'  end;'#10'implementation'#10'end.'#10;

function IdP3All(const pTag: string): string;
begin
  Result:= 'P3  [' + pTag + ']: lint-all''s per-class loop visits every class (43)';
end;

function IdP1(const pTag: string; const pLeaf: TLeaf): string;
begin
  Result:= 'P1  [' + pTag + '] ' + pLeaf.Name + ' -- class-metric findings == lint-all''s, full tuples';
end;

function IdP3(const pTag: string; const pLeaf: TLeaf): string;
begin
  Result:= 'P3  [' + pTag + '] ' + pLeaf.Name + ' -- per-class loop visits only this file''s classes (' + IntToStr(pLeaf.Classes) + ')';
end;

function IsCm(const pRule: string): Boolean;
begin
  Result:= False;
  for var R: string in CM do
    if R = pRule then
      Exit(True);
end;

/// <summary>The runner's CmTuples: sorted 'rule|severity|line|col|message' of the class-metric findings of one file.</summary>
function CmTuples(const pRows: TArray<TJSONObject>; const pFileAbs: string): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    for var R: TJSONObject in pRows do
      if IsCm(TT4s2.Fld(R, 'rule')) and SameText(TT4s2.Fld(R, 'file_path'), pFileAbs) then
        L.Add(TT4s2.Fld(R, 'rule') + '|' + TT4s2.Fld(R, 'severity') + '|' + TT4s2.Fld(R, 'start_line') + '|' + TT4s2.Fld(R, 'start_col') + '|' + TT4s2.Fld(R, 'message'));
    L.CaseSensitive:= True;
    L.Sort;
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

/// <summary>Whether any row is a finding of a rule.</summary>
function HasRule(const pRows: TArray<TJSONObject>; const pRule: string): Boolean;
begin
  Result:= False;
  for var R: TJSONObject in pRows do
    if TT4s2.Fld(R, 'rule') = pRule then
      Exit(True);
end;

/// <summary>The runner's ProfInt: the first capture of the pattern in the text, -1 when absent.</summary>
function ProfInt(const pText, pPattern: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

/// <summary>Spawns one lint verb with DRAGLINT_PROFILE=1; the rows come from stdout JSON, the profile from stderr.</summary>
function RunRows(pFx: TC4Fx; const pArgs: array of string; out pRows: TArray<TJSONObject>; out pHolder: TJSONValue): string;
begin
  SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var R: TDLProcResult:= TT3.Go(pFx, pArgs);
    Result:= R.StdErr;
    pRows:= nil;
    pHolder:= nil;
    var B: Integer:= R.StdOut.IndexOf('[');
    if B >= 0 then
      pHolder:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B));
    if pHolder is TJSONArray then
      for var V: TJSONValue in TJSONArray(pHolder) do
        if V is TJSONObject then
          pRows:= pRows + [TJSONObject(V)];
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

/// <summary>The unused/stale review-marker findings on uHub.pas (the runner's UnusedOnHub filtered).</summary>
function UnusedOnHub(const pRows: TArray<TJSONObject>): TArray<string>;
begin
  Result:= nil;
  for var R: TJSONObject in pRows do
  begin
    var Rule: string:= TT4s2.Fld(R, 'rule');
    if (Rule.StartsWith('review-marker-unused') or Rule.StartsWith('review-marker-stale')) and TT4s2.Fld(R, 'file_path').ToLower.EndsWith('uhub.pas') then
      Result:= Result + [Rule + ':' + TT4s2.Fld(R, 'start_line') + ' ' + TT4s2.Fld(R, 'message')];
  end;
end;

function SameTuples(const pA, pB: TArray<string>): Boolean;
begin
  Result:= string.Join(#10, pA) = string.Join(#10, pB);
end;

function ChainText(pFrom, pTo: Integer; const pFmt: string): string;
begin
  Result:= '';
  for var I: Integer:= pFrom to pTo do
    Result:= Result + (if Result = '' then '' else #10) + pFmt.Replace('%N', IntToStr(I)).Replace('%P', IntToStr(I - 1));
end;

procedure TDLT4ds2LintFileClassMetricsParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2classmetrics');
  var Keep: TArray<TJSONValue>:= nil;
  try
    var Proj: string:= Fx.P('proj');
    Fx.Put('proj\uBase.pas', 'unit uBase;'#10'interface'#10'type'#10'  TBase = class'#10'  end;'#10'  TD0 = class'#10'  end;'#10 +
      ChainText(1, 8, '  TD%N = class(TD%P)'#10'  end;') + #10'implementation'#10'end.'#10);
    Fx.Put('proj\uKids.pas', 'unit uKids;'#10'interface'#10'uses'#10'  uBase;'#10'type'#10 + ChainText(1, 11, '  TK%N = class(TBase)'#10'  end;') + #10'implementation'#10'end.'#10);
    Fx.Put('proj\uHub.pas', 'unit uHub;'#10'interface'#10'type'#10'  THub = class'#10'  end;'#10'implementation'#10'end.'#10);
    Fx.Put('proj\uUsers.pas', 'unit uUsers;'#10'interface'#10'uses'#10'  uHub;'#10'type'#10 + ChainText(1, 21, '  TU%N = class'#10'  public'#10'    F: THub;'#10'  end;') +  // dl:ok large-magic-number@c92d -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      #10'implementation'#10'end.'#10);
    Fx.Put('proj\uEmpty.pas', 'unit uEmpty;'#10'interface'#10'function Nothing: Integer;'#10'implementation'#10'function Nothing: Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10'end.'#10);
    var Db: string:= Fx.P('cm.sqlite');
    var Rules: string:= TDLPaths.Repo('rules');
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Proj, '--db', Db]);
    FRec.Add(ID_SANITY, (Idx.ExitCode = 0) and not TRegEx.IsMatch(Idx.Both, '\b[1-9]\d* errors\b'), Idx.Both);
    for var Tag: string in MODES do
    begin
      var Extra: TArray<string>:= nil;
      if Tag <> 'defaults' then
        Extra:= ['--enable', 'fan-in'];
      var AllRows: TArray<TJSONObject>;
      var H: TJSONValue;
      var AllArgs: TArray<string>:= TT4s2.Cat(['lint-all', '--db', Db, '--rules-dir', Rules, '--json'], Extra);
      var AllProf: string:= RunRows(Fx, AllArgs, AllRows, H);
      Keep:= Keep + [H];
      if Tag = 'defaults' then
      begin
        FRec.Add(ID_P2_DEEP, HasRule(AllRows, 'deep-inheritance'), 'fixture TD0..TD8 should exceed DIT 6');
        FRec.Add(ID_P2_KIDS, HasRule(AllRows, 'too-many-children'), 'uKids holds 11 subclasses of TBase');
        FRec.Add(ID_P2_FAN_OFF, not HasRule(AllRows, 'fan-in'), 'if it is, the OFF list changed and P3b is measuring something else');
        FRec.Add(ID_P3B_SKIP, TRegEx.IsMatch(AllProf, 'ComputeAllFanIn\s+skipped'), 'profile: no ComputeAllFanIn skipped line');
      end
      else
      begin
        FRec.Add(ID_P2_FAN_ON, HasRule(AllRows, 'fan-in'), 'uUsers holds 21 classes coupled to THub');
        FRec.Add(ID_P3B_NO_SKIP, not TRegEx.IsMatch(AllProf, 'ComputeAllFanIn\s+skipped'), 'the enable must reach the skip predicate');
      end;
      var AllN: Integer:= ProfInt(AllProf, 'per-class loop\s+(\d+) class\(es\)');
      FRec.Add(IdP3All(Tag), AllN = 43, 'visited: ' + IntToStr(AllN) + ' (-1 = profile line absent)');  // dl:ok large-magic-number@1998, magic-literal@1998 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      for var Leaf: TLeaf in LEAVES do
      begin
        var Abs: string:= Fx.P('proj\' + Leaf.Name);
        var OneRows: TArray<TJSONObject>;
        var OneArgs: TArray<string>:= TT4s2.Cat(['lint', Abs, '--db', Db, '--rules-dir', Rules, '--json'], Extra);
        var OneProf: string:= RunRows(Fx, OneArgs, OneRows, H);
        Keep:= Keep + [H];
        var Want: TArray<string>:= CmTuples(AllRows, Abs);
        var Got: TArray<string>:= CmTuples(OneRows, Abs);
        FRec.Add(IdP1(Tag, Leaf), SameTuples(Want, Got), 'lint-all: ' + string.Join(' ; ', Want) + ' || per-file: ' + string.Join(' ; ', Got));
        var N: Integer:= ProfInt(OneProf, 'per-class loop\s+(\d+) class\(es\)');
        FRec.Add(IdP3(Tag, Leaf), N = Leaf.Classes, 'visited: ' + IntToStr(N) + ' (-1 = profile line absent)');
      end;
    end;
    // P4: --rule fan-in still computes it
    var HubAbs: string:= Fx.P('proj\uHub.pas');
    var RuleRows: TArray<TJSONObject>;
    var H4: TJSONValue;
    RunRows(Fx, ['lint', HubAbs, '--db', Db, '--rules-dir', Rules, '--rule', 'fan-in', '--json'], RuleRows, H4);
    Keep:= Keep + [H4];
    var RuleGot: TArray<string>:= CmTuples(RuleRows, HubAbs);
    FRec.Add(ID_P4, (Length(RuleGot) = 1) and RuleGot[0].Contains('THub is referenced by 21 other classes'), 'got: ' + string.Join(' ; ', RuleGot));
    // M: a marker on a metric the filter drops must still be accounted for
    Fx.Put('proj\uHub.pas', HUB_MARKED);
    var Idx2: TDLProcResult:= TT3.Go(Fx, ['index', Proj, '--db', Db]);
    FRec.Add(ID_SANITY2, Idx2.ExitCode = 0, Idx2.Both);
    var MAll: TArray<TJSONObject>;
    var MOne: TArray<TJSONObject>;
    var HA: TJSONValue;
    var HB: TJSONValue;
    var MAllProf: string:= RunRows(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--json'], MAll, HA);
    var MOneProf: string:= RunRows(Fx, ['lint', HubAbs, '--db', Db, '--rules-dir', Rules, '--json'], MOne, HB);
    Keep:= Keep + [HA, HB];
    var Ua: TArray<string>:= UnusedOnHub(MAll);
    var Uo: TArray<string>:= UnusedOnHub(MOne);
    FRec.Add(ID_M1, Length(Ua) = 0, string.Join(' ; ', Ua));
    FRec.Add(ID_M2, Length(Uo) = 0, string.Join(' ; ', Uo));
    FRec.Add(ID_M3, not TRegEx.IsMatch(MAllProf, 'ComputeAllFanIn\s+skipped') and not TRegEx.IsMatch(MOneProf, 'ComputeAllFanIn\s+skipped'),
      'a marked rule must be computed even though the final filter drops it');
    FRec.Add(ID_M3B, not HasRule(MAll, 'fan-in'), 'pinning a rule for its marker must not turn it on');
  finally
    for var J: TJSONValue in Keep do
      J.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintFileClassMetricsParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintFileClassMetricsParityTest.T1MetricsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_SANITY];
  Ids:= Ids + [ID_P2_DEEP, ID_P2_KIDS, ID_P2_FAN_OFF, ID_P3B_SKIP];
  Ids:= Ids + [IdP3All('defaults')];
  for var Leaf: TLeaf in LEAVES do
    Ids:= Ids + [IdP1('defaults', Leaf), IdP3('defaults', Leaf)];
  Ids:= Ids + [ID_P2_FAN_ON, ID_P3B_NO_SKIP, IdP3All('--enable fan-in')];
  for var Leaf: TLeaf in LEAVES do
    Ids:= Ids + [IdP1('--enable fan-in', Leaf), IdP3('--enable fan-in', Leaf)];
  Ids:= Ids + [ID_P4, ID_SANITY2, ID_M1, ID_M2, ID_M3, ID_M3B];
  TC4Registry.Add('T1MetricsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintFileClassMetricsParityTest);

end.
