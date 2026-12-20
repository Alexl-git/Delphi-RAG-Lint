unit DRagLint.CLI.Explorer;

{ drag-lint 2.0 -- the `explorer` verb: Project Explorer, one offline HTML file with the map of a project.

    drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) [--output <file.html>] [--findings <lint.json>]
                       [--changes-since <rev|YYYY-MM-DD>] [--json] [--no-source-links]

  Parses its own flags (like site): DRagLint.CLI.ParseArgs returns before its flag loop for this verb and
  DRagLint.CLI.RunCommand dispatches here in one line. The accepted flags are the ONE table EXPLORER_FLAG_NAMES. The order of
  the parts is in BuildExplorerModel; what each part fills is written in DRagLint.Explorer.Types. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Runs `drag-lint explorer ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; 1 = the index cannot be read or the file cannot be written; 2 = usage error, no index, or an index
/// without own units (nothing is written); 3 = unknown flag.</returns>
/// <remarks>Without --output the page or the JSON goes to stdout. The summary line and errors go to stderr. Read-only for the
/// index. Not thread-safe; reads ParamStr.</remarks>
function RunExplorerVerb: Integer;

/// <summary>Reads an index and runs every part that fills the model.</summary>
/// <param name="pDbPath">The project index, full path.</param>
/// <param name="pSourceLinks">False removes every full path (DRagLint.Explorer.Share).</param>
/// <param name="pFindings">A document of `lint-all --json`; '' = no findings.</param>
/// <param name="pChangesSince">The day or revision from which commits are counted; '' = they are not.</param>
/// <returns>The finished model; imported coverage is in it when there is any.</returns>
/// <exception cref="EExplorerOverlay">The findings or the commit log cannot be read.</exception>
/// <exception cref="EExplorerNoUnits">The index holds no unit of the project's own code.</exception>
/// <exception cref="Exception">The file is not a readable index.</exception>
function BuildExplorerModel(const pDbPath: string; pSourceLinks: Boolean; const pFindings: string = '';
  const pChangesSince: string = ''): TExplorerModel;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math, DRagLint.Core.CliError, DRagLint.Index.Manifest, DRagLint.CLI.Common,
  DRagLint.CLI.HelpText, DRagLint.Explorer.Store, DRagLint.Explorer.Readme, DRagLint.Explorer.Overlay, DRagLint.Explorer.Share, DRagLint.Explorer.Areas, DRagLint.Explorer.Map,
  DRagLint.Explorer.Tour, DRagLint.Explorer.TourHtml, DRagLint.Explorer.Html, DRagLint.Explorer.Page;

const
  CVerb = 'explorer';
  CExitOk = 0;
  CExitFail = 1;
  CExitUsage = 2;
  CExitUnknownFlag = 3;
  CFirstArg = 2; // ParamStr(1) is the verb
  CUsage = 'usage: drag-lint explorer (--db <project.sqlite> | --project <x.dproj>) [--output <file.html>] ' +
    '[--findings <lint.json>] [--changes-since <rev|YYYY-MM-DD>] [--json] [--no-source-links]';
  BYTES_PER_MB = 1024 * 1024;
  LEAST_MB = 0.1;

type
  TExplorerFlag = (efDb, efProject, efOutput, efOut, efFindings, efChangesSince, efJson, efNoSourceLinks, efHelp, efOutputEncoding);

const
  EXPLORER_FLAG_NAMES: array[TExplorerFlag] of string = ('--db', '--project', '--output', '--out', '--findings',
    '--changes-since', '--json', '--no-source-links', '--help', '--output-encoding');
  EXPLORER_VALUE_FLAGS = [efDb, efProject, efOutput, efOut, efFindings, efChangesSince, efOutputEncoding];

type
  TExplorerArgs = record
    DbPath, Project, OutFile, Findings, ChangesSince: string;
    Json, NoSourceLinks, ShowHelp: Boolean;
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

function ParseExplorerArgs(out pArgs: TExplorerArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TExplorerArgs);
  pError:= '';
  pBadFlag:= '';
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
      efJson: pArgs.Json:= True;
      efNoSourceLinks: pArgs.NoSourceLinks:= True;
      efHelp: pArgs.ShowHelp:= True;
      efOutputEncoding: ; { consumed before the dispatch; the output is 7-bit text in any case }
    end;
    Inc(I);
  end;
  Result:= True;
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
  const pChangesSince: string = ''): TExplorerModel;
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
  if not pSourceLinks then
    MakeShareable(Result);
  GroupUnits(Result);
  LayOutMap(Result);
  PlanTour(Result);
end;

function Execute(var pArgs: TExplorerArgs): Integer;
begin
  if (pArgs.DbPath = '') and (pArgs.Project = '') then
    Exit(Usage('give --db <project.sqlite> or --project <x.dproj>'));
  Result:= ResolveDb(pArgs);
  if Result <> CExitOk then
    Exit;
  if not FileExists(pArgs.DbPath) then
    Exit(Usage('no index at ' + pArgs.DbPath + (if pArgs.Project <> '' then ' -- run: drag-lint index --project ' +
      pArgs.Project + ', or pass --db' else '')));
  if SameFileName(pArgs.OutFile, pArgs.DbPath) then
    Exit(Usage('--output names the index itself'));
  try
    var Model:= BuildExplorerModel(pArgs.DbPath, not pArgs.NoSourceLinks, pArgs.Findings, pArgs.ChangesSince);
    var Text:= if pArgs.Json then ExplorerJson(Model) + #10 else ExplorerPageHtml(Model, TourHtml(Model));
    if pArgs.OutFile <> '' then
      TFile.WriteAllBytes(pArgs.OutFile, TEncoding.ASCII.GetBytes(Text))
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
