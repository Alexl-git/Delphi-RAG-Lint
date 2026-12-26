unit DRagLint.CLI.TeamSite;

{ `team-site`: the static pages of a store of result bundles (DRagLint.Site.Team). Needs no index, no project and no
  other program. Parses its own flags; the accepted ones are in TEAM_SITE_FLAG_NAMES (docs-sync guard, check 9). }

interface

/// <summary>Runs the `team-site` verb from the process command line.</summary>
/// <returns>0 = the pages are written (bundles that could not be read are named on stderr and on the first page);
/// 1 = the store is missing or holds no readable bundle, or a file cannot be written; 2 = usage error, or --output holds
/// files of something else; 3 = unknown flag.</returns>
function RunTeamSiteVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, System.SysUtils,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the verb reports an unknown flag with the shared cli_err_unknown_flag text every verb uses
  DRagLint.CLI.HelpText, DRagLint.Site.Team;

const
  VERB_NAME = 'team-site';
  EXIT_OK = 0;
  EXIT_FAILURE = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  USAGE_LINE = 'usage: drag-lint team-site --store <folder> --output <html folder>';

type
  /// <summary>The flags team-site accepts.</summary>
  TTeamSiteFlag = (tfStore, tfOutput, tfOut, tfHelp, tfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  TEAM_SITE_FLAG_NAMES: array[TTeamSiteFlag] of string = ('--store', '--output', '--out', '--help', '--output-encoding');
  TEAM_SITE_VALUE_FLAGS = [tfStore, tfOutput, tfOut, tfOutputEncoding];

type
  TTeamSiteArgs = record
    Store, OutDir: string;
    ShowHelp: Boolean;
  end;

function Complain(const pWhy: string; pExit: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB_NAME + ': ' + pWhy);
  if pExit = EXIT_USAGE then
    Writeln(ErrOutput, USAGE_LINE);
  Result:= pExit;
end;

function FlagOf(const pToken: string; out pFlag: TTeamSiteFlag): Boolean;
begin
  for var Flag:= Low(TTeamSiteFlag) to High(TTeamSiteFlag) do
    if pToken = TEAM_SITE_FLAG_NAMES[Flag] then
    begin
      pFlag:= Flag;
      Exit(True);
    end;
  pFlag:= tfHelp;
  Result:= (pToken = '-h') or (pToken = '/?');
end;

{ EXIT_OK, or the exit code after the error was printed }
function ParseTeamSiteArgs(out pArgs: TTeamSiteArgs): Integer;
begin
  pArgs:= Default(TTeamSiteArgs);
  var Index:= FIRST_ARG;
  while Index <= ParamCount do
  begin
    var Token:= ParamStr(Index);
    var Flag: TTeamSiteFlag;
    if not FlagOf(Token, Flag) then
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, 'Unknown argument: ' + Token, CommandLineWantsJson, 'flag', Token);
      Exit(EXIT_UNKNOWN_FLAG);
    end;
    var Value:= '';
    if Flag in TEAM_SITE_VALUE_FLAGS then
    begin
      Inc(Index);
      Value:= ParamStr(Index);
      if (Value = '') or Value.StartsWith('--') then
        Exit(Complain(Token + ' needs a value', EXIT_USAGE));
    end;
    case Flag of
      tfStore: pArgs.Store:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      tfOutput, tfOut: pArgs.OutDir:= ExcludeTrailingPathDelimiter(ExpandFileName(Value)); { --output is canonical, --out the alias }
      tfHelp: pArgs.ShowHelp:= True;
      tfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
    end;
    Inc(Index);
  end;
  Result:= EXIT_OK;
end;

function Execute(const pArgs: TTeamSiteArgs): Integer;
begin
  try
    var Done:= GenerateTeamSite(pArgs.Store, pArgs.OutDir);
    for var Line in Done.Unreadable do
      Writeln(ErrOutput, VERB_NAME + ': left out, cannot be read: ' + Line);
    Writeln(Format('%s: %d project page(s) from %d bundle(s) -> %s (%d file(s) written, %d removed)', [VERB_NAME, Done.Projects,
      Done.Bundles, pArgs.OutDir, Done.Written, Done.Removed]));
    Result:= EXIT_OK;
  except
    on E: ETeamSiteOutDir do
      Result:= Complain(E.Message, EXIT_USAGE);
    on E: Exception do
      Result:= Complain(E.Message, EXIT_FAILURE);
  end;
end;

function RunTeamSiteVerb: Integer;
begin
  var Args: TTeamSiteArgs;
  Result:= ParseTeamSiteArgs(Args);
  if Result <> EXIT_OK then
    Exit;
  if Args.ShowHelp then
    WriteVerbHelp(VERB_NAME)
  else if (Args.Store = '') or (Args.OutDir = '') then
    Result:= Complain('give --store <folder> and --output <html folder>', EXIT_USAGE)
  else
    Result:= Execute(Args);
end;

end.
