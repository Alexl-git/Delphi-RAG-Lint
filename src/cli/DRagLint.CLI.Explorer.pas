unit DRagLint.CLI.Explorer;

{ drag-lint 2.0 -- the `explorer` verb: Project Explorer, one offline HTML file with the map of a project.

    drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) [--output <file.html>] [--findings <lint.json>]
                       [--changes-since <rev|YYYY-MM-DD>] [--owners] [--json] [--no-source-links]
    drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) --wiki <dir> [--guides <dir>]

  --wiki writes a folder instead: the pages of the `site` verb with an overview, a page per area and the map in front.

  Parses its own flags (like site): DRagLint.CLI.ParseArgs returns before its flag loop for this verb and
  DRagLint.CLI.RunCommand dispatches here in one line. The accepted flags are the ONE table EXPLORER_FLAG_NAMES. The order of
  the parts is in BuildExplorerModel; what each part fills is written in DRagLint.Explorer.Types. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Runs `drag-lint explorer ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; 1 = the index cannot be read or the file cannot be written; 2 = usage error, no index, or an index
/// without own units (nothing is written); 3 = unknown flag.</returns>
/// <remarks>
/// With --wiki a folder of pages is written (DRagLint.Site.Generator with DRagLint.Explorer.Wiki). Without --output the page or the JSON goes to stdout. The summary line and errors go to stderr. Read-only for the
/// index. Not thread-safe; reads ParamStr.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Explorer.Execute, DRagLint.CLI.Explorer.ParseExplorerArgs, DRagLint.CLI.Explorer.Usage, DRagLint.CLI.HelpText.WriteVerbHelp, DRagLint.Core.CliError.CommandLineWantsJson, DRagLint.Core.CliError.WriteCliError, Writeln</para>
/// <para>Returns: CExitUnknownFlag; Usage(Error); CExitOk; Execute(Args)</para>
/// <seealso cref="DRagLint.CLI.Explorer.Execute"/>
/// <seealso cref="DRagLint.CLI.Explorer.ParseExplorerArgs"/>
/// <seealso cref="DRagLint.CLI.Explorer.Usage"/>
/// <seealso cref="DRagLint.CLI.HelpText.WriteVerbHelp"/>
/// <seealso cref="DRagLint.Core.CliError.CommandLineWantsJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunExplorerVerb: Integer;

/// <summary>Reads an index and runs every part that fills the model.</summary>
/// <param name="pDbPath">The project index, full path.</param>
/// <param name="pSourceLinks">False removes every full path (DRagLint.Explorer.Share).</param>
/// <param name="pFindings">A document of `lint-all --json`; '' = no findings.</param>
/// <param name="pChangesSince">The day or revision from which commits are counted; '' = they are not.</param>
/// <param name="pOwners">True counts the people who changed each unit.</param>
/// <returns>The finished model; imported coverage is in it when there is any.</returns>
/// <exception cref="EExplorerOverlay">The findings or the commit log cannot be read.</exception>
/// <exception cref="EExplorerNoUnits">The index holds no unit of the project's own code.</exception>
/// <exception cref="Exception">The file is not a readable index.</exception>
function BuildExplorerModel(const pDbPath: string; pSourceLinks: Boolean; const pFindings: string = '';
  const pChangesSince: string = ''; pOwners: Boolean = False): TExplorerModel;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  DRagLint.CLI.RenewHint,
  System.SysUtils, System.IOUtils, System.Math, DRagLint.Core.CliError, DRagLint.Index.Manifest, DRagLint.CLI.Common,
  DRagLint.CLI.HelpText, DRagLint.Explorer.Store, DRagLint.Explorer.Readme, DRagLint.Explorer.Overlay, DRagLint.Explorer.Share, DRagLint.Explorer.Areas, DRagLint.Explorer.Map,
  DRagLint.Explorer.Tour, DRagLint.Explorer.TourHtml, DRagLint.Explorer.Html, DRagLint.Explorer.Page,
  DRagLint.Explorer.Wiki, DRagLint.Core.Model, DRagLint.Charts.Tools, DRagLint.Site.Generator, DRagLint.Site.Guides, DRagLint.Site.OtherSets, DRagLint.CLI.Site;  // dl:ok uses-global-census@6aaa -- names of files, versions and limits that their own unit owns; nothing to move

const
  CVerb = 'explorer';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CUsage = 'usage: drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) [--output <file.html>] ' +
    '[--findings <lint.json>] [--changes-since <rev|YYYY-MM-DD>] [--owners] [--json] [--no-source-links] [--wiki <dir> [--guides <dir>] [--link <name>=<folder>[=<url>] ...] [--rtl-help] [--library-db <db>|none ...]]';
  BYTES_PER_MB = 1024 * 1024;
  LEAST_MB = 0.1;

type
  TExplorerFlag = (efDb, efProject, efOutput, efOut, efFindings, efChangesSince, efOwners, efJson, efNoSourceLinks, efWiki, efGuides, efLink, efRtlHelp, efLibraryDb, efHelp, efOutputEncoding);

const
  EXPLORER_FLAG_NAMES: array[TExplorerFlag] of string = ('--db', '--project', '--output', '--out', '--findings',
    '--changes-since', '--owners', '--json', '--no-source-links', '--wiki', '--guides', '--link', '--rtl-help', '--library-db', '--help', '--output-encoding');
  EXPLORER_VALUE_FLAGS = [efDb, efProject, efOutput, efOut, efFindings, efChangesSince, efWiki, efGuides, efLink, efLibraryDb, efOutputEncoding];

type
  TExplorerArgs = record
    DbPath, Project, OutFile, Findings, ChangesSince, WikiDir, GuidesDir: string;
    Owners, Json, NoSourceLinks, ShowHelp, RtlHelp: Boolean;
    Links: TArray<TSiteLinkSpec>;
    { as given, see LinkLibraries }
    LibraryDbs: TArray<string>;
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

function FlagOf(const pTok: string; out pFlag: TExplorerFlag): Boolean;
begin
  for var F:= Low(TExplorerFlag) to High(TExplorerFlag) do
    if pTok = EXPLORER_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= efHelp;
  Result:= (pTok = '-h') or (pTok = '/?');
end;

{ '' or which options do not go together; reads the values of --link }
function WrongTogether(var pArgs: TExplorerArgs; const pLinkValues: TArray<string>): string;
begin
  Result:= '';
  if (pArgs.WikiDir <> '') and ((pArgs.OutFile <> '') or pArgs.Json or pArgs.NoSourceLinks) then
    Result:= '--wiki goes without --output, --json and --no-source-links: its unit and class pages hold source links';
  if (pArgs.GuidesDir <> '') and (pArgs.WikiDir = '') then
    Result:= '--guides goes with --wiki: the guides become pages of its folder';
  if (pArgs.WikiDir = '') and (pArgs.RtlHelp or (Length(pLinkValues) > 0) or (Length(pArgs.LibraryDbs) > 0)) then
    Result:= '--link, --rtl-help and --library-db go with --wiki: its class pages hold the links';
  for var LinkValue in pLinkValues do
  begin
    var Spec: TSiteLinkSpec;
    if Result <> '' then
      Break;
    if ParseLinkSpec(LinkValue, Spec, Result) then
      pArgs.Links:= pArgs.Links + [Spec];
  end;
end;

function ParseExplorerArgs(out pArgs: TExplorerArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TExplorerArgs);
  pError:= '';
  pBadFlag:= '';
  var LinkValues: TArray<string>:= [];
  var I:= CFirstArg;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TExplorerFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in EXPLORER_VALUE_FLAGS then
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
      efDb: pArgs.DbPath:= ExpandFileName(Value);
      efProject: pArgs.Project:= ExpandFileName(Value);
      efOutput, efOut: pArgs.OutFile:= ExpandFileName(Value); { --output is canonical, --out the alias }
      efFindings: pArgs.Findings:= ExpandFileName(Value);
      efChangesSince: pArgs.ChangesSince:= Value;
      efOwners: pArgs.Owners:= True;
      efJson: pArgs.Json:= True;
      efNoSourceLinks: pArgs.NoSourceLinks:= True;
      efWiki: pArgs.WikiDir:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      efGuides: pArgs.GuidesDir:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      efRtlHelp: pArgs.RtlHelp:= True;
      efLibraryDb: pArgs.LibraryDbs:= pArgs.LibraryDbs + [if SameText(Value, NO_LIBRARY) then NO_LIBRARY else ExpandFileName(Value)];
      efLink: LinkValues:= LinkValues + [Value]; { read below: without --wiki the reason is that one }
      efHelp: pArgs.ShowHelp:= True;
      efOutputEncoding: ; { consumed before the dispatch; the output is 7-bit text in any case }
    end;
    Inc(I);
  end;
  pError:= WrongTogether(pArgs, LinkValues);
  Result:= pError = '';
end;

{ --db, else the project index of --project (the manifest section that owns it, else the _D-RAG default) }
function ResolveDb(var pArgs: TExplorerArgs): Integer;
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

function BuildExplorerModel(const pDbPath: string; pSourceLinks: Boolean; const pFindings: string = '';
  const pChangesSince: string = ''; pOwners: Boolean = False): TExplorerModel;
begin
  Result:= LoadExplorerModel(pDbPath);
  FindReadme(Result);
  AddCoverage(Result, pDbPath);
  if pFindings <> '' then
  begin
    var Strangers:= AddFindings(Result, pFindings);
    if Strangers > 0 then
      Writeln(ErrOutput, Format('%s: %d findings belong to files that are not on the page', [CVerb, Strangers]));
  end;
  if pChangesSince <> '' then
    AddChanges(Result, pChangesSince);
  if pOwners then
    AddOwners(Result);
  if not pSourceLinks then
    MakeShareable(Result);
  GroupUnits(Result);
  LayOutMap(Result);
  PlanTour(Result);
end;

{ the folder of pages: the site generator with the wiki of Project Explorer }
function WriteWiki(const pArgs: TExplorerArgs): Integer;
begin
  Result:= CExitOk;
  var Opts:= Default(TSiteOptions);
  Opts.DbPath:= pArgs.DbPath;
  Opts.OutDir:= pArgs.WikiDir;
  Opts.GuidesDir:= pArgs.GuidesDir;
  Opts.EngineVersion:= DRAGLINT_VERSION;
  Opts.Links:= pArgs.Links;
  Opts.RtlHelp:= pArgs.RtlHelp;
  { asked only when something may link outside }
  if pArgs.RtlHelp or (Length(pArgs.Links) > 0) then
  begin
    var Why:= LinkLibraries(pArgs.Project, pArgs.LibraryDbs, pArgs.RtlHelp, Opts.LibraryDbs);
    if Why <> '' then
      Exit(Usage(Why));
  end;
  try
    Opts.DotExe:= ResolveGraphvizDot('', DragLintSettingsPath, '', ExtractFilePath(ParamStr(0)), SHARED_DOT_DEFAULT);
  except
    on E: Exception do
      Exit(Fail('the charts of the wiki need Graphviz dot.exe: ' + E.Message));
  end;
  try
    var Wiki:= TExplorerWiki.Create(BuildExplorerModel(pArgs.DbPath, True, pArgs.Findings, pArgs.ChangesSince, pArgs.Owners));
    try
      Opts.Wiki:= Wiki;
      var Res:= GenerateSite(Opts);
      Writeln(ErrOutput, Format('%s: %d pages (%d units, %d classes and interfaces, %d areas with overview and map) in %s', [CVerb,
        Res.Pages + Res.WikiPages, Res.UnitPages, Res.TypePages, Res.WikiPages, pArgs.WikiDir]));
      if Res.MissedLinks > 0 then
        Writeln(ErrOutput, Format('%s: %d names without a link: a used unit that may declare them is in no index (%s); --library-db names a library index',
          [CVerb, Res.MissedLinks, string.Join(', ', Res.UnknownUnits)]));
      if pArgs.GuidesDir <> '' then
      begin
        for var P in Res.GuideProblems do
          Writeln(ErrOutput, P);
        Writeln(ErrOutput, Format('%s: %d guide pages; %d links without a target', [CVerb, Res.GuidePages, Length(Res.GuideProblems)]));
      end;
      Writeln(ErrOutput, Format('%s: %d pages written, %d unchanged, %d removed; %d charts laid out, %d reused', [CVerb, Res.Written,
        Res.Unchanged, Res.Removed, Res.LaidOut, Res.Reused]));
    finally
      Wiki.Free;
    end;
  except
    on E: EExplorerNoUnits do
      Result:= Usage(E.Message + ': ' + pArgs.DbPath);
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

function Execute(var pArgs: TExplorerArgs): Integer;
begin
  if (pArgs.DbPath = '') and (pArgs.Project = '') then
    Exit(Usage('give --db <project.sqlite> or --project <x.dproj>'));
  Result:= ResolveDb(pArgs);
  if Result <> CExitOk then
    Exit;
  if not FileExists(pArgs.DbPath) then
    Exit(Usage('no index at ' + pArgs.DbPath + (if pArgs.Project <> '' then ' -- run: drag-lint ' +
      RenewIndexArgs(pArgs.DbPath, nil, '', pArgs.Project) + ', or pass --db' else '')));
  if pArgs.WikiDir <> '' then
    Exit(WriteWiki(pArgs));
  if SameFileName(pArgs.OutFile, pArgs.DbPath) then
    Exit(Usage('--output names the index itself'));
  try
    var Model:= BuildExplorerModel(pArgs.DbPath, not pArgs.NoSourceLinks, pArgs.Findings, pArgs.ChangesSince, pArgs.Owners);
    var Text:= if pArgs.Json then ExplorerJson(Model) + #10 else ExplorerPageHtml(Model, TourHtml(Model));
    if pArgs.OutFile <> '' then
    begin
      CreateFolderOf(pArgs.OutFile);
      TFile.WriteAllBytes(pArgs.OutFile, TEncoding.ASCII.GetBytes(Text));
    end
    else
      Write(Text);
    Writeln(ErrOutput, Format('%s: %d units, %d areas, %d tour steps, %.1f MB', [CVerb, Length(Model.Units), Length(Model.Areas),
      Length(Model.Tour), Max(LEAST_MB, Length(Text) / BYTES_PER_MB)], TFormatSettings.Invariant));
  except
    on E: EExplorerNoUnits do
      Result:= Usage(E.Message + ': ' + pArgs.DbPath);
    on E: EExplorerOverlay do
      Result:= Usage(E.Message);
    on E: Exception do
      Result:= Fail(E.Message);
  end;
end;

function RunExplorerVerb: Integer;
begin
  var Args: TExplorerArgs;
  var Error, BadFlag: string;
  if not ParseExplorerArgs(Args, Error, BadFlag) then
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
