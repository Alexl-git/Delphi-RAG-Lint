unit DRagLint.CLI.ExportTexts;

{ drag-lint 2.17, translation helper, first step (lane TRANSA317): the verb `export-texts`. Asks every ITextSource for its texts and writes one
  table. Read-only: it writes --output and nothing else, and sends nothing anywhere. Needs no index. The accepted flags are in ONE table
  named EXPORT_TEXTS_FLAG_NAMES, which the docs-sync guard reads. }

interface

type
  /// <summary>The flags `export-texts` accepts.</summary>
  TExportTextsFlag = (etfProject, etfRoot, etfRepo, etfOutput, etfSeparator, etfSkipMarked, etfLanguage, etfOnlyOpen, etfHelp,
    etfOutputEncoding);

const
  /// <summary>The spelling of each flag.</summary>
  EXPORT_TEXTS_FLAG_NAMES: array[TExportTextsFlag] of string = ('--project', '--root', '--repo', '--output', '--separator', '--skip-marked',
    '--language', '--only-open', '--help', '--output-encoding');

/// <summary>Runs the `export-texts` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; 1 = the output cannot be written, or the repository cannot be read; 2 = usage error; 3 = unknown flag. The command
/// line turns 0 into 2 when a file was not read, or not to its end.</returns>
function RunExportTextsVerb: Integer;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.TextsRun,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the shared answer to an unknown flag
  DRagLint.Core.CmdArgs,
  DRagLint.Parser.SecretMask,
  DRagLint.Report.Texts,
  DRagLint.Report.TextsMatch,
  DRagLint.Report.TextsStore,
  DRagLint.Report.TextsSuspect;

const
  VERB_NAME = 'export-texts';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  USAGE_LINE = 'usage: drag-lint export-texts (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--repo <repository>] [--output <file.csv>] ' +
    '[--separator comma|semicolon|tab] [--skip-marked] [--language <code>] [--only-open]';
  VALUE_FLAGS = [etfProject, etfRoot, etfRepo, etfOutput, etfSeparator, etfLanguage, etfOutputEncoding];
  SEPARATOR_NAMES: array[0..2] of string = ('comma', 'semicolon', 'tab');
  SEPARATORS: array[0..2] of Char = (',', ';', #9);
  LANGUAGE_COLUMNS: array[0..2] of string = ('translation_', 'state_', 'was_');

type
  { The parsed command line of one run. }
  TExportTextsArgs = record
    Asked: TTextProgram;
    OutFile: string;
    Separator: Integer;
    SkipMarked: Boolean;
    OnlyOpen: Boolean;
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
      etfProject: pArgs.Asked.Project:= ExpandFileName(Value);
      etfRoot: pArgs.Asked.Root:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      etfRepo: pArgs.Asked.Repo:= ExpandFileName(Value);
      etfOutput: pArgs.OutFile:= ExpandFileName(Value);
      etfSeparator: pArgs.Separator:= IndexText(Value, SEPARATOR_NAMES);
      etfSkipMarked: pArgs.SkipMarked:= True;
      etfLanguage: pArgs.Asked.Language:= Value;
      etfOnlyOpen: pArgs.OnlyOpen:= True;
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
  Result:= ProgramProblem(pArgs.Asked);
  if Result <> '' then
    Exit;
  if pArgs.Separator < 0 then
    Result:= '--separator takes comma, semicolon or tab'
  else if pArgs.OnlyOpen and (pArgs.Asked.Language = '') then
    Result:= '--only-open needs --language';
end;

{ Nobody has to translate a text that is marked and was not translated. }
function IsOpen(const pRun: TTextRun; pIndex: Integer): Boolean;
begin
  var State:= pRun.Matches.Texts[pIndex].State;
  Result:= (State = tsOutdated) or (State in [tsNew, tsOffered]) and (pRun.Texts.Items[pIndex].NoText = '');
end;

{ The columns for a language: the translation, its state, and the words it was made for when they are others today. An old or offered
  translation is there to be read; import-texts does not take it until somebody changes it or writes ok into the state. }
function LanguageCells(const pRun: TTextRun; pOnlyOpen: Boolean): TMoreCells;
begin
  Result:=
    function(pIndex: Integer; out pCells: TArray<string>): Boolean
    begin
      var Text:= pRun.Texts.Items[pIndex];
      var Match:= pRun.Matches.Texts[pIndex];
      if (Text.NoText <> '') and (Match.State in [tsNew, tsOffered]) then
      begin
        pCells:= ['', '', '']; { nobody has to translate it }
        Exit(not pOnlyOpen);
      end;
      Result:= not pOnlyOpen or IsOpen(pRun, pIndex);
      var Known:= if Match.Known < 0 then Default(TTranslation) else pRun.Known[Match.Known];
      var Was:= if (Match.Known < 0) or (TextHash(Known.Source) = TextHash(Text.Text)) then '' else Known.Source;
      pCells:= [SafeForSheet(pRun.Secrets.Clean(Known.Text)), TRANSLATION_STATES[Match.State], SafeForSheet(pRun.Secrets.Clean(Was))];
    end;
end;

procedure WriteSummary(const pRun: TTextRun; const pArgs: TExportTextsArgs);
begin
  var Marked:= 0;
  for var Row in pRun.Texts.Items do
    if Row.NoText <> '' then
      Inc(Marked);
  Writeln(ErrOutput, Format('%s: %d text(s) for the user, %d more that probably are none (%s)%s', [VERB_NAME, pRun.Texts.Items.Count - Marked, Marked,
    if pArgs.SkipMarked or pArgs.OnlyOpen then 'left out' else 'marked in the column no_user_text', if pArgs.OutFile = '' then '' else ' -> ' + pArgs.OutFile]));
  if pArgs.Asked.Language <> '' then
  begin
    var Open:= 0;
    for var I:= 0 to pRun.Texts.Items.Count - 1 do
      if IsOpen(pRun, I) then
        Inc(Open);
    Writeln(ErrOutput, Format('%s: %s: %d of them new, outdated or offered', [VERB_NAME, pArgs.Asked.Language, Open]));
  end;
  if pArgs.Asked.Repo = '' then
    Writeln(ErrOutput, VERB_NAME, ': without --repo the texts of the field repository are not in the table');
end;

{ The suspects that share one line of the answer when they are many: those of one list, or those of one file that are there because of their way. }
function GroupOf(const pRun: TTextRun; const pSuspect: TSuspect): string;
begin
  var Text:= pRun.Texts.Items[pSuspect.Index];
  Result:= if Text.Prop.EndsWith('[]') then Text.Prop else if Text.Doubt <> '' then ':' else pSuspect.Index.ToString;
  Result:= Text.FilePath + '|' + pSuspect.Why + '|' + Result;
end;

{ A password under a name that says nothing stands in the table: the end of the answer says where, and never what. }
procedure WriteSuspects(const pRun: TTextRun; const pArgs: TExportTextsArgs);
const
  MOST_LINES = 4; { of one group }
begin
  var Suspects: TArray<TSuspect>:= nil;
  for var One in SuspiciousTexts(pRun.Texts.Items.ToArray) do
    if not (pArgs.SkipMarked and (pRun.Texts.Items[One.Index].NoText <> '') or pArgs.OnlyOpen and not IsOpen(pRun, One.Index)) then
      Suspects:= Suspects + [One]; { the others are not in the table }
  if Suspects = nil then
    Exit;
  var Lines: TArray<string>:= nil;
  var Groups:= TDictionary<string, Integer>.Create;
  try
    for var One in Suspects do
    begin
      var Count: Integer;
      Groups.TryGetValue(GroupOf(pRun, One), Count);
      Groups.AddOrSetValue(GroupOf(pRun, One), Count + 1);
    end;
    for var One in Suspects do
    begin
      var Count:= Groups[GroupOf(pRun, One)];
      if Count = 0 then
        Continue; { the first one spoke for it }
      var Text:= pRun.Texts.Items[One.Index];
      var Place:= ExtractRelativePath(IncludeTrailingPathDelimiter(pRun.BaseDir), Text.FilePath) + (if Text.Line = 0 then '' else ':' + Text.Line.ToString);
      var Hint:= One.Hint;
      if Count > MOST_LINES then
      begin
        Hint:= Format('%d texts%s, the first is %s', [Count, if Text.Prop.EndsWith('[]') then ' of ' + Text.Prop else ' of this file', One.Hint]);
        Groups[GroupOf(pRun, One)]:= 0;
      end;
      Lines:= Lines + [Format('  %s  %s: %s', [Place, Hint, One.Why])];
    end;
  finally
    Groups.Free;
  end;
  Writeln(ErrOutput, Format('%s: %d text(s) of the table can be a password, although no name says so. Look at them before you give the table to somebody:', [VERB_NAME, Length(Suspects)]));
  for var Line in Lines do
    Writeln(ErrOutput, Line);
  Writeln(ErrOutput, '  If one is a password, write ', MASKED_VALUE, ' into its row, and better take it out of the program.');
end;

function Execute(const pArgs: TExportTextsArgs): Integer;
begin
  Result:= EXIT_OK;
  try
    var Run:= TTextRun.Create(pArgs.Asked);
    try
      if (pArgs.OutFile <> '') and Run.Owns(pArgs.OutFile) then
        Exit(Usage('--output names a file of the project: ' + pArgs.OutFile));
      Run.Read;
      var Names: TArray<string>:= nil;
      var Cells: TMoreCells:= nil;
      if pArgs.Asked.Language <> '' then
      begin
        for var Prefix in LANGUAGE_COLUMNS do
          Names:= Names + [Prefix + pArgs.Asked.Language];
        Cells:= LanguageCells(Run, pArgs.OnlyOpen);
      end;
      var Table:= TextsToCsv(Run.Texts, Run.BaseDir, SEPARATORS[pArgs.Separator], pArgs.SkipMarked, Names, Cells);
      if pArgs.OutFile = '' then
        Write(Table)
      else
        WriteSheet(pArgs.OutFile, Table);
      WriteSummary(Run, pArgs);
      WriteSuspects(Run, pArgs);
    finally
      Run.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', E.Message);
      Result:= EXIT_FAIL;
    end;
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
