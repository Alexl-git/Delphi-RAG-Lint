unit DRagLint.CLI.FormCheck;

{ drag-lint 2.10 -- lane FORM-V12: the `form-check` verb. Reads its flags, finds the index, asks DRagLint.Report.FormCheck and writes text,
  JSON or a page. Parses its own flags like `font-report`; the accepted flags are in ONE table named FORM_CHECK_FLAG_NAMES, which the
  docs-sync guard (check 9) reads. The flags of the "what if" runs of lane FORM-V9 belong into that table and into TFormCheckOptions. }

interface

type
  /// <summary>The flags `form-check` accepts.</summary>
  TFormCheckFlag = (fcfProject, fcfDb, fcfLibraryDb, fcfForm, fcfHtml, fcfJson, fcfHelp, fcfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FORM_CHECK_FLAG_NAMES: array[TFormCheckFlag] of string = ('--project', '--db', '--library-db', '--form', '--html', '--json', '--help', '--output-encoding');

/// <summary>Runs the `form-check` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the forms were checked, with or without findings; 1 = the check did not run or the page cannot be written; 2 = usage, no
/// index, or no such form; 3 = unknown flag.</returns>
function RunFormCheckVerb: Integer;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  DRagLint.Core.CliError, // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.Interfaces,
  DRagLint.Core.JsonFile,
  DRagLint.Storage.FileMembership,
  DRagLint.CLI.Common,
  DRagLint.CLI.ConsumerDbs,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.Support,
  DRagLint.Report.FormCheckHtml,
  DRagLint.Report.FormCheck; // dl:unit DRagLint.Report.FormCheck accepted -- the verb name stands beside the report it names

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  SCHEMA = FORM_CHECK_VERB + '/1';
  USAGE_LINE = 'usage: drag-lint ' + FORM_CHECK_VERB + ' (<form.dfm|unit.pas> | --project <x.dproj> | --db <file.sqlite>) [--form <name>] [--library-db <file.sqlite|none>] ' +
    '[--html <file>] [--json]';
  VALUE_FLAGS = [fcfProject, fcfDb, fcfLibraryDb, fcfForm, fcfHtml, fcfOutputEncoding];
  FORM_EXTENSIONS: array[0..1] of string = ('.dfm', '.pas');
  NO_LIBRARY = 'none';

type
  { The parsed command line of one run. }
  TFormCheckArgs = record
    FormFile: string;
    Values: array[TFormCheckFlag] of string;
    Given: set of TFormCheckFlag;
  end;

function Fail(const pWhy: string; pExit: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', FORM_CHECK_VERB, ': ', pWhy);
  if pExit = EXIT_USAGE then
    Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= pExit;
end;

function FlagOf(const pTok: string; out pFlag: TFormCheckFlag): Boolean;
begin
  for var Flag:= Low(TFormCheckFlag) to High(TFormCheckFlag) do
    if pTok = FORM_CHECK_FLAG_NAMES[Flag] then
    begin
      pFlag:= Flag;
      Exit(True);
    end;
  pFlag:= fcfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TFormCheckArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TFormCheckArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    Inc(I);
    var Flag: TFormCheckFlag;
    if not FlagOf(Tok, Flag) then
    begin
      if Tok.StartsWith('-') then
        pBadFlag:= Tok
      else if pArgs.FormFile = '' then
      begin
        pArgs.FormFile:= ExpandFileName(Tok);
        Continue;
      end;
      pError:= 'Unknown argument: ' + Tok;
      Exit(False);
    end;
    Include(pArgs.Given, Flag);
    if Flag not in VALUE_FLAGS then
      Continue;
    pArgs.Values[Flag]:= ParamStr(I);
    if (pArgs.Values[Flag] = '') or pArgs.Values[Flag].StartsWith('--') then
    begin
      pError:= Tok + ' needs a value';
      Exit(False);
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ '' when the flags fit together and name something that exists. }
function ArgsProblem(const pArgs: TFormCheckArgs): string;
begin
  Result:= '';
  if (pArgs.FormFile = '') and (pArgs.Given * [fcfProject, fcfDb] = []) then
    Result:= 'give a form file, --project <x.dproj> or --db <file.sqlite>'
  else if pArgs.Given * [fcfProject, fcfDb] = [fcfProject, fcfDb] then
    Result:= '--project and --db exclude each other'
  else if (pArgs.FormFile <> '') and (fcfForm in pArgs.Given) then
    Result:= 'a form file and --form exclude each other'
  else if (pArgs.FormFile <> '') and not MatchText(ExtractFileExt(pArgs.FormFile), FORM_EXTENSIONS) then
    Result:= 'not a form file or its unit: ' + pArgs.FormFile
  else if (pArgs.FormFile <> '') and not FileExists(ChangeFileExt(pArgs.FormFile, FORM_EXTENSIONS[0])) then
    Result:= 'form file not found: ' + ChangeFileExt(pArgs.FormFile, FORM_EXTENSIONS[0])
  else if (fcfProject in pArgs.Given) and not FileExists(pArgs.Values[fcfProject]) then
    Result:= 'project file not found: ' + pArgs.Values[fcfProject]
  else if (fcfDb in pArgs.Given) and not FileExists(pArgs.Values[fcfDb]) then
    Result:= 'no index: ' + ExpandFileName(pArgs.Values[fcfDb])
  else if (fcfLibraryDb in pArgs.Given) and not SameText(pArgs.Values[fcfLibraryDb], NO_LIBRARY) and not FileExists(pArgs.Values[fcfLibraryDb]) then
    Result:= '--library-db does not exist: ' + pArgs.Values[fcfLibraryDb];
end;

{ The arguments the shared code that finds an index takes. }
function SharedArgs(const pArgs: TFormCheckArgs): TArgs;
begin
  Result:= Default(TArgs);
  Result.Command:= FORM_CHECK_VERB;
  if fcfProject in pArgs.Given then
    Result.ProjectPath:= ExpandFileName(pArgs.Values[fcfProject]);
  if fcfDb in pArgs.Given then
    Result.DbPaths:= [ExpandFileName(pArgs.Values[fcfDb])];
  if pArgs.FormFile <> '' then
    Result.InFile:= ChangeFileExt(pArgs.FormFile, FORM_EXTENSIONS[1]);
end;

{ The index of the project; of a form alone the first one that holds its unit. '' = found. }
function FindIndex(const pArgs: TFormCheckArgs; const pShared: TArgs; out pDb: string): string;
begin
  pDb:= '';
  for var Db in ResolveConsumerDbs(pShared) do
    if (Db <> '') and FileExists(Db) and (pDb = '') and ((pShared.InFile = '') or DbContainsFile(Db, pShared.InFile)) then
      pDb:= ExpandFileName(Db);
  Result:= if pDb <> '' then '' else if pArgs.FormFile <> '' then Format('no index holds %s; build it with `drag-lint index --project <x.dproj>`, or name it with --db',
    [pShared.InFile]) else Format('no index of %s; build it with `drag-lint index --project`', [pShared.ProjectPath]);
end;

{ ---------- the output ---------- }

function TextsJson(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text in pTexts do
    Result.Add(Text);
end;

function FindingJson(const pFinding: TFormCheckFinding): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('no', TJSONNumber.Create(pFinding.No)).AddPair('rule', pFinding.Rule).AddPair('severity', pFinding.Severity);
  Result.AddPair('control', pFinding.Control).AddPair('class', pFinding.ClsName).AddPair('line', TJSONNumber.Create(pFinding.Line)).AddPair('message', pFinding.Message);
  if pFinding.Frame.Known then
  begin
    var Area:= pFinding.Frame.Rect;
    Result.AddPair('frame', TJSONObject.Create.AddPair('left', TJSONNumber.Create(Area.Left)).AddPair('top', TJSONNumber.Create(Area.Top))
      .AddPair('width', TJSONNumber.Create(Area.Width)).AddPair('height', TJSONNumber.Create(Area.Height)));
  end
  else
    Result.AddPair('frame', TJSONNull.Create).AddPair('why_no_frame', pFinding.Frame.Why);
end;

function ReportJson(const pReport: TFormCheckReport): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('db', pReport.DbPath).AddPair('findings', TJSONNumber.Create(pReport.FindingCount));
    var Rules:= TJSONArray.Create;
    Root.AddPair('rules', Rules);
    for var Rule in pReport.Rules do
      Rules.AddElement(TJSONObject.Create.AddPair('id', Rule.Id).AddPair('title', Rule.Title).AddPair('on_by_default', TJSONBool.Create(Rule.OnByDefault)));
    var Forms:= TJSONArray.Create;
    Root.AddPair('forms', Forms);
    for var Form in pReport.Forms do
    begin
      var Findings:= TJSONArray.Create;
      for var Finding in Form.Findings do
        Findings.AddElement(FindingJson(Finding));
      Forms.AddElement(TJSONObject.Create.AddPair('name', Form.Name).AddPair('file', Form.Path).AddPair('pixels_per_inch', TJSONNumber.Create(Form.PixelsPerInch))
        .AddPair('findings', Findings));
    end;
    Root.AddPair('not_read', TextsJson(pReport.NotRead)).AddPair('notes', TextsJson(pReport.Notes));
    Result:= JsonDocText(Root) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function SummaryLine(const pReport: TFormCheckReport): string;
begin
  Result:= Format('%s: %d finding(s) in %d form(s), %d rule(s)', [FORM_CHECK_TITLE, pReport.FindingCount, Length(pReport.Forms), Length(pReport.Rules)]);
end;

function ReportText(const pReport: TFormCheckReport): string;
begin
  var Text:= TStringBuilder.Create;
  try
    for var Form in pReport.Forms do
    begin
      if Form.Findings = nil then
        Continue;
      Text.AppendFormat('%s (%s)', [Form.Name, Form.Path]).AppendLine;
      for var Finding in Form.Findings do
        Text.AppendFormat('  %d. line %d [%s] %s', [Finding.No, Finding.Line, Finding.Rule, Finding.Message]).AppendLine;
      Text.AppendLine;
    end;
    for var Path in pReport.NotRead do
      Text.Append('could not be read: ').AppendLine(Path);
    for var Note in pReport.Notes do
      Text.Append('note: ').AppendLine(Note);
    Text.AppendLine(SummaryLine(pReport));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure WritePage(const pReport: TFormCheckReport; const pFile: string; pJsonToo: Boolean);
begin
  CreateFolderOf(pFile);
  TFile.WriteAllBytes(pFile, TEncoding.UTF8.GetBytes(FormCheckHtml(pReport)));
  var Line:= SummaryLine(pReport) + ' -> ' + pFile;
  if pJsonToo then
    Writeln(ErrOutput, Line)
  else
    Writeln(Line);
end;

{ ---------- the run ---------- }

function OptionsOf(const pArgs: TFormCheckArgs; const pShared: TArgs; const pDb: string): TFormCheckOptions;
begin
  Result:= Default(TFormCheckOptions);
  Result.DbPath:= pDb;
  Result.Form:= if pArgs.FormFile <> '' then ChangeFileExt(pArgs.FormFile, FORM_EXTENSIONS[0]) else pArgs.Values[fcfForm];
  Result.WithPictures:= fcfHtml in pArgs.Given;
  var Named:= pArgs.Values[fcfLibraryDb];
  if SameText(Named, NO_LIBRARY) then
  begin
    Result.LibraryDb:= NO_LIBRARY;
    Exit;
  end;
  Result.LibraryDb:= if Named <> '' then ExpandFileName(Named) else ResolveLibraryDb(pShared);
  var Why:= 'no library index was found';
  if Result.LibraryDb <> '' then
    Result.LibStore:= OpenLibraryStoreIfCurrent(Result.LibraryDb, Why);
  if Result.LibStore = nil then
    Writeln(ErrOutput, Format('WARNING: %s: %s: the classes of the controls are not known, so the check says less', [FORM_CHECK_VERB, Why]));
end;

function Execute(const pArgs: TFormCheckArgs): Integer;
begin
  Result:= EXIT_OK;
  var Shared:= SharedArgs(pArgs);
  var Db: string;
  var Problem:= FindIndex(pArgs, Shared, Db);
  if Problem <> '' then
    Exit(Fail(Problem, EXIT_USAGE));
  try
    var Options:= OptionsOf(pArgs, Shared, Db);
    var Readable: Boolean;
    Options.Store:= OpenReadOnlyStore(Db, Readable);
    if not Readable then
      Exit(EXIT_USAGE); { OpenReadOnlyStore has said why }
    var Report:= BuildFormCheck(Options);
    if fcfHtml in pArgs.Given then
      WritePage(Report, ExpandFileName(pArgs.Values[fcfHtml]), fcfJson in pArgs.Given);
    if fcfJson in pArgs.Given then
      Write(ReportJson(Report))
    else if fcfHtml not in pArgs.Given then
      Write(ReportText(Report));
  except
    on E: EFormNotFound do
      Exit(Fail(E.Message, EXIT_USAGE));
    on E: EFormCheck do
      Exit(Fail(E.Message, EXIT_FAIL));
    on E: EStreamError do
      Exit(Fail(E.Message, EXIT_FAIL));
    on E: EInOutError do
      Exit(Fail(E.Message, EXIT_FAIL));
  end;
end;

function RunFormCheckVerb: Integer;
var
  Args: TFormCheckArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Fail(Error, EXIT_USAGE));
    WriteCliError(CLI_ERR_UNKNOWN_FLAG, Error, CommandLineWantsJson, 'flag', BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if fcfHelp in Args.Given then
  begin
    WriteVerbHelp(FORM_CHECK_VERB);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  Result:= if Error <> '' then Fail(Error, EXIT_USAGE) else Execute(Args);
end;

end.
