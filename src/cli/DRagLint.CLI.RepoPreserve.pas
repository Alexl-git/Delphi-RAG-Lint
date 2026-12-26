unit DRagLint.CLI.RepoPreserve;

{ drag-lint 1.66 -- lane ORMT2-B (ORM redo T8 / T10): the CLI adapter of `repo verify-preserve` and `repo restore --run`
  (DRagLint.FieldRepo.OrmPreserve / OrmRun): flag reading, the run folder, the printed report and the exit codes
  (0 preserved / done, 1 changed / refused, 2 bad arguments or an unreadable path or manifest). }

interface

uses
  System.SysUtils;

const
  /// <summary>The sub-verb list fragment this unit adds to `repo` (appended to SUB_VERBS).</summary>
  REPO_PRESERVE_SUBS = ', verify-preserve';

/// <summary>True for a sub-verb this unit runs: verify-preserve, or restore with --run on the command line.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for verify-preserve (any case), and for restore when --run is given.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoPreserve.ArgValue, System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERIFY) or (SameText(pSub, SUB_RESTORE) and (ArgValue('--run') &lt;&gt; ''))</para>
/// <seealso cref="DRagLint.CLI.RepoPreserve.ArgValue"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoPreserveSub(const pSub: string): Boolean;

/// <summary>Runs `repo verify-preserve (--before &lt;dir|file&gt; --after &lt;dir|file&gt; | --run &lt;id&gt;) [--json]`
/// or `repo restore --run &lt;id&gt; [--apply] [--json]` from the command line.</summary>
/// <param name="pSub">verify-preserve or restore.</param>
/// <param name="pDefaultRunDir">Called only when --run names a bare id and no --run-dir is given: the run folder of the
/// repository (--repo / --project), or '' when none resolves.</param>
/// <param name="pJson">--json.</param>
/// <returns>verify-preserve: 0 nothing changed outside the regions, 1 a unit changed or is missing, 2 bad arguments.
/// restore: 0 done (or a dry run), 1 --apply and a file REFUSED, 2 bad arguments or no readable manifest.</returns>
/// <remarks>
/// Reads no repository. Output on stdout when the exit code is 0 or the output is JSON, else on stderr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.RepoPreserve.ArgFlag, DRagLint.CLI.RepoPreserve.RunManifest, DRagLint.CLI.RepoPreserve.Verify, DRagLint.FieldRepo.OrmRun.RestoreOrmRun, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0, System.Classes.TStrings.GetTextStr, System.SysUtils.Format/2, System.SysUtils.SameText/2, Write</para>
/// <para>Returns: if SameText(pSub, SUB_VERIFY) then Verify(pDefaultRunDir, pJson, VOut); EXIT_BAD_ARGS</para>
/// <para>Catches: EInOutError (swallowed); EOrmPreserveError (swallowed); EOrmRunError (swallowed)</para>
/// <seealso cref="DRagLint.CLI.RepoPreserve.ArgFlag"/>
/// <seealso cref="DRagLint.CLI.RepoPreserve.RunManifest"/>
/// <seealso cref="DRagLint.CLI.RepoPreserve.Verify"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.RestoreOrmRun"/>
/// <seealso cref="System.Classes.TStringList.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoPreserveVerb(const pSub: string; const pDefaultRunDir: TFunc<string>; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.Classes,
  DRagLint.FieldRepo.OrmPreserve,
  DRagLint.FieldRepo.OrmRun;

const
  SUB_VERIFY = 'verify-preserve';
  SUB_RESTORE = 'restore';
  EXIT_OK = 0;
  EXIT_BAD_ARGS = 2;

function ArgValue(const pFlag: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pFlag) then
      Exit(ParamStr(I + 1));
end;

function ArgFlag(const pFlag: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), pFlag) then
      Exit(True);
end;

function IsRepoPreserveSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_VERIFY) or (SameText(pSub, SUB_RESTORE) and (ArgValue('--run') <> ''));
end;

{ the manifest --run names (--run-dir, else the repository's run folder) }
function RunManifest(const pDefaultRunDir: TFunc<string>): string;
var
  VRun, VDir: string;
begin
  VRun := ArgValue('--run');
  VDir := ArgValue('--run-dir');
  if (VDir = '') and not FileExists(VRun) and not DirectoryExists(VRun) and Assigned(pDefaultRunDir) then
    VDir := pDefaultRunDir();
  Result := ResolveOrmRunManifest(VRun, VDir);
end;

function Verify(const pDefaultRunDir: TFunc<string>; pJson: Boolean; pOut: TStrings): Integer;
var
  VInputs: TArray<TOrmPreserveInput>;
begin
  if ArgValue('--run') <> '' then
    VInputs := OrmRunPreserveInputs(RunManifest(pDefaultRunDir))
  else if (ArgValue('--before') = '') or (ArgValue('--after') = '') then
  begin
    pOut.Add('repo verify-preserve: give --before <folder|file> and --after <folder|file>, or --run <run id>');
    Exit(EXIT_BAD_ARGS);
  end
  else
    VInputs := PreserveInputsFromPaths(ExpandFileName(ArgValue('--before')), ExpandFileName(ArgValue('--after')));
  Result := ReportPreserve(VerifyPreserve(VInputs), pJson, pOut);
end;

function RunRepoPreserveVerb(const pSub: string; const pDefaultRunDir: TFunc<string>; pJson: Boolean): Integer;
var
  VOut: TStringList;
begin
  VOut := TStringList.Create;
  try
    try
      Result := if SameText(pSub, SUB_VERIFY) then Verify(pDefaultRunDir, pJson, VOut)
        else RestoreOrmRun(RunManifest(pDefaultRunDir), ArgFlag('--apply'), pJson, VOut);
    except
      on E: EOrmPreserveError do
      begin
        VOut.Add(Format('repo %s: %s', [pSub, E.Message]));
        Result := EXIT_BAD_ARGS;
      end;
      on E: EOrmRunError do
      begin
        VOut.Add(Format('repo %s: %s', [pSub, E.Message]));
        Result := EXIT_BAD_ARGS;
      end;
      on E: EInOutError do
      begin
        VOut.Add(Format('repo %s: %s', [pSub, E.Message]));
        Result := EXIT_BAD_ARGS;
      end;
    end;
    if (Result = EXIT_OK) or pJson then
      Write(VOut.Text)
    else
      Write(ErrOutput, VOut.Text);
  finally
    VOut.Free;
  end;
end;

end.
