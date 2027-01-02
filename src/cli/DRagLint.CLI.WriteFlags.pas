unit DRagLint.CLI.WriteFlags;

{ 2.10 TAILS300C: the command line has one parser, so every command accepts the flags that say HOW sources are written -- also a
  command that never reads them. `unwith --apply --no-compile-gate` built all the same, `lint --fix --apply --dry-run` wrote. One
  table says which of these flags a source-writing command obeys; the others are refused before anything is written. }

interface

uses
  DRagLint.CLI.Common;

/// <summary>The refusal of a flag about writing that the command would ignore.</summary>
/// <param name="pArgs">The parsed command line.</param>
/// <returns>The error line; '' when the run writes no source, the command is not in the table or every flag is obeyed.</returns>
/// <remarks>Judged are --dry-run, --plan and --diff (beside --apply), --no-backup, --no-compile, --compile-gate, --no-compile-gate,
/// --rsvars, --build-timeout and --build-in-project. A run that writes nothing is never refused. --compile-gate passes on a command that always builds.
/// The commands that parse their own flags (font-replace, form-realign, form-colours, format-method, undo-change, datamodule, uses-recover) refuse an unknown one themselves.</remarks>
function IgnoredWriteFlag(const pArgs: TArgs): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.Refactor.BuildOutputs;  // dl:unit DRagLint.Refactor.BuildOutputs accepted -- the switch --build-in-project and its value belong to the unit that decides where a check build writes

type
  TWriteFlag = (wfDryRun, wfPlan, wfDiff, wfNoBackup, wfNoCompile, wfCompileGate, wfNoCompileGate, wfRsVars, wfBuildTimeout, wfBuildInProject);
  TWriteFlags = set of TWriteFlag;

  TWriter = record
    Verb: string;       { a command, or `repo` / `rules` with its sub-command }
    Obeys: TWriteFlags; { read by the command, or answered by it with a message of its own }
  end;

const
  FLAG_NAMES: array[TWriteFlag] of string = ('--dry-run', '--plan', '--diff', '--no-backup', '--no-compile', '--compile-gate',
    '--no-compile-gate', '--rsvars', '--build-timeout', CBuildInProjectFlag);
  BUILD = [wfRsVars, wfBuildTimeout, wfBuildInProject, wfCompileGate]; { always built, or built unless --no-compile-gate says not }
  GATED = BUILD + [wfNoBackup, wfNoCompileGate];
  PROVED = BUILD + [wfNoBackup, wfNoCompile];
  LINT_FIX = GATED;
  REDUNDANT_CAST = 'redundant-cast'; { its fix has a run of its own, which reads --no-compile }

  WRITERS: array[0..48] of TWriter = (
    (Verb: 'lint';                     Obeys: LINT_FIX),
    (Verb: 'lint-all';                 Obeys: LINT_FIX),
    (Verb: 'lint-project';             Obeys: LINT_FIX),
    (Verb: 'check-ast';                Obeys: LINT_FIX),
    (Verb: 'unwith';                   Obeys: BUILD + [wfNoBackup, wfPlan]),
    (Verb: 'cycles';                   Obeys: PROVED + [wfPlan]),
    (Verb: 'narrow-param';             Obeys: PROVED),
    (Verb: 'extract-interface';        Obeys: PROVED),
    (Verb: 'lazy-init';                Obeys: PROVED),
    (Verb: 'rename';                   Obeys: PROVED + [wfPlan, wfDryRun]),
    (Verb: 'change-signature';         Obeys: GATED + [wfPlan]),
    (Verb: 'create-overload';          Obeys: GATED + [wfPlan]),
    (Verb: 'extract-superclass';       Obeys: GATED + [wfPlan]),
    (Verb: 'move-member';              Obeys: GATED + [wfPlan]),
    (Verb: 'create-enum-helper';       Obeys: GATED),
    (Verb: 'extract-method';           Obeys: GATED),
    (Verb: 'find-unit';                Obeys: GATED),
    (Verb: 'safe-delete';              Obeys: GATED),
    (Verb: 'document';                 Obeys: [wfNoBackup]),
    (Verb: 'document-all';             Obeys: [wfNoBackup]),
    (Verb: 'doc-forget';               Obeys: [wfNoBackup]),
    (Verb: 'convert-apply';            Obeys: [wfNoBackup]),
    (Verb: 'allow';                    Obeys: []),
    (Verb: 'exceptions-sync';          Obeys: []),
    (Verb: 'shared-unit';              Obeys: []),
    (Verb: 'uses-fix';                 Obeys: []),
    (Verb: 'reconcile-project';        Obeys: []),
    (Verb: 'bookmarks-strip';          Obeys: []),
    (Verb: 'bookmarks-restore';        Obeys: []),
    (Verb: 'format';                   Obeys: [wfDryRun, wfDiff]),
    (Verb: 'rules disable';            Obeys: []),
    (Verb: 'rules enable';             Obeys: []),
    (Verb: 'repo gen-orm';             Obeys: [wfNoBackup]),
    (Verb: 'repo update-orm';          Obeys: [wfNoBackup]),
    (Verb: 'repo adopt-regions';       Obeys: [wfNoBackup]),
    (Verb: 'repo gen-orm-tests';       Obeys: [wfNoBackup]),
    (Verb: 'repo gen-dataservice';     Obeys: [wfNoBackup]),
    (Verb: 'repo upgrade-orm-headers'; Obeys: [wfNoBackup]),
    (Verb: 'repo gen-lookup-layer';    Obeys: [wfNoBackup]),
    (Verb: 'repo gen-param-array';     Obeys: BUILD + [wfNoBackup, wfPlan]),
    (Verb: 'repo write-dfm';           Obeys: [wfDryRun]),
    (Verb: 'repo write-grid';          Obeys: [wfDryRun]),
    (Verb: 'repo gen-calc';            Obeys: [wfDryRun]),
    (Verb: 'repo gen-events';          Obeys: [wfDryRun]),
    (Verb: 'repo gen-handlers';        Obeys: [wfDryRun]),
    (Verb: 'repo sync-events';         Obeys: [wfDryRun]),
    (Verb: 'repo setup-like';          Obeys: [wfDryRun]),
    (Verb: 'repo suggest-by-name';     Obeys: [wfDryRun]),
    (Verb: 'repo suggest-by-domain';   Obeys: [wfDryRun])
  );

{ The flags of the run, in the order of FLAG_NAMES. }
function GivenFlags(const pArgs: TArgs): TWriteFlags;
begin
  Result:= [];
  if pArgs.DryRun then Include(Result, wfDryRun);
  if pArgs.Plan then Include(Result, wfPlan);
  if pArgs.ShowDiff then Include(Result, wfDiff);
  if pArgs.NoBackup then Include(Result, wfNoBackup);
  if pArgs.NoCompile then Include(Result, wfNoCompile);
  if pArgs.CompileGate then Include(Result, wfCompileGate);
  if pArgs.NoCompileGate then Include(Result, wfNoCompileGate);
  if pArgs.CycleRsVars <> '' then Include(Result, wfRsVars);
  if pArgs.CycleBuildTimeout <> '' then Include(Result, wfBuildTimeout);
  if GBuildInProject then Include(Result, wfBuildInProject);
end;

{ format, rename and rules disable / enable write without --apply; the lint commands write with --fix only. }
function RunWrites(const pArgs: TArgs): Boolean;
begin
  if SameText(pArgs.Command, 'format') then Exit(not (pArgs.DryRun or pArgs.ShowDiff));
  if SameText(pArgs.Command, 'rules') then Exit(True);
  if SameText(pArgs.Command, 'rename') then Exit(not (pArgs.DryRun or pArgs.Plan or pArgs.PreviewJson));
  Result:= pArgs.Apply and (pArgs.Fix or not MatchText(pArgs.Command, ['lint', 'lint-all', 'lint-project', 'check-ast']));
end;

function ReasonOf(pFlag: TWriteFlag; const pObeys: TWriteFlags): string;
begin
  case pFlag of
    wfDryRun, wfPlan, wfDiff: Result:= 'this run writes';
    wfNoBackup: Result:= 'it gives no choice about a backup';
    wfNoCompile, wfNoCompileGate:
      Result:= if wfNoCompileGate in pObeys then 'the flag of this command is --no-compile-gate'
        else if wfRsVars in pObeys then 'every applied rewrite is built'
        else 'it starts no build';
  else
    Result:= 'it starts no build';
  end;
end;

function IgnoredWriteFlag(const pArgs: TArgs): string;
begin
  Result:= '';
  if not RunWrites(pArgs) then Exit;
  var Verb: string:= if MatchText(pArgs.Command, ['repo', 'rules']) then pArgs.Command + ' ' + pArgs.SubCommand else pArgs.Command;
  for var Writer: TWriter in WRITERS do
  begin
    if not SameText(Writer.Verb, Verb) then Continue;
    var Obeys: TWriteFlags:= Writer.Obeys;
    if pArgs.Fix and SameText(pArgs.FixRule, REDUNDANT_CAST) then Include(Obeys, wfNoCompile);
    for var Flag: TWriteFlag in GivenFlags(pArgs) - Obeys do
      Exit(Format('ERROR: %s cannot take %s: %s. Nothing written', [Writer.Verb, FLAG_NAMES[Flag], ReasonOf(Flag, Obeys)]));
  end;
end;

end.