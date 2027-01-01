unit DRagLint.CLI.ExportTexts;

{ drag-lint 2.17, translation helper, first step (lane TRANSA317): the verb `export-texts`. Asks every ITextSource for its texts and writes one
  table. Read-only: it writes --output and nothing else, and sends nothing anywhere. Needs no index. The accepted flags are in ONE table
  named EXPORT_TEXTS_FLAG_NAMES, which the docs-sync guard reads. }

interface

type
  /// <summary>The flags `export-texts` accepts.</summary>
  TExportTextsFlag = (etfProject, etfRoot, etfRepo, etfOutput, etfSeparator, etfSkipMarked, etfHelp, etfOutputEncoding);

const
  /// <summary>The spelling of each flag.</summary>
  EXPORT_TEXTS_FLAG_NAMES: array[TExportTextsFlag] of string = ('--project', '--root', '--repo', '--output', '--separator', '--skip-marked',
    '--help', '--output-encoding');

/// <summary>Runs the `export-texts` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; 1 = the output cannot be written, or the repository cannot be read; 2 = usage error; 3 = unknown flag. The command
/// line turns 0 into 2 when a file was not read, or not to its end.</returns>
function RunExportTextsVerb: Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.CLI.FontReport, // dl:unit DRagLint.CLI.FontReport accepted -- the files of a project or folder are found the same way
  DRagLint.CLI.HelpText,
  DRagLint.CLI.LintRun, // dl:unit DRagLint.CLI.LintRun accepted -- the defines of a project are found the way lint finds them
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the shared answer to an unknown flag
  DRagLint.Core.CmdArgs,
  DRagLint.Core.DirWalk,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Report.Texts,
  DRagLint.Report.TextsCode,
  DRagLint.Report.TextsForm,
  DRagLint.Report.TextsRepo;

const
  VERB_NAME = 'export-texts';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  USAGE_LINE = 'usage: drag-lint export-texts (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--repo <repository>] [--output <file.csv>] ' +
    '[--separator comma|semicolon|tab] [--skip-marked]';
  VALUE_FLAGS = [etfProject, etfRoot, etfRepo, etfOutput, etfSeparator, etfOutputEncoding];
  PROJECT_EXTENSIONS: array[0..2] of string = ('.dproj', '.dpr', '.dpk');
  SEPARATOR_NAMES: array[0..2] of string = ('comma', 'semicolon', 'tab');
  SEPARATORS: array[0..2] of Char = (',', ';', #9);

type
  { The parsed command line of one run. }
  TExportTextsArgs = record
    Project: string;
    Root: string;
    Repo: string;
    OutFile: string;
    Separator: Integer;
    SkipMarked: Boolean;
    ShowHelp: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

function FlagOf(const pTok: string; out pFlag: TExportTextsFlag): Boolean;
begin
  for var F:= Low(TExportTextsFlag) to High(TExportTextsFlag) do
    if pTok = EXPORT_TEXTS_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= etfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TExportTextsArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TExportTextsArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TExportTextsFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      Exit(False);
    end;
    var Value:= '';
    if Flag in VALUE_FLAGS then
    begin
      Inc(I);
      Value:= ParamStr(I);
      if (Value = '') or Value.StartsWith('--') then
      begin
        pError:= Tok + ' needs a value';
        Exit(False);
      end;
    end;
    case Flag of
      etfProject: pArgs.Project:= ExpandFileName(Value);
      etfRoot: pArgs.Root:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      etfRepo: pArgs.Repo:= ExpandFileName(Value);
      etfOutput: pArgs.OutFile:= ExpandFileName(Value);
      etfSeparator: pArgs.Separator:= IndexText(Value, SEPARATOR_NAMES);
      etfSkipMarked: pArgs.SkipMarked:= True;
      etfHelp: pArgs.ShowHelp:= True;
      etfOutputEncoding: ; { consumed by Run before the dispatch }
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ '' when the flags fit together and name something that exists. }
function ArgsProblem(const pArgs: TExportTextsArgs): string;
begin
  Result:= '';
  if (pArgs.Project = '') = (pArgs.Root = '') then
    Result:= 'give --project <project file> or --root <folder>, one of them'
  else if (pArgs.Project <> '') and not MatchText(ExtractFileExt(pArgs.Project), PROJECT_EXTENSIONS) then
    Result:= '--project takes a .dproj, .dpr or .dpk: ' + pArgs.Project
  else if (pArgs.Project <> '') and not FileExists(pArgs.Project) then
    Result:= 'project file not found: ' + pArgs.Project
  else if (pArgs.Root <> '') and not DirectoryExists(pArgs.Root) then
    Result:= 'folder not found: ' + pArgs.Root
  else if (pArgs.Repo <> '') and not FileExists(pArgs.Repo) then
    Result:= 'repository not found: ' + pArgs.Repo
  else if pArgs.Separator < 0 then
    Result:= '--separator takes comma, semicolon or tab';
end;

{ Each file once: the closure of a project can name one twice. }
function OneEach(const pFiles: TArray<string>): TArray<string>;
begin
  var Seen:= TDictionary<string, Boolean>.Create;
  var Files:= TList<string>.Create;
  try
    for var Path in pFiles do
      if Seen.TryAdd(LowerCase(Path), True) then
        Files.Add(Path);
    Result:= Files.ToArray;
  finally
    Files.Free;
    Seen.Free;
  end;
end;

procedure WriteSummary(const pTexts: TTextList; const pArgs: TExportTextsArgs);
begin
  var Marked:= 0;
  for var Row in pTexts.Items do
    if Row.NoText <> '' then
      Inc(Marked);
  Writeln(ErrOutput, Format('%s: %d text(s) for the user, %d more that probably are none (%s)%s', [VERB_NAME, pTexts.Items.Count - Marked, Marked,
    if pArgs.SkipMarked then 'left out' else 'marked in the column no_user_text', if pArgs.OutFile = '' then '' else ' -> ' + pArgs.OutFile]));
  if pArgs.Repo = '' then
    Writeln(ErrOutput, VERB_NAME, ': without --repo the texts of the field repository are not in the table');
end;

function Execute(const pArgs: TExportTextsArgs): Integer;
begin
  Result:= EXIT_OK;
  var Texts:= TTextList.Create;
  try
    try
      var Input:= Default(TTextInput);
      Input.Project:= pArgs.Project;
      Input.BaseDir:= if pArgs.Project <> '' then ExtractFileDir(pArgs.Project) else pArgs.Root;
      Input.RepoFile:= pArgs.Repo;
      Input.Files:= OneEach(FontSourceFiles(pArgs.Project, pArgs.Root));
      if (pArgs.OutFile <> '') and MatchText(pArgs.OutFile, Input.Files + [pArgs.Project, pArgs.Repo]) then
        Exit(Usage('--output names a file of the project: ' + pArgs.OutFile));
      { a text in a branch this build does not compile is not shown }
      TAstParseCache.SetPreprocess(True, ResolveIndexProfile(pArgs.Project, '', ''));
      for var Source in [FormTextSource, CodeTextSource, RepoTextSource] do
        Source.Collect(Input, Texts);
      var Table:= TextsToCsv(Texts, Input.BaseDir, SEPARATORS[pArgs.Separator], pArgs.SkipMarked);
      if pArgs.OutFile = '' then
        Write(Table)
      else
      begin
        CreateFolderOf(pArgs.OutFile);
        TFile.WriteAllBytes(pArgs.OutFile, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Table)); { Excel knows UTF-8 by the mark }
      end;
      WriteSummary(Texts, pArgs);
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', E.Message);
        Result:= EXIT_FAIL;
      end;
    end;
  finally
    Texts.Free;
  end;
  Flush(ErrOutput);
end;

function RunExportTextsVerb: Integer;
var
  Args: TExportTextsArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Usage(Error));
    WriteUnknownOption(BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if Args.ShowHelp then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  Result:= if Error <> '' then Usage(Error) else Execute(Args);
end;

end.
