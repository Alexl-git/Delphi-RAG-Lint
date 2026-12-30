program LintConfigTests;

{$APPTYPE CONSOLE}

uses
  DRagLint.Core.DelphiName in '..\..\src\core\DRagLint.Core.DelphiName.pas',
  DRagLint.Core.NameRegEx in '..\..\src\core\DRagLint.Core.NameRegEx.pas',
  DRagLint.Core.JsonFile in '..\..\src\core\DRagLint.Core.JsonFile.pas',
  System.SysUtils, System.IOUtils,
  DRagLint.Core.PageHint in '..\..\src\core\DRagLint.Core.PageHint.pas',
  DRagLint.Core.SourcePages in '..\..\src\core\DRagLint.Core.SourcePages.pas',
  DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas',
  DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas',
  DRagLint.Core.Model in '..\..\src\core\DRagLint.Core.Model.pas',
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  DRagLint.Project.OwnRoots in '..\..\src\project\DRagLint.Project.OwnRoots.pas',
  DRagLint.Project.Settings in '..\..\src\project\DRagLint.Project.Settings.pas',
  DRagLint.Lint.Config in '..\..\src\lint\DRagLint.Lint.Config.pas',
  DRagLint.Lint.ConfigWriter in '..\..\src\lint\DRagLint.Lint.ConfigWriter.pas',
  DRagLint.Core.RuleFiles in '..\..\src\core\DRagLint.Core.RuleFiles.pas',
  DRagLint.Lint.Compliance in '..\..\src\lint\DRagLint.Lint.Compliance.pas';

var
  GPass, GFail: Integer;

procedure Check(const AName: string; ACond: Boolean);
begin
  if ACond then begin Inc(GPass); Writeln('PASS  ', AName); end
  else begin Inc(GFail); Writeln('FAIL  ', AName); end;
end;

const
  CONFIG_JSON =
    '{'#10 +
    '  "disabled": ["magic-number"],'#10 +
    '  "enabled":  ["naming-pascalcase"],'#10 +
    '  "severity": { "object-leak": "error" },'#10 +
    '  "thresholds": { "too-many-parameters": 3, "cyclomatic-complexity": 99 },'#10 +
    '  "profiles": { "ci": { "disabled": ["deep-nesting"] } }'#10 +
    '}'#10;

procedure TestNaming;
var
  Cfg: TLintConfig;
  Path: string;
begin
  // 1. No config -> defaults match the repo conventions.
  Cfg:= TLintConfig.Load('', '');
  Check('naming default class prefix T', Cfg.Naming.ClassPrefix = 'T');
  Check('naming default field prefix F', Cfg.Naming.FieldPrefix = 'F');
  { 1.52.2 owner ruling Q7: param-name-prefix ON, accepted list p, A, Hungarian accepted. }
  Check('naming default param prefix p (preferred)', Cfg.Naming.ParamPrefix = 'p');
  Check('naming default param prefixes p,A', (Length(Cfg.Naming.ParamPrefixes) = 2) and (Cfg.Naming.ParamPrefixes[0] = 'p') and (Cfg.Naming.ParamPrefixes[1] = 'A'));
  Check('naming default param_hungarian allowed', Cfg.Naming.ParamHungarian = 'allowed');
  Check('naming default method PascalCase', Cfg.Naming.MethodCase = 'PascalCase');

  // 2. Override: disable param prefix, change field prefix.
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-naming.json');
  TFile.WriteAllText(Path,
    '{ "naming": { "param_prefix": "", "field_prefix": "Fld" } }', TEncoding.UTF8);
  try
    Cfg:= TLintConfig.Load(Path, '');
    Check('naming param prefix disabled (empty)', Cfg.Naming.ParamPrefix = '');
    Check('naming legacy empty param_prefix empties the accepted list', Length(Cfg.Naming.ParamPrefixes) = 0);
    Check('naming field prefix overridden', Cfg.Naming.FieldPrefix = 'Fld');
    Check('naming class prefix still default', Cfg.Naming.ClassPrefix = 'T');
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;

  // 3. New v0.69 D3 fields: defaults + overrides.
  Cfg:= TLintConfig.Load('', '');
  Check('naming default keyword_case lowercase', Cfg.Naming.KeywordCase = 'lowercase');
  Check('naming default min_identifier_len 3', Cfg.Naming.MinIdentifierLen = 3);
  Check('naming default short_identifier_check off', Cfg.Naming.ShortIdentifierCheck = False);
  Check('naming default hungarian_prefixes nonempty', Length(Cfg.Naming.HungarianPrefixes) > 0);

  Path:= TPath.Combine(TPath.GetTempPath, 'dl-naming-d3.json');
  TFile.WriteAllText(Path,
    '{ "naming": { "keyword_case": "", "min_identifier_len": 5, ' +
    '"short_identifier_check": true, "hungarian_prefixes": ["foo","bar"] } }',
    TEncoding.UTF8);
  try
    Cfg:= TLintConfig.Load(Path, '');
    Check('naming keyword_case overridden empty', Cfg.Naming.KeywordCase = '');
    Check('naming min_identifier_len overridden 5', Cfg.Naming.MinIdentifierLen = 5);
    Check('naming short_identifier_check overridden true', Cfg.Naming.ShortIdentifierCheck = True);
    Check('naming hungarian_prefixes overridden len 2', Length(Cfg.Naming.HungarianPrefixes) = 2);
    Check('naming hungarian_prefixes first foo',
      (Length(Cfg.Naming.HungarianPrefixes) = 2) and (Cfg.Naming.HungarianPrefixes[0] = 'foo'));
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

procedure TestConfig;
var
  Cfg: TLintConfig;
  Path: string;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-cfg-test.json');
  TFile.WriteAllText(Path, CONFIG_JSON, TEncoding.UTF8);
  try
    Cfg:= TLintConfig.Load(Path, '');

    // severity remap
    Check('severity remap object-leak->error',
      Cfg.ApplySeverity('object-leak', 'info') = 'error');
    Check('severity passthrough for unmapped',
      Cfg.ApplySeverity('use-after-free', 'warning') = 'warning');

    // disabled
    Check('disabled magic-number dropped', not Cfg.ShouldKeep('magic-number', False));
    Check('non-disabled kept', Cfg.ShouldKeep('object-leak', False));

    // default-disabled rule re-enabled by config "enabled"
    Check('off-by-default + in enabled -> kept',
      Cfg.ShouldKeep('naming-pascalcase', True));
    Check('off-by-default + NOT enabled -> dropped',
      not Cfg.ShouldKeep('some-other-off-rule', True));

    // thresholds
    Check('threshold override too-many-parameters=3',
      Cfg.ThresholdFor('too-many-parameters', 7) = 3);
    Check('threshold default when unset',
      Cfg.ThresholdFor('too-many-locals', 25) = 25);

    // Profile merge. The semantics are ASYMMETRIC, and deliberately so --
    // e2fcc49 (2026-07-01, "profiles override full config") made LIST fields
    // (disabled, enabled) replace the top-level list WHOLESALE, while MAP
    // fields (severity, thresholds, naming) update per key so base entries the
    // profile omits are inherited. 09e7fd2 walked severity back into the
    // per-key group. See TLintConfig.Load's own doc comment, which states this.
    // This block asserted the pre-e2fcc49 "lists merge" behaviour and had been
    // red ever since, unnoticed because nothing ran tests\lintconfig.
    Cfg:= TLintConfig.Load(Path, 'ci');
    Check('profile ci adds deep-nesting to disabled',
      not Cfg.ShouldKeep('deep-nesting', False));
    // LIST field: 'ci' lists only deep-nesting, so the top-level
    // disabled ["magic-number"] is gone and magic-number is kept again.
    Check('profile REPLACES top-level disabled list wholesale',
      Cfg.ShouldKeep('magic-number', False));
    // MAP fields: 'ci' mentions neither, so both base entries survive.
    Check('profile INHERITS top-level severity (map field, per-key)',
      Cfg.ApplySeverity('object-leak', 'info') = 'error');
    Check('profile INHERITS top-level thresholds (map field, per-key)',
      Cfg.ThresholdFor('too-many-parameters', 7) = 3);

    // --enable composition
    Cfg:= TLintConfig.Load(Path, '');
    Cfg.AddEnabled(['some-other-off-rule']);
    Check('AddEnabled re-includes off-by-default',
      Cfg.ShouldKeep('some-other-off-rule', True));

    // empty path => no-op config
    Cfg:= TLintConfig.Load('', '');
    Check('empty config keeps everything', Cfg.ShouldKeep('magic-number', False) = True);
    Check('empty config default threshold', Cfg.ThresholdFor('too-many-parameters', 7) = 7);
    Check('empty config severity passthrough', Cfg.ApplySeverity('object-leak', 'info') = 'info');
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

procedure TestAutoFix;
var
  Cfg, Cfg2: TLintConfig;
  Path, Json: string;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-autofix-test.json');
  TFile.WriteAllText(Path,
    '{ "autofix": ["redundant-cast"] }', TEncoding.UTF8);
  try
    // 1. load + read
    Cfg:= TLintConfig.Load(Path, '');
    Check('autofix redundant-cast is IsAutoFix=True', Cfg.IsAutoFix('redundant-cast'));
    Check('autofix self-assignment is IsAutoFix=False', not Cfg.IsAutoFix('self-assignment'));

    // 2. independence from enabled/disabled: autofix does not add to the
    // enabled list, and adding to enabled does not add to autofix.
    Check('autofix rule not in EnabledIds', Length(Cfg.EnabledIds) = 0);
    Cfg.AddEnabled(['redundant-cast']);
    Check('enabling autofix rule keeps IsAutoFix true', Cfg.IsAutoFix('redundant-cast'));
    Check('enabling a rule does not add it to autofix',
      not Cfg.IsAutoFix('some-newly-enabled-rule'));
    Cfg.AddDisabled(['redundant-cast']);
    Check('disabling an autofix rule keeps IsAutoFix true (independent)',
      Cfg.IsAutoFix('redundant-cast'));

    // 3. AddAutoFix works in memory; the WRITER drops the retired "autofix" key
    // (490be45a, 1.37.0: every autofix is default-ON, "autofix_off" is the only
    // brake) and round-trips "autofix_off" instead.
    Cfg2:= TLintConfig.Load(Path, '');
    Cfg2.AddAutoFix(['self-assignment']);
    Check('AddAutoFix adds without removing prior', Cfg2.IsAutoFix('redundant-cast'));
    Check('AddAutoFix adds new id', Cfg2.IsAutoFix('self-assignment'));
    Check('AutoFixIds length 2', Length(Cfg2.AutoFixIds) = 2);
    Cfg2.SetAutoFixOff(['redundant-cast']);

    Json:= TLintConfigWriter.ToJson(Cfg2);
    Check('serialized json drops the retired autofix key', Pos('"autofix"', Json) = 0);
    Check('serialized json contains autofix_off key', Pos('"autofix_off"', Json) > 0);
    Check('serialized json contains the brake rule id', Pos('redundant-cast', Json) > 0);
    Check('serialized json does not leak the autofix-only id', Pos('self-assignment', Json) = 0);

    TFile.WriteAllText(Path, Json, TEncoding.UTF8);
    Cfg2:= TLintConfig.Load(Path, '');
    Check('reload after round-trip: autofix_off redundant-cast kept', Cfg2.IsAutoFixOff('redundant-cast'));
    Check('reload after round-trip: unrelated rule not autofix_off', not Cfg2.IsAutoFixOff('self-assignment'));
    Check('reload after round-trip: retired autofix list is gone', Length(Cfg2.AutoFixIds) = 0);
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

{ D9: `ifdef_allow` is a top-level key the RAD Studio options frame now edits.
  Part 1 VERIFIES the old claim that SaveToFile preserves it; part 2 is the
  new behaviour -- an edited IfdefAllow must reach the file, and clearing it
  must remove the key rather than resurrect the on-disk value. }
procedure TestIfdefAllow;
var
  Cfg : TLintConfig;
  Path: string;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-ifdef-allow-test.json');
  TFile.WriteAllText(Path,
    '{ "ifdef_allow": ["TRACE_BP", "NOABLAS"], "exclude_paths": ["vendor"] }', TEncoding.ASCII);
  try
    // 1. preservation through an unrelated edit
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('I1 ifdef_allow loaded', Length(Cfg.IfdefAllow) = 2);
    TLintConfigWriter.SetThreshold(Cfg, 'deep-nesting', 7);
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('I1 ifdef_allow survives an unrelated save', Length(Cfg.IfdefAllow) = 2);
    Check('I1b a key the writer does not own survives too',
      Pos('exclude_paths', TFile.ReadAllText(Path)) > 0);

    // 2. an edit is written
    Cfg.IfdefAllow:= ['TRACE_CODESITE'];
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('I2 edited ifdef_allow is written',
      (Length(Cfg.IfdefAllow) = 1) and (Cfg.IfdefAllow[0] = 'TRACE_CODESITE'));

    // 3. clearing removes it
    Cfg.IfdefAllow:= nil;
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('I3 cleared ifdef_allow stays cleared', Length(Cfg.IfdefAllow) = 0);
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

{ L5:WriteAnsiCrlf wrote Ord(Ch) into a BYTE, so every character above #255
  was silently TRUNCATED to its low byte and #128..#255 went out as raw
  non-ASCII bytes -- a data change and an encoding-policy breach, with no
  error. It now escapes every non-ASCII UTF-16 unit as a JSON \uXXXX escape:
  the file stays strict 7-bit ASCII and the value round-trips exactly. }
procedure TestNonAsciiEscaped;
const
  // e-acute (Latin-1), a CJK ideograph, and a surrogate PAIR (U+1F600).
  VAL_LATIN1 = 'CAF'#$00C9;
  VAL_CJK    = 'X'#$4E2D;
  VAL_ASTRAL = 'S'#$D83D#$DE00;
var
  Cfg  : TLintConfig;
  Path : string;
  Bytes: TBytes;
  B    : Byte;
  AllAscii: Boolean;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-nonascii-test.json');
  if TFile.Exists(Path) then TFile.Delete(Path);
  try
    Cfg:= TLintConfigWriter.LoadOrDefault('');
    Cfg.IfdefAllow:= [VAL_LATIN1, VAL_CJK, VAL_ASTRAL];
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Bytes:= TFile.ReadAllBytes(Path);
    AllAscii:= True;
    for B in Bytes do
      if B > 127 then AllAscii:= False;
    Check('L5a written file is strict 7-bit ASCII', AllAscii);
    Check('L5b non-ASCII written as \u escape',
      Pos('\U00C9', UpperCase(TEncoding.ASCII.GetString(Bytes))) > 0);
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('L5c three values round-trip', Length(Cfg.IfdefAllow) = 3);
    if Length(Cfg.IfdefAllow) = 3 then
    begin
      Check('L5d Latin-1 value round-trips exactly', Cfg.IfdefAllow[0] = VAL_LATIN1);
      Check('L5e CJK value round-trips exactly',     Cfg.IfdefAllow[1] = VAL_CJK);
      Check('L5f surrogate pair round-trips exactly', Cfg.IfdefAllow[2] = VAL_ASTRAL);
    end;
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

{ 1.38 two-way modernize: "target_compiler" is a scalar a profile overrides, and a
  key the writer does not own -- so it must survive an unrelated save verbatim. }
procedure TestTargetCompiler;
var
  Cfg : TLintConfig;
  Path: string;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-target-compiler-test.json');
  TFile.WriteAllText(Path,
    '{ "target_compiler": "12", "profiles": { "legacy": { "target_compiler": "XE7" }, "plain": { "disabled": ["x"] } } }',
    TEncoding.ASCII);
  try
    Check('TC1 top-level target_compiler loaded', TLintConfig.Load(Path, '').TargetCompiler = '12');
    Check('TC2 a profile overrides it', TLintConfig.Load(Path, 'legacy').TargetCompiler = 'XE7');
    Check('TC3 a profile that does not name it inherits the top level', TLintConfig.Load(Path, 'plain').TargetCompiler = '12');
    Check('TC4 absent key = empty', TLintConfig.Load('', '').TargetCompiler = '');
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    TLintConfigWriter.SetThreshold(Cfg, 'deep-nesting', 7);
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Check('TC5 target_compiler survives an unrelated writer save', TLintConfig.Load(Path, '').TargetCompiler = '12');
    Check('TC6 ... and so does the profile override', TLintConfig.Load(Path, 'legacy').TargetCompiler = 'XE7');
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;

{ BK-SCOPEUI B44 (DISRULE H6): a dock Load -> Save used to copy every project-scope
  rule_overrides "enabled": false entry into the top-level "disabled" array, so reverting the
  override left the rule disabled by a second, invisible copy. }
procedure TestRuleOverrideRoundTrip;
var
  Cfg : TLintConfig;
  Path: string;
  Raw : string;
begin
  Path:= TPath.Combine(TPath.GetTempPath, 'dl-ruleovr-test.json');
  TFile.WriteAllText(Path,
    '{ "disabled": ["plain-off"], "rule_overrides": { ' +
    '"magic-number": { "enabled": false, "reason": "legacy", "date": "2026-11-18" }, ' +
    '"deep-nesting": { "exclude_units": ["uOld"] } } }', TEncoding.ASCII);
  try
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('O1 override still disables the rule', not Cfg.ShouldKeep('magic-number', False));
    Check('O1b top-level disabled still disables', not Cfg.ShouldKeep('plain-off', False));
    Check('O1c an unrelated rule is kept', Cfg.ShouldKeep('other-rule', False));
    TLintConfigWriter.SaveToFile(Path, Cfg);
    Raw:= TFile.ReadAllText(Path);
    Check('O2 save writes the override id once (in rule_overrides), not again in "disabled"', Length(Raw.Split(['"magic-number"'])) = 2);
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('O2b reload: "disabled" holds only the top-level id', (Length(Cfg.DisabledIds) = 1) and (Cfg.DisabledIds[0] = 'plain-off'));
    Check('O2c reload: the override block survives, entry intact', (Length(Cfg.RuleOverrides) = 2) and (Pos('legacy', Raw) > 0));
    Check('O2d reload: the rule is still disabled by the override', not Cfg.ShouldKeep('magic-number', False));

    Check('O3 revert reports it removed the entry', TLintConfigWriter.RevertRuleOverride(Path, 'magic-number'));
    Cfg:= TLintConfigWriter.LoadOrDefault(Path);
    Check('O3b after revert the rule runs again', Cfg.ShouldKeep('magic-number', False));
    Check('O3c the other override stays', (Length(Cfg.RuleOverrides) = 1) and Cfg.IsRuleExcludedInUnit('deep-nesting', 'uOld'));
    Check('O3d top-level disabled untouched by the revert', not Cfg.ShouldKeep('plain-off', False));
    Check('O4 reverting an id with no override reports False', not TLintConfigWriter.RevertRuleOverride(Path, 'magic-number'));
    Check('O5 reverting the last entry drops the block', TLintConfigWriter.RevertRuleOverride(Path, 'deep-nesting')
      and (Pos('rule_overrides', TFile.ReadAllText(Path)) = 0));
  finally
    if TFile.Exists(Path) then TFile.Delete(Path);
  end;
end;
{ REVFIX-162A S2: "ide_required_units" belongs to the config that gave it.
  Loading config A (key = zz) and then config B (no key) must leave B with the
  default cx, dx -- before the fix the list was a process-wide global that B
  inherited from A (serve / LSP / plugin linting two projects). }
procedure TestIdeRequiredUnitsPerConfig;
var
  PathA, PathB: string;
  A, B, D     : TLintConfig;
begin
  PathA:= TPath.Combine(TPath.GetTempPath, 'dl-ideunits-a-' + IntToStr(Random(MaxInt)) + '.json');
  PathB:= TPath.Combine(TPath.GetTempPath, 'dl-ideunits-b-' + IntToStr(Random(MaxInt)) + '.json');
  try
    TFile.WriteAllText(PathA, '{ "ide_required_units": [" ZZ "] }');
    TFile.WriteAllText(PathB, '{ "disabled": ["magic-number"] }');
    A:= TLintConfig.Load(PathA, '');
    B:= TLintConfig.Load(PathB, '');
    Check('IR1 config A keeps its own list (trimmed, lower-cased)',
      string.Join(',', A.EffectiveIdeRequiredUnits) = 'zz');
    Check('IR2 config B (no key) loaded AFTER A gets the default, not A''s list',
      string.Join(',', B.EffectiveIdeRequiredUnits) = 'cx,dx');
    Check('IR3 config A is unchanged by loading B',
      string.Join(',', A.EffectiveIdeRequiredUnits) = 'zz');
    D:= TLintConfig.Load('', '');
    Check('IR4 no config at all: default cx,dx', string.Join(',', D.EffectiveIdeRequiredUnits) = 'cx,dx');
  finally
    if TFile.Exists(PathA) then TFile.Delete(PathA);
    if TFile.Exists(PathB) then TFile.Delete(PathB);
  end;
end;

begin
  GPass:= 0; GFail:= 0;
  try
    TestIdeRequiredUnitsPerConfig;
    TestConfig;
    TestNaming;
    TestAutoFix;
    TestIfdefAllow;
    TestNonAsciiEscaped;
    TestTargetCompiler;
    TestRuleOverrideRoundTrip;
  except
    on E: Exception do begin Writeln('EXCEPTION ', E.ClassName, ': ', E.Message); Inc(GFail); end;
  end;
  Writeln('');
  Writeln(Format('lintconfig-tests: %d pass / %d fail / %d total', [GPass, GFail, GPass + GFail]));
  if GFail > 0 then Halt(1) else Halt(0);
end.
