unit DRagLint.CLI.RepoNameSuggest;

{ drag-lint 2.14 -- lane SUGGEST315: `repo suggest-by-name`. The rule and the writing are DRagLint.FieldRepo.NameSuggest; here are
  the command line, the text and the JSON.
  2.18 -- lane DOMHELP318: `repo suggest-by-domain, the same command line over DomainSuggestions. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  REPO_NAMESUGGEST_SUBS = ', suggest-by-name, suggest-by-domain';

/// <summary>True for the sub-verbs this unit runs: suggest-by-name and suggest-by-domain.</summary>
/// <param name="pSub">Word behind `repo`.</param>
/// <returns>True when RunRepoNameSuggestVerb handles it.</returns>
function IsRepoNameSuggestSub(const pSub: string): Boolean;

/// <remarks>suggest-by-domain prints the offered rows and a count per reason for the rest; --all prints every row. Its ids and its
/// plan line are the same with and without --all, and it has no --offers-only.</remarks>
/// <summary>Runs `repo suggest-by-name|suggest-by-domain [--table T,...] [--field F,...] [--offers-only] [--select FILE [--apply]] [--dry-run]` or
/// `--undo [--dry-run]`.</summary>
/// <param name="pSub">suggest-by-name or suggest-by-domain.</param>
/// <param name="pRepoPath">The repository file.</param>
/// <param name="pJson">One JSON document instead of text.</param>
/// <returns>0 = done, a dry run included; 1 = the repository is missing, too old to be written, or a failure; 2 = a usage error,
/// --apply without --select included, or a bad --select file.</returns>
/// <remarks>Only --select and --undo write. Nothing is chosen by default, so --apply alone has nothing to write and is refused.</remarks>
function RunRepoNameSuggestVerb(const pSub, pRepoPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.NameSuggest,
  DRagLint.FieldRepo.Schema;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'suggest-by-name';
  SUB_DOMAIN = 'suggest-by-domain';
  FLAG_APPLY = '--apply';
  FLAG_SELECT = '--select';
  FLAG_DRY_RUN = '--dry-run';
  FLAG_UNDO = '--undo';
  FLAG_TABLE = '--table';
  FLAG_FIELD = '--field';
  FLAG_OFFERS = '--offers-only';
  FLAG_ALL = '--all';
  PLAN_MARK = '# plan ';

type
  { A command line that cannot be run. }
  EUsage = class(Exception);

  { What a run wrote. }
  TWritten = record
    Rows: TArray<TNsRow>;
    Backup: string;
  end;

function IsRepoNameSuggestSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME) or SameText(pSub, SUB_DOMAIN);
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

{ The value of a flag; '' = the flag is not given. }
function CommandLineValue(const pFlag: string): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
    begin
      Result := ParamStr(VI + 1);
      if (Result = '') or Result.StartsWith('--') then
        raise EUsage.CreateFmt('%s needs a value', [pFlag]);
      Exit;
    end;
end;

function ListValue(const pFlag: string): TArray<string>;
var
  VPart: string;
begin
  Result := nil;
  for VPart in CommandLineValue(pFlag).Split([',', ';']) do
    if Trim(VPart) <> '' then
      Result := Result + [Trim(VPart)];
end;

function StringsJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

function OfferedOnly(const pRows: TArray<TNsRow>): TArray<TNsRow>;
var
  VRow: TNsRow;
begin
  Result := nil;
  for VRow in pRows do
    if VRow.Offer then
      Result := Result + [VRow];
end;

function RestJson(const pRest: TArray<TNsRest>): TJSONArray;
var
  VOne: TNsRest;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VOne in pRest do
  begin
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('fields', TJSONNumber.Create(VOne.Fields));
    VItem.AddPair('line', VOne.Line);
  end;
end;

function OfferCount(const pRows: TArray<TNsRow>): Integer;
var
  VRow: TNsRow;
begin
  Result := 0;
  for VRow in pRows do
    if VRow.Offer then
      Inc(Result);
end;

{ The changes in the form the dialogs of RAD Studio read; choice, offer and note are this command's own. }
function ChangesJson(const pRows: TArray<TNsRow>): TJSONArray;
var
  VRow: TNsRow;
  VItem: TJSONObject;
  VChange: TFrChange;
begin
  Result := TJSONArray.Create;
  for VRow in pRows do
  begin
    VChange := VRow.Change;
    VItem := TJSONObject.Create;
    Result.AddElement(VItem);
    VItem.AddPair('id', TJSONNumber.Create(VChange.Id));
    VItem.AddPair('op', 'update');
    VItem.AddPair('target', VChange.Target);
    VItem.AddPair('prop', VChange.Prop);
    VItem.AddPair('old', VChange.OldValue);
    VItem.AddPair('new', VChange.NewValue);
    VItem.AddPair('checked', TJSONBool.Create(False));
    VItem.AddPair('blocked', '');
    VItem.AddPair('choice', VRow.Choice);
    VItem.AddPair('offer', TJSONBool.Create(VRow.Offer));
    VItem.AddPair('note', VRow.Note);
    VItem.AddPair('tables', StringsJson(VRow.Tables));
    VItem.AddPair('otherTypeTables', StringsJson(VRow.OtherTypeTables));
  end;
end;

procedure PrintPlanJson(const pSub, pRepoPath, pPlanId: string; const pRows: TArray<TNsRow>; const pRest: TArray<TNsRest>;
  const pWritten: TWritten);
var
  VRoot, VSet: TJSONObject;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', pSub);
    VRoot.AddPair('repository', pRepoPath);
    VSet := TJSONObject.Create;
    VRoot.AddPair('changeSet', VSet);
    VSet.AddPair('count', TJSONNumber.Create(Length(pRows)));
    VSet.AddPair('offered', TJSONNumber.Create(OfferCount(pRows)));
    VSet.AddPair('changes', ChangesJson(pRows));
    if SameText(pSub, SUB_DOMAIN) then
      VRoot.AddPair('rest', RestJson(pRest));
    VRoot.AddPair('plan', pPlanId);
    VRoot.AddPair('applied', TJSONNumber.Create(Length(pWritten.Rows)));
    VRoot.AddPair('backup', pWritten.Backup);
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

{ pHidden = rows that are not printed: the header counts the offered ones only. }
procedure PrintPlanText(const pPlanId: string; const pRows: TArray<TNsRow>; const pRest: TArray<TNsRest>; pHidden: Integer;
  pOfferedOnly: Boolean);
var
  VRow: TNsRow;
  VSet: TFrChangeSet;
  VOne: TNsRest;
begin
  if pOfferedOnly then
    Writeln(Format('%d values offered', [OfferCount(pRows)]))
  else
    Writeln(Format('%d values offered, %d only shown', [OfferCount(pRows), Length(pRows) - OfferCount(pRows)]));
  for VRow in pRows do
  begin
    VSet := Default(TFrChangeSet);
    VSet.Changes := [VRow.Change];
    Writeln(RenderChangeSetText(VSet)[1]); // the line of the change, without the header and "(unchecked)": no row is checked
    Writeln('  ', VRow.Note);
  end;
  for VOne in pRest do
    Writeln(VOne.Line);
  if pHidden > 0 then
    Writeln(FLAG_ALL, ' shows the ', pHidden, ' values that are only shown');
  Writeln(PLAN_MARK, pPlanId);
end;

procedure PrintWritten(const pSub: string; const pWritten: TWritten; const pRepoPath: string);
var
  VRow: TNsRow;
begin
  for VRow in pWritten.Rows do
    Writeln(ApplyLogLine(VRow.Change));
  if pWritten.Backup <> '' then
    Writeln('backup ', pWritten.Backup);
  Writeln('applied: ', Length(pWritten.Rows), ' values');
  if pWritten.Rows <> nil then
    Writeln('repo ', pSub, ' ', FLAG_UNDO, ' --repo "', pRepoPath, '" takes this run back');
end;

procedure RunUndo(const pSub, pRepoPath: string; pJson: Boolean);
var
  VRepo: TFDConnection;
  VItems: TArray<TNsUndo>;
  VItem: TNsUndo;
  VBackup: string;
  VDryRun: Boolean;
  VRoot, VObject: TJSONObject;
  VList: TJSONArray;
begin
  if CommandLineFlag(FLAG_APPLY) or CommandLineFlag(FLAG_SELECT) then
    raise EUsage.CreateFmt('%s does not go with %s or %s', [FLAG_UNDO, FLAG_APPLY, FLAG_SELECT]);
  VDryRun := CommandLineFlag(FLAG_DRY_RUN);
  VRepo := OpenRepository(pRepoPath, VDryRun);
  try
    VItems := UndoNameSuggestions(VRepo, pRepoPath, VDryRun, VBackup,
      if SameText(pSub, SUB_DOMAIN) then NS_ORIGIN_DOMAIN else NS_ORIGIN_KIND);
  finally
    VRepo.Free;
  end;
  if VItems = nil then
    raise ERepoError.Create('there is no run to take back');
  if pJson then
  begin
    VRoot := TJSONObject.Create;
    try
      VRoot.AddPair('verb', pSub);
      VRoot.AddPair('dryRun', TJSONBool.Create(VDryRun));
      VList := TJSONArray.Create;
      VRoot.AddPair('undone', VList);
      for VItem in VItems do
      begin
        VObject := TJSONObject.Create;
        VList.AddElement(VObject);
        VObject.AddPair('key', VItem.Key);
        VObject.AddPair('value', VItem.Value);
        VObject.AddPair('takenBack', TJSONBool.Create(VItem.TakenBack));
      end;
      VRoot.AddPair('backup', VBackup);
      Writeln(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
    Exit;
  end;
  for VItem in VItems do
    Writeln(if VItem.TakenBack then 'taken back: ' else 'kept, changed since: ', VItem.Key, ' "', VItem.Value, '"');
  if VDryRun then
    Writeln('dry run: nothing written')
  else
    Writeln('backup ', VBackup);
end;

procedure RunPlan(const pSub, pRepoPath: string; pJson: Boolean);
var
  VRepo: TFDConnection;
  VFilter: TNsFilter;
  VRows, VShown: TArray<TNsRow>;
  VRest: TArray<TNsRest>;
  VPlanId, VSelect: string;
  VWrite, VDomain, VOfferedOnly: Boolean;
  VWritten: TWritten;
begin
  VSelect := CommandLineValue(FLAG_SELECT);
  if CommandLineFlag(FLAG_APPLY) and (VSelect = '') then
    raise EUsage.CreateFmt('%s needs %s <file>: a suggestion is written only when somebody chose it. The file has the # plan line ' +
      'of the dry run and the ids, or `all` for every offered value', [FLAG_APPLY, FLAG_SELECT]);
  if (VSelect <> '') and not TFile.Exists(VSelect) then
    raise EUsage.Create('the --select file does not exist: ' + VSelect);
  VWrite := (VSelect <> '') and not CommandLineFlag(FLAG_DRY_RUN);
  VFilter.Tables := ListValue(FLAG_TABLE);
  VFilter.Fields := ListValue(FLAG_FIELD);
  VDomain := SameText(pSub, SUB_DOMAIN);
  if VDomain and CommandLineFlag(FLAG_OFFERS) then
    raise EUsage.CreateFmt('%s is a flag of %s; %s prints the offered values only, %s prints every value',
      [FLAG_OFFERS, SUB_NAME, SUB_DOMAIN, FLAG_ALL]);
  VFilter.OffersOnly := CommandLineFlag(FLAG_OFFERS);
  VOfferedOnly := VDomain and not CommandLineFlag(FLAG_ALL);
  VRest := nil;
  VWritten := Default(TWritten);
  VRepo := OpenRepository(pRepoPath, not VWrite);
  try
    if VDomain then
      VRows := DomainSuggestions(ReadNameColumns(VRepo), VFilter, VRest)
    else
      VRows := NameSuggestions(ReadNameColumns(VRepo), VFilter);
    VPlanId := NameSuggestPlanId(VRows);
    if VWrite then
    begin
      VWritten.Rows := SelectNameRows(VRows, VPlanId, TSourceFile.ReadAllLines(VSelect));
      VWritten.Backup := ApplyNameSuggestions(VRepo, pRepoPath, VWritten.Rows, VPlanId);
    end;
  finally
    VRepo.Free;
  end;
  VShown := if VOfferedOnly then OfferedOnly(VRows) else VRows;
  if pJson then
  begin
    PrintPlanJson(pSub, pRepoPath, VPlanId, VShown, VRest, VWritten);
    Exit;
  end;
  if VWrite then
  begin
    PrintWritten(pSub, VWritten, pRepoPath);
    Exit;
  end;
  PrintPlanText(VPlanId, VShown, VRest, Length(VRows) - Length(VShown), VOfferedOnly);
  Writeln('dry run: nothing written (', FLAG_SELECT, ' <file> with the # plan line and the ids you choose writes them)');
end;

function RunRepoNameSuggestVerb(const pSub, pRepoPath: string; pJson: Boolean): Integer;
begin
  Result := EXIT_OK;
  try
    if CommandLineFlag(FLAG_UNDO) then
      RunUndo(pSub, pRepoPath, pJson)
    else
      RunPlan(pSub, pRepoPath, pJson);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'repo ', pSub, ': ', E.Message);
      Result := if (E is EUsage) or (E is EFrChangeSetError) then EXIT_USAGE else EXIT_FAIL;
    end;
  end;
end;

end.
