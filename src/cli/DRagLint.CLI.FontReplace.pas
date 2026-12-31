unit DRagLint.CLI.FontReplace;

{ drag-lint 2.8 -- lane FONTREPL28: the `font-replace` verb. Reads its flags, asks DRagLint.Refactor.FontReplace for a plan, prints
  it, and writes the files only with --apply. Parses its own flags like `font-report`; the accepted flags are in ONE table named
  FONT_REPLACE_FLAG_NAMES, which the docs-sync guard (check 9) reads. }

interface

type
  /// <summary>The flags `font-replace` accepts.</summary>
  TFontReplaceFlag = (fpfProject, fpfRoot, fpfFrom, fpfTo, fpfSizeMap, fpfIncludeAlike, fpfSelect, fpfApply, fpfJson, fpfPreviewJson, fpfHtml,
    fpfOutput, fpfHelp, fpfOutputEncoding, fpfDb, fpfLibraryDb, fpfFailOnNewVisual, fpfBackupDir);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  FONT_REPLACE_FLAG_NAMES: array[TFontReplaceFlag] of string = ('--project', '--root', '--from', '--to', '--size-map', '--include-alike',
    '--select', '--apply', '--json', '--preview-json', '--html', '--output', '--help', '--output-encoding',
    '--db', '--library-db', '--fail-on-new-visual', '--backup-dir');

/// <summary>Runs the `font-replace` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = the plan was printed, or applied; 1 = writing failed and the files have their old content again; 2 = usage error,
/// or the plan cannot be applied (a held file, a file that cannot be changed safely, an unknown id, another plan id, with
/// --fail-on-new-visual a text that would be cut or covered, or forms that cannot be checked): nothing was written; 3 = unknown flag.</returns>
function RunFontReplaceVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils
, System.IOUtils
, System.StrUtils
, System.JSON
, DRagLint.Core.CliError // dl:unit DRagLint.Core.CliError accepted -- the unknown-flag text every verb uses
, DRagLint.Core.Encoding
, DRagLint.Core.JsonFile { JsonDocText }
, DRagLint.Core.Interfaces { ISymbolStore }
, DRagLint.Index.Manifest { the index of the project }
, DRagLint.Lint.Config
, DRagLint.V151.Api
, DRagLint.V300.VisualChecks
, DRagLint.V300.VisualRun
, DRagLint.CLI.Common
, DRagLint.CLI.FontReport
, DRagLint.CLI.HelpText
, DRagLint.CLI.LooseFix { NotCompiledLine }
, DRagLint.Refactor.LastChange { undo-change }
, DRagLint.CLI.Support { LintLibraryDb }
, DRagLint.Refactor.FontReplace // dl:unit DRagLint.Refactor.FontReplace accepted -- the plan and the limit that belongs to it
, DRagLint.Refactor.FontReplaceHtml
, DRagLint.Refactor.FontVisual
, DRagLint.Refactor.Preview { refactor-preview/1 }
  ;

const
  VERB_NAME = 'font-replace';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'font-replace/1';
  PLAN_MARK = '# plan ';
  NAMES_SHOWN = 8; { of a long list, in text; --json has all }
  MAX_POINTS = 400;
  USAGE_LINE = 'usage: drag-lint font-replace (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) --from "<font>" [--from "<font>"]... --to "<font>" [--size-map "8=9,10=10"] ' +
    '[--include-alike] [--select <file>] [--db <index>] [--library-db <index>] [--fail-on-new-visual] [--apply [--backup-dir <folder>]] [--json | --preview-json | --html] [--output <file>]';
  VALUE_FLAGS = [fpfProject, fpfRoot, fpfFrom, fpfTo, fpfSizeMap, fpfSelect, fpfOutput, fpfOutputEncoding, fpfDb, fpfLibraryDb, fpfBackupDir];
  PROJECT_EXTENSIONS: array[0..2] of string = ('.dproj', '.dpr', '.dpk');
  KIND_NAMES: array[TFontChangeKind] of string = ('form', 'literal', 'constant');
  REFUSE_BLOCKED = 'plan-blocked';

type
  { The parsed command line of one run. }
  TReplaceArgs = record
    Project: string;
    Root: string;
    Request: TFontRequest;
    SizeMap: string;
    SelectFile: string;
    SelectPlan: string;
    OutFile: string;
    BackupDir: string;
    Db: string;
    LibraryDb: string;
    FailOnNewVisual: Boolean;
    Apply: Boolean;
    AsJson: Boolean;
    AsPreview: Boolean;
    AsHtml: Boolean;
    ShowHelp: Boolean;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

function FlagOf(const pTok: string; out pFlag: TFontReplaceFlag): Boolean;
begin
  for var F:= Low(TFontReplaceFlag) to High(TFontReplaceFlag) do
    if pTok = FONT_REPLACE_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= fpfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

procedure SetArg(var pArgs: TReplaceArgs; pFlag: TFontReplaceFlag; const pValue: string);
begin
  case pFlag of
    fpfProject: pArgs.Project:= ExpandFileName(pValue);
    fpfRoot: pArgs.Root:= ExcludeTrailingPathDelimiter(ExpandFileName(pValue));
    fpfFrom:
      if not MatchStr(pValue, pArgs.Request.FromFonts) then
        pArgs.Request.FromFonts:= pArgs.Request.FromFonts + [pValue];
    fpfBackupDir: pArgs.BackupDir:= ExcludeTrailingPathDelimiter(ExpandFileName(pValue));
    fpfTo: pArgs.Request.ToFont:= pValue.Trim;
    fpfSizeMap: pArgs.SizeMap:= pValue;
    fpfSelect: pArgs.SelectFile:= ExpandFileName(pValue);
    fpfOutput: pArgs.OutFile:= ExpandFileName(pValue);
    fpfIncludeAlike: pArgs.Request.IncludeAlike:= True;
    fpfApply: pArgs.Apply:= True;
    fpfJson: pArgs.AsJson:= True;
    fpfPreviewJson: pArgs.AsPreview:= True;
    fpfHtml: pArgs.AsHtml:= True;
    fpfHelp: pArgs.ShowHelp:= True;
    fpfDb: pArgs.Db:= ExpandFileName(pValue);
    fpfLibraryDb: pArgs.LibraryDb:= ExpandFileName(pValue);
    fpfFailOnNewVisual: pArgs.FailOnNewVisual:= True;
    fpfOutputEncoding: ; { consumed by Run before the dispatch; accepted so it is not "unknown" }
  end;
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TReplaceArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TReplaceArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TFontReplaceFlag;
    if not FlagOf(Tok, Flag) then
    begin
      pBadFlag:= Tok;
      pError:= 'Unknown argument: ' + Tok;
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
    SetArg(pArgs, Flag, Value);
    Inc(I);
  end;
  Result:= True;
end;

{ `8=9,10=10` in points; '' or what is wrong with it. }
function ReadSizeMap(const pText: string; var pSizes: TArray<TFontSizeChange>): string;
begin
  Result:= '';
  if pText = '' then
    Exit;
  for var Item in pText.Split([',']) do
  begin
    var Parts:= Item.Split(['=']);
    var Size: TFontSizeChange;
    if (Length(Parts) <> 2) or not TryStrToInt(Parts[0].Trim, Size.OldSize) or not TryStrToInt(Parts[1].Trim, Size.NewSize) or
      (Size.NewSize < 1) or (Size.NewSize > MAX_POINTS) then
      Exit('--size-map takes pairs of whole points, old=new, such as "8=9,10=10": ' + pText);
    for var Known in pSizes do
      if Known.OldSize = Size.OldSize then
        Exit(Format('--size-map names size %d twice', [Size.OldSize]));
    if Size.OldSize <> Size.NewSize then
      pSizes:= pSizes + [Size];
  end;
end;

{ '' when the flags fit together and name something that exists. }
function ArgsProblem(const pArgs: TReplaceArgs): string;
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
  else if (pArgs.Request.FromFonts = nil) or (pArgs.Request.ToFont = '') then
    Result:= 'give the font to replace with --from and the new one with --to'
  else if MatchStr(pArgs.Request.ToFont, pArgs.Request.FromFonts) then
    Result:= '--from and --to are the same font'
  else if Length(pArgs.Request.ToFont) > MAX_FONT_NAME then
    Result:= Format('--to is longer than the %d characters Windows keeps of a font name', [MAX_FONT_NAME])
  else if Ord(pArgs.AsJson) + Ord(pArgs.AsPreview) + Ord(pArgs.AsHtml) > 1 then
    Result:= '--json, --preview-json and --html exclude each other'
  else if pArgs.Apply and (pArgs.AsPreview or pArgs.AsHtml) then
    Result:= '--apply does not go with --preview-json or --html: they show what would be written'
  else if (pArgs.BackupDir <> '') and FileExists(pArgs.BackupDir) then
    Result:= '--backup-dir takes a folder, this is a file: ' + pArgs.BackupDir
  else if (pArgs.SelectFile <> '') and not FileExists(pArgs.SelectFile) then
    Result:= 'file not found: ' + pArgs.SelectFile
  else if (pArgs.Db <> '') and not FileExists(pArgs.Db) then
    Result:= 'index not found: ' + pArgs.Db
  else if (pArgs.LibraryDb <> '') and not FileExists(pArgs.LibraryDb) then
    Result:= 'index not found: ' + pArgs.LibraryDb;
end;

{ The ids of a --select file; ids say nothing without the plan they were read from. '' or what is wrong with it. }
function ReadSelection(var pArgs: TReplaceArgs): string;
begin
  Result:= '';
  if pArgs.SelectFile = '' then
    Exit;
  pArgs.Request.HasIds:= True;
  for var Raw in TSourceFile.ReadUserLines(pArgs.SelectFile) do
  begin
    var Line:= Raw.Trim;
    if Line.StartsWith(PLAN_MARK) then
      pArgs.SelectPlan:= Line.Substring(Length(PLAN_MARK)).Trim
    else if (Line <> '') and not Line.StartsWith('#') then
      pArgs.Request.Ids:= pArgs.Request.Ids + [Line];
  end;
  if pArgs.SelectPlan = '' then
    Result:= Format('the --select file has no line "%s<id>": copy it from the preview the ids are from', [PLAN_MARK]);
end;

{ ---------- Form Check ---------- }

{ The index of the project: --db, else the one the manifest or the project folder has. '' with pWhy when there is none. }
function ProjectIndexOf(const pArgs: TReplaceArgs; out pWhy: string): string;
const
  HOW = '; make one with drag-lint index --project, or name it with --db';
begin
  pWhy:= '';
  Result:= pArgs.Db;
  if Result <> '' then
    Exit;
  if pArgs.Project = '' then
  begin
    pWhy:= 'with --root the index has to be named with --db';
    Exit;
  end;
  var Claimants: TArray<string>;
  if ResolveOwnProjectDb(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir), pArgs.Project, Result, Claimants) = pdmAmbiguous then
    pWhy:= 'more than one index section names the project: ' + string.Join(', ', Claimants) + '; name the index with --db'
  else if not FileExists(Result) then
  begin
    pWhy:= 'the project has no index (' + Result + ')' + HOW;
    Result:= '';
  end;
end;

{ The library index tells what the classes of the VCL and of other components are; without it most controls cannot be judged. }
function LibraryOf(const pArgs: TReplaceArgs): ISymbolStore;
begin
  Result:= nil;
  var Args:= Default(TArgs);
  Args.ProjectPath:= pArgs.Project;
  if pArgs.LibraryDb <> '' then
    Args.LibraryDbs:= [pArgs.LibraryDb];
  var Path:= LintLibraryDb(Args);
  if Path = '' then
    Exit;
  var Opened: Boolean;
  Result:= OpenReadOnlyStore(Path, Opened, True);
  if not Opened then
    Result:= nil;
end;

{ Fills pPlan.Visual and the warnings. A check that cannot run never stops a preview; --fail-on-new-visual refuses then. }
procedure CheckForms(const pArgs: TReplaceArgs; const pFiles: TArray<string>; var pPlan: TFontPlan);
begin
  try
    var Path:= ProjectIndexOf(pArgs, pPlan.Visual.Why);
    if Path = '' then
      Exit;
    var Opened: Boolean;
    var Store:= OpenReadOnlyStore(Path, Opened, True);
    if not Opened then
    begin
      pPlan.Visual.Why:= 'the index cannot be read by this version: ' + Path;
      Exit;
    end;
    var Libraries:= LibraryOf(pArgs);
    if Libraries = nil then
    begin
      pPlan.Visual.Why:= 'there is no library index, so the classes of the controls are not known; name it with --library-db';
      Exit;
    end;
    var Run:= TVisualRun.Create(TV151ProjectCtx.Make(Store, Libraries, Default(TLintConfig), '', pFiles, pArgs.Project));
    try
      AddVisualWarnings(pPlan, Run, AllVisualChecks(Run));
    finally
      Run.Free;
    end;
  except
    on E: Exception do
    begin
      pPlan.Visual:= Default(TFontVisual);
      pPlan.Visual.Why:= E.Message;
    end;
  end;
end;

{ What --fail-on-new-visual refuses; '' = nothing. }
function VisualObstacle(const pVisual: TFontVisual): string;
begin
  Result:= '';
  if not pVisual.Checked then
    Result:= '--fail-on-new-visual: the forms were not checked: ' + pVisual.Why
  else if pVisual.NewFindings > 0 then
    Result:= Format('--fail-on-new-visual: %d place(s) would be cut or overlap and do not now, see the warnings', [pVisual.NewFindings])
  else if pVisual.NotChecked > 0 then
    Result:= Format('--fail-on-new-visual: %d control(s) cannot be checked with the new font, see the notes', [pVisual.NotChecked]);
end;

function VisualText(const pVisual: TFontVisual): string;
begin
  Result:= if not pVisual.Checked then 'form check: not run, ' + pVisual.Why
    else Format('form check: %d place(s) are cut or overlap with the new font and do not now, in %d form(s) that take it', [pVisual.NewFindings, pVisual.Forms]);
end;

{ ---------- the output ---------- }

{ What stops the plan, with the plan id of the selection counted in; '' = nothing. }
function ObstacleOf(const pArgs: TReplaceArgs; const pPlan: TFontPlan): string;
begin
  Result:= if (pArgs.SelectPlan <> '') and not SameText(pArgs.SelectPlan, pPlan.PlanId)
    then Format('the --select file is from plan %s, the plan is now %s: a file or an option changed since; choose again from a new preview', [pArgs.SelectPlan, pPlan.PlanId])
    else pPlan.Obstacle;
  if (Result = '') and pArgs.FailOnNewVisual then
    Result:= VisualObstacle(pPlan.Visual);
end;

function SizeText(const pRequest: TFontRequest): string;
begin
  if pRequest.Sizes = nil then
    Exit('unchanged: every place keeps the size it has; --size-map "8=9" sets another one');
  var Parts: TArray<string>:= nil;
  for var Size in pRequest.Sizes do
    Parts:= Parts + [Format('%d becomes %d', [Size.OldSize, Size.NewSize])];
  Result:= string.Join(', ', Parts) + ' (--size-map); every other size stays';
end;

function ShortList(const pItems: TArray<string>): string;
begin
  Result:= string.Join('; ', Copy(pItems, 0, NAMES_SHOWN));
  if Length(pItems) > NAMES_SHOWN then
    Result:= Result + Format('; and %d more', [Length(pItems) - NAMES_SHOWN]);
end;

procedure AddChange(const pText: TStringBuilder; const pChange: TFontChange; const pNew: string);
begin
  pText.AppendFormat('  %s:%d', [pChange.FilePath, pChange.Line]).AppendLine;
  pText.AppendFormat('    %s: ''%s'' -> ''%s''', [pChange.What, pChange.OldFont, pNew]);
  if pChange.NewSize <> '' then
    pText.AppendFormat(', size %s -> %s', [pChange.OldSize, pChange.NewSize]);
  pText.AppendLine;
  pText.Append('    id: ').AppendLine(pChange.Id);
  if (pChange.HeldBack <> '') and not pChange.Chosen then
    pText.Append('    NOT CHANGED unless its id is chosen: ').AppendLine(pChange.HeldBack);
  if pChange.Takes <> nil then
    pText.AppendFormat('    also takes the new font (%d): ', [Length(pChange.Takes)]).AppendLine(ShortList(pChange.Takes));
  if pChange.Overrides <> nil then
    pText.AppendFormat('    does not take it (%d): ', [Length(pChange.Overrides)]).AppendLine(ShortList(pChange.Overrides));
  for var Note in pChange.Notes do
    pText.Append('    note: ').AppendLine(Note);
  for var Warning in pChange.Warnings do
    pText.Append('    WARNING: ').AppendLine(Warning);
end;

procedure AddProblems(const pText: TStringBuilder; const pHeading: string; const pProblems: TArray<TFontFileProblem>);
begin
  if pProblems = nil then
    Exit;
  pText.AppendLine.AppendLine(pHeading);
  for var Problem in pProblems do
    pText.AppendFormat('  %s: %s', [Problem.FilePath, Problem.Why]).AppendLine;
end;

function PlanText(const pPlan: TFontPlan; const pObstacle: string; const pBackups: TArray<string>; pApply: Boolean): string;
begin
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('%s: %s -> ''%s'' in %s', [VERB_NAME, pPlan.Request.FromText, pPlan.Request.ToFont, pPlan.Request.Source]).AppendLine;
    Text.Append('size: ').AppendLine(SizeText(pPlan.Request));
    for var Note in pPlan.Notes do
      Text.Append('note: ').AppendLine(Note);
    Text.AppendLine(VisualText(pPlan.Visual));
    Text.AppendLine.AppendFormat('places: %d, of them %d to change in %d file(s)', [Length(pPlan.Changes), pPlan.ChosenCount, Length(pPlan.Outputs)]).AppendLine;
    for var Change in pPlan.Changes do
      AddChange(Text, Change, pPlan.Request.ToFont);
    Text.AppendLine.AppendFormat('cannot decide: %d (never changed, look at them)', [Length(pPlan.Undecided)]).AppendLine;
    for var Item in pPlan.Undecided do
      Text.AppendFormat('  %s:%d  %s  [%s]', [Item.FilePath, Item.Line, Item.What, Item.Why]).AppendLine;
    AddProblems(Text, 'cannot be opened for writing', pPlan.HeldFiles);
    AddProblems(Text, 'cannot be changed safely (choose the other places with --select)', pPlan.RefusedFiles);
    for var Problem in pPlan.Unread do
      Text.Append('could not be read: ').AppendLine(Problem);
    for var Id in pPlan.UnknownIds do
      Text.Append('not in the plan: ').AppendLine(Id);
    Text.AppendLine.Append(PLAN_MARK).AppendLine(pPlan.PlanId);
    for var Backup in pBackups do
      Text.Append('backup: ').AppendLine(Backup);
    if pObstacle <> '' then
      Text.Append('NOTHING WRITTEN: ').AppendLine(pObstacle)
    else if pApply then
      Text.AppendFormat('applied: %d place(s) in %d file(s)', [pPlan.ChosenCount, Length(pPlan.Outputs)]).AppendLine
        .Append(if pPlan.Outputs = nil then '' else 'Undo: drag-lint undo-change --in "' + pPlan.Outputs[0].FileName + '"' + sLineBreak)
    else
      Text.AppendLine('preview: nothing written (add --apply to write; --select <file> with the "# plan" line and ids to choose places)');
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

function TextsJson(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text in pTexts do
    Result.Add(Text);
end;

function ChangeJson(const pChange: TFontChange; const pNew: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('id', pChange.Id).AddPair('kind', KIND_NAMES[pChange.Kind]).AddPair('file', pChange.FilePath).AddPair('line', TJSONNumber.Create(pChange.Line));
  Result.AddPair('what', pChange.What).AddPair('old', pChange.OldFont).AddPair('new', pNew);
  Result.AddPair('old_size', pChange.OldSize).AddPair('new_size', pChange.NewSize);
  Result.AddPair('chosen', TJSONBool.Create(pChange.Chosen)).AddPair('held_back', pChange.HeldBack);
  Result.AddPair('takes', TextsJson(pChange.Takes)).AddPair('overrides', TextsJson(pChange.Overrides));
  Result.AddPair('notes', TextsJson(pChange.Notes)).AddPair('warnings', TextsJson(pChange.Warnings));
end;

function ProblemsJson(const pProblems: TArray<TFontFileProblem>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Problem in pProblems do
    Result.AddElement(TJSONObject.Create.AddPair('file', Problem.FilePath).AddPair('reason', Problem.Why));
end;

function PlanJson(const pPlan: TFontPlan; const pObstacle: string; const pBackups: TArray<string>; pApplied: Boolean): string;
begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('source', pPlan.Request.Source).AddPair('from', string.Join(', ', pPlan.Request.FromFonts))
      .AddPair('from_fonts', TextsJson(pPlan.Request.FromFonts)).AddPair('to', pPlan.Request.ToFont);
    Root.AddPair('to_installed', TJSONBool.Create(pPlan.ToInstalled)).AddPair('size', SizeText(pPlan.Request)).AddPair('plan', pPlan.PlanId);
    Root.AddPair('applied', TJSONBool.Create(pApplied)).AddPair('obstacle', pObstacle);
    Root.AddPair('chosen', TJSONNumber.Create(pPlan.ChosenCount)).AddPair('files', TJSONNumber.Create(Length(pPlan.Outputs)));
    Root.AddPair('notes', TextsJson(pPlan.Notes));
    Root.AddPair('visual', TJSONObject.Create.AddPair('checked', TJSONBool.Create(pPlan.Visual.Checked)).AddPair('reason', pPlan.Visual.Why)
      .AddPair('forms', TJSONNumber.Create(pPlan.Visual.Forms)).AddPair('new', TJSONNumber.Create(pPlan.Visual.NewFindings))
      .AddPair('not_checked', TJSONNumber.Create(pPlan.Visual.NotChecked)));
    var Changes:= TJSONArray.Create;
    Root.AddPair('changes', Changes);
    for var Change in pPlan.Changes do
      Changes.AddElement(ChangeJson(Change, pPlan.Request.ToFont));
    var Undecided:= TJSONArray.Create;
    Root.AddPair('undecided', Undecided);
    for var Item in pPlan.Undecided do
      Undecided.AddElement(TJSONObject.Create.AddPair('file', Item.FilePath).AddPair('line', TJSONNumber.Create(Item.Line)).AddPair('what', Item.What).AddPair('reason', Item.Why));
    Root.AddPair('held_files', ProblemsJson(pPlan.HeldFiles)).AddPair('refused_files', ProblemsJson(pPlan.RefusedFiles));
    Root.AddPair('unread', TextsJson(pPlan.Unread)).AddPair('unknown_ids', TextsJson(pPlan.UnknownIds)).AddPair('backups', TextsJson(pBackups));
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

function PreviewText(const pPlan: TFontPlan; const pObstacle: string): string;
begin
  var Preview:= TRefactorPreview.Make(VERB_NAME, Format('%s -> ''%s''', [pPlan.Request.FromText, pPlan.Request.ToFont]), PreviewApplyCmdOfProcess);
  if pObstacle <> '' then
    Preview.Refuse(REFUSE_BLOCKED, pObstacle)
  else
    for var Output in pPlan.Outputs do
      PreviewAddRewrite(Preview, Output.FileName, Output.NewBytes);
  Result:= Preview.ToJson + sLineBreak;
end;

function Execute(const pArgs: TReplaceArgs): Integer;
begin
  try
    var Files:= FontSourceFiles(pArgs.Project, pArgs.Root);
    var Plan:= PlanFontReplace(pArgs.Request, Files);
    { the changed lines of --preview-json have no room for warnings }
    if pArgs.FailOnNewVisual or not pArgs.AsPreview then
      CheckForms(pArgs, Files, Plan);
    var Obstacle:= ObstacleOf(pArgs, Plan);
    Result:= if Obstacle = '' then EXIT_OK else EXIT_USAGE;
    var Backups: TArray<string>:= nil;
    var Applied:= pArgs.Apply and (Obstacle = '');
    if Applied then
    begin
      Backups:= ApplyFontPlan(Plan, pArgs.BackupDir);
      KeepForUndo(Plan.Outputs);
      Writeln(ErrOutput, NotCompiledLine(Backups));
    end;
    var Text:= if pArgs.AsHtml then FontPlanToHtml(Plan, Obstacle, SizeText(Plan.Request)) else if pArgs.AsPreview then PreviewText(Plan, Obstacle) else if pArgs.AsJson then PlanJson(Plan, Obstacle, Backups, Applied)
      else PlanText(Plan, Obstacle, Backups, Applied);
    if pArgs.OutFile = '' then
      Write(Text)
    else
    begin
      CreateFolderOf(pArgs.OutFile);
      TFile.WriteAllBytes(pArgs.OutFile, TEncoding.UTF8.GetBytes(Text));
      Writeln(Format('%s: %d place(s) in %d file(s) %s -> %s', [VERB_NAME, Plan.ChosenCount, Length(Plan.Outputs), if Applied then 'changed' else 'to change', pArgs.OutFile]));
    end;
    if Obstacle = '' then
      Exit;
    Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': nothing written: ', Obstacle);
    for var Problem in Plan.HeldFiles + Plan.RefusedFiles do
      Writeln(ErrOutput, '  ', Problem.FilePath, ': ', Problem.Why);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', E.Message);
      Result:= EXIT_FAIL;
    end;
  end;
  Flush(ErrOutput);
end;

function RunFontReplaceVerb: Integer;
var
  Args: TReplaceArgs;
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
  if Error = '' then
    Error:= ReadSizeMap(Args.SizeMap, Args.Request.Sizes);
  if Error = '' then
    Error:= ReadSelection(Args);
  if Error <> '' then
    Exit(Usage(Error));
  Args.Request.Source:= if Args.Project <> '' then Args.Project else Args.Root;
  Result:= Execute(Args);
end;

end.