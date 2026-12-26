unit DRagLint.CLI.RepoFibConsumer;

{ drag-lint 1.63 -- lane RG-FIB (PLAN-163 N1): `repo gen-fib-consumer`, the CLI adapter of
  DRagLint.FieldRepo.FibConsumer: flag reading, argument checks, the file writes.
  Writes only to the --output path it is given (and, for --mode dfm, the form beside it). }

interface

const
  /// <summary>The sub-verb list fragment this unit adds to `repo` (appended to SUB_VERBS).</summary>
  REPO_FIBCONSUMER_SUBS = ', gen-fib-consumer';

/// <summary>True for a sub-verb this unit runs.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for gen-fib-consumer (any case).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.IsLaneSub (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERB)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoFibConsumerSub(const pSub: string): Boolean;

/// <summary>Runs `drag-lint repo gen-fib-consumer --table T [--mode const|dfm] [--unit U] [--datamodule M]
/// --output file.pas`: writes the generated consumer of one FIB$ registry table.</summary>
/// <param name="pRepoPath">Resolved repository file (from --repo or --project).</param>
/// <param name="pOutFile">--output value: the unit file to write; required.</param>
/// <returns>0 = written; 1 = the repository is missing or unreadable; 2 = bad arguments (no --table, unknown or
/// non-FIB$ table, bad --mode, --unit / --datamodule not an identifier, no --output, its folder missing).</returns>
/// <remarks>
/// --table takes the DL_ or the FIB$ name. --mode defaults to const. --unit defaults to the --output base
/// name; with --mode dfm the form is written beside the unit (same base name, .dfm), so --unit must equal it.
/// The repository is opened read only. Not thread-safe; main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.DispatchRepo (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: Default, DRagLint.CLI.RepoFibConsumer.CommandLineValue, DRagLint.CLI.RepoFibConsumer.Generate, DRagLint.CLI.RepoFibConsumer.UsageError, DRagLint.FieldRepo.FibConsumer.ParseFibConsumerMode, System.SysUtils.ChangeFileExt, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileName, System.SysUtils.Trim, Writeln</para>
/// <para>Returns: EXIT_FAIL; EXIT_USAGE; Generate(pRepoPath, ExpandFileName(pOutFile), VOpt)</para>
/// <para>Catches: EFibConsumerError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.RepoFibConsumer.CommandLineValue"/>
/// <seealso cref="DRagLint.CLI.RepoFibConsumer.Generate"/>
/// <seealso cref="DRagLint.CLI.RepoFibConsumer.UsageError"/>
/// <seealso cref="DRagLint.FieldRepo.FibConsumer.ParseFibConsumerMode"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoFibConsumerVerb(const pRepoPath, pOutFile: string): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.FibConsumer;

const
  SUB_VERB   = 'gen-fib-consumer';
  VERB       = 'repo gen-fib-consumer';
  EXIT_OK    = 0;
  EXIT_FAIL  = 1;
  EXIT_USAGE = 2;
  FORM_EXT   = '.dfm';
  DEFAULT_MODE = 'const';

function IsRepoFibConsumerSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_VERB);
end;

function CommandLineValue(const pFlag: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), pFlag) then
      Exit(ParamStr(I + 1));
end;

{ '' when the arguments are usable, else what is wrong with them. }
function UsageError(const pOutFile: string; const pOptions: TFibConsumerOptions): string;
begin
  Result := '';
  if pOptions.Table = '' then
    Result := 'give --table <DL_ or FIB$ table>'
  else if pOutFile = '' then
    Result := 'give --output <file.pas> (there is no default path)'
  else if not TDirectory.Exists(ExtractFilePath(ExpandFileName(pOutFile))) then
    Result := 'the output folder does not exist: ' + ExtractFilePath(ExpandFileName(pOutFile))
  else if (pOptions.Mode = fcmDfm) and not SameText(ChangeFileExt(ExtractFileName(pOutFile), ''), pOptions.UnitName) then
    Result := '--unit "' + pOptions.UnitName + '" and --output "' + ExtractFileName(pOutFile)
      + '" must have the same name (the form is found by it)';
end;

procedure WriteAsciiFile(const pFile, pText: string);
begin
  CreateFolderOf(pFile);
  TFile.WriteAllBytes(pFile, TEncoding.ASCII.GetBytes(pText));
end;

function Generate(const pRepoPath, pOutFile: string; const pOptions: TFibConsumerOptions): Integer;
var
  VConn: TFDConnection;
  VSource: TFibConsumerSource;
begin
  VConn := OpenRepository(pRepoPath, True);
  try
    VSource := GenFibConsumer(VConn, pOptions);
  finally
    VConn.Free;
  end;
  WriteAsciiFile(pOutFile, VSource.Pas);
  if pOptions.Mode = fcmDfm then
    WriteAsciiFile(ChangeFileExt(pOutFile, FORM_EXT), VSource.Dfm);
  Writeln('wrote ', pOutFile, ': unit ', pOptions.UnitName, ', table ', UpperCase(pOptions.Table), ', mode ',
    if pOptions.Mode = fcmDfm then 'dfm' else DEFAULT_MODE);
  Result := EXIT_OK;
end;

function RunRepoFibConsumerVerb(const pRepoPath, pOutFile: string): Integer;
var
  VOpt: TFibConsumerOptions;
  VMode, VError: string;
begin
  if not TFile.Exists(pRepoPath) then
  begin
    Writeln(ErrOutput, VERB, ': the repository does not exist: ', pRepoPath);
    Exit(EXIT_FAIL);
  end;
  try
    VOpt := Default(TFibConsumerOptions);
    VOpt.Table := Trim(CommandLineValue('--table'));
    VMode := CommandLineValue('--mode');
    VOpt.Mode := ParseFibConsumerMode(if VMode = '' then DEFAULT_MODE else VMode);
    VOpt.UnitName := CommandLineValue('--unit');
    if VOpt.UnitName = '' then
      VOpt.UnitName := ChangeFileExt(ExtractFileName(pOutFile), '');
    VOpt.ModuleName := CommandLineValue('--datamodule');
    VOpt.SourceName := ChangeFileExt(ExtractFileName(pRepoPath), '');
    VError := UsageError(pOutFile, VOpt);
    if VError <> '' then
    begin
      Writeln(ErrOutput, VERB, ': ', VError);
      Exit(EXIT_USAGE);
    end;
    Result := Generate(pRepoPath, ExpandFileName(pOutFile), VOpt);
  except
    on E: EFibConsumerError do
    begin
      Writeln(ErrOutput, VERB, ': ', E.Message);
      Result := EXIT_USAGE;
    end;
  end;
end;

end.
