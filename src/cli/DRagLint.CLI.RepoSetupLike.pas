unit DRagLint.CLI.RepoSetupLike;

{ drag-lint 2.14 -- lane LIKETHAT314: `repo setup-like`, sets up one dataset and its grid like another one on the same table.
  The plan and the writing are DRagLint.FieldRepo.SetupLike; here are the command line, the text and the JSON. }

interface

uses
  System.SysUtils;

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  REPO_SETUPLIKE_SUBS = ', setup-like';

/// <summary>True for the sub-verb this unit runs: setup-like.</summary>
/// <param name="pSub">Word behind `repo`.</param>
/// <returns>True when RunRepoSetupLikeVerb handles it.</returns>
function IsRepoSetupLikeSub(const pSub: string): Boolean;

/// <summary>Runs `repo setup-like --from FORM.dfm --dataset NAME [--view NAME] --to FORM.dfm --to-dataset NAME
/// [--to-view NAME] [--table DATASET=TABLE ...] [--charset CS] [--apply | --select FILE]`, `--undo --to FORM.dfm`, or `--list --to FORM.dfm`.</summary>
/// <param name="pRepoPath">The repository file; '' = none, the source form alone is enough.</param>
/// <param name="pJson">One JSON document instead of text.</param>
/// <param name="pUnitsOf">Asked for the units that declare a name the code of an event uses (2.19); nil = nobody knows.</param>
/// <returns>0 = done, a dry run included; 1 = refused, or a file that cannot be read or written (nothing is written then);
/// 2 = a usage error or a bad --select file.</returns>
/// <remarks>The repository is only read. Standard output is the report, the error output the reason of a refusal.</remarks>
function RunRepoSetupLikeVerb(const pRepoPath: string; pJson: Boolean; const pUnitsOf: TFunc<string, string>): Integer;

implementation

uses
  System.IOUtils,
  System.JSON,
  DRagLint.CLI.RepoDfmWrite,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.ConnCharset,
  DRagLint.FieldRepo.SetupLike;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'setup-like';
  FLAG_APPLY = '--apply';
  FLAG_SELECT = '--select';
  FLAG_DRY_RUN = '--dry-run';
  FLAG_UNDO = '--undo';
  FLAG_TO = '--to';
  FLAG_LIST = '--list';
  FLAG_CHARSET = '--charset';
  FLAG_TABLE = '--table';
  NO_TABLE = '-';
  PLAN_MARK = '# plan ';
  DRY_RUN_LINE = 'dry run: nothing written (add --apply, or --select <file> with the # plan line and the ids, to write)';

type
  { A command line that cannot be run. }
  EUsage = class(Exception);

function IsRepoSetupLikeSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Exit(ParamStr(VI + 1));
end;

function Needed(const pFlag, pWhat: string): string;
begin
  Result := CommandLineValue(pFlag);
  if (Result = '') or Result.StartsWith('--') then
    raise EUsage.CreateFmt('give %s: %s', [pWhat, pFlag]);
end;

function StringsJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

function PlaceText(const pPlace: TFslPlace): string;
begin
  Result := ExtractFileName(pPlace.FileName) + ' ' + pPlace.Dataset + (if pPlace.View = '' then '' else ', grid ' + pPlace.View);
end;

function PlaceJson(const pPlace: TFslPlace): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', pPlace.FileName);
  Result.AddPair('dataset', pPlace.Dataset);
  Result.AddPair('view', pPlace.View);
end;

procedure PrintRow(const pRow: TFslRow);
var
  VSet: TFrChangeSet;
  VLine: string;
  VId: Integer;
begin
  VSet.Direction := fdRepoToDfm;
  VSet.Changes := [pRow.Change];
  for VLine in Copy(RenderChangeSetText(VSet), 1) do // without the count line
    Writeln(VLine);
  if pRow.Note <> '' then
    Writeln('  note: ', pRow.Note);
  for VId in pRow.Requires do
    Writeln('  needs change ', VId);
end;

{ What a run wrote. }
type
  TWritten = record
    Count: Integer;
    Files: TArray<string>;
  end;

procedure PrintText(pPlan: TSetupLike; const pBde: TArray<string>; const pWritten: TWritten; pWrite: Boolean);
var
  VLine: string;
  VRow: TFslRow;
  VI: Integer;
begin
  Writeln('table  ', if pPlan.Table = '' then NO_TABLE else pPlan.Table);
  Writeln('match  ', pPlan.Match.Text);
  Writeln('like   ', PlaceText(pPlan.Options.Source));
  Writeln('set up ', PlaceText(pPlan.Options.Target));
  for VLine in pBde do
    Writeln(VLine);
  Writeln(RenderChangeSetText(pPlan.ChangeSet)[0]);
  for VRow in pPlan.Rows do
    PrintRow(VRow);
  Writeln(PLAN_MARK, pPlan.PlanId);
  if (pPlan.Match.Basis = fsbFieldNames) and (pPlan.Rows <> nil) then
    Writeln('no change is ticked: only field names say that the two datasets belong together. Choose with ', FLAG_SELECT, ', or name the table of both with ', FLAG_TABLE, ' <dataset>=<table>');
  for VLine in pPlan.Notes do
    Writeln('warning: ', VLine);
  if not pWrite then
  begin
    Writeln(DRY_RUN_LINE);
    Exit;
  end;
  for VI := 0 to High(pWritten.Files) do
    Writeln('written: ', pWritten.Files[VI], ' (backup ', pPlan.Backups[VI], ')');
  Writeln('applied: ', pWritten.Count, ' changes');
  if pWritten.Files <> nil then
    Writeln('to take it back: drag-lint repo ', SUB_NAME, ' ', FLAG_UNDO, ' ', FLAG_TO, ' "', pPlan.Options.Target.FileName, '"');
end;

function RowsJson(pPlan: TSetupLike): TJSONArray;
var
  VRow: TFslRow;
  VItem: TJSONObject;
  VNeeds: TJSONArray;
  VId: Integer;
begin
  Result := TJSONArray.Create;
  for VRow in pPlan.Rows do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('id', TJSONNumber.Create(VRow.Change.Id));
    VItem.AddPair('part', FslPartName(VRow.Part));
    VItem.AddPair('note', VRow.Note);
    VNeeds := TJSONArray.Create;
    VItem.AddPair('needs', VNeeds);
    for VId in VRow.Requires do
      VNeeds.Add(VId);
  end;
end;

procedure PrintPlanJson(pPlan: TSetupLike; const pBde: TArray<string>; const pWritten: TWritten);
var
  VRoot, VMatch: TJSONObject;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUB_NAME);
    VRoot.AddPair('table', pPlan.Table);
    VMatch := TJSONObject.Create;
    VRoot.AddPair('match', VMatch);
    VMatch.AddPair('basis', FslBasisName(pPlan.Match.Basis));
    VMatch.AddPair('text', pPlan.Match.Text);
    VMatch.AddPair('common', TJSONNumber.Create(pPlan.Match.Common));
    VRoot.AddPair('source', PlaceJson(pPlan.Options.Source));
    VRoot.AddPair('target', PlaceJson(pPlan.Options.Target));
    VRoot.AddPair('bde', StringsJson(pBde));
    VRoot.AddPair('changeSet', TJSONObject.ParseJSONValue(RenderChangeSetJson(pPlan.ChangeSet)));
    VRoot.AddPair('rows', RowsJson(pPlan));
    VRoot.AddPair('plan', pPlan.PlanId);
    VRoot.AddPair('warnings', StringsJson(pPlan.Notes));
    VRoot.AddPair('applied', TJSONNumber.Create(pWritten.Count));
    VRoot.AddPair('written', StringsJson(pWritten.Files));
    VRoot.AddPair('backups', StringsJson(pPlan.Backups));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

procedure RunUndo(pJson: Boolean);
var
  VForm, VLine: string;
  VFiles: TArray<string>;
  VRoot: TJSONObject;
begin
  if CommandLineFlag(FLAG_APPLY) or CommandLineFlag(FLAG_SELECT) then
    raise EUsage.CreateFmt('%s does not go with %s or %s', [FLAG_UNDO, FLAG_APPLY, FLAG_SELECT]);
  VForm := TPath.GetFullPath(Needed(FLAG_TO, 'the form to take back'));
  if CommandLineFlag(FLAG_DRY_RUN) then
  begin
    if not TFile.Exists(SetupLikeJournal(VForm)) then
      raise EFslRefused.Create('there is no run to take back: ' + SetupLikeJournal(VForm) + ' does not exist');
    VFiles := nil;
  end
  else
    VFiles := UndoSetupLike(VForm);
  if pJson then
  begin
    VRoot := TJSONObject.Create;
    try
      VRoot.AddPair('verb', SUB_NAME);
      VRoot.AddPair('undone', StringsJson(VFiles));
      Writeln(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
    Exit;
  end;
  for VLine in VFiles do
    Writeln('restored: ', VLine);
  if VFiles = nil then
    Writeln('dry run: nothing written; without ', FLAG_DRY_RUN, ' the files named in ', SetupLikeJournal(VForm), ' get their old bytes back');
end;

{ The datasets of one form and their grids: what the dialog in RAD Studio offers. }
procedure RunList(pJson: Boolean);
var
  VForm: string;
  VDataset: TFslDataset;
  VRoot, VItem: TJSONObject;
  VItems: TJSONArray;
begin
  VForm := TPath.GetFullPath(Needed(FLAG_TO, 'the form to list'));
  if not pJson then
  begin
    for VDataset in SetupLikeDatasets(VForm) do
      Writeln(VDataset.Name, ' (', VDataset.DatasetClass, '), ', VDataset.FieldCount, ' fields, grids: ',
        if VDataset.Views = nil then '-' else string.Join(', ', VDataset.Views), ', table: ', if VDataset.TableName = '' then NO_TABLE else VDataset.TableName);
    Exit;
  end;
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUB_NAME);
    VRoot.AddPair('file', VForm);
    VItems := TJSONArray.Create;
    VRoot.AddPair('datasets', VItems);
    for VDataset in SetupLikeDatasets(VForm) do
    begin
      VItem := TJSONObject.Create;
      VItems.AddElement(VItem);
      VItem.AddPair('name', VDataset.Name);
      VItem.AddPair('class', VDataset.DatasetClass);
      VItem.AddPair('fields', TJSONNumber.Create(VDataset.FieldCount));
      VItem.AddPair('views', StringsJson(VDataset.Views));
      VItem.AddPair('table', VDataset.TableName);
      VItem.AddPair('fieldNames', StringsJson(VDataset.FieldNames));
    end;
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

{ The values of --table: <dataset>=<table>, more than once. }
function NamedTables: TArray<TFslNamedTable>;
var
  VI: Integer;
  VParts: TArray<string>;
  VOne: TFslNamedTable;
begin
  Result := nil;
  for VI := 1 to ParamCount do
  begin
    if not SameText(ParamStr(VI), FLAG_TABLE) then
      Continue;
    VParts := ParamStr(VI + 1).Split(['=']);
    if (Length(VParts) <> 2) or (Trim(VParts[0]) = '') or (Trim(VParts[1]) = '') then
      raise EUsage.CreateFmt('%s wants <dataset>=<table>, not "%s"', [FLAG_TABLE, ParamStr(VI + 1)]);
    VOne.Dataset := Trim(VParts[0]);
    VOne.TableName := Trim(VParts[1]);
    Result := Result + [VOne];
  end;
end;

function ReadOptions(const pRepoPath: string): TFslOptions;
begin
  Result := Default(TFslOptions);
  Result.RepoPath := pRepoPath;
  Result.Source.FileName := TPath.GetFullPath(Needed('--from', 'the form to be like'));
  Result.Source.Dataset := Needed('--dataset', 'the dataset to be like');
  Result.Source.View := CommandLineValue('--view');
  Result.Target.FileName := TPath.GetFullPath(Needed(FLAG_TO, 'the form to set up'));
  Result.Target.Dataset := if CommandLineFlag('--to-dataset') then Needed('--to-dataset', 'the dataset to set up') else '';
  Result.Tables := NamedTables;
  Result.Target.View := CommandLineValue('--to-view');
end;

procedure RunPlan(const pRepoPath: string; pJson: Boolean; const pUnitsOf: TFunc<string, string>);
var
  VOptions: TFslOptions;
  VPlan: TSetupLike;
  VBde: TArray<string>;
  VSelect, VCharset, VError: string;
  VWrite: Boolean;
  VWritten: TWritten;
  VChosen: TArray<TFrChange>;
begin
  VOptions := ReadOptions(pRepoPath);
  VOptions.UnitsOf := pUnitsOf;
  VCharset := CommandLineValue(FLAG_CHARSET);
  VError := CharsetOptionError(CommandLineFlag(FLAG_CHARSET), if VCharset.StartsWith('--') then '' else VCharset);
  if VError <> '' then
    raise EUsage.Create(VError);
  VSelect := CommandLineValue(FLAG_SELECT);
  if (VSelect <> '') and not TFile.Exists(VSelect) then
    raise EUsage.Create('the --select file does not exist: ' + VSelect);
  VWrite := (CommandLineFlag(FLAG_APPLY) or (VSelect <> '')) and not CommandLineFlag(FLAG_DRY_RUN);
  VOptions.Bde := DfmWriteBdeRules([VOptions.Target.FileName], pRepoPath, VBde);
  VOptions.Bde.Charset := VCharset;
  VWritten := Default(TWritten);
  VPlan := TSetupLike.Create(VOptions);
  try
    if VWrite then
    begin
      VChosen := ChosenPlanChanges(VPlan.ChangeSet, VPlan.PlanId, VSelect);
      VWritten.Files := VPlan.Apply(VChosen);
      VWritten.Count := Length(VChosen);
    end;
    if pJson then
      PrintPlanJson(VPlan, VBde, VWritten)
    else
      PrintText(VPlan, VBde, VWritten, VWrite);
  finally
    VPlan.Free;
  end;
end;

function RunRepoSetupLikeVerb(const pRepoPath: string; pJson: Boolean; const pUnitsOf: TFunc<string, string>): Integer;
begin
  Result := EXIT_OK;
  try
    if CommandLineFlag(FLAG_UNDO) then
      RunUndo(pJson)
    else if CommandLineFlag(FLAG_LIST) then
      RunList(pJson)
    else
      RunPlan(pRepoPath, pJson, pUnitsOf);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', SUB_NAME, ': ', E.Message);
      Result := if (E is EUsage) or (E is EFrChangeSetError) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
