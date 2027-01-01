unit DLT.T4gs3.RunFlagVerbMap;

/// <summary>Twin of run_flag_verb_map.ps1: the per-verb flag map (flag -> TArgs field -> reader -> verb) proved on
/// planted Pascal (comments, strings, {$IFDEF}s, alias fold, refusal-only reads), then derived from the real
/// src\cli\DRagLint.CLI.pas and held against --help: alias table two-way, canonical-only help lines, the pinned
/// cross-verb set, and the ratcheted per-verb gap baseline.</summary>
/// <remarks>Same 43 checks as the runner (one test per Check line, same names). Built on the Delphi port of
/// lib\CliFlagVerbMap.ps1 (DLT.T4gs3.FlagVerbMap); --help is read from the SPAWNED engine (DLTESTER_ENGINE_EXE),
/// everything else is source text. Category t4gs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flag_verb_map.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs3')]
  TDLT4gs3RunFlagVerbMapTest = class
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
    procedure T1RunFlagVerbMapCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4gs3.FlagVerbMap;

const
  { 102 at 26 commands until 2.11. Since 2.12 --help lists each option of the registry that no line of the command names, so a new gap
    is closed by the flags of features\entries, not by a higher number here. }
  BASELINE_CELLS = 0;
  BASELINE_VERBS = 0;
  MIN_VERBS = 50;
  MIN_FLAGS = 100;
  MIN_GROUPS = 4;
  MAX_FB_FLAGS = 20;
  CRLF = #13#10;
  FLAG_RX = '--[A-Za-z][A-Za-z0-9-]*';
  ALIAS_ROW_RX = '^\s{2}(-\S+)\s+also:\s+(.*)$';
  { 2.10: --rules-dir is read before the dispatch (UseRulesFolder), so that the data files of every command come from that folder }
  EXPECTED_GLOBAL: array[0..11] of string = ('--config', '--db', '--dir', '--enable', '--in', '--no-create', '--platform', '--project',
    '--rule', '--rules-dir', '--target-compiler', '--unit');
  // 1.70 INT-170: --verify-edits / --verify-strict are accepted by ParseArgs ONLY for rename and lint (MatchText(Result.Command,
  // ['rename', 'lint']) at the parse); the map does not model a parse-time verb guard, so it charges them to every verb that
  // shares the lint routine (lint-all, lint-project, check-ast), where the parser never sets them. Both are on lint's and
  // rename's --help lines.
  // 2.1 INT21h: --preview-json is accepted ONLY for the refactor verbs (MatchText(Result.Command, PREVIEW_JSON_VERBS) at the
  // parse); the map charges it to check-ast / lint-all / lint-project, which share a routine reading Args.PreviewJson but never get it.
  EXEMPT: array[0..9] of string = ('--expr', '--from-block', '--selftest-fts5', '--selftest-schema', '--use-ignore', '--dir',
    '--target', '--verify-edits', '--verify-strict', '--preview-json');
  { The map charges these to the command, and the command does nothing with them: the parser sets them for the other extract command only,
    or they reach the settings of the rules, of which the command reads the excluded folders. --help must not offer them. }
  WITHOUT_EFFECT: array[0..14] of string = ('extract-interface --base-unit', 'extract-superclass --own-unit', 'check-init --repo',
    'allow --taint-profile', 'document --disable', 'document --fix-rule', 'document --stand-in-for', 'document --taint-profile',
    'document-all --disable', 'document-all --fix-rule', 'document-all --stand-in-for', 'document-all --taint-profile',
    'exceptions-sync --disable', 'exceptions-sync --stand-in-for', 'exceptions-sync --taint-profile');
  // $KnownNoField of the runner: every flag that binds no TArgs field, named (the WHY lives in the runner).
  // 1.70 INT-170: --max-dependants and --stdin are parsed by verify-edit itself (DRagLint.CLI.VerifyEdit), not into TArgs.
  KNOWN_NO_FIELD: TArray<string> = ['--build-in-project', '--sites', '--sites-file', '--budget-s', '--in-flight', '--facts', '--max-dependants', '--case-sensitive', '--clientProcessId', '--manifest', '--output-encoding',
    '--stdio', '--ctor-wide', '--prepare-queries', '--dfm', '--project-dfms', '--charset', '--table', '--step-size', '--progress-form',
    '--field-marks', '--header-hints', { 2.15 SCHEMA315: repo describe and repo write-grid read them from the command line }
    '--code-dir', '--server-dir', '--client-dir', '--save-form', '--timestamp-bind', '--domain-bind', '--stream-form', '--base-units', '--begin-end', '--field-events', '--datamodule', '--backup-name', '--event', '--from-column',
    '--to-column', '--fields', '--per-field', '--property', '--only-status', '--include-agree', '--absent-votes', '--skip', '--other-connection', '--links', '--overwrite-edited', '--stats', '--unit-file', '--dataset',
    '--workers', '--hook', '--safe-path', '--backup-dir', '--verify', '--keep', '--ddl', '--select', '--local', '--sample',
    '--seed', '--warmup-ms', '--delphi-lsp-config', '--columns', '--field', '--form', '--impl', '--kinds', '--tables',
    '--view', '--server-unit', '--mode', '--plan-dir', '--seed-dir', '--backup-manifest', '--for-swap', '--legacy',
    '--discard', '--include-edited', '--map', '--to-bytetag', '--before', '--after', '--run', '--run-dir', '--no-manifest', '--legacy-exit-codes', '--new-key-reply', '--list-delete', '--clean-uses',
    '--fix-callers', '--tests-dir', '--via-modules', '--no-user-defaults',
    // 2.4 FIELDIMP24: repo import-fields parses these itself (DRagLint.CLI.RepoImportFields.FlagValue), not into TArgs.
    '--conn-env', '--conn-file', '--password-stdin', '--table-prefix', '--text-size', '--zone',
    // 2.9 FEV29-D: repo read-orm reads its sizes itself (DRagLint.CLI.RepoOrmRead), not into TArgs.
    '--size',
    // 2.2 LSPSTATS: lsp-stats parses --dl-version and --examples itself (DRagLint.CLI.LspStats), not into TArgs.
    '--dl-version', '--examples',
    // 2.5 ORMDDL25: repo ddl parses these itself (DRagLint.CLI.RepoRegen.ParseRegenArgs), not into TArgs.
    '--phase', '--constraints-late', '--none-record',
    // 2.14 LIKETHAT314: repo setup-like reads these from ParamStr, not into TArgs.
    '--to-dataset', '--to-view', '--undo',
    // 2.14 SUGGEST315: repo suggest-by-name reads this from ParamStr, not into TArgs.
    '--offers-only',
    // 2.14 PREVIEW315: repo preview-change reads these from ParamStr, not into TArgs.
    '--change', '--max-places', '--html',
    // 2.9 FEV29: repo event-side, repo describe and repo sync-events read these from ParamStr, not into TArgs.
    '--derive', '--event-sides', '--set', '--server-project', '--targets', '--to-server',
    // 2.16 FIELDREPO316: repo sync-events and repo gen-orm / update-orm read these from ParamStr, not into TArgs.
    '--from-repository', '--field-labels'];

type
  TGap = record
    Rows: TArray<TPair<string, string>>;   // verb -> missing flags joined by ' '
    Total: Integer;
    Missing: Integer;
    NoBlock: TArray<string>;
  end;

function Canonical(const pFlag: string; pAliasOf: TDictionary<string, string>): string;
begin
  if not pAliasOf.TryGetValue(pFlag, Result) then Result:= pFlag;
end;

/// Get-VerbGap of the runner.
{ The gap rows as 'verb: flags; ...', so a grown gap names what lost its help line. }
function GapRowsText(const pGap: TGap): string;
begin
  Result:= '';
  for var R: TPair<string, string> in pGap.Rows do
    Result:= Result + R.Key + ': ' + R.Value + '; ';
end;

function VerbGap(pVerbFlags: TT4gSetMap; pBlocks: TT4gSetMap; pHelpSet, pGlobal: TT4gStrSet; const pExempt: array of string;
  pAliasOf: TDictionary<string, string>): TGap;
begin
  var Rows: TList<TPair<string, string>>:= TList<TPair<string, string>>.Create;
  var NoBlock: TList<string>:= TList<string>.Create;
  try
    Result.Total:= 0;
    Result.Missing:= 0;
    for var Verb: string in pVerbFlags.SortedKeys do
    begin
      var Blk: TT4gStrSet;
      if not pBlocks.TryGetValue(Verb, Blk) then
      begin
        NoBlock.Add(Verb);
        Continue;
      end;
      var Folded: TList<string>:= TList<string>.Create;
      try
        for var F: string in pVerbFlags[Verb].Sorted do Folded.Add(Canonical(F, pAliasOf));
        var Want: TList<string>:= TList<string>.Create;
        var Miss: TList<string>:= TList<string>.Create;
        try
          for var F: string in TT4gFlagVerbMap.SortUniqueCI(Folded.ToArray) do
            if pHelpSet.Contains(F) and not pGlobal.Contains(F) and not TT4gFlagVerbMap.HasCI(pExempt, F) and
              not TT4gFlagVerbMap.HasCI(WITHOUT_EFFECT, Verb + ' ' + F) then Want.Add(F);
          for var F: string in Want do
            if not Blk.Contains(F) then Miss.Add(F);
          Inc(Result.Total, Want.Count);
          Inc(Result.Missing, Miss.Count);
          if Miss.Count > 0 then Rows.Add(TPair<string, string>.Create(Verb, string.Join(' ', Miss.ToArray)));
        finally
          Miss.Free;
          Want.Free;
        end;
      finally
        Folded.Free;
      end;
    end;
    Result.Rows:= Rows.ToArray;
    Result.NoBlock:= NoBlock.ToArray;
  finally
    NoBlock.Free;
    Rows.Free;
  end;
end;

/// Get-ParserAliasGroups of the runner: every `(A = 'x') or (A = 'y')` line is an alias group.
function ParserAliasGroups(const pCliText: string): TArray<string>;
begin
  var Gate: TRegEx:= TRegEx.Create('\(A\s*=\s*''-[^'']*''\)\s*or\s*\(A\s*=\s*''-', [roIgnoreCase]);
  var Lit: TRegEx:= TRegEx.Create('A\s*=\s*''(-[^'']*)''');
  var L: TList<string>:= TList<string>.Create;
  try
    for var Line: string in TT4gFlagVerbMap.SplitLines(pCliText) do
    begin
      if not Gate.IsMatch(Line) then Continue;
      var Lits: TList<string>:= TList<string>.Create;
      try
        for var M: TMatch in Lit.Matches(Line) do Lits.Add(M.Groups[1].Value);
        if Lits.Count >= 2 then
        begin
          var A: TArray<string>:= Lits.ToArray;
          TArray.Sort<string>(A, TStringComparer.Ordinal);
          L.Add(string.Join(' ', A));
        end;
      finally
        Lits.Free;
      end;
    end;
    Result:= TT4gFlagVerbMap.SortUniqueCI(L.ToArray);
  finally
    L.Free;
  end;
end;

/// Get-AliasTokenRx of the runner.
function AliasTokenRx(const pAlias: string): string;
begin
  Result:= '(?<![A-Za-z0-9-])' + TRegEx.Escape(pAlias) + '(?![A-Za-z0-9-])';
end;

/// Compare-Object of two string lists (case-insensitive): '<only-in-A tag>x' / '<only-in-B tag>y'.
function CompareSets(const pRef, pDiff: array of string; const pRefOnly, pDiffOnly: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pRef do
      if not TT4gFlagVerbMap.HasCI(pDiff, S) then L.Add(Format(pRefOnly, [S]));
    for var S: string in pDiff do
      if not TT4gFlagVerbMap.HasCI(pRef, S) then L.Add(Format(pDiffOnly, [S]));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function Plant: string;
begin
  Result:= 'function DoPlanted(const AArgs: TArgs): Integer;' + CRLF +
    'begin' + CRLF +
    '  { a brace comment naming AArgs.ZzInBraceComment and Result.ZzInBraceComment }' + CRLF +
    '  // a line comment naming AArgs.ZzInLineComment' + CRLF +
    '  (* an old-style comment naming AArgs.ZzInOldComment *)' + CRLF +
    '  Writeln(''a string literal naming AArgs.ZzInString and a fake {$IFDEF} directive'');' + CRLF +
    '  Result:= AArgs.ZzPlainlyRead;' + CRLF +
    '  {$IFDEF WIN32}' + CRLF +
    '  Result:= AArgs.ZzInDeadBranch;' + CRLF +
    '  {$ELSE}' + CRLF +
    '  Result:= AArgs.ZzInLiveBranch;' + CRLF +
    '  {$ENDIF}' + CRLF +
    '  {$IFDEF ZZ_NO_RULING_FOR_THIS}' + CRLF +
    '  Result:= AArgs.ZzInUnevaluatedBranch;' + CRLF +
    '  {$ENDIF}' + CRLF +
    'end;';
end;

function CountRule(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '\bArgs\.Rule\b').Count;
end;

procedure TDLT4gs3RunFlagVerbMapTest.SetupFixture;  // dl:ok method-too-long@0a11 -- REVIEWED 2026-12-06 DTEST4G: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the run state
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= TDLPaths.RepoRoot;
  var Exe: string:= TDLPaths.EngineExe;
  FRec.Add('engine exe present', (Exe <> '') and TFile.Exists(Exe), Exe);
  if not ((Exe <> '') and TFile.Exists(Exe)) then Exit;
  var Cli: string:= TPath.Combine(Repo, 'src\cli\DRagLint.CLI.pas');
  FRec.Add('CLI source present', TFile.Exists(Cli), Cli);

  // --- planted cases (comment / string literal / inactive {$IFDEF})
  var PlantText: string:= Plant;
  var Pl: TT4gProjections:= TT4gFlagVerbMap.Lex(PlantText);
  var Plr: TT4gResolved:= TT4gFlagVerbMap.ResolveConditionals(Pl.NoComments, Pl.Code);
  var Seen: TT4gStrSet:= TT4gStrSet.Create;
  try
    for var M: TMatch in TRegEx.Matches(Plr.Code, '\bAArgs\.([A-Za-z_][A-Za-z0-9_]*)') do Seen.Add(M.Groups[1].Value);
    FRec.Add('CONTROL a plain AArgs read IS found (else every absence below is vacuous)', Seen.Contains('ZzPlainlyRead'),
      'if this fails, every PLANT assertion below is vacuous');
    FRec.Add('CONTROL the lexer preserves length, so offsets stay true',
      (Length(Pl.NoComments) = Length(PlantText)) and (Length(Pl.Code) = Length(PlantText)),
      Format('in=%d nc=%d cd=%d', [Length(PlantText), Length(Pl.NoComments), Length(Pl.Code)]));
    FRec.Add('PLANT a read inside a { brace comment } is not a read', not Seen.Contains('ZzInBraceComment'));
    FRec.Add('PLANT a read inside a // line comment is not a read', not Seen.Contains('ZzInLineComment'));
    FRec.Add('PLANT a read inside an (* old comment *) is not a read', not Seen.Contains('ZzInOldComment'));
    FRec.Add('PLANT a read inside a string literal is not a read', not Seen.Contains('ZzInString'));
    FRec.Add('PLANT a read in an INACTIVE {$IFDEF WIN32} branch is dropped', not Seen.Contains('ZzInDeadBranch'));
    FRec.Add('PLANT a read in the ACTIVE {$ELSE} branch survives', Seen.Contains('ZzInLiveBranch'));
    FRec.Add('PLANT an UNRULED {$IFDEF} keeps its branch (superset, not a silent drop)', Seen.Contains('ZzInUnevaluatedBranch'));
    FRec.Add('PLANT the unruled directive is NAMED, not swallowed',
      (Length(Plr.Unevaluated) = 1) and TRegEx.IsMatch(Plr.Unevaluated[0], 'ZZ_NO_RULING_FOR_THIS', [roIgnoreCase]),
      'unevaluated: ' + string.Join(' ', Plr.Unevaluated));
    var Stray: TList<string>:= TList<string>.Create;
    try
      for var U: string in Plr.Unevaluated do
        if not TRegEx.IsMatch(U, 'ZZ_NO_RULING_FOR_THIS', [roIgnoreCase]) then Stray.Add(U);
      FRec.Add('PLANT a {$IFDEF} inside a STRING LITERAL opens no conditional', Stray.Count = 0,
        'stray directive(s): ' + string.Join(' ', Stray.ToArray));
    finally
      Stray.Free;
    end;
  finally
    Seen.Free;
  end;

  // --- planted cases (alias fold)
  var PAlias: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var PNoAlias: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var PVerbs: TT4gSetMap:= TT4gSetMap.Create;
  var PBlocks: TT4gSetMap:= TT4gSetMap.Create;
  var PHelp: TT4gStrSet:= TT4gStrSet.Create;
  var PNone: TT4gStrSet:= TT4gStrSet.Create;
  try
    PAlias.Add('--zz-short', '--zz-canon');
    for var F: string in ['--zz-canon', '--zz-short', '--zz-undoc', '--zz-named'] do
    begin
      PVerbs.Ensure('zz-verb').Add(F);
      PHelp.Add(F);
    end;
    PBlocks.Ensure('zz-verb').Add('--zz-canon');
    PBlocks['zz-verb'].Add('--zz-named');
    var Pg: TGap:= VerbGap(PVerbs, PBlocks, PHelp, PNone, [], PAlias);
    var PgFlags: string:= '';
    for var R: TPair<string, string> in Pg.Rows do PgFlags:= PgFlags + R.Value + ';';
    FRec.Add('CONTROL an undocumented NON-alias flag is still counted after the fold',
      (Pg.Missing = 1) and (Length(Pg.Rows) = 1) and SameText(Pg.Rows[0].Value, '--zz-undoc'),
      Format('missing=%d flags=%s', [Pg.Missing, PgFlags]));
    FRec.Add('PLANT an alias of a flag the line names is one option, not a second cell', Pg.Total = 3,  // dl:ok magic-literal@f703 -- REVIEWED 2026-12-06 DTEST4G: expected number or byte copied from the runner check
      Format('consumes=%d (canon+short fold to 1, + undoc + named)', [Pg.Total]));
    var Pg2: TGap:= VerbGap(PVerbs, PBlocks, PHelp, PNone, [], PNoAlias);
    FRec.Add('CONTROL without the alias table the same alias IS a missing cell (the fold is what removes it)', Pg2.Missing = 2,
      Format('missing=%d', [Pg2.Missing]));
  finally
    PNone.Free;
    PHelp.Free;
    PBlocks.Free;
    PVerbs.Free;
    PNoAlias.Free;
    PAlias.Free;
  end;
  var PTxt: string:= '  drag-lint zz-verb [--zz-short <f>]' + CRLF + 'Flag aliases:' + CRLF + '  --zz-canon          also: --zz-short' + CRLF;
  var PLeak: Integer:= 0;
  for var L: string in TT4gFlagVerbMap.SplitLines(PTxt) do
    if not TRegEx.IsMatch(L, '^\s{2}-\S*\s+also:', [roIgnoreCase]) and TRegEx.IsMatch(L, AliasTokenRx('--zz-short'), [roIgnoreCase]) then
      Inc(PLeak);
  FRec.Add('CONTROL an alias on a verb line IS reported by the leak scan', PLeak = 1, Format('leaks=%d', [PLeak]));
  FRec.Add('CONTROL the alias token regex does not match a longer flag',
    (not TRegEx.IsMatch('--include-mode', AliasTokenRx('--in'), [roIgnoreCase])) and TRegEx.IsMatch('[--in <f>]', AliasTokenRx('--in'), [roIgnoreCase]));

  // --- planted cases (refusal-only reads)
  var PRefuse: string:= 'begin' + CRLF +
    '  if Args.RuleConflict <> '''' then' + CRLF + '  begin' + CRLF + '    Writeln(ErrOutput, Args.RuleConflict);' + CRLF +
    '    Exit(2);' + CRLF + '  end;' + CRLF +
    '  if Args.Rule.Contains('''') then' + CRLF + '  begin' + CRLF + '    Writeln(ErrOutput, Format('''', [Args.Rule]));' + CRLF +
    '    Exit(2);' + CRLF + '  end;' + CRLF + 'end;';
  var PConsume: string:= 'begin' + CRLF + '  if Args.Rule <> '''' then' + CRLF + '  begin' + CRLF + '    UseTheRule(Args.Rule);' + CRLF +
    '  end;' + CRLF + 'end;';
  var PNoExit: string:= 'begin' + CRLF + '  if Args.Rule.Contains('''') then' + CRLF + '  begin' + CRLF +
    '    Writeln(ErrOutput, Args.Rule);' + CRLF + '  end;' + CRLF + 'end;';
  var LeftRefuse: Integer:= CountRule(TT4gFlagVerbMap.RemoveRefusalOnlyReads(PRefuse, 'Rule'));
  var LeftConsume: Integer:= CountRule(TT4gFlagVerbMap.RemoveRefusalOnlyReads(PConsume, 'Rule'));
  var LeftNoExit: Integer:= CountRule(TT4gFlagVerbMap.RemoveRefusalOnlyReads(PNoExit, 'Rule'));
  FRec.Add('CONTROL the helper sees a plain Args.Rule read (else the absences below are vacuous)', CountRule(PRefuse) = 2);
  FRec.Add('PLANT an `if Args.Rule... then begin .. Exit(2); end` block is refusal-only: no Args.Rule left', LeftRefuse = 0,
    Format('left=%d', [LeftRefuse]));
  FRec.Add('CONTROL an UNDOCUMENTED consumer of Args.Rule (no Exit(2)) still counts as a read', LeftConsume = 2,
    Format('left=%d', [LeftConsume]));
  FRec.Add('CONTROL a block that reads Args.Rule but does not refuse (no Exit(2)) still counts', LeftNoExit = 2,
    Format('left=%d', [LeftNoExit]));
  FRec.Add('PLANT the helper leaves RuleConflict alone (it has its own refusal-only entry)',
    TRegEx.Matches(TT4gFlagVerbMap.RemoveRefusalOnlyReads(PRefuse, 'Rule'), '\bArgs\.RuleConflict\b').Count = 2);

  // --- the map, against the real source
  var Map: TT4gVerbFlagMap:= TT4gFlagVerbMap.VerbFlagMap(Cli);
  try
    FRec.Add('map: verbs derived from the dispatch chain', Map.VerbFlags.Count > MIN_VERBS, Format('(%d verb(s))', [Map.VerbFlags.Count]));
    FRec.Add('map: flags bound to a TArgs field', Map.FlagFields.Count > MIN_FLAGS, Format('(%d flag(s))', [Map.FlagFields.Count]));
    FRec.Add('map: routines with a body', Map.Routines.Count > MIN_FLAGS, Format('(%d routine(s))', [Map.Routines.Count]));
    // @($map.VerbFlags['x']).Count is 1 for an absent key in PowerShell (@($null)); mirrored.
    var Fb: TT4gStrSet;
    var FbCount: Integer:= 1;
    if Map.VerbFlags.TryGetValue('fb-snapshot', Fb) then FbCount:= Fb.Count;
    FRec.Add('no qualified call is read as a call to the dispatcher Run', FbCount < MAX_FB_FLAGS,
      Format('fb-snapshot consumes %d flag(s)', [FbCount]));
    for var V: string in ['index', 'lsp', 'serve', 'resolve-dbs'] do
    begin
      var VS: TT4gStrSet;
      var N: Integer:= 1;
      if Map.VerbFlags.TryGetValue(V, VS) then N:= VS.Count;
      FRec.Add('multi-line dispatch arm resolves: ' + V, N > 0, 'an entry-routine-only dispatch model scores this arm as unresolved and maps none of its flags');
    end;
    var InPlace: string:= '';
    var IP: TT4gStrSet;
    if Map.FlagFields.TryGetValue('--in-place', IP) then InPlace:= string.Join(',', IP.Sorted);
    FRec.Add('a branch GUARD read is not a field binding', SameText(InPlace, 'GhostInPlace'), '--in-place binds ' + InPlace);
    var Known: TArray<string>:= KNOWN_NO_FIELD;
    var NfUnlisted: TList<string>:= TList<string>.Create;
    var NfStale: TList<string>:= TList<string>.Create;
    try
      for var F: string in Map.NoField do
        if not TT4gFlagVerbMap.HasCI(Known, F) then NfUnlisted.Add(F);
      for var F: string in Known do
        if not TT4gFlagVerbMap.HasCI(Map.NoField, F) then NfStale.Add(F);
      FRec.Add('flags that bind no TArgs field are named, not dropped',
        (Length(Map.NoField) > 0) and (NfUnlisted.Count = 0) and (NfStale.Count = 0),
        'unlisted no-field: [' + string.Join(' ', NfUnlisted.ToArray) + '] listed but binds a field now: [' + string.Join(' ', NfStale.ToArray) + ']');
    finally
      NfStale.Free;
      NfUnlisted.Free;
    end;

    // --- the gap vs --help
    var HelpRun: TDLProcResult:= TDLProcess.Run(Exe, ['--help']);
    var HelpText: string:= HelpRun.StdOut + HelpRun.StdErr;
    var Blocks: TT4gSetMap:= TT4gSetMap.Create;
    var HelpSet: TT4gStrSet:= TT4gStrSet.Create;
    var AliasOf: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
    var GlobalFlags: TT4gStrSet:= TT4gStrSet.Create;
    try
      var VerbLine: TRegEx:= TRegEx.Create('^\s{2}drag-lint\s+([a-z][a-z0-9-]*)');
      var Section: TRegEx:= TRegEx.Create('^[A-Z][A-Za-z /]+:\s*$', [roIgnoreCase]);
      var FlagRx: TRegEx:= TRegEx.Create(FLAG_RX);
      var Cur: string:= '';
      for var L: string in TT4gFlagVerbMap.SplitLines(HelpText) do
      begin
        var VM: TMatch:= VerbLine.Match(L);
        if VM.Success then
        begin
          Cur:= VM.Groups[1].Value;
          Blocks.Ensure(Cur);
        end
        else if Section.IsMatch(L) then Cur:= '';
        if Cur <> '' then
          for var M: TMatch in FlagRx.Matches(L) do Blocks[Cur].Add(M.Value);
      end;
      FRec.Add('help: verb blocks parsed', Blocks.Count > MIN_VERBS, Format('(%d block(s))', [Blocks.Count]));
      for var M: TMatch in FlagRx.Matches(HelpText) do HelpSet.Add(M.Value);
      FRec.Add('help: flag set parsed', HelpSet.Count > MIN_FLAGS, Format('(%d flag(s))', [HelpSet.Count]));

      var AliasPath: string:= TPath.Combine(Repo, 'features\flag-aliases.json');
      FRec.Add('alias table present', TFile.Exists(AliasPath), AliasPath);
      var TableGroups: TList<string>:= TList<string>.Create;
      try
        if TFile.Exists(AliasPath) then
        begin
          var Js: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(AliasPath));
          try  // dl:ok nested-try-depth@2639 -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
            for var Row: TJSONValue in (Js.GetValue<TJSONArray>('aliases')) do
            begin
              var Canon: string:= Row.GetValue<string>('canonical');
              var Members: TList<string>:= TList<string>.Create;
              try
                Members.Add(Canon);
                for var A: TJSONValue in Row.GetValue<TJSONArray>('aliases') do
                begin
                  AliasOf.AddOrSetValue(A.Value, Canon);
                  Members.Add(A.Value);
                end;
                var MA: TArray<string>:= Members.ToArray;
                TArray.Sort<string>(MA, TStringComparer.Ordinal);
                TableGroups.Add(string.Join(' ', MA));
              finally
                Members.Free;
              end;
            end;
          finally
            Js.Free;
          end;
        end;
        var TG: TArray<string>:= TT4gFlagVerbMap.SortUniqueCI(TableGroups.ToArray);
        var PG: TArray<string>:= ParserAliasGroups(TFile.ReadAllText(Cli));
        FRec.Add('alias groups read from the parser (else the two-way check below is vacuous)', Length(PG) >= MIN_GROUPS,
          Format('(%d group(s)): %s', [Length(PG), string.Join(' | ', PG)]));
        var GrpDiff: TArray<string>:= CompareSets(PG, TG, 'parser-only[%s]', 'table-only[%s]');
        FRec.Add('alias table == the parser''s alias groups (two-way)', Length(GrpDiff) = 0, 'difference: ' + string.Join(' ', GrpDiff));
      finally
        TableGroups.Free;
      end;

      var AliasRow: TRegEx:= TRegEx.Create(ALIAS_ROW_RX, [roIgnoreCase]);
      var HelpLines: TArray<string>:= TT4gFlagVerbMap.SplitLines(HelpText);
      var Leaks: TList<string>:= TList<string>.Create;
      var Listed: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
      try
        for var L: string in HelpLines do
        begin
          if AliasRow.IsMatch(L) then Continue;
          for var A: string in AliasOf.Keys do
            if TRegEx.IsMatch(L, AliasTokenRx(A), [roIgnoreCase]) then Leaks.Add(A + ' in: ' + L.Trim);
        end;
        FRec.Add('no --help line outside the alias section names an alias (canonical only)', Leaks.Count = 0,
          Format('%d leak(s): %s', [Leaks.Count, string.Join(' | ', Leaks.ToArray)]));
        for var L: string in HelpLines do
        begin
          var AM: TMatch:= AliasRow.Match(L);
          if AM.Success then
            for var T: string in TRegEx.Split(AM.Groups[2].Value, '[,\s]+') do
              if T <> '' then Listed.AddOrSetValue(T, AM.Groups[1].Value);
        end;
        var Unlisted: TList<string>:= TList<string>.Create;
        try  // dl:ok nested-try-depth@91ec -- REVIEWED 2026-12-06 DTEST4G: try-finally per owned object, mirroring the runner scopes; splitting would pass half the run state around
          for var A: TPair<string, string> in AliasOf do
          begin
            var Under: string;
            if not (Listed.TryGetValue(A.Key, Under) and SameText(Under, A.Value)) then Unlisted.Add(A.Key);
          end;
          FRec.Add('every alias is listed once in the --help "Flag aliases:" section, under its canonical flag', Unlisted.Count = 0,
            'not listed (or under the wrong flag): ' + string.Join(' ', Unlisted.ToArray));
        finally
          Unlisted.Free;
        end;
      finally
        Listed.Free;
        Leaks.Free;
      end;

      for var F: string in Map.GlobalFields do
      begin
        var FS: TT4gStrSet;
        if Map.FieldFlags.TryGetValue(F, FS) then
          for var X: string in FS.Sorted do GlobalFlags.Add(Canonical(X, AliasOf));
      end;
      var GlobalDiff: TArray<string>:= CompareSets(EXPECTED_GLOBAL, GlobalFlags.Sorted, '-%s', '+%s');
      FRec.Add('cross-verb flag set is exactly the pinned set (--config --db --dir --in --platform --project --target-compiler)',
        Length(GlobalDiff) = 0, 'difference: ' + string.Join(' ', GlobalDiff));

      var Gap: TGap:= VerbGap(Map.VerbFlags, Blocks, HelpSet, GlobalFlags, EXEMPT, AliasOf);
      FRec.Add('gap has not grown past the recorded baseline (cells)', Gap.Missing <= BASELINE_CELLS,
        Format('%d > %d', [Gap.Missing, BASELINE_CELLS]));
      FRec.Add('gap has not grown past the recorded baseline (verbs)', Length(Gap.Rows) <= BASELINE_VERBS,
        Format('%d > %d', [Length(Gap.Rows), BASELINE_VERBS]) + ' -- ' + GapRowsText(Gap));
    finally
      GlobalFlags.Free;
      AliasOf.Free;
      HelpSet.Free;
      Blocks.Free;
    end;
  finally
    Map.Free;
  end;
end;

procedure TDLT4gs3RunFlagVerbMapTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs3RunFlagVerbMapTest.T1RunFlagVerbMapCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RunFlagVerbMapCheck', ['engine exe present',
    'CLI source present',
    'CONTROL a plain AArgs read IS found (else every absence below is vacuous)',
    'CONTROL the lexer preserves length, so offsets stay true',
    'PLANT a read inside a { brace comment } is not a read',
    'PLANT a read inside a // line comment is not a read',
    'PLANT a read inside an (* old comment *) is not a read',
    'PLANT a read inside a string literal is not a read',
    'PLANT a read in an INACTIVE {$IFDEF WIN32} branch is dropped',
    'PLANT a read in the ACTIVE {$ELSE} branch survives',
    'PLANT an UNRULED {$IFDEF} keeps its branch (superset, not a silent drop)',
    'PLANT the unruled directive is NAMED, not swallowed',
    'PLANT a {$IFDEF} inside a STRING LITERAL opens no conditional',
    'CONTROL an undocumented NON-alias flag is still counted after the fold',
    'PLANT an alias of a flag the line names is one option, not a second cell',
    'CONTROL without the alias table the same alias IS a missing cell (the fold is what removes it)',
    'CONTROL an alias on a verb line IS reported by the leak scan',
    'CONTROL the alias token regex does not match a longer flag',
    'CONTROL the helper sees a plain Args.Rule read (else the absences below are vacuous)',
    'PLANT an `if Args.Rule... then begin .. Exit(2); end` block is refusal-only: no Args.Rule left',
    'CONTROL an UNDOCUMENTED consumer of Args.Rule (no Exit(2)) still counts as a read',
    'CONTROL a block that reads Args.Rule but does not refuse (no Exit(2)) still counts',
    'PLANT the helper leaves RuleConflict alone (it has its own refusal-only entry)',
    'map: verbs derived from the dispatch chain',
    'map: flags bound to a TArgs field',
    'map: routines with a body',
    'no qualified call is read as a call to the dispatcher Run',
    'multi-line dispatch arm resolves: index',
    'multi-line dispatch arm resolves: lsp',
    'multi-line dispatch arm resolves: serve',
    'multi-line dispatch arm resolves: resolve-dbs',
    'a branch GUARD read is not a field binding',
    'flags that bind no TArgs field are named, not dropped',
    'help: verb blocks parsed',
    'help: flag set parsed',
    'alias table present',
    'alias groups read from the parser (else the two-way check below is vacuous)',
    'alias table == the parser''s alias groups (two-way)',
    'no --help line outside the alias section names an alias (canonical only)',
    'every alias is listed once in the --help "Flag aliases:" section, under its canonical flag',
    'cross-verb flag set is exactly the pinned set (--config --db --dir --in --platform --project --target-compiler)',
    'gap has not grown past the recorded baseline (cells)',
    'gap has not grown past the recorded baseline (verbs)']);
  TDUnitX.RegisterTestFixture(TDLT4gs3RunFlagVerbMapTest);

end.
