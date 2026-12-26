unit DRagLint.CLI.Site;

{ drag-lint 1.60 -- lane SITE (G-77 S3, PLAN-160 item 3; owner default Q160-7 A): the `site` verb.

    drag-lint site (--db <project.sqlite> | --project <x.dproj>) --output <dir> [--max-pages N] [--full] [--source] [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...]
                   [--history [--no-names]]
    drag-lint site (--db <project.sqlite> | --project <x.dproj>) --guides <dir> --check-guides

  Writes a static API reference site of one project index (DRagLint.Site.Generator): a hub page with the unit /
  class tree and a search box, one page per unit and one per class / interface with their DocInsight text, members
  and one chart (viewer v1). Parses its own flags (like metrics / sbom): DRagLint.CLI.ParseArgs returns before its
  flag loop for this verb and DRagLint.CLI.RunCommand dispatches here in one line. The accepted flags are the ONE
  table SITE_FLAG_NAMES. Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 3.

  1.61 (lane SITE2, G-77 S4): pages gain callers, impact, DFM wiring, tables touched and a collaboration chart; a
  re-run over its own site is incremental (changed files only; --full lays out every chart again) and prints a second
  summary line: written / unchanged / removed pages, charts laid out / reused. }

interface

/// <summary>Runs `drag-lint site ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = site written, or --check-guides found no dead link; 1 = --check-guides found one, or failure (the index cannot be read, dot.exe is missing or failed, a file cannot be
/// written); 2 = usage error or refusal (no --db / --project, no --output, a bad --max-pages, no index for the project,
/// an output folder that is not empty and holds no site marker); 3 = unknown flag.</returns>
/// <remarks>
/// The summary line goes to stdout, errors to stderr. Read-only for the index. Not thread-safe; reads
/// ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.HelpText.WriteVerbHelp, DRagLint.CLI.Site.Execute, DRagLint.CLI.Site.ParseSiteArgs, DRagLint.CLI.Site.Usage, DRagLint.Core.CliError.CommandLineWantsJson, DRagLint.Core.CliError.WriteCliError, Writeln</para>
/// <para>Returns: CExitUnknownFlag; Usage(Error); CExitOk; Execute(Args)</para>
/// <seealso cref="DRagLint.CLI.HelpText.WriteVerbHelp"/>
/// <seealso cref="DRagLint.CLI.Site.Execute"/>
/// <seealso cref="DRagLint.CLI.Site.ParseSiteArgs"/>
/// <seealso cref="DRagLint.CLI.Site.Usage"/>
/// <seealso cref="DRagLint.Core.CliError.CommandLineWantsJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunSiteVerb: Integer;

/// <summary>The library indexes that say which unit declares a name, for the links of a site to other places.</summary>
/// <param name="pProject">The project of the run, or ''; the manifest names its library.</param>
/// <param name="pGiven">The values of --library-db, full paths; 'none' = no library; nil = the one of the manifest.</param>
/// <param name="pRtlHelp">True when --rtl-help was given; it needs a library.</param>
/// <param name="pDbs">The indexes to read.</param>
/// <returns>'' or what is wrong.</returns>
function LinkLibraries(const pProject: string; const pGiven: TArray<string>; pRtlHelp: Boolean; out pDbs: TArray<string>): string;

const
  /// <summary>The value of --library-db that switches the library off.</summary>
  NO_LIBRARY = 'none';

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.CLI.RenewHint,
  System.SysUtils, DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses
  DRagLint.Core.Model, // dl:unit DRagLint.Core.Model accepted -- DRAGLINT_VERSION is the engine version the hub page names
  DRagLint.Index.Manifest, DRagLint.CLI.Common, DRagLint.CLI.HelpText, DRagLint.Charts.Tools,  // dl:ok uses-global-census@e3e3 -- REVIEWED v160 INT: the site verb needs one shared const of Charts.Tools; moving it is a refactor of its own
  DRagLint.CLI.Support, DRagLint.Site.OtherSets, DRagLint.Site.Generator, DRagLint.Site.Guides;

const
  CVerb = 'site';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CUsage = 'usage: drag-lint site (--db <project.sqlite> | --project <x.dproj>) --output <dir> [--max-pages N] [--full] [--source] [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...] [--history [--no-names]]' +
    sLineBreak + '       drag-lint site (--db <project.sqlite> | --project <x.dproj>) --guides <dir> --check-guides';

type
  TSiteFlag = (sfDb, sfProject, sfOutput, sfOut, sfMaxPages, sfHelp, sfOutputEncoding, sfFull, sfSource, sfGuides, sfCheckGuides, sfLink, sfRtlHelp, sfLibraryDb, sfHistory, sfNoNames);

const
  SITE_FLAG_NAMES: array[TSiteFlag] of string = ('--db', '--project', '--output', '--out', '--max-pages', '--help',
    '--output-encoding', '--full', '--source', '--guides', '--check-guides', '--link', '--rtl-help', '--library-db', '--history', '--no-names');
  SITE_VALUE_FLAGS = [sfDb, sfProject, sfOutput, sfOut, sfMaxPages, sfOutputEncoding, sfGuides, sfLink, sfLibraryDb];

type
  TSiteArgs = record
    DbPath, Project, OutDir, GuidesDir: string;
    MaxPages: Integer;
    ShowHelp: Boolean;
    Full: Boolean;
    Source: Boolean;
    CheckGuides: Boolean;
    Links: TArray<TSiteLinkSpec>;
    RtlHelp: Boolean;
    { as given; 'none' = no library, empty = the one of the manifest }
    LibraryDbs: TArray<string>;
    History: Boolean;
    NoNames: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, CVerb + ': ' + pWhy);
  Writeln(ErrOutput, CUsage);
  Result:= CExitUsage;
end;

function Fail(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + CVerb + ': ' + pWhy);
  Result:= CExitFail;
end;

function FlagOf(const pTok: string; out pFlag: TSiteFlag): Boolean;
begin
  for var F:= Low(TSiteFlag) to High(TSiteFlag) do
    if pTok = SITE_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= sfHelp;
  Result:= (pTok = '-h') or (pTok = '/?');
end;

function ParseSiteArgs(out pArgs: TSiteArgs; out pError, pBadFlag: string): Boolean;  // dl:ok duplicate-code@cad7 -- REVIEWED 2026-12-20 v200 SELFLINT: the same argument loop as ParseExplorerArgs over another flag enum (the per-verb parser pattern); a shared generic would cost more than the copy
begin
  pArgs:= Default(TSiteArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= CFirstArg;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TSiteFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in SITE_VALUE_FLAGS then
    begin
      if (I + 1 > ParamCount) or ParamStr(I + 1).StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
      Inc(I);
      Value:= ParamStr(I);
    end;
    case Flag of
      sfDb: pArgs.DbPath:= ExpandFileName(Value);
      sfProject: pArgs.Project:= ExpandFileName(Value);
      sfOutput, sfOut: pArgs.OutDir:= ExcludeTrailingPathDelimiter(ExpandFileName(Value)); { --output is canonical, --out the alias }
      sfMaxPages:
        if not TryStrToInt(Value, pArgs.MaxPages) or (pArgs.MaxPages < 1) then
        begin
          pError:= '--max-pages needs a whole number of 1 or more, not ' + Value;
          Exit(False);
        end;
      sfHelp: pArgs.ShowHelp:= True;
      sfFull: pArgs.Full:= True;
      sfSource: pArgs.Source:= True;
      sfGuides: pArgs.GuidesDir:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      sfCheckGuides: pArgs.CheckGuides:= True;
      sfRtlHelp: pArgs.RtlHelp:= True;
      sfLibraryDb: pArgs.LibraryDbs:= pArgs.LibraryDbs + [if SameText(Value, NO_LIBRARY) then NO_LIBRARY else ExpandFileName(Value)];
      sfLink:
        begin
          var Spec: TSiteLinkSpec;
          if not ParseLinkSpec(Value, Spec, pError) then
            Exit(False);
          pArgs.Links:= pArgs.Links + [Spec];
        end;
      sfHistory: pArgs.History:= True;
      sfNoNames: pArgs.NoNames:= True;
      sfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ --db, else the project index of --project (the manifest section that owns it, else the _D-RAG default) }
function ResolveDb(var pArgs: TSiteArgs): Integer;
begin
  Result:= CExitOk;
  if pArgs.DbPath <> '' then
    Exit;
  var Manifest: TIndexManifest;
  try
    Manifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
  except
    on E: Exception do
      Manifest:= Default(TIndexManifest);  { no manifest: the _D-RAG default below }
  end;
  var Claimants: TArray<string>;
  if ResolveOwnProjectDb(Manifest, pArgs.Project, pArgs.DbPath, Claimants) = pdmAmbiguous then
  begin
    ReportAmbiguousProject(CVerb, pArgs.Project, Claimants);
    Result:= CExitUsage;
  end;
end;

function LinkLibraries(const pProject: string; const pGiven: TArray<string>; pRtlHelp: Boolean; out pDbs: TArray<string>): string;
begin
  Result:= '';
  pDbs:= [];
  if Length(pGiven) = 0 then
  begin
    var Args:= Default(TArgs);
    Args.ProjectPath:= pProject;
    pDbs:= ResolveLibraryDbs(Args);
  end;
  for var Db in pGiven do
    if Db <> NO_LIBRARY then
    begin
      if not FileExists(Db) then
        Exit('no library index at ' + Db);
      pDbs:= pDbs + [Db];
    end;
  if pRtlHelp and (Length(pDbs) = 0) then
    Result:= '--rtl-help needs the library index: give --library-db <db>';
end;

{ the links of the guides without a site: one line per dead link, for a build server }
function RunCheckGuides(const pArgs: TSiteArgs): Integer;
begin
  try
    var Count: Integer;
    var Problems:= CheckGuides(pArgs.DbPath, pArgs.GuidesDir, Count);
    for var P in Problems do
      Writeln(P);
    Writeln(Format('%s: %d guide(s) checked, %d link(s) without a target', [CVerb, Count, Length(Problems)]));
    Result:= if Length(Problems) = 0 then CExitOk else CExitFail;
  except
    on E: ESiteGuides do
      Result:= Usage(E.Message);
    on E: Exception do
      Result:= Fail(E.Message);
  end;
end;

function Execute(var pArgs: TSiteArgs): Integer;
begin
  if (pArgs.DbPath = '') and (pArgs.Project = '') then
    Exit(Usage('give --db <project.sqlite> or --project <x.dproj>'));
  if pArgs.CheckGuides and (pArgs.GuidesDir = '') then
    Exit(Usage('--check-guides needs --guides <dir>'));
  if pArgs.CheckGuides and (pArgs.OutDir <> '') then
    Exit(Usage('--check-guides writes nothing: leave --output out'));
  if pArgs.NoNames and not pArgs.History then
    Exit(Usage('--no-names belongs to --history'));
  if not pArgs.CheckGuides and (pArgs.OutDir = '') then
    Exit(Usage('give --output <dir>'));
  Result:= ResolveDb(pArgs);
  if Result <> CExitOk then
    Exit;
  if not FileExists(pArgs.DbPath) then
    Exit(Usage('no index at ' + pArgs.DbPath + (if pArgs.Project <> '' then ' -- run: drag-lint ' +
      RenewIndexArgs(pArgs.DbPath, nil, '', pArgs.Project) + ', or pass --db' else '')));
  if pArgs.CheckGuides then
    Exit(RunCheckGuides(pArgs));
  var Opts:= Default(TSiteOptions);
  Opts.DbPath:= pArgs.DbPath;
  Opts.OutDir:= pArgs.OutDir;
  Opts.MaxPages:= pArgs.MaxPages;
  Opts.EngineVersion:= DRAGLINT_VERSION;
  Opts.Full:= pArgs.Full;
  Opts.Source:= pArgs.Source;
  Opts.GuidesDir:= pArgs.GuidesDir;
  Opts.Links:= pArgs.Links;
  Opts.RtlHelp:= pArgs.RtlHelp;
  { asked only when something may link outside }
  var Why:= if pArgs.RtlHelp or (Length(pArgs.Links) > 0) then LinkLibraries(pArgs.Project, pArgs.LibraryDbs, pArgs.RtlHelp, Opts.LibraryDbs) else '';
  if Why <> '' then
    Exit(Usage(Why));
  Opts.History:= pArgs.History;
  Opts.HideNames:= pArgs.NoNames;
  try
    Opts.DotExe:= ResolveGraphvizDot('', DragLintSettingsPath, '', ExtractFilePath(ParamStr(0)), SHARED_DOT_DEFAULT);
  except
    on E: Exception do
      Exit(Fail('the charts need Graphviz dot.exe: ' + E.Message));
  end;
  try
    var R:= GenerateSite(Opts);
    Writeln(Format('%s: %d page(s) (%d unit, %d class / interface), %d chart(s) written to %s', [CVerb, R.Pages,
      R.UnitPages, R.TypePages, R.Charts, pArgs.OutDir]));
    if pArgs.Source then
      Writeln(Format('%s: %d source page(s); %d unit(s) without one (the file is gone or changed after it was indexed)', [CVerb,
        R.SourcePages, R.UnitPages - R.SourcePages]));
    if pArgs.GuidesDir <> '' then
    begin
      for var P in R.GuideProblems do
        Writeln(ErrOutput, P);
      Writeln(Format('%s: %d guide page(s); %d link(s) without a target', [CVerb, R.GuidePages, Length(R.GuideProblems)]));
    end;
    if R.MissedLinks > 0 then
      Writeln(Format('%s: %d name(s) without a link: a used unit that may declare them is in no index (%s); --library-db names a library index', [CVerb,
        R.MissedLinks, string.Join(', ', R.UnknownUnits)]));
    for var Note in R.HistoryNotes do
      Writeln(ErrOutput, CVerb + ': ' + Note);
    if R.TotalPages > R.Pages then
      Writeln(Format('%s: --max-pages %d: %d of %d page(s) written; names without a page are not linked', [CVerb,
        pArgs.MaxPages, R.Pages, R.TotalPages]));
    Writeln(Format('%s: %d page(s) written, %d unchanged, %d removed; %d chart(s) laid out, %d reused', [CVerb,
      R.Written, R.Unchanged, R.Removed, R.LaidOut, R.Reused]));
    Result:= CExitOk;
  except
    on E: ESiteLinks do
      Result:= Usage(E.Message);
    on E: ESiteOutDir do
      Result:= Usage(E.Message);
    on E: ESiteGuides do
      Result:= Usage(E.Message);
    on E: Exception do
      Result:= Fail(E.Message);
  end;
end;

function RunSiteVerb: Integer;
begin
  var Args: TSiteArgs;
  var Error, BadFlag: string;
  if not ParseSiteArgs(Args, Error, BadFlag) then
  begin
    if BadFlag <> '' then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
      Exit(CExitUnknownFlag);
    end;
    Exit(Usage(Error));
  end;
  if Args.ShowHelp then
  begin
    if not WriteVerbHelp(CVerb) then
      Writeln(CUsage);
    Exit(CExitOk);
  end;
  Result:= Execute(Args);
end;

end.
