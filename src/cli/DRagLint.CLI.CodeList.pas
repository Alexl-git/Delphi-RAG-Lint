unit DRagLint.CLI.CodeList;

{ The verb `code-list`: one of the lists of DRagLint.Report.CodeLists, or all of them, as text, JSON or a page. Reads the index and, for
  var-params, the sources; writes nothing but --output. Parses its own flags; CODE_LIST_FLAG_NAMES is what the docs-sync guard reads. }

interface

/// <summary>Runs `drag-lint code-list`; the list and the flags are read from the command line.</summary>
/// <returns>0 = written; 1 = the output file cannot be written; 2 = usage, no such list or unit, no index; 3 = unknown flag.</returns>
function RunCodeListVerb: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.Core.DirWalk,
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.IOUtils
  , System.JSON
  , DRagLint.Core.CliError  // dl:unit DRagLint.Core.CliError accepted -- the text of an unknown flag is owned there for all verbs
  , DRagLint.Core.JsonFile { JsonDocText }
  , DRagLint.Core.Model
  , DRagLint.Index.Freshness
  , DRagLint.Index.Manifest
  , DRagLint.Project.OwnRoots
  , DRagLint.Report.CodeLists  // dl:unit DRagLint.Report.CodeLists accepted -- the names of the lists belong to the report
  , DRagLint.Report.CodeListsHtml
  , DRagLint.Storage.SQLite
  , DRagLint.CLI.Common
  , DRagLint.CLI.HelpText
  ;

const
  VERB = 'code-list';
  ALL_LISTS = 'all';
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'code-list/1';
  USAGE_LINE = 'usage: drag-lint code-list <list>|all (--db <file.sqlite> | --project <x.dproj>) [--unit <name>] [--json | --html] [--output <file>]';
  SHARED_NOTE = 'The index knows one project: what looks unused by others may be used by a project that shares the unit, for example a test project.';

  NO_CALLS_NOTE = 'The index has no resolved calls, so used-outside, called-once and recursive are empty: index the project (index --project) first.';

type
  TCodeListFlag = (cfDb, cfProject, cfUnit, cfJson, cfHtml, cfOutput, cfHelp, cfOutputEncoding);

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table.</summary>
  CODE_LIST_FLAG_NAMES: array[TCodeListFlag] of string = ('--db', '--project', '--unit', '--json', '--html', '--output', '--help',
    '--output-encoding');
  VALUE_FLAGS = [cfDb, cfProject, cfUnit, cfOutput, cfOutputEncoding];

type
  ECodeListUsage = class(Exception);
  ECodeListFlag = class(Exception);

  TOptions = record
    ListName: string;
    Values: array[TCodeListFlag] of string;
    Given: set of TCodeListFlag;
    function Has(AFlag: TCodeListFlag): Boolean;
  end;

  TAnswer = record
    Title: string;
    Lists: TArray<TCodeList>;
    Notes: TArray<string>;
    Stale: Integer;
  end;

function TOptions.Has(AFlag: TCodeListFlag): Boolean;
begin
  Result:= AFlag in Given;
end;

function FlagOf(const AText: string): TCodeListFlag;
begin
  for Result:= Low(TCodeListFlag) to High(TCodeListFlag) do
    if AText = CODE_LIST_FLAG_NAMES[Result] then Exit;
  if (AText = '-h') or (AText = '/?') then Exit(cfHelp);
  raise ECodeListFlag.Create(AText);
end;

function ReadOptions: TOptions;
begin
  Result:= Default(TOptions);
  var LArg: Integer:= FIRST_ARG;
  while LArg <= ParamCount do
  begin
    var LText: string:= ParamStr(LArg);
    Inc(LArg);
    if (Result.ListName = '') and (LText <> '') and not CharInSet(LText[1], ['-', '/']) then
    begin
      Result.ListName:= LText;
      Continue;
    end;
    var LFlag: TCodeListFlag:= FlagOf(LText);
    Include(Result.Given, LFlag);
    if LFlag not in VALUE_FLAGS then Continue;
    if (LArg > ParamCount) or ParamStr(LArg).StartsWith('--') then
      raise ECodeListUsage.Create(CODE_LIST_FLAG_NAMES[LFlag] + ' needs a value');
    Result.Values[LFlag]:= ParamStr(LArg);
    Inc(LArg);
  end;
  if [cfJson, cfHtml] <= Result.Given then raise ECodeListUsage.Create('give --json or --html, not both');
end;

{ --db, else the index of --project: the section of the configuration that owns it, else the _D-RAG default }
function IndexPath(const AOptions: TOptions): string;
begin
  if AOptions.Has(cfDb) then Result:= ExpandFileName(AOptions.Values[cfDb])
  else if AOptions.Has(cfProject) then
  begin
    var LClaimants: TArray<string>;
    var LProject: string:= ExpandFileName(AOptions.Values[cfProject]);
    if ResolveOwnProjectDb(TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir), LProject, Result, LClaimants) = pdmAmbiguous then
    begin
      ReportAmbiguousProject(VERB, LProject, LClaimants);
      raise ECodeListUsage.Create('give --db');
    end;
  end
  else
    raise ECodeListUsage.Create('give --db <file.sqlite> or --project <x.dproj>');
  if not FileExists(Result) then raise ECodeListUsage.Create('no index at ' + Result + '; run drag-lint index first');
end;

{ --project, else the .dproj beside the folder of a default index (<project folder>\_D-RAG\<name>.sqlite) }
function ProjectFileOf(const AOptions: TOptions; const ADbPath: string): string;
begin
  if AOptions.Has(cfProject) then Exit(ExpandFileName(AOptions.Values[cfProject]));
  Result:= TPath.Combine(ExtractFileDir(ExtractFileDir(ADbPath)), ChangeFileExt(ExtractFileName(ADbPath), '.dproj'));
  if not FileExists(Result) then Result:= '';
end;

function KindsOf(const AListName: string): TArray<TCodeListKind>;
begin
  Result:= nil;
  for var LKind: TCodeListKind:= Low(TCodeListKind) to High(TCodeListKind) do
    if SameText(AListName, ALL_LISTS) or SameText(AListName, CODE_LIST_NAMES[LKind]) then Result:= Result + [LKind];
  if Result = nil then
    raise ECodeListUsage.CreateFmt('%s; the lists are %s and %s', [if AListName = '' then 'name a list' else 'no list ' + AListName,
      string.Join(', ', CODE_LIST_NAMES), ALL_LISTS]);
end;

function HasUnit(AStore: TSQLiteSymbolStore; const AUnitName: string): Boolean;
begin
  Result:= False;
  for var LFile: TFileStamp in AStore.GetAllFileStamps do
    if SameText(ChangeFileExt(ExtractFileName(LFile.Path), ''), AUnitName) then Exit(True);
end;

function ReadAnswer(const AOptions: TOptions): TAnswer;
begin
  var LKinds: TArray<TCodeListKind>:= KindsOf(AOptions.ListName);
  var LDb: string:= IndexPath(AOptions);
  Result:= Default(TAnswer);
  var LSource: TCodeListSource;
  LSource.Store:= TSQLiteSymbolStore.CreateReadable(LDb);
  var LKeep: IInterface:= LSource.Store; // dl:ok write-only-local@6055 -- the interface owns the store and frees it at the end of the routine
  LSource.Own:= TOwnRoots.Load(AnchorDirForDb(LDb));
  if LSource.Own.Error <> '' then raise ECodeListUsage.Create(LSource.Own.Error);
  LSource.ProjectFile:= ProjectFileOf(AOptions, LDb);
  LSource.UnitName:= AOptions.Values[cfUnit];
  if (LSource.UnitName <> '') and not HasUnit(LSource.Store, LSource.UnitName) then
    raise ECodeListUsage.CreateFmt('no unit %s in this index', [LSource.UnitName]);
  Result.Title:= ChangeFileExt(ExtractFileName(LDb), '');
  var LAboutUsers: Boolean:= False;
  var LNeedsCalls: Boolean:= False;
  for var LKind: TCodeListKind in LKinds do
  begin
    Result.Lists:= Result.Lists + [ReadCodeList(LSource, LKind)];
    if LKind in [clOwnUnit, clCalledOnce] then LAboutUsers:= True;
    if LKind in [clUsedOutside, clCalledOnce, clRecursive] then LNeedsCalls:= True;
  end;
  Result.Stale:= Length(ChangedFilePaths(LSource.Store));
  if Result.Stale > 0 then
    Result.Notes:= [Format('%d file(s) changed after they were indexed; run drag-lint index first.', [Result.Stale])];
  if LNeedsCalls and not KnowsCalls(LSource.Store) then Result.Notes:= Result.Notes + [NO_CALLS_NOTE];
  if LAboutUsers then Result.Notes:= Result.Notes + [SHARED_NOTE];
end;

function RowJson(const AList: TCodeList; const ARow: TCodeListRow): TJSONObject;
var
  LNumber: Integer;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('name', ARow.Name);
  Result.AddPair('kind', ARow.Kind);
  Result.AddPair('unit', ARow.UnitName);
  Result.AddPair('file', ARow.Path);
  Result.AddPair('line', TJSONNumber.Create(ARow.Line));
  for var LColumn: Integer:= 0 to High(AList.Columns) do
    if MatchStr(AList.Columns[LColumn], CODE_LIST_COUNTS) and TryStrToInt(ARow.Values[LColumn], LNumber) then
      Result.AddPair(AList.Columns[LColumn], TJSONNumber.Create(LNumber))
    else
      Result.AddPair(AList.Columns[LColumn], ARow.Values[LColumn]);
end;

function AnswerJson(const AAnswer: TAnswer): string;
begin
  var LRoot: TJSONObject:= TJSONObject.Create;
  try
    LRoot.AddPair('schema', SCHEMA);
    LRoot.AddPair('project', AAnswer.Title);
    LRoot.AddPair('stale_files', TJSONNumber.Create(AAnswer.Stale));
    var LLists: TJSONArray:= TJSONArray.Create;
    var LNotes: TJSONArray:= TJSONArray.Create;
    for var LNote: string in AAnswer.Notes do LNotes.Add(LNote);
    LRoot.AddPair('notes', LNotes);
    LRoot.AddPair('lists', LLists);
    for var LList: TCodeList in AAnswer.Lists do
    begin
      var LItem: TJSONObject:= TJSONObject.Create;
      LLists.AddElement(LItem);
      LItem.AddPair('list', CODE_LIST_NAMES[LList.ListKind]);
      LItem.AddPair('title', CODE_LIST_TITLES[LList.ListKind]);
      LItem.AddPair('count', TJSONNumber.Create(Length(LList.Rows)));
      var LRows: TJSONArray:= TJSONArray.Create;
      LItem.AddPair('rows', LRows);
      for var LRow: TCodeListRow in LList.Rows do LRows.AddElement(RowJson(LList, LRow));
    end;
    Result:= JsonDocText(LRoot, JSON_INDENT) + sLineBreak;
  finally
    LRoot.Free;
  end;
end;

function AnswerText(const AAnswer: TAnswer): string;
begin
  var LText: TStringBuilder:= TStringBuilder.Create;
  try
    for var LList: TCodeList in AAnswer.Lists do
    begin
      LText.AppendFormat('%s: %s (%d)', [CODE_LIST_NAMES[LList.ListKind], CODE_LIST_TITLES[LList.ListKind], Length(LList.Rows)]).AppendLine;
      for var LRow: TCodeListRow in LList.Rows do
      begin
        LText.AppendFormat('  %s(%d): %s %s', [LRow.Path, LRow.Line, LRow.Kind, LRow.Name]);
        for var LColumn: Integer:= 0 to High(LList.Columns) do
          if LRow.Values[LColumn] <> '' then
            LText.AppendFormat('  %s=%s', [LList.Columns[LColumn], LRow.Values[LColumn]]);
        LText.AppendLine;
      end;
    end;
    for var LNote: string in AAnswer.Notes do LText.Append('note: ').AppendLine(LNote);
    Result:= LText.ToString;
  finally
    LText.Free;
  end;
end;

function Fail(const AWhy: string; ACode: Integer): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ' + VERB + ': ' + AWhy);
  if ACode = EXIT_USAGE then Writeln(ErrOutput, USAGE_LINE);
  Result:= ACode;
end;

function WriteAnswer(const AOptions: TOptions; const AAnswer: TAnswer): Integer;
begin
  Result:= EXIT_OK;
  var LText: string:= if AOptions.Has(cfJson) then AnswerJson(AAnswer)
    else if AOptions.Has(cfHtml) then CodeListsHtml(AAnswer.Lists, AAnswer.Title, AAnswer.Notes) else AnswerText(AAnswer);
  if not AOptions.Has(cfOutput) then
  begin
    Write(LText);
    Exit;
  end;
  try
    CreateFolderOf(AOptions.Values[cfOutput]);
    TFile.WriteAllBytes(AOptions.Values[cfOutput], TEncoding.UTF8.GetBytes(LText));
    var LCount: Integer:= 0;
    for var LList: TCodeList in AAnswer.Lists do Inc(LCount, Length(LList.Rows));
    Writeln(Format('%s: %d list(s), %d row(s) -> %s', [VERB, Length(AAnswer.Lists), LCount, AOptions.Values[cfOutput]]));
  except
    on E: EInOutError do Result:= Fail(E.Message, EXIT_FAIL);
    on E: EStreamError do Result:= Fail(E.Message, EXIT_FAIL);
  end;
end;

function RunCodeListVerb: Integer;
begin
  try
    var LOptions: TOptions:= ReadOptions;
    if LOptions.Has(cfHelp) then
    begin
      if not WriteVerbHelp(VERB) then Writeln(USAGE_LINE);
      Exit(EXIT_OK);
    end;
    Result:= WriteAnswer(LOptions, ReadAnswer(LOptions));
  except
    on E: ECodeListFlag do
    begin
      WriteCliError(CLI_ERR_UNKNOWN_FLAG, 'Unknown argument: ' + E.Message, CommandLineWantsJson, 'flag', E.Message);
      Result:= EXIT_UNKNOWN_FLAG;
    end;
    on E: ECodeListUsage do Result:= Fail(E.Message, EXIT_USAGE);
  end;
end;

end.