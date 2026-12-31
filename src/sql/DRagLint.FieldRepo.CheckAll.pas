unit DRagLint.FieldRepo.CheckAll;

{ drag-lint 2.14 -- lane REPOCHECK314: `repo check-all`, the one check of a build server. Four parts -- repository, database,
  forms, units -- are compared by the readers their own verbs use (repo check, repo refresh-schema, repo reconcile, repo
  update-orm and repo check-const), always as a dry run. This unit holds the rule that turns the answers into ONE verdict: a part
  that compared nothing, or could not read something it was asked to compare, is never clean. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.CalcOrderCheck,
  DRagLint.FieldRepo.FbSchemaRead;

const
  /// <summary>Names of the parts, as --skip takes them and the report prints them.</summary>
  PART_REPOSITORY = 'repository';
  PART_DATABASE = 'database';
  PART_FORMS = 'forms';
  PART_UNITS = 'units';
  /// <summary>Exit codes of the verb: everything compared and equal, differences, could not check.</summary>
  EXIT_AGREE = 0;
  EXIT_DIFFER = 1;
  EXIT_NOT_CHECKED = 2;
  /// <summary>TFrAgreementReport.Verb of a comparison of two databases, and the sub-verb.</summary>
  VERB_COMPARE_DB = 'compare-db';

type
  /// <summary>Verdict of one part or of the whole run.</summary>
  /// <remarks>agrNotChecked wins over agrDiffer: a run that could not compare everything says so, whatever it found.</remarks>
  TFrAgreement = (agrClean, agrDiffer, agrNotChecked, agrSkipped);

  /// <summary>One place where two sides do not agree.</summary>
  TFrDisagreement = record
    /// <summary>Stable code: a `repo check` code, only-in-database, only-in-repository, changed, a `repo reconcile` status,
    /// orm-unit-new, orm-unit-changed, orm-unit-missing, const-unit-stale.</summary>
    Code: string;
    /// <summary>What it is about: TABLE.FIELD, a file, ...</summary>
    Where: string;
    /// <summary>Both values, or what to do.</summary>
    Text: string;
  end;

  /// <summary>The answer of one part.</summary>
  TFrAgreementPart = record
    /// <summary>One of the PART_ names.</summary>
    Name: string;
    /// <summary>True = the caller left the part out with --skip.</summary>
    Skipped: Boolean;
    /// <summary>How many things were compared; 0 makes the part agrNotChecked.</summary>
    Compared: Integer;
    /// <summary>True = an empty part is an answer (a database without procedures); then Compared = 0 is no problem.</summary>
    MayBeEmpty: Boolean;
    /// <summary>What Compared counts, plural: 'fields', 'columns', 'values', 'units'.</summary>
    ComparedWhat: string;
    /// <summary>The differences.</summary>
    Differences: TArray<TFrDisagreement>;
    /// <summary>Why something could not be compared; one entry makes the part agrNotChecked.</summary>
    Problems: TArray<string>;
    /// <summary>What the reader left out on purpose or wants to tell; no influence on the verdict.</summary>
    Notes: TArray<string>;
    /// <summary>The verdict of the part.</summary>
    /// <returns>agrSkipped, else agrNotChecked (a problem, or nothing compared), else agrDiffer, else agrClean.</returns>
    function Agreement: TFrAgreement;
    /// <summary>Adds a difference.</summary>
    /// <param name="pCode">Stable code.</param>
    /// <param name="pWhere">Place.</param>
    /// <param name="pText">Both values.</param>
    procedure Differ(const pCode, pWhere, pText: string);
    /// <summary>Adds a reason why something could not be compared.</summary>
    /// <param name="pText">The reason, without a password.</param>
    procedure Problem(const pText: string);
  end;

  /// <summary>The whole answer.</summary>
  TFrAgreementReport = record
    /// <summary>'' = repo check-all; VERB_COMPARE_DB = two databases, Repository is the first one.</summary>
    Verb: string;
    /// <summary>The repository file.</summary>
    Repository: string;
    /// <summary>compare-db: the second database.</summary>
    Second: string;
    /// <summary>A reason that stopped the run before any part (bad arguments, no repository); '' = none.</summary>
    Problem: string;
    /// <summary>The parts, in the order repository, database, forms, units.</summary>
    Parts: TArray<TFrAgreementPart>;
    /// <summary>The verdict of the run.</summary>
    /// <returns>agrNotChecked when Problem is set, a part is, or every part was skipped; else agrDiffer; else agrClean. Never
    /// agrSkipped.</returns>
    function Agreement: TFrAgreement;
    /// <summary>The exit code of the verdict.</summary>
    /// <returns>EXIT_AGREE, EXIT_DIFFER or EXIT_NOT_CHECKED.</returns>
    function ExitCode: Integer;
  end;

/// <summary>An empty part.</summary>
/// <param name="pName">One of the PART_ names.</param>
/// <param name="pComparedWhat">What it counts, plural.</param>
/// <returns>A part with nothing compared, so agrNotChecked until a reader fills it.</returns>
function NewAgreementPart(const pName, pComparedWhat: string): TFrAgreementPart;

/// <summary>Is the repository consistent in itself (repo check)?</summary>
/// <param name="pRepo">Open repository, read only.</param>
/// <param name="pDfms">Forms whose OnCalcFields handlers are compared too; may be nil.</param>
/// <param name="pScan">The calc read scan of repo check; may be nil.</param>
/// <returns>The part; errors and warnings are differences, notes are notes.</returns>
function RepositoryAgreement(pRepo: TFDConnection; const pDfms: TArray<string>; const pScan: TFrCalcReadScan): TFrAgreementPart;

/// <summary>Does the database have what the repository says (repo refresh-schema, dry run)?</summary>
/// <param name="pRepo">Open repository, read only.</param>
/// <param name="pModel">The schema read from the database.</param>
/// <returns>The part; every planned change is a difference, one that refresh-schema leaves unchecked too.</returns>
/// <exception cref="ERepoError">The repository is too old for the comparison.</exception>
function DatabaseAgreement(pRepo: TFDConnection; const pModel: TFbSchemaModel): TFrAgreementPart;

/// <summary>Do the forms state what the repository holds (repo reconcile)?</summary>
/// <param name="pRepo">Open repository, read only.</param>
/// <param name="pFiles">The forms.</param>
/// <returns>The part; every status but agree and formLocal is a difference. A row the owner decided with repo reconcile is
/// agree. A dataset without a table is a note.</returns>
/// <exception cref="ERepoError">The repository is older than schema 4.</exception>
function FormsAgreement(pRepo: TFDConnection; const pFiles: TArray<string>): TFrAgreementPart;

/// <summary>Adds the generated registry units (repo check-const) to the units part.</summary>
/// <param name="pRepo">Open repository, read only.</param>
/// <param name="pFiles">Files written by repo gen-const.</param>
/// <param name="pPart">The part; one unit is counted per file that could be judged.</param>
procedure AddConstUnits(pRepo: TFDConnection; const pFiles: TArray<string>; var pPart: TFrAgreementPart);

/// <summary>Adds the generated ORM units to the units part.</summary>
/// <param name="pPlanText">Output of `repo update-orm --json` without --apply; anything else is a problem, with its text.</param>
/// <param name="pPart">The part; a new or changed unit is a difference, and an i or u unit whose other half is missing. A
/// refused unit or region and a table without field rows are problems: the generator did not compare them. A table without any
/// unit is a note.</param>
/// <remarks>Pure; reads no file.</remarks>
procedure AddOrmPlan(const pPlanText: string; var pPart: TFrAgreementPart);

/// <summary>Reads the schema of a live Firebird database.</summary>
/// <param name="pConnection">'Database=..;User_Name=..;Password=..'.</param>
/// <returns>The model; only SELECTs in a read-only transaction ran.</returns>
/// <exception cref="EFbConnStringError">A key that creates, drops or re-opens a database; nothing was opened.</exception>
/// <exception cref="EFrDbProviderError">Another driver than FB; nothing was opened.</exception>
function ReadLiveSchema(const pConnection: string): TFbSchemaModel;

/// <summary>The report as text.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>One line per part with its differences, problems and notes, then `result: ...`.</returns>
function RenderAgreementText(const pReport: TFrAgreementReport): TArray<string>;

/// <summary>The report as one JSON object.</summary>
/// <param name="pReport">The answer.</param>
/// <returns>`{"schema":"repo-check-all/1","repository","result","exit_code","problem","parts":[{"part","result","compared",
/// "compared_what","differences":[{"code","where","text"}],"problems":[],"notes":[]}]}`; result is clean, differences or
/// not-checked, for a part also skipped.</returns>
function RenderAgreementJson(const pReport: TFrAgreementReport): string;

/// <summary>The word of a verdict in the text and the JSON.</summary>
/// <param name="pAgreement">The verdict.</param>
/// <returns>clean, differences, not-checked or skipped.</returns>
function AgreementWord(pAgreement: TFrAgreement): string;

implementation

uses
  System.JSON,
  System.StrUtils,
  DRagLint.Sql.FbConnString,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.Check,
  DRagLint.FieldRepo.ConstMark,
  DRagLint.FieldRepo.DbProviderFb,
  DRagLint.FieldRepo.FbImport,
  DRagLint.FieldRepo.OrmPlanJson,
  DRagLint.FieldRepo.Reconcile,
  DRagLint.FieldRepo.ReconcileRun,
  DRagLint.FieldRepo.SchemaSeed;

const
  FIELDS_TABLE = 'DL_FIELDS_INFO';
  WORDS: array[TFrAgreement] of string = ('clean', 'differences', 'not-checked', 'skipped');
  EMPTY_VALUE = '(empty)';
  MAX_TEXT_VALUE = 160;
  { lines of an update-orm plan that say a unit was not compared }
  ORM_NOT_COMPARED: array[0..1] of string = ('no field row', 'left unchanged');
  { and the end of the line for a file that is not there; most tables of a repository have no unit }
  ORM_NO_FILE = ': file does not exist';
  INTERFACE_PREFIX = 'i';
  CLASS_PREFIX = 'u';

function AgreementWord(pAgreement: TFrAgreement): string;
begin
  Result := WORDS[pAgreement];
end;

{ TFrAgreementPart }

function TFrAgreementPart.Agreement: TFrAgreement;
begin
  if Skipped then
    Result := agrSkipped
  else if (Length(Problems) > 0) or ((Compared = 0) and not MayBeEmpty) then
    Result := agrNotChecked
  else if Length(Differences) > 0 then
    Result := agrDiffer
  else
    Result := agrClean;
end;

procedure TFrAgreementPart.Differ(const pCode, pWhere, pText: string);
var
  VItem: TFrDisagreement;
begin
  VItem.Code := pCode;
  VItem.Where := pWhere;
  VItem.Text := pText;
  Differences := Differences + [VItem];
end;

procedure TFrAgreementPart.Problem(const pText: string);
begin
  Problems := Problems + [pText];
end;

{ TFrAgreementReport }

function TFrAgreementReport.Agreement: TFrAgreement;
var
  VPart: TFrAgreementPart;
  VJudged: Boolean;
begin
  if Problem <> '' then
    Exit(agrNotChecked);
  Result := agrClean;
  VJudged := False;
  for VPart in Parts do
  begin
    if VPart.Agreement = agrSkipped then
      Continue;
    VJudged := True;
    { the order of the enumeration is the order of weight }
    if VPart.Agreement > Result then
      Result := VPart.Agreement;
  end;
  if not VJudged then
    Result := agrNotChecked;
end;

function TFrAgreementReport.ExitCode: Integer;
begin
  case Agreement of
    agrClean: Result := EXIT_AGREE;
    agrDiffer: Result := EXIT_DIFFER;
  else
    Result := EXIT_NOT_CHECKED;
  end;
end;

function NewAgreementPart(const pName, pComparedWhat: string): TFrAgreementPart;
begin
  Result := Default(TFrAgreementPart);
  Result.Name := pName;
  Result.ComparedWhat := pComparedWhat;
end;

function OrEmpty(const pValue: string): string;
begin
  Result := if pValue = '' then EMPTY_VALUE else pValue;
end;

function RepositoryAgreement(pRepo: TFDConnection; const pDfms: TArray<string>; const pScan: TFrCalcReadScan): TFrAgreementPart;
var
  VFinding: TFrCheckFinding;
begin
  Result := NewAgreementPart(PART_REPOSITORY, 'fields');
  Result.Compared := RepoRowCount(pRepo, FIELDS_TABLE);
  if Result.Compared = 0 then
    Result.Problem('the repository holds no field');
  for VFinding in CheckRepository(pRepo, pDfms, pScan) do
    if VFinding.Severity = fcsNote then
      Result.Notes := Result.Notes + [Format('%s %s: %s', [VFinding.Code, VFinding.Where, VFinding.Message])]
    else
      Result.Differ(VFinding.Code, VFinding.Where, VFinding.Message);
end;

function DatabaseAgreement(pRepo: TFDConnection; const pModel: TFbSchemaModel): TFrAgreementPart;
var
  VChange: TFrChange;
  VWarnings: TArray<string>;
begin
  Result := NewAgreementPart(PART_DATABASE, 'columns');
  Result.Compared := Length(pModel.Columns);
  if Result.Compared = 0 then
    Result.Problem('the database has no table');
  for VChange in PlanSchemaChanges(pRepo, pModel, ssmRefresh, VWarnings).Changes do
    case VChange.Op of
      fcoInsert: Result.Differ('only-in-database', VChange.Target, OrEmpty(VChange.NewValue));
      fcoDelete: Result.Differ('only-in-repository', VChange.Target, OrEmpty(VChange.OldValue));
    else
      Result.Differ('changed', VChange.Target, Format('%s: repository %s, database %s', [VChange.Prop, OrEmpty(VChange.OldValue),
        OrEmpty(VChange.NewValue)]));
    end;
  Result.Notes := VWarnings;
end;

{ The values of the forms, each with the number of places that state it. }
function StatedValues(const pRow: TRcRow): string;
var
  VAlternative: TRcAlternative;
  VTexts: TArray<string>;
begin
  VTexts := nil;
  for VAlternative in pRow.Alternatives do
    VTexts := VTexts + [Format('%s (%d)', [OrEmpty(VAlternative.Value), VAlternative.Votes])];
  Result := string.Join('; ', VTexts);
end;

function FormsAgreement(pRepo: TFDConnection; const pFiles: TArray<string>): TFrAgreementPart;
var
  VReport: TRcReport;
  VRow: TRcRow;
begin
  Result := NewAgreementPart(PART_FORMS, 'values');
  VReport := BuildReconcileReport(pRepo, pFiles, Default(TRcOptions));
  Result.Compared := Length(VReport.Rows);
  if Result.Compared = 0 then
    Result.Problem(Format('%d form(s) read, none states a field of a table', [Length(pFiles)]));
  for VRow in VReport.Rows do
    if VRow.Status not in [rcsAgree, rcsFormLocal] then
      Result.Differ(RcStatusName(VRow.Status), VRow.Key, Format('repository %s, forms %s', [OrEmpty(VRow.Current.Value), StatedValues(VRow)]));
  Result.Notes := VReport.Header.Warnings;
end;

procedure AddConstUnits(pRepo: TFDConnection; const pFiles: TArray<string>; var pPart: TFrAgreementPart);
var
  VFile: string;
  VCheck: TConstCheck;
begin
  for VFile in pFiles do
  begin
    VCheck := CheckConstUnit(pRepo, VFile);
    case VCheck.State of
      ccsCurrent: Inc(pPart.Compared);
      ccsStale:
        begin
          Inc(pPart.Compared);
          pPart.Differ('const-unit-stale', VFile, string.Join('; ', VCheck.Reasons));
        end;
    else
      pPart.Problem(VFile + ': ' + string.Join('; ', VCheck.Reasons));
    end;
  end;
end;

{ What differs in one unit of the plan: the regions and the uses changes. }
function OrmUnitText(pUnit: TJSONObject): string;
var
  VItem: TJSONValue;
  VArray: TJSONArray;
  VRegions, VTexts: TArray<string>;
begin
  VRegions := nil;
  VTexts := nil;
  if pUnit.TryGetValue<TJSONArray>('regions', VArray) then
    for VItem in VArray do
      VRegions := VRegions + [VItem.GetValue<string>('id', '?')];
  if Length(VRegions) > 0 then
    VTexts := ['regions ' + string.Join(', ', VRegions)];
  if pUnit.TryGetValue<TJSONArray>('uses', VArray) then
    for VItem in VArray do
      VTexts := VTexts + ['uses ' + VItem.Value];
  if pUnit.TryGetValue<TJSONArray>('labels', VArray) then
    for VItem in VArray do
      VTexts := VTexts + [VItem.Value];
  Result := string.Join('; ', VTexts);
  if Result = '' then
    Result := 'run repo update-orm to see the difference';
end;

procedure AddOrmUnits(pUnits: TJSONArray; var pPart: TFrAgreementPart);
var
  VItem: TJSONValue;
  VKind, VFile: string;
begin
  for VItem in pUnits do
  begin
    VKind := VItem.GetValue<string>('kind', '');
    VFile := VItem.GetValue<string>('file', '');
    Inc(pPart.Compared);
    if VKind <> 'unchanged' then
      pPart.Differ('orm-unit-' + VKind, VFile, OrmUnitText(VItem as TJSONObject));
  end;
end;

{ i<Table> and u<Table> belong together. Both missing: the table was never generated (a note). One of them missing: a difference.
  A missing u<Table>_SERVER / _CLIENT has no i unit at all: never generated, a note. }
procedure AddOrmMissing(const pMissing: TArray<string>; pUnits: TJSONArray; var pPart: TFrAgreementPart);
var
  VFile, VName, VPartner: string;
  VNever: TArray<string>;
  VItem: TJSONValue;
  VOther: Boolean;
begin
  VNever := nil;
  for VFile in pMissing do
  begin
    VName := ExtractFileName(VFile);
    VPartner := (if VName.StartsWith(INTERFACE_PREFIX, True) then CLASS_PREFIX else INTERFACE_PREFIX) + VName.Substring(1);
    VOther := False;
    for VItem in pUnits do
      VOther := VOther or SameText(ExtractFileName(VItem.GetValue<string>('file', '')), VPartner);
    if VOther then
      pPart.Differ('orm-unit-missing', VFile, 'the file does not exist, ' + VPartner + ' does')
    else
      VNever := VNever + [ChangeFileExt(VName, '')];
  end;
  if Length(VNever) > 0 then
    pPart.Notes := pPart.Notes + ['no such generated unit, so nothing to compare: ' + string.Join(', ', VNever)];
end;

procedure AddOrmSkipped(pLines, pUnits: TJSONArray; var pPart: TFrAgreementPart);
var
  VItem: TJSONValue;
  VLine, VMark: string;
  VProblem: Boolean;
  VMissing: TArray<string>;
begin
  VMissing := nil;
  for VItem in pLines do
  begin
    VLine := VItem.GetValue<string>('text', '');
    if VLine.EndsWith(ORM_NO_FILE) then
    begin
      VMissing := VMissing + [VLine.Substring(0, Length(VLine) - Length(ORM_NO_FILE))];
      Continue;
    end;
    VProblem := IsRefusedLine(VLine);
    for VMark in ORM_NOT_COMPARED do
      if VLine.Contains(VMark) then
        VProblem := True;
    if VProblem then
      pPart.Problem(VLine)
    else
      pPart.Notes := pPart.Notes + [VLine];
  end;
  AddOrmMissing(VMissing, pUnits, pPart);
end;

procedure AddOrmPlan(const pPlanText: string; var pPart: TFrAgreementPart);
var
  VRoot: TJSONValue;
  VUnits, VLines, VHand: TJSONArray;
  VItem: TJSONValue;
begin
  VRoot := TJSONObject.ParseJSONValue(pPlanText);
  try
    if (VRoot = nil) or not VRoot.TryGetValue<TJSONArray>('units', VUnits) then
    begin
      pPart.Problem('the ORM units could not be compared: ' + (if Trim(pPlanText) = '' then 'update-orm gave no plan' else Trim(pPlanText)));
      Exit;
    end;
    if VUnits.Count = 0 then
      pPart.Problem('no generated ORM unit was found in --code-dir');
    AddOrmUnits(VUnits, pPart);
    if VRoot.TryGetValue<TJSONArray>('skipped', VLines) then
      AddOrmSkipped(VLines, VUnits, pPart);
    if VRoot.TryGetValue<TJSONArray>('hand_code', VHand) then
      for VItem in VHand do
        pPart.Notes := pPart.Notes + ['hand-written code: ' + VItem.Value];
  finally
    VRoot.Free;
  end;
end;

function ReadLiveSchema(const pConnection: string): TFbSchemaModel;
var
  VConnection: TFDConnection;
  VSources: TFbSchemaSources;
  VDatabase: string;
begin
  RequireFbConnectionSafe(pConnection);
  RequireFbDriver(pConnection);
  VConnection := OpenSourceConnection(pConnection, VDatabase);
  try
    VSources := OpenFbSchemaSources(VConnection);
    try
      Result := ReadSchemaModel(VSources, 'live', DatabaseOfConnection(pConnection));
    finally
      FreeFbSchemaSources(VSources);
    end;
  finally
    VConnection.Free;
  end;
end;

{ One line, not longer than a build log can bear; the JSON has the whole value. }
function OneLine(const pText: string): string;
begin
  Result := pText.Replace(#13#10, ' | ').Replace(#13, ' | ').Replace(#10, ' | ');
  if Length(Result) > MAX_TEXT_VALUE then
    Result := Result.Substring(0, MAX_TEXT_VALUE) + '...';
end;

function PartText(const pPart: TFrAgreementPart): TArray<string>;
var
  VItem: TFrDisagreement;
  VLine: string;
begin
  if pPart.Skipped then
  begin
    Result := [pPart.Name + ': skipped (--skip)'];
    Exit;
  end;
  case pPart.Agreement of
    agrClean: Result := [Format('%s: clean, %d %s compared', [pPart.Name, pPart.Compared, pPart.ComparedWhat])];
    agrDiffer: Result := [Format('%s: %d difference(s), %d %s compared', [pPart.Name, Length(pPart.Differences), pPart.Compared, pPart.ComparedWhat])];
  else
    Result := [Format('%s: COULD NOT CHECK, %d %s compared, %d difference(s) so far', [pPart.Name, pPart.Compared, pPart.ComparedWhat,
      Length(pPart.Differences)])];
  end;
  for VLine in pPart.Problems do
    Result := Result + ['  PROBLEM ' + OneLine(VLine)];
  for VItem in pPart.Differences do
    Result := Result + [Format('  DIFF %s %s: %s', [VItem.Code, VItem.Where, OneLine(VItem.Text)])];
  for VLine in pPart.Notes do
    Result := Result + ['  note ' + OneLine(VLine)];
end;

function RenderAgreementText(const pReport: TFrAgreementReport): TArray<string>;
var
  VPart: TFrAgreementPart;
  VSkipped: string;
  VNames: TArray<string>;
begin
  Result := [if pReport.Verb = VERB_COMPARE_DB then Format('repo compare-db: %s and %s', [pReport.Repository, pReport.Second])
    else 'repo check-all: ' + pReport.Repository];
  VNames := nil;
  if pReport.Problem <> '' then
    Result := Result + ['PROBLEM ' + pReport.Problem];
  for VPart in pReport.Parts do
  begin
    Result := Result + PartText(VPart);
    if VPart.Skipped then
      VNames := VNames + [VPart.Name];
  end;
  VSkipped := if VNames = nil then '' else ' (not looked at: ' + string.Join(', ', VNames) + ')';
  case pReport.Agreement of
    agrClean: Result := Result + ['result: clean' + VSkipped];
    agrDiffer: Result := Result + ['result: DIFFERENCES' + VSkipped];
  else
    Result := Result + ['result: COULD NOT CHECK' + VSkipped];
  end;
end;

function StringsJson(const pLines: TArray<string>): TJSONArray;
var
  VLine: string;
begin
  Result := TJSONArray.Create;
  for VLine in pLines do
    Result.Add(VLine);
end;

function PartJson(const pPart: TFrAgreementPart): TJSONObject;
var
  VList: TJSONArray;
  VItem: TFrDisagreement;
  VRow: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('part', pPart.Name);
  Result.AddPair('result', AgreementWord(pPart.Agreement));
  Result.AddPair('compared', TJSONNumber.Create(pPart.Compared));
  Result.AddPair('compared_what', pPart.ComparedWhat);
  VList := TJSONArray.Create;
  Result.AddPair('differences', VList);
  for VItem in pPart.Differences do
  begin
    VRow := TJSONObject.Create;
    VList.AddElement(VRow);
    VRow.AddPair('code', VItem.Code);
    VRow.AddPair('where', VItem.Where);
    VRow.AddPair('text', VItem.Text);
  end;
  Result.AddPair('problems', StringsJson(pPart.Problems));
  Result.AddPair('notes', StringsJson(pPart.Notes));
end;

function RenderAgreementJson(const pReport: TFrAgreementReport): string;
var
  VRoot: TJSONObject;
  VParts: TJSONArray;
  VPart: TFrAgreementPart;
begin
  VRoot := TJSONObject.Create;
  try
    if pReport.Verb = VERB_COMPARE_DB then
    begin
      VRoot.AddPair('schema', 'repo-compare-db/1');
      VRoot.AddPair('first', pReport.Repository);
      VRoot.AddPair('second', pReport.Second);
    end
    else
    begin
      VRoot.AddPair('schema', 'repo-check-all/1');
      VRoot.AddPair('repository', pReport.Repository);
    end;
    VRoot.AddPair('result', AgreementWord(pReport.Agreement));
    VRoot.AddPair('exit_code', TJSONNumber.Create(pReport.ExitCode));
    VRoot.AddPair('problem', pReport.Problem);
    VParts := TJSONArray.Create;
    VRoot.AddPair('parts', VParts);
    for VPart in pReport.Parts do
      VParts.AddElement(PartJson(VPart));
    Result := VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

end.
