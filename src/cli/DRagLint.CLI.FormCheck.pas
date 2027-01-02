unit DRagLint.CLI.FormCheck;

{ drag-lint 2.10 -- lane FORM-V12: the `form-check` verb. Reads its flags, finds the index, asks DRagLint.Report.FormCheck and writes text,
  JSON or a page. Parses its own flags like `font-report`; the accepted flags are in ONE table named FORM_CHECK_FLAG_NAMES, which the
  docs-sync guard (check 9) reads. FORM-V15: --font-change, --scale and --text-growth try a change, --pages writes one page for each form.
  FORMSCALE315: --target-compiler and --font-as decide what the form looks like after a Delphi has loaded it. }

interface

type
  /// <summary>The flags `form-check` accepts.</summary>
  TFormCheckFlag = (fcfProject, fcfDb, fcfLibraryDb, fcfForm, fcfFontChange, fcfScale, fcfTextGrowth, fcfLanguage, fcfFontAs, fcfTargetCompiler, fcfHtml, fcfPages, fcfJson, fcfHelp, fcfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FORM_CHECK_FLAG_NAMES: array[TFormCheckFlag] of string = ('--project', '--db', '--library-db', '--form', '--font-change', '--scale', '--text-growth', '--language',
    '--font-as', '--target-compiler', '--html', '--pages', '--json', '--help', '--output-encoding');

/// <summary>Runs the `form-check` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the forms were checked, with or without findings; 1 = the check did not run or the page cannot be written; 2 = usage, no
/// index, or no such form; 3 = unknown flag. The command line makes 2 of the 0 when a form was not read to its end (NameFormGaps).</returns>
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
  DRagLint.Lint.TargetCompiler,
  DRagLint.Core.JsonFile,
  DRagLint.Project.OwnRoots,
  DRagLint.Storage.FileMembership,
  DRagLint.CLI.Common,
  DRagLint.CLI.ConsumerDbs,
  DRagLint.CLI.HelpText,
  DRagLint.CLI.Support,
  DRagLint.CLI.TextsRun,
  DRagLint.Report.FormCheckHtml,
  DRagLint.Report.FormSource,
  DRagLint.Report.FormCheckName,  // dl:unit DRagLint.Report.FormCheckName accepted -- the names of these constants belong to that unit
  DRagLint.Report.FormCheck,
  DRagLint.Report.Texts,
  DRagLint.Report.TextsMatch,
  DRagLint.Report.TextsStore,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Simulate;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  SCHEMA = FORM_CHECK_VERB + '/1';
  USAGE_LINE = 'usage: drag-lint ' + FORM_CHECK_VERB + ' (<form.dfm|unit.pas> | --project <x.dproj> | --db <file.sqlite>) [--form <name>] [--library-db <file.sqlite|none>] ' +
    '[--font-change "<Old[:size]=New[:size]>"] [--scale <percent>] [--text-growth <percent>] [--language <code>] [--font-as "<Old=New>"] [--target-compiler <ver|auto>] [--html <file>] [--pages <folder>] [--json]';
  VALUE_FLAGS = [fcfProject, fcfDb, fcfLibraryDb, fcfForm, fcfFontChange, fcfScale, fcfTextGrowth, fcfLanguage, fcfFontAs, fcfTargetCompiler, fcfHtml, fcfPages, fcfOutputEncoding];
  FULL_SCALE_PIXELS = 96; { pixels per inch at 100 % }
  FULL_SCALE = 100;
  LEAST_SCALE = 50;
  MOST_SCALE = 500;
  MOST_GROWTH = 300;
  MOST_POINTS = 400;
  FORM_EXTENSIONS: array[0..1] of string = ('.dfm', '.pas');
  NO_LIBRARY = 'none';

type
  { The parsed command line of one run. }
  TFormCheckArgs = record
    FormFile: string;
    Values: array[TFormCheckFlag] of string;
    Given: set of TFormCheckFlag;
    Changes: TArray<TVisualChange>;
    ChangeTexts: TArray<string>;
    Notes: TArray<string>; { about the changes, for the report }
    Compiler: Integer; { 0 = not given }
    procedure AddChange(const pChange: TVisualChange; const pText: string);
  end;

  { One side of --font-change }
  TFontSide = record
    Name: string;
    Size: Integer; { 0 = not given }
    function Read(const pText: string): Boolean;
    function Text: string;
  end;

procedure TFormCheckArgs.AddChange(const pChange: TVisualChange; const pText: string);
begin
  Changes:= Changes + [pChange];
  ChangeTexts:= ChangeTexts + [pText];
end;

{ `Tahoma` or `Tahoma:8` }
function TFontSide.Read(const pText: string): Boolean;
begin
  Size:= 0;
  Name:= pText.Trim;
  var Colon:= Name.LastIndexOf(':');
  Result:= True;
  if Colon >= 0 then
  begin
    Result:= TryStrToInt(Name.Substring(Colon + 1).Trim, Size) and (Size > 0) and (Size <= MOST_POINTS);
    Name:= Name.Substring(0, Colon).Trim;
  end;
  Result:= Result and (Name <> '');
end;

function TFontSide.Text: string;
begin
  Result:= if Size = 0 then Name else Format('%s %d', [Name, Size]);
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

{ A percent value, also with the sign behind it. }
function ReadPercent(const pArgs: TFormCheckArgs; pFlag: TFormCheckFlag; pLeast, pMost: Integer; out pPercent: Integer): Boolean;
begin
  Result:= TryStrToInt(pArgs.Values[pFlag].TrimRight(['%']).Trim, pPercent) and (pPercent >= pLeast) and (pPercent <= pMost);
end;

{ The captions of the forms in another language, as import-texts keeps them. '' = there are some. }
function ReadTranslations(var pArgs: TFormCheckArgs): string;
const
  HAS_TRANSLATION = [tsValid, tsMoved, tsOutdated];
begin
  var Asked:= Default(TTextProgram);
  Asked.Project:= if fcfProject in pArgs.Given then ExpandFileName(pArgs.Values[fcfProject]) else '';
  Asked.Language:= pArgs.Values[fcfLanguage];
  if Asked.Project = '' then
    Exit('--language needs --project: the translations are kept beside it');
  Result:= ProgramProblem(Asked);
  if Result <> '' then
    Exit;
  var Edits: TArray<TVisualEdit>:= nil;
  var Without:= 0;
  var InLists:= 0;
  var Run:= TTextRun.Create(Asked);
  try
    if not Run.Kept.Exists then
      Exit(Format('there are no translations in %s: %s. import-texts makes them', [Asked.Language, Run.Kept.Where]));
    try
      Run.Read(True);
    except
      on E: ETranslationStore do
        Exit(E.Message);
    end;
    for var I:= 0 to Run.Texts.Items.Count - 1 do
    begin
      var Text:= Run.Texts.Items[I];
      var Match:= Run.Matches.Texts[I];
      if Match.State not in HAS_TRANSLATION then
        Inc(Without, Ord(Text.NoText = ''))
      else if (Text.Kind = tkForm) and not Text.Prop.Contains('[') then
        Edits:= Edits + [TVisualEdit.Make(Text.FilePath, Text.Line, Text.Prop, Run.Known[Match.Known].Text)]
      else
        Inc(InLists);
    end;
  finally
    Run.Free;
  end;
  pArgs.AddChange(TVisualChange.Edits(Edits), 'texts in ' + Asked.Language);
  if Without > 0 then
    pArgs.Notes:= pArgs.Notes + [Format('%d text(s) of the forms have no translation in %s and stay as they are', [Without, Asked.Language])];
  if InLists > 0 then
    pArgs.Notes:= pArgs.Notes + [Format('%d translation(s) of entries of lists and columns are not tried', [InLists])];
end;

{ '' when the changes to try can be read. They are done in the order font, text, scale: a scaled form has other pixels per inch. }
function ReadChanges(var pArgs: TFormCheckArgs): string;
begin
  Result:= '';
  if fcfFontChange in pArgs.Given then
  begin
    var Sides:= pArgs.Values[fcfFontChange].Split(['=']);
    var Before, After: TFontSide;
    if (Length(Sides) <> 2) or not Before.Read(Sides[0]) or not After.Read(Sides[1]) then
      Exit('--font-change takes "Old=New" or "Old:8=New:9": ' + pArgs.Values[fcfFontChange]);
    if (Before.Size = 0) <> (After.Size = 0) then
      Exit('--font-change takes a size for both fonts or for none: ' + pArgs.Values[fcfFontChange]);
    pArgs.AddChange(TVisualChange.Font(Before.Name, After.Name, Before.Size, After.Size), Format('font %s becomes %s', [Before.Text, After.Text]));
  end;
  if fcfLanguage in pArgs.Given then
  begin
    Result:= ReadTranslations(pArgs);
    if Result <> '' then
      Exit;
  end;
  var Percent: Integer;
  if fcfTextGrowth in pArgs.Given then
  begin
    if not ReadPercent(pArgs, fcfTextGrowth, 1, MOST_GROWTH, Percent) then
      Exit(Format('--text-growth takes a percent value, 1 to %d: %s', [MOST_GROWTH, pArgs.Values[fcfTextGrowth]]));
    pArgs.AddChange(TVisualChange.LongerText(Percent), Format('texts %d %% longer', [Percent]));
  end;
  if fcfScale in pArgs.Given then
  begin
    if not ReadPercent(pArgs, fcfScale, LEAST_SCALE, MOST_SCALE, Percent) then
      Exit(Format('--scale takes a percent value, %d to %d: %s', [LEAST_SCALE, MOST_SCALE, pArgs.Values[fcfScale]]));
    pArgs.AddChange(TVisualChange.Scale(FULL_SCALE_PIXELS * Percent div FULL_SCALE), Format('screen scaling %d %%', [Percent]));
  end;
end;

{ '' when --target-compiler names a Delphi and --font-as names fonts. }
function ReadLoading(var pArgs: TFormCheckArgs): string;
begin
  var Fonts: TArray<TVisualChange>;
  Result:= TVisualRun.ReadFontsAs(pArgs.Values[fcfFontAs], Fonts);
  if Result <> '' then
    Exit(FORM_CHECK_FLAG_NAMES[fcfFontAs] + ': ' + Result);
  if fcfTargetCompiler in pArgs.Given then
    ResolveTargetCompiler(pArgs.Values[fcfTargetCompiler], '', '', if fcfProject in pArgs.Given then ExpandFileName(pArgs.Values[fcfProject]) else '', pArgs.Compiler, Result);
end;

{ The arguments the shared code that finds an index takes. }
function SharedArgs(const pArgs: TFormCheckArgs): TArgs;
begin
  Result:= Default(TArgs);
  Result.Command:= FORM_CHECK_VERB;
  if fcfProject in pArgs.Given then
    Result.ProjectPath:= ProjectFileOf(ExpandFileName(pArgs.Values[fcfProject]));
  if fcfDb in pArgs.Given then
    Result.DbPaths:= [ExpandFileName(pArgs.Values[fcfDb])];
  Result.TargetCompiler:= pArgs.Values[fcfTargetCompiler];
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
  if pFinding.Change <> '' then
    Result.AddPair('change', pFinding.Change);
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

function PossibleJson(const pPlaces: TArray<TFormCheckPossible>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Place in pPlaces do
    Result.AddElement(TJSONObject.Create.AddPair('rule', Place.Rule).AddPair('control', Place.Control).AddPair('class', Place.ClsName)
      .AddPair('line', TJSONNumber.Create(Place.Line)).AddPair('message', Place.Message).AddPair('why', Place.Why));
end;

function FormJson(const pForm: TFormCheckForm; pWithChange: Boolean): TJSONObject;
begin
  var Findings:= TJSONArray.Create;
  for var Finding in pForm.Findings do
    Findings.AddElement(FindingJson(Finding));
  Result:= TJSONObject.Create.AddPair('name', pForm.Name).AddPair('file', pForm.Path).AddPair('pixels_per_inch', TJSONNumber.Create(pForm.PixelsPerInch));
  if pForm.Loaded <> '' then
    Result.AddPair('loaded', pForm.Loaded);
  if pForm.Page <> '' then
    Result.AddPair('page', pForm.Page);
  if pWithChange then
    Result.AddPair('touched', TJSONBool.Create(pForm.Touched)).AddPair('gone', TextsJson(pForm.Gone)).AddPair('notes', TextsJson(pForm.Notes))
  else
    Result.AddPair('possible', PossibleJson(pForm.Possible)).AddPair('not_judged', TextsJson(pForm.NotJudgedAll));
  Result.AddPair('findings', Findings);
end;

function CountsJson(const pTexts: TFormCheckTexts): TJSONObject;
begin
  var Reasons:= TJSONArray.Create;
  for var Reason in pTexts.Reasons do
    Reasons.AddElement(TJSONObject.Create.AddPair('why', Reason.Key).AddPair('count', TJSONNumber.Create(Reason.Value)));
  Result:= TJSONObject.Create.AddPair('measured', TJSONNumber.Create(pTexts.Measured)).AddPair('height_only', TJSONNumber.Create(pTexts.HeightOnly))
    .AddPair('not_measured', TJSONNumber.Create(pTexts.NotMeasured)).AddPair('reasons', Reasons);
end;

function ReportJson(const pReport: TFormCheckReport): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('db', pReport.DbPath).AddPair('findings', TJSONNumber.Create(pReport.FindingCount));
    if pReport.WhatIf <> nil then
      Root.AddPair('what_if', TextsJson(pReport.WhatIf)).AddPair('new_findings', TJSONNumber.Create(pReport.NewCount));
    Root.AddPair('missing_fonts', TextsJson(pReport.MissingFonts));
    if pReport.WhatIf = nil then
      Root.AddPair('possible', TJSONNumber.Create(pReport.PossibleCount)).AddPair('texts', CountsJson(pReport.Texts));
    var Rules:= TJSONArray.Create;
    Root.AddPair('rules', Rules);
    for var Rule in pReport.Rules do
      Rules.AddElement(TJSONObject.Create.AddPair('id', Rule.Id).AddPair('title', Rule.Title).AddPair('on_by_default', TJSONBool.Create(Rule.OnByDefault)));
    var Forms:= TJSONArray.Create;
    Root.AddPair('forms', Forms);
    for var Form in pReport.Forms do
      Forms.AddElement(FormJson(Form, pReport.WhatIf <> nil));
    AddGapsToJson(Root, pReport.Gaps);
    Root.AddPair('notes', TextsJson(pReport.Notes));
    Result:= JsonDocText(Root) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function SummaryLine(const pReport: TFormCheckReport): string;
begin
  Result:= Format('%s: %d finding(s) in %d form(s), %d rule(s)', [FORM_CHECK_TITLE, pReport.FindingCount, Length(pReport.Forms), Length(pReport.Rules)]);
  if pReport.WhatIf <> nil then
    Result:= Format('%s; what if %s: %d new', [Result, string.Join(', ', pReport.WhatIf), pReport.NewCount]);
  if pReport.PossibleCount > 0 then
    Result:= Format('%s; %d possible place(s) to look at yourself', [Result, pReport.PossibleCount]);
end;

function ReportText(const pReport: TFormCheckReport): string;
begin
  var Text:= TStringBuilder.Create;
  try
    for var Font in pReport.MissingFonts do
      Text.Append('warning: ').AppendLine(Font);
    for var Form in pReport.Forms do
    begin
      if (Form.Loaded = '') and (Form.Findings = nil) and (Form.Gone = nil) and (Form.Possible = nil) and (Form.NotJudged = nil) then
        Continue;
      Text.AppendFormat('%s (%s)', [Form.Name, Form.Path]).AppendLine;
      if Form.Loaded <> '' then
        Text.Append('  when it is loaded: ').AppendLine(Form.Loaded);
      for var Finding in Form.Findings do
        Text.AppendFormat('  %d. %sline %d [%s] %s', [Finding.No, if Finding.Change = '' then '' else Finding.Change + ': ', Finding.Line, Finding.Rule, Finding.Message])
          .AppendLine;
      for var Gone in Form.Gone do
        Text.Append('  gone: ').AppendLine(Gone);
      for var Note in Form.Notes do
        Text.Append('  note: ').AppendLine(Note);
      for var Place in Form.Possible do
        Text.Append('  possible, look yourself: ').AppendLine(Place.InWords);
      for var Line in Form.NotJudged do
        Text.Append('  not judged: ').AppendLine(Line);
      Text.AppendLine;
    end;
    for var Gap in pReport.Gaps do
      Text.AppendFormat('%s: %s: %s', [if Gap.Partly then 'not read to its end' else 'could not be read', Gap.Path, Gap.Why]).AppendLine;
    for var Note in pReport.Notes do
      Text.Append('note: ').AppendLine(Note);
    if pReport.Texts.InWords <> '' then
      Text.AppendLine(pReport.Texts.InWords);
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

{ One page for each form. The name begins with the number of the form: two folders can hold units of one name. }
procedure WritePages(var pReport: TFormCheckReport; const pFolder: string);
begin
  CreateFolderIfMissing(pFolder);
  for var I:= 0 to High(pReport.Forms) do
  begin
    var Page:= TPath.Combine(pFolder, Format('%.4d-%s.html', [I + 1, TPath.GetFileNameWithoutExtension(pReport.Forms[I].Path)]));
    TFile.WriteAllBytes(Page, TEncoding.UTF8.GetBytes(FormCheckHtml(pReport, I)));
    pReport.Forms[I].Page:= Page;
  end;
end;

{ ---------- the run ---------- }

function OptionsOf(const pArgs: TFormCheckArgs; const pShared: TArgs; const pDb: string; out pWarning: string): TFormCheckOptions;
begin
  pWarning:= '';
  Result:= Default(TFormCheckOptions);
  Result.DbPath:= pDb;
  Result.Form:= if pArgs.FormFile <> '' then ChangeFileExt(pArgs.FormFile, FORM_EXTENSIONS[0]) else pArgs.Values[fcfForm];
  Result.WithPictures:= [fcfHtml, fcfPages] * pArgs.Given <> [];
  Result.AllPictures:= fcfPages in pArgs.Given;
  Result.Changes:= pArgs.Changes;
  Result.ChangeTexts:= pArgs.ChangeTexts;
  Result.Compiler:= pArgs.Compiler;
  Result.FontAs:= pArgs.Values[fcfFontAs];
  if pArgs.Changes <> nil then
  begin
    var Own:= TOwnRoots.Load(if pShared.ProjectPath <> '' then ExtractFilePath(pShared.ProjectPath) else AnchorDirForDb(pDb));
    if Own.Error <> '' then
      raise EFormCheck.Create(Own.Error);
    Result.IsOurs:=
      function(pPath: string): Boolean
      begin
        Result:= Own.IsOurs(pPath);
      end;
  end;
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
  begin
    pWarning:= Why + ': the classes of the controls are not known, so the check says less';
    var Hint:= if Result.LibraryDb = '' then MissingLibraryHint(pShared) else '';
    Writeln(ErrOutput, Format('WARNING: %s: %s', [FORM_CHECK_VERB, pWarning]) + (if Hint = '' then '' else '. ' + Hint));
  end;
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
    var Warning: string;
    var Options:= OptionsOf(pArgs, Shared, Db, Warning);
    var Readable: Boolean;
    Options.Store:= OpenReadOnlyStore(Db, Readable);
    if not Readable then
      Exit(EXIT_USAGE); { OpenReadOnlyStore has said why }
    var Report:= BuildFormCheck(Options);
    if Warning <> '' then
      Report.Notes:= Report.Notes + [Warning]; { who reads the JSON or the page does not see stderr }
    Report.Notes:= Report.Notes + pArgs.Notes;
    if fcfPages in pArgs.Given then
      WritePages(Report, ExpandFileName(pArgs.Values[fcfPages]));
    if fcfHtml in pArgs.Given then
      WritePage(Report, ExpandFileName(pArgs.Values[fcfHtml]), fcfJson in pArgs.Given);
    if fcfJson in pArgs.Given then
      Write(ReportJson(Report))
    else if fcfHtml not in pArgs.Given then
      Write(ReportText(Report));
  except
    on E: EFormNotFound do
      Result:= Fail(E.Message, EXIT_USAGE);
    on E: EFormCheck do
      Result:= Fail(E.Message, EXIT_FAIL);
    on E: EStreamError do
      Result:= Fail(E.Message, EXIT_FAIL);
    on E: EInOutError do
      Result:= Fail(E.Message, EXIT_FAIL);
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
    WriteUnknownOption(BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if fcfHelp in Args.Given then
  begin
    WriteVerbHelp(FORM_CHECK_VERB);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  if Error = '' then
    Error:= ReadChanges(Args);
  if Error = '' then
    Error:= ReadLoading(Args);
  Result:= if Error <> '' then Fail(Error, EXIT_USAGE) else Execute(Args);
end;

end.
