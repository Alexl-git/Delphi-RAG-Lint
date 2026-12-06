unit DLT.T3s11.WithHidingRule;

/// <summary>Twin of run_with_hiding_rule.ps1 (docs\PLAN-with-scope-refs-and-hiding.md, Part 2): rule with-hides-outer-symbol, shipped enabled. Inside `with`, a bare `Height` / `Width` binds to the with-target and hides the outer symbol of that name. Fixture units: a routine local hidden by the with-target, a member with no outer twin (silent), the hidden side inherited through an in-project ancestor, multi-item and nested layers (the INNER layer wins), the silencers (an unresolvable with-target, the TObject floor), the OFF switch (a disabling config) and the cross-store bridge (the ancestor lives only in a SEPARATE library index passed with --library-db; without it the same file degrades to silent). D2: `lint FILE --rule with-hides-outer-symbol` reaches the checker, narrows to the named rule, and a different --rule does not report it. Most assertions are silences, each paired with a firing control.</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (ids = the runner's Check names). The nine fixture units (tests\dltester\areas\t3s11\fixtures\src_*.txt and lib_*.txt, .txt so the index never sees them) are written into a scratch src / lib folder, indexed through a scratch manifest by `index --all --only` (two sections, as the runner), and linted by SPAWNED engines with stdout and stderr merged as 2&gt;&amp;1. The library index is the fixture's own (uWhFakeVcl), never a real library DB. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_with_hiding_rule.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WithHidingRuleTest = class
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
    procedure T1HidingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

const
  RULE = 'with-hides-outer-symbol';
  ID_LOCAL = 'LOCAL: a routine local hidden by the with-target is reported';
  ID_LOCAL_TYPE = 'and it names the winning layer type';
  ID_LOCAL_HIDDEN = 'and it names what is hidden';
  ID_LOCAL_WARNING = 'and it is a warning';
  ID_NO_COLLISION = 'NO COLLISION: a member with no outer twin is SILENT';
  ID_SELF = 'SELF: TWhDerivedForm.Width (inherited) is found as the hidden side';
  ID_SELF_CLASS = 'and the message names the enclosing class';
  ID_SELF_SIBLING = 'and its sibling routine stays SILENT';
  ID_MULTI = 'MULTI-ITEM and NESTED both report Width';
  ID_MULTI_INNER = 'the winner is the INNER layer (the panel), not the cell';
  ID_MULTI_OUTER = 'and the hidden side is named as the outer layer';
  ID_INNER_ONLY = 'INNER-ONLY: a name only the inner layer has is SILENT';
  ID_UNRESOLVABLE = 'UNRESOLVABLE target -> SILENT even with a colliding local';
  ID_FLOOR = 'TOBJECT FLOOR: Refresh/Free-class members do not fire';
  ID_SILENCE_CTL = 'POSITIVE CONTROL: the run that proves those silences is not empty';
  ID_OFF = 'a disabling config reports nothing';
  ID_OFF_CTL = 'POSITIVE CONTROL: the off run still produced other findings';
  ID_BRIDGE_WITH = 'WITH --library-db: the cross-store ancestor is reached';
  ID_BRIDGE_NONE = 'WITHOUT it: the same file, same index, degrades to SILENT';
  ID_BRIDGE_CTL = 'POSITIVE CONTROL: the no-library run still linted the file';
  ID_D2_LOCAL = 'D2 --rule with-hides-outer-symbol reports the LOCAL finding';
  ID_D2_BRIDGE = 'D2 --rule with-hides-outer-symbol reaches the cross-store BRIDGE finding';
  ID_D2_NARROWS = 'D2 --rule narrows: only the named rule is reported';
  ID_D2_OTHER = 'D2 a DIFFERENT --rule does not report it';
  SRC_UNITS: array[0..5] of string = ('uWhTypes', 'uWhLocal', 'uWhSelf', 'uWhLayers', 'uWhSilent', 'uWhBridge');
  MANIFEST_LF = '{'#10 +
    '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "SecWh", "db": "wh.sqlite", "include": ["src"] }, { "name": "SecWhLib", "db": "whlib.sqlite", "include": ["lib"] } ] }'#10 +
    '}';

/// <summary>A fixture text of this area (tests\dltester\areas\t3s11\fixtures), as the runner's here-string (no trailing newline).</summary>
function Fix(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t3s11\fixtures\' + pName), TEncoding.ASCII).TrimRight([#13, #10]);
end;

/// <summary>The lines of a text.</summary>
function LinesOfText(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>The lines of pLines that name pFile and the quoted name (the runner's HitIn).</summary>
function HitIn(const pLines: TArray<string>; const pFile, pName: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pLines do
    if C4Rx(L, TRegEx.Escape(pFile)) and C4Rx(L, '''' + pName + '''') then
      Result:= Result + [L];
end;

function Joined(const pLines: TArray<string>): string;
begin
  Result:= string.Join(' ', pLines);
end;

/// <summary>The lines carrying the rule id of an engine output.</summary>
function RuleLines(const pOut: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in LinesOfText(pOut) do
    if C4Rx(L, RULE) then
      Result:= Result + [L];
end;

procedure TDLT3s11WithHidingRuleTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11hiding');
  try
    for var U: string in SRC_UNITS do
      Fx.Put('src\' + U + '.pas', Fix('src_' + U + '.pas.txt'));
    Fx.Put('lib\uWhFakeVcl.pas', Fix('lib_uWhFakeVcl.pas.txt'));
    var Manifest: string:= Fx.P('manifest.drag-lint.json');
    TFile.WriteAllText(Manifest, MANIFEST_LF, TEncoding.ASCII);
    var Db: string:= Fx.P('out\wh.sqlite');
    var LibDb: string:= Fx.P('out\whlib.sqlite');
    var CfgOff: string:= Fx.P('off.json');
    TFile.WriteAllText(CfgOff, '{ "disabled": [ "with-hides-outer-symbol" ] }', TEncoding.ASCII);

    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecWh', '--jobs', '1']);
    TT3.Go(Fx, ['index', '--all', '--config', Manifest, '--only', 'SecWhLib', '--jobs', '1']);
    if not TFile.Exists(Db) then
      Exit;  // the runner's FATAL: index did not produce the DB
    var OnOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--quiet']).Both;
    var OffOut: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--config', CfgOff, '--quiet']).Both;
    var BridgeSrc: string:= Fx.P('src\uWhBridge.pas');
    var BridgeWith: string:= TT3.Go(Fx, ['lint', BridgeSrc, '--db', Db, '--library-db', LibDb, '--quiet']).Both;
    var BridgeNone: string:= TT3.Go(Fx, ['lint', BridgeSrc, '--db', Db, '--quiet']).Both;
    // D2: `lint --rule with-hides-outer-symbol` never reached CheckWithHiding while its call sat under the type-aware rule gate
    var LocalSrc: string:= Fx.P('src\uWhLocal.pas');
    var RuleLocal: string:= TT3.Go(Fx, ['lint', LocalSrc, '--db', Db, '--rule', RULE, '--quiet']).Both;
    var RuleBridge: string:= TT3.Go(Fx, ['lint', BridgeSrc, '--db', Db, '--library-db', LibDb, '--rule', RULE, '--quiet']).Both;
    var RuleOther: string:= TT3.Go(Fx, ['lint', LocalSrc, '--db', Db, '--rule', 'unused-local', '--quiet']).Both;

    var Lines: TArray<string>:= RuleLines(OnOut);

    // THE FINDING
    var Loc: TArray<string>:= HitIn(Lines, 'uWhLocal.pas', 'Width');
    FRec.Add(ID_LOCAL, Length(Loc) = 1, 'got ' + IntToStr(Length(Loc)) + ' of ' + IntToStr(Length(Lines)) + ' total');
    FRec.Add(ID_LOCAL_TYPE, C4Rx(Joined(Loc), 'TWhPanel'), '');
    FRec.Add(ID_LOCAL_HIDDEN, C4Rx(Joined(Loc), 'local or parameter'), '');
    FRec.Add(ID_LOCAL_WARNING, C4Rx(Joined(Loc), '\[warning\]'), '');
    FRec.Add(ID_NO_COLLISION, Length(HitIn(Lines, 'uWhLocal.pas', 'Caption')) = 0, 'RED means the rule fires on every with-member, not on hiding');

    // ANCESTRY -- the hidden side is inherited from another unit
    var Self_: TArray<string>:= HitIn(Lines, 'uWhSelf.pas', 'Width');
    FRec.Add(ID_SELF, Length(Self_) = 1, 'got ' + IntToStr(Length(Self_)));
    FRec.Add(ID_SELF_CLASS, C4Rx(Joined(Self_), 'TWhDerivedForm'), 'RED means the transitive-ancestor walk stopped at the class own members');
    FRec.Add(ID_SELF_SIBLING, Length(HitIn(Lines, 'uWhSelf.pas', 'Caption')) = 0, '');

    // LAYERS -- innermost wins, and the order is the assertion
    var Multi: TArray<string>:= HitIn(Lines, 'uWhLayers.pas', 'Width');
    FRec.Add(ID_MULTI, Length(Multi) = 2, 'got ' + IntToStr(Length(Multi)) + ' (expect one per routine)');
    FRec.Add(ID_MULTI_INNER, C4Rx(Joined(Multi), 'TWhPanel') and not C4Rx(Joined(Multi), 'binds to TWhCell'), 'with A, B do resolves innermost-first');
    FRec.Add(ID_MULTI_OUTER, C4Rx(Joined(Multi), 'outer with layer'), '');
    FRec.Add(ID_INNER_ONLY, Length(HitIn(Lines, 'uWhLayers.pas', 'Peculiar')) = 0, 'nothing is hidden when no outer scope declares it');

    // THE SILENCERS
    FRec.Add(ID_UNRESOLVABLE, Length(HitIn(Lines, 'uWhSilent.pas', 'Width')) = 0, 'no surface, no claim -- absence beats a guess');
    FRec.Add(ID_FLOOR, Length(HitIn(Lines, 'uWhSilent.pas', 'Free')) = 0, 'members of everything would make every with a finding');
    FRec.Add(ID_SILENCE_CTL, Length(Lines) >= 4, 'only ' + IntToStr(Length(Lines)) + ' finding(s) -- the silences above prove nothing');  // dl:ok magic-literal@523b -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins

    // OFF SWITCH
    FRec.Add(ID_OFF, not C4Rx(OffOut, RULE), '');
    FRec.Add(ID_OFF_CTL, C4Rx(OffOut, ':\d+:\d+'), 'a silent run would pass the check above for the wrong reason');

    // CROSS-STORE BRIDGE (--library-db)
    FRec.Add(ID_BRIDGE_WITH, C4Rx(BridgeWith, RULE), 'TBridgeForm inherits Width from TFakeVclForm, which only the library index has');
    FRec.Add(ID_BRIDGE_NONE, not C4Rx(BridgeNone, RULE), 'if this fires too, the ancestor was resolvable without the library store and the pair proves nothing');
    FRec.Add(ID_BRIDGE_CTL, C4Rx(BridgeNone, 'uWhBridge'), 'a run that produced NO output at all would satisfy the silence check for the wrong reason');

    // lint <file> --rule with-hides-outer-symbol (D2)
    FRec.Add(ID_D2_LOCAL, C4Rx(RuleLocal, RULE), 'RED means CheckWithHiding is still gated on the type-aware id list');
    FRec.Add(ID_D2_BRIDGE, C4Rx(RuleBridge, RULE), '');
    var Leaked: Integer:= 0;
    for var L: string in LinesOfText(RuleLocal) do
      if C4Rx(L, ':\d+:\d+') and not C4Rx(L, RULE) then
        Inc(Leaked);
    FRec.Add(ID_D2_NARROWS, Leaked = 0, 'another rule id leaked into a --rule run');
    FRec.Add(ID_D2_OTHER, not C4Rx(RuleOther, RULE), 'the with-hiding checker must stay behind its own gate');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WithHidingRuleTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WithHidingRuleTest.T1HidingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HidingCheck', [ID_LOCAL, ID_LOCAL_TYPE, ID_LOCAL_HIDDEN, ID_LOCAL_WARNING, ID_NO_COLLISION, ID_SELF, ID_SELF_CLASS, ID_SELF_SIBLING,
    ID_MULTI, ID_MULTI_INNER, ID_MULTI_OUTER, ID_INNER_ONLY, ID_UNRESOLVABLE, ID_FLOOR, ID_SILENCE_CTL, ID_OFF, ID_OFF_CTL, ID_BRIDGE_WITH, ID_BRIDGE_NONE,
    ID_BRIDGE_CTL, ID_D2_LOCAL, ID_D2_BRIDGE, ID_D2_NARROWS, ID_D2_OTHER]);
  TDUnitX.RegisterTestFixture(TDLT3s11WithHidingRuleTest);

end.
