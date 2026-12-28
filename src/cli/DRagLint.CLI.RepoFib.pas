unit DRagLint.CLI.RepoFib;

{ drag-lint 1.61 -- lane FIBINV: the `repo fib-readers` sub-verb, the FIB$ reader inventory. It reads
  the project index, no field repository: DRagLint.CLI.Repo dispatches here before it resolves one.
  The store's text search (`query --text 'FIB$' --substring`) runs once per source (pas, dfm, sql);
  DRagLint.FieldRepo.FibReaders classifies and groups the hits. Scaffold: lane FRAME (1.54). }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Empty = none; otherwise starts with ', ' (', name').</remarks>
  REPO_FIB_SUBS = ', fib-readers';

/// <summary>True for a sub-verb this unit runs.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True for fib-readers (any case).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: SameText(pSub, SUB_VERB)</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRepoFibSub(const pSub: string): Boolean;

/// <summary>Runs `repo fib-readers [--db file | --project file] [--all] [--json] [--output file]`.</summary>
/// <param name="pSub">The sub-verb, IsRepoFibSub(pSub) is True.</param>
/// <param name="pProject">--project, '' when absent; its index comes from the manifest when --db is absent.</param>
/// <param name="pOutFile">--output, '' when absent = the report goes to stdout.</param>
/// <param name="pJson">--json: one JSON object; otherwise one line per reader and a summary line.</param>
/// <returns>0 = ok (also when nothing is found); 1 = the index is missing, unreadable or has no text
/// search; 2 = usage error (neither --db nor --project).</returns>
/// <remarks>
/// Read-only: the index is opened read-only and never written. --all adds the comment / doc
/// mentions. Each source is searched with a cap of 5000 hits; a source that reaches it makes the
/// report say `capped`.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.RepoFib.CommandLineFlag, DRagLint.CLI.RepoFib.CommandLineValue, DRagLint.CLI.RepoFib.EmitReport, DRagLint.CLI.RepoFib.ResolveFibDb, DRagLint.CLI.RepoFib.SearchFibHits, DRagLint.FieldRepo.FibReaders.FibReadersJson, DRagLint.FieldRepo.FibReaders.FibReadersLines, DRagLint.FieldRepo.FibReaders.GroupFibReaders, System.SysUtils.FileExists, System.SysUtils.TStringHelper.Join/2, Writeln</para>
/// <para>Returns: EXIT_USAGE; EXIT_FAIL; EXIT_OK</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.CLI.RepoFib.CommandLineFlag"/>
/// <seealso cref="DRagLint.CLI.RepoFib.CommandLineValue"/>
/// <seealso cref="DRagLint.CLI.RepoFib.EmitReport"/>
/// <seealso cref="DRagLint.CLI.RepoFib.ResolveFibDb"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunRepoFibVerb(const pSub, pProject, pOutFile: string; pJson: Boolean): Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.CLI.Common,
  DRagLint.CLI.ConsumerDbs,
  DRagLint.Index.Manifest,
  DRagLint.FieldRepo.FibReaders;

const
  EXIT_OK      = 0;
  EXIT_FAIL    = 1;
  EXIT_USAGE   = 2;
  SUB_VERB     = 'fib-readers'; // featuregen reads it from the SameText below
  FIB_NEEDLE   = 'FIB$';
  SEARCH_MODE  = 'substring';
  SEARCH_LIMIT = 5000;
  SOURCES: array[0..2] of string = ('pas', 'dfm', 'sql');

function IsRepoFibSub(const pSub: string): Boolean;
begin
  Result:= SameText(pSub, SUB_VERB);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result:= '';
  for VI:= 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then Exit(ParamStr(VI + 1));
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result:= False;
  for VI:= 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then Exit(True);
end;

{ --db when given, else the project index the manifest names for --project; '' = none found. }
function ResolveFibDb(const pProject: string): string;
var
  VManifest: TIndexManifest;
  VClaimants: TArray<string>;
begin
  Result:= CommandLineValue('--db');
  if (Result <> '') or (pProject = '') then Exit;
  VManifest:= LoadManifestForProject(ExtractFilePath(ParamStr(0)), pProject);
  if ResolveOwnProjectDb(VManifest, pProject, Result, VClaimants) <> pdmUnique then Result:= '';
end;

{ Every FIB$ hit of the index; pCapped when one source returned its full limit. }
function SearchFibHits(const pStore: ISymbolStore; out pCapped: Boolean): TArray<TStringLitMatch>;
var
  VSource: string;
  VHits: TArray<TStringLitMatch>;
begin
  Result:= nil;
  pCapped:= False;
  for VSource in SOURCES do
  begin
    VHits:= pStore.SearchText(FIB_NEEDLE, SEARCH_MODE, VSource, SEARCH_LIMIT);
    if Length(VHits) >= SEARCH_LIMIT then pCapped:= True;
    Result:= Result + VHits;
  end;
end;

procedure EmitReport(const pText, pOutFile: string);
begin
  if pOutFile = '' then Write(pText)
  else
  begin
    CreateFolderOf(pOutFile);
    TFile.WriteAllText(pOutFile, pText, TEncoding.UTF8);
  end;
end;

function RunRepoFibVerb(const pSub, pProject, pOutFile: string; pJson: Boolean): Integer;
var
  VDbFile: string;
  VOk, VCapped: Boolean;
  VStore: ISymbolStore;
  VReaders: TArray<TFibReader>;
begin
  if (pProject = '') and (CommandLineValue('--db') = '') then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': give --db <index file> or --project <project file>');
    Exit(EXIT_USAGE);
  end;
  VDbFile:= ResolveFibDb(pProject);
  if (VDbFile = '') or not FileExists(VDbFile) then
  begin
    Writeln(ErrOutput, 'repo ', pSub, ': no project index; give --db <file> or --project <project file> with an index');
    Exit(EXIT_FAIL);
  end;
  try
    VStore:= OpenReadOnlyStore(VDbFile, VOk);
    if not VOk then Exit(EXIT_FAIL);
    VReaders:= GroupFibReaders(SearchFibHits(VStore, VCapped), CommandLineFlag('--all'));
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': cannot read ', VDbFile, ': ', E.Message);
      Exit(EXIT_FAIL);
    end;
  end;
  if pJson then EmitReport(FibReadersJson(VReaders, VCapped) + sLineBreak, pOutFile)
  else EmitReport(string.Join(sLineBreak, FibReadersLines(VReaders, VCapped)) + sLineBreak, pOutFile);
  Result:= EXIT_OK;
end;

end.
