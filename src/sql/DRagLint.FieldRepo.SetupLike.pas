unit DRagLint.FieldRepo.SetupLike;

{ drag-lint 2.14 -- lane LIKETHAT314: `repo setup-like`, "set up this dataset and its grid like that one": the persistent
  fields, captions, formats, event code, code of the calculated fields and grid columns of one dataset for another dataset
  on the same table, as ONE plan.

  2.20: a dataset may name no table, as most memory tables. Then the user names it, or the field names are the match: such a
  plan is made under the name of no table, and none of its changes is ticked.

  Nothing is planned here that another command plans already. The source form is read into a private copy of the repository
  (DfmReadPlan, GridReadPlan); what the repository says about these fields from other forms is cleared there first, so that the
  source form alone decides. Then the target is written in steps on private copies of its two files: fields and properties
  (DfmWritePlan), grid columns (GridWrite), events and calculated fields (EventSync, with the order of CalcPlace), events of
  grid columns and views (EventGen), order. Each step sees what the step before wrote. The difference between the private
  copies and the real files is what Apply writes: both files or none.

  A selection is applied by running the steps again with exactly the chosen changes. A chosen change that is not possible
  without one that was left out ends the run; nothing is written then.

  The repository itself is never written. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.ChangeSet,
  DRagLint.FieldRepo.DfmRead,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.DfmWritePlan,
  DRagLint.FieldRepo.GridCopy,
  DRagLint.FieldRepo.GridRead;

const
  /// <summary>As a view name: the grid is no part of the run.</summary>
  FSL_NO_VIEW = 'none';

type
  /// <summary>Why one dataset cannot be set up like the other, or why a selection cannot be applied. Nothing was written.</summary>
  EFslRefused = class(Exception);

  /// <summary>What a change of the plan is about.</summary>
  TFslPart = (
    /// <summary>A new persistent field.</summary>
    fspField,
    /// <summary>A property of a field the target has already.</summary>
    fspProperty,
    /// <summary>A new grid column.</summary>
    fspColumn,
    /// <summary>A property of a grid column the target has already.</summary>
    fspColumnProperty,
    /// <summary>A handler of a field, of the dataset, or OnCalcFields.</summary>
    fspEvent,
    /// <summary>A handler of a grid column or of the grid view.</summary>
    fspGridEvent,
    /// <summary>The order of the fields or columns.</summary>
    fspOrder);

  /// <summary>One change of the plan.</summary>
  TFslRow = record
    /// <summary>Id, text and state, as in every change set.</summary>
    Change: TFrChange;
    Part: TFslPart;
    /// <summary>Names the change in every run over the same files, whatever its id is there.</summary>
    Key: string;
    /// <summary>What a person should know before choosing it; '' = nothing.</summary>
    Note: string;
    /// <summary>Ids of the changes that must be chosen with it.</summary>
    Requires: TArray<Integer>;
  end;

  /// <summary>One side of the run.</summary>
  TFslPlace = record
    /// <summary>The .dfm file; its unit is the .pas beside it.</summary>
    FileName: string;
    /// <summary>Name of the dataset component.</summary>
    Dataset: string;
    /// <summary>Name of the grid view; '' = the only one that shows the dataset; FSL_NO_VIEW = leave the grid alone.</summary>
    View: string;
  end;

  /// <summary>A table the user names for a dataset (2.20).</summary>
  TFslNamedTable = record
    /// <summary>Name of the dataset component, of the source or of the target.</summary>
    Dataset: string;
    /// <summary>The table whose rows it holds.</summary>
    TableName: string;
  end;

  /// <summary>What says that the two datasets hold the same rows (2.20).</summary>
  TFslBasis = (
    /// <summary>Both forms state one table, themselves or through a link that the code makes.</summary>
    fsbTable,
    /// <summary>One table, named by the user for at least one dataset.</summary>
    fsbNamed,
    /// <summary>The field names alone.</summary>
    fsbFieldNames);

  /// <summary>How the two datasets were matched (2.20).</summary>
  TFslMatch = record
    Basis: TFslBasis;
    /// <summary>One line for the user, with the table or with how many field names of how many.</summary>
    Text: string;
    /// <summary>Number of field names both datasets have.</summary>
    Common: Integer;
  end;

  /// <summary>What to do.</summary>
  TFslOptions = record
    /// <summary>The field repository; '' = none, the source form alone is enough. It is only read.</summary>
    RepoPath: string;
    /// <summary>The dataset to be like.</summary>
    Source: TFslPlace;
    /// <summary>The dataset to set up. Without a name the one that fits the source best is taken (2.20).</summary>
    Target: TFslPlace;
    /// <summary>2.20: the tables the user names for datasets whose form names none.</summary>
    Tables: TArray<TFslNamedTable>;
    /// <summary>The BDE policy of the target form, and in Charset the character set of the connection of the dataset to set up;
    /// '' = as the forms state it.</summary>
    Bde: TDfmwBdeRules;
    /// <summary>2.19: asked for the units that declare a name (unit names with commas between them); nil = nobody knows.</summary>
    UnitsOf: TFunc<string, string>;
  end;

  /// <summary>One planned run. It keeps private copies in the temp folder until it is freed.</summary>
  /// <remarks>Not thread-safe. Nothing outside the temp folder is written before Apply.</remarks>
  TSetupLike = class  // dl:ok high-response@4fee, god-class@4fee -- REVIEWED 2026-12-30 LIKETHAT314: one run over the read, write, grid and event planners; it calls each once
  strict private
  type
    { What of the source grid view the target gets. }
    TSourceGrid = record
      Form: TFrGridReadForm;
      View: TFrGridReadView;
    end;
  strict private
    FOptions: TFslOptions;
    FFolder: string;      // the private folder
    FRepo: string;        // the private repository
    FWork: string;        // the private copy of the target DFM; its unit is beside it
    FTable: string;
    FMatch: TFslMatch;
    FSource: TDfmrDataset;
    FTarget: TDfmrDataset;
    FGrid: TSourceGrid;
    FTargetView: TFrGridReadView;
    FHasGrid: Boolean;
    FOldDfm, FOldPas: TBytes;
    FRows: TList<TFslRow>;
    FNotes: TArray<string>;
    FChosen: TDictionary<string, Boolean>; // nil = the default of each change
    FPlanId: string;
    FBackups: TArray<string>;
    procedure Note(const pText: string);
    function TargetPas: string;
    procedure CheckFiles;
    procedure CheckTarget;
    procedure MatchDatasets;
    procedure MatchByNames;
    procedure FindTarget(pRepo: TFDConnection);
    procedure StateTables(const pFiles: array of string);
    procedure CopyTarget;
    procedure CopyRepository;
    procedure ReadSource;
    procedure ClearStated(pRepo: TFDConnection);
    procedure ReadGrid(pRepo: TFDConnection);
    procedure FindViews;
    procedure NoteLeftOut;
    procedure NoteKept;
    procedure ResetWork;
    procedure RunSteps;
    function WorkForm: TGridCopyForm;
    function Add(const pChange: TFrChange; pPart: TFslPart; const pKey, pNote: string): Boolean;
    function InsertOf(pPart: TFslPart; const pTarget: string): Integer;
    procedure Require(pId: Integer);
    procedure RequireNames(const pNames: TArray<string>);
    function SourceIndex(const pField: string): Integer;
    procedure StepFields;
    function FieldItems(const pPlan: TDfmwPlan): TArray<Integer>;
    function IsHiddenInSource(const pItem: TDfmwItem): Boolean;
    procedure NoteTextDoubt(const pPlan: TDfmwPlan);
    function IsClassOfConnection(const pClass: string): Boolean;
    procedure TakeSourceClass(var pPlan: TDfmwPlan; pItem: Integer);
    procedure StepColumns;
    procedure AddLeftOutEditors(const pRequest: TGridWriteRequest; const pAdded: TArray<string>);
    procedure RenameStored(pRepo: TFDConnection);
    procedure StepEvents;
    procedure StepGridEvents;
    procedure StepOrder;
    procedure MarkEmptyCalc;
    procedure UntickDependants;
    procedure OrderChildren(const pParent, pWhat: string; const pWanted: TArray<string>; pChecked: Boolean);
    procedure MakePlanId;
    function Outputs: TArray<TDfmwOutput>;
    function CheckedChoice(const pChosen: TArray<TFrChange>): TDictionary<string, Boolean>;
  public
    /// <summary>Plans a run.</summary>
    /// <param name="pOptions">The two datasets, the repository and the policy.</param>
    /// <exception cref="EFslRefused">It is not clear what is meant, or the two datasets do not fit; the message says why.</exception>
    /// <exception cref="EDfmWriteError">The target form or its unit is one the writers refuse.</exception>
    /// <exception cref="EDfmReadError">A form cannot be read.</exception>
    constructor Create(const pOptions: TFslOptions);
    /// <summary>Deletes the private copies.</summary>
    destructor Destroy; override;
    /// <summary>The changes in plan order.</summary>
    /// <returns>Fields, columns, events, grid events, order.</returns>
    function Rows: TArray<TFslRow>;
    /// <summary>The changes as a change set, for a --select file.</summary>
    /// <returns>Direction repo-to-dfm; the ids of Rows.</returns>
    function ChangeSet: TFrChangeSet;
    /// <summary>Writes the form and its unit, both or none, with a backup beside each, and the file Undo reads.</summary>
    /// <param name="pChosen">Changes of ChangeSet.</param>
    /// <returns>The written files; nil = the choice changes nothing.</returns>
    /// <exception cref="EFslRefused">A chosen change is blocked, or is not possible without one that was not chosen.</exception>
    /// <exception cref="EDfmWriteError">A file was changed since the plan or cannot be written; both have their old bytes.</exception>
    function Apply(const pChosen: TArray<TFrChange>): TArray<string>;
    /// <summary>Facts to look at that belong to no change: what is not taken over and why.</summary>
    property Notes: TArray<string> read FNotes;
    /// <summary>The table both datasets are on; '' = the field names alone are the match.</summary>
    /// <returns>Name of the table.</returns>
    function Table: string;
    /// <summary>What the match of the two datasets rests on (2.20).</summary>
    property Match: TFslMatch read FMatch;
    /// <summary>The two places with the names of the views that were found; '' = no grid is part of the run.</summary>
    property Options: TFslOptions read FOptions;
    /// <summary>Hash of everything the plan was made from: two plans with one id mean the same by every id.</summary>
    property PlanId: string read FPlanId;
    /// <summary>The backups of the last Apply, in the order of the files it returned.</summary>
    property Backups: TArray<string> read FBackups;
  end;

  /// <summary>One dataset of a form, to choose from.</summary>
  TFslDataset = record
    /// <summary>Component name.</summary>
    Name: string;
    /// <summary>Class, e.g. TFDQuery.</summary>
    DatasetClass: string;
    /// <summary>Number of its persistent fields.</summary>
    FieldCount: Integer;
    /// <summary>The grid views of the form that show it.</summary>
    Views: TArray<string>;
    /// <summary>The table it is on, by its form or by a link the code makes; '' = not known, or more than one (2.20).</summary>
    TableName: string;
    /// <summary>The field names of its persistent fields (2.20).</summary>
    FieldNames: TArray<string>;
  end;

/// <summary>The datasets of a form with the grids that show them.</summary>
/// <param name="pForm">The .dfm file; it is only read.</param>
/// <returns>In the order of the form.</returns>
/// <exception cref="EDfmReadError">The form cannot be read.</exception>
function SetupLikeDatasets(const pForm: string): TArray<TFslDataset>;

/// <summary>The word for a part, in the text and in the JSON.</summary>
/// <param name="pPart">The part.</param>
/// <returns>field, property, column, column-property, event, grid-event or order.</returns>
function FslPartName(pPart: TFslPart): string;

/// <summary>The word for a basis in the JSON.</summary>
/// <param name="pBasis">The basis.</param>
/// <returns>table, named or field-names.</returns>
function FslBasisName(pBasis: TFslBasis): string;

/// <summary>The file with which the last Apply on a form is taken back.</summary>
/// <param name="pForm">The .dfm file of the target.</param>
/// <returns>A path beside the form.</returns>
function SetupLikeJournal(const pForm: string): string;

/// <summary>Gives the form and its unit the bytes they had before the last Apply; both or none.</summary>
/// <param name="pForm">The .dfm file of the target.</param>
/// <param name="pDryRun">True = all checks, nothing is written.</param>
/// <returns>The files.</returns>
/// <exception cref="EFslRefused">There is no such run, a backup is missing, a file was changed since, or the file it reads was copied here and the
/// run also changed a file of another folder.</exception>
function UndoSetupLike(const pForm: string; pDryRun: Boolean = False): TArray<string>;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.Hash,
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.ConnCharset,
  DRagLint.FieldRepo.Migrate,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.DfmReadCalc,
  DRagLint.FieldRepo.DfmReadInherit,
  DRagLint.FieldRepo.DfmReadPlan,
  DRagLint.FieldRepo.EventGen,
  DRagLint.FieldRepo.EventSide, // dl:unit DRagLint.FieldRepo.EventSide accepted -- the sides belong to the event sides
  DRagLint.FieldRepo.EventSync,
  DRagLint.FieldRepo.GridColumnEvents,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridReadPlan,
  DRagLint.FieldRepo.GridViewEventRead,
  DRagLint.FieldRepo.GridViewEvents,
  DRagLint.FieldRepo.GridWrite,
  DRagLint.FieldRepo.GridWrite.Untangle,
  DRagLint.FieldRepo.Handlers,
  DRagLint.FieldRepo.Kinds,
  DRagLint.Sql.WideBind,
  DRagLint.Refactor.UndoJournal;

const
  EXT_PAS = '.pas';
  EXT_DFM = '.dfm';
  KIND_OBJECT = 'object';
  PLAN_ID_LENGTH = 16; // hex digits
  JOURNAL_SCHEMA = 'repo-setup-like-undo/1';
  JOURNAL_EXTENSION = '.setup-like-undo.json';
  KEY_BREAK = '|';
  CLASS_WIDE_STRING = 'TWideStringField';
  LINE_FEED = 10;
  BLANK = 32;
  SOURCE_CAPTION = 'DL_GRID_COLUMNS.CAPTION';
  SOURCE_WIDTH = 'DL_GRID_COLUMNS.WIDTH';
  PART_NAMES: array[TFslPart] of string = ('field', 'property', 'column', 'column-property', 'event', 'grid-event', 'order');
  { what read-grid stores of a column; a name with a dot at its end stands for all below it }
  READ_COLUMN_PROPS: array[0..7] of string = ('Caption', 'DataBinding.FieldName', 'Width', 'PropertiesClassName', 'Properties.', 'Position.',
    'LayoutItem', 'DataBinding.');
  PARAMS_DATASET = 'DataSet: TDataSet';
  BASIS_NAMES: array[TFslBasis] of string = ('table', 'named', 'field-names');
  { stands for the table while a plan rests on field names; it is in the private copies only }
  TABLE_OF_NAMES = 'FIELD_NAMES_ONLY';
  SQL_STORED_CODE = 'SELECT "FIELD_NAME", "%0:s" FROM "DL_FIELDS_INFO" WHERE UPPER("TABLE_NAME") = UPPER(:T) AND COALESCE("%0:s", '''') <> ''''';
  SQL_NEW_CODE = 'UPDATE "DL_FIELDS_INFO" SET "%s" = :C WHERE UPPER("TABLE_NAME") = UPPER(:T) AND "FIELD_NAME" = :F';
  SQL_STORED_DATASET_CODE = 'SELECT "EVENT_NAME", "EVENT_CODE" FROM "DL_DATASET_EVENTS" WHERE UPPER("OWNER_NAME") = UPPER(:T)';
  SQL_NEW_DATASET_CODE = 'UPDATE "DL_DATASET_EVENTS" SET "EVENT_CODE" = :C WHERE UPPER("OWNER_NAME") = UPPER(:T) AND "EVENT_NAME" = :E';
  PROP_VISIBLE = 'VISIBLE';
  EVENT_CALC_FIELDS = 'OnCalcFields';
  KIND_CALCULATED = 'FieldKind = fkCalculated';
  WHY_EMPTY = 'the field stays empty: change %d, the OnCalcFields of %s that computes it, is %s';
  PROP_READ_ONLY = 'Options.Editing'; // written for a calculated field
  { the columns of DL_FIELDS_INFO that hold what a form says about a field, and the value that says nothing }
  SQL_CLEAR = 'UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = NULL, "DISPLAY_FORMAT" = NULL, "EDIT_FORMAT" = NULL, "ALIGNMENT" = NULL, ' +
    '"DISPLAY_WIDTH" = 0, "VISIBLE" = 1, "FIELD_PROPS" = NULL WHERE UPPER("TABLE_NAME") = UPPER(:T)';
  SQL_CLEAR_PROVENANCE = 'DELETE FROM "DL_FIELD_PROVENANCE" WHERE UPPER("TABLE_NAME") = UPPER(:T)';

function FslPartName(pPart: TFslPart): string;
begin
  Result := PART_NAMES[pPart];
end;

function FslBasisName(pBasis: TFslBasis): string;
begin
  Result := BASIS_NAMES[pBasis];
end;

{ The names of the persistent fields of a dataset. }
function FieldNamesOf(const pDataset: TDfmrDataset): TArray<string>;
var
  VField: TDfmrField;
begin
  Result := nil;
  for VField in pDataset.Fields do
    Result := Result + [VField.FieldName];
end;

{ The report of read-dfm about the datasets of a form, made with an empty repository; pDataset = '' means all. }
function DatasetReports(const pForm, pDataset: string): TArray<TDfmrDatasetReport>;
var
  VFile: string;
  VRepo: TFDConnection;
begin
  VFile := TPath.Combine(TPath.GetTempPath, 'dl-list-' + TGuid.NewGuid.ToString.Trim(['{', '}']) + '.dlrepo');
  CreateRepository(VFile);
  try
    VRepo := OpenRepository(VFile, True);
    try
      Result := PlanDfmRead(VRepo, [pForm], pDataset).Datasets;
    finally
      VRepo.Free;
    end;
  finally
    TFile.Delete(VFile);
  end;
end;

{ The one table of a dataset; '' = its form names none, or several. }
function OwnTable(const pReport: TDfmrDatasetReport): string;
begin
  Result := if (pReport.Home <> '') or (pReport.JoinTables <> nil) then '' else pReport.TableName;
end;

function SetupLikeDatasets(const pForm: string): TArray<TFslDataset>;
var
  VDataset: TDfmrDataset;
  VReport: TDfmrDatasetReport;
  VReports: TArray<TDfmrDatasetReport>;
  VOne: TFslDataset;
  VView: TFrGridReadView;
  VViews: TArray<TFrGridReadView>;
  VIsBinary: Boolean;
begin
  Result := nil;
  VViews := ReadGridForm(DfmTextBytes(pForm, VIsBinary), pForm, '').Views;
  VReports := DatasetReports(pForm, '');
  for VDataset in LoadDfmForm(pForm).Datasets do
  begin
    VOne.Name := VDataset.Name;
    VOne.DatasetClass := VDataset.DatasetClass;
    VOne.FieldCount := Length(VDataset.Fields);
    VOne.FieldNames := FieldNamesOf(VDataset);
    VOne.TableName := '';
    for VReport in VReports do
      if SameText(VReport.Dataset, VDataset.Name) then
        VOne.TableName := OwnTable(VReport);
    VOne.Views := nil;
    for VView in VViews do
      if SameText(VView.Dataset, VDataset.Name) then
        VOne.Views := VOne.Views + [VView.ViewName];
    Result := Result + [VOne];
  end;
end;

function SetupLikeJournal(const pForm: string): string;
begin
  Result := ExpandFileName(pForm) + JOURNAL_EXTENSION;
end;

function UndoSetupLike(const pForm: string; pDryRun: Boolean): TArray<string>;
begin
  try
    Result := UndoFromJournal(SetupLikeJournal(pForm), JOURNAL_SCHEMA, ubBeside, pDryRun);
  except
    on E: EUndoJournal do
      Exception.RaiseOuterException(EFslRefused.Create(E.Message));
  end;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((pA = nil) or CompareMem(Pointer(pA), Pointer(pB), Length(pA)));
end;

{ The component a change is about: the last word of `FILE.dfm COMPONENT`. }
function ComponentOf(const pTarget: string): string;
begin
  Result := pTarget.Substring(pTarget.LastIndexOf(' ') + 1);
end;

function IndexOfName(const pName: string; const pNames: TArray<string>): Integer;
begin
  Result := IndexText(pName, pNames);
end;

{ `Precision = 15` -> Precision, for every property of FIELD_PROPS. }
function PropNamesOf(const pProps: string): TArray<string>;
var
  VGroup: string;
begin
  Result := nil;
  for VGroup in FrFieldPropGroups(pProps) do
    Result := Result + [Trim(VGroup.Split(['='])[0])];
end;

procedure Refuse(const pText: string; const pArgs: array of const);
begin
  raise EFslRefused.CreateFmt(pText, pArgs);
end;

{ The bytes of a step into the private copies. }
procedure Save(const pOutputs: TArray<TDfmwOutput>);
var
  VOutput: TDfmwOutput;
begin
  for VOutput in pOutputs do
    TFile.WriteAllBytes(VOutput.FileName, VOutput.NewBytes);
end;

{ TSetupLike }

constructor TSetupLike.Create(const pOptions: TFslOptions);
begin
  inherited Create;
  FRows := TList<TFslRow>.Create;
  FOptions := pOptions;
  FOptions.Source.FileName := ExpandFileName(FOptions.Source.FileName);
  FOptions.Target.FileName := ExpandFileName(FOptions.Target.FileName);
  CheckFiles;
  FFolder := TPath.Combine(TPath.GetTempPath, 'dl-like-' + TGuid.NewGuid.ToString.Trim(['{', '}']));
  CreateFolderIfMissing(FFolder);
  CopyRepository;
  MatchDatasets;
  { asked here: a data module in another folder has no copy beside the working copy }
  if FOptions.Bde.Charset = '' then
    FOptions.Bde.Charset := NewConnCharsetFinder('').Find(LoadDfmForm(FOptions.Target.FileName), FTarget.Name).Name;
  CopyTarget;
  StateTables([FOptions.Source.FileName, FOptions.Target.FileName, FWork]);
  FindViews;
  ReadSource;
  RunSteps;
  MarkEmptyCalc;
  UntickDependants;
  NoteLeftOut;
  NoteKept;
  MakePlanId;
end;

destructor TSetupLike.Destroy;
begin
  ForgetDfmTables;
  FChosen.Free;
  FRows.Free;
  if (FFolder <> '') and TDirectory.Exists(FFolder) then
    TDirectory.Delete(FFolder, True);
  inherited;
end;

procedure TSetupLike.Note(const pText: string);
begin
  if (FChosen = nil) and (IndexOfName(pText, FNotes) < 0) then
    FNotes := FNotes + [pText];
end;

function TSetupLike.TargetPas: string;
begin
  Result := ChangeFileExt(FOptions.Target.FileName, EXT_PAS);
end;

{ The dataset of a form; refused when the form does not have it. }
function DatasetOf(const pPlace: TFslPlace): TDfmrDataset;
var
  VDataset: TDfmrDataset;
begin
  for VDataset in LoadDfmForm(pPlace.FileName).Datasets do
    if SameText(VDataset.Name, pPlace.Dataset) then
      Exit(VDataset);
  raise EFslRefused.CreateFmt('%s has no dataset %s', [ExtractFileName(pPlace.FileName), pPlace.Dataset]);
end;

procedure TSetupLike.CheckFiles;
var
  VFile: string;
  VIsBinary: Boolean;
begin
  for VFile in [FOptions.Source.FileName, FOptions.Target.FileName, TargetPas] do
    if not TFile.Exists(VFile) then
      Refuse('the file does not exist: %s', [VFile]);
  if SameText(FOptions.Source.FileName, FOptions.Target.FileName) and SameText(FOptions.Source.Dataset, FOptions.Target.Dataset) then
    Refuse('source and target are the same dataset: %s of %s', [FOptions.Source.Dataset, ExtractFileName(FOptions.Source.FileName)]);
  DfmTextBytes(FOptions.Target.FileName, VIsBinary);
  if VIsBinary then
    Refuse('%s is a binary form file: save it as text first', [ExtractFileName(FOptions.Target.FileName)]);
  if not SameText(ReadDfmRootHead(FOptions.Target.FileName).Kind, KIND_OBJECT) then
    Refuse('%s is an inherited form or a frame in use: which fields and handlers its ancestor has is not clear from this file',
      [ExtractFileName(FOptions.Target.FileName)]);
  FSource := DatasetOf(FOptions.Source);
  if FOptions.Target.Dataset <> '' then
    CheckTarget;
  if FSource.Fields = nil then
    Refuse('%s of %s has no persistent fields: there is nothing to take over', [FSource.Name, ExtractFileName(FOptions.Source.FileName)]);
end;

procedure TSetupLike.CheckTarget;
begin
  FTarget := DatasetOf(FOptions.Target);
  if not SameText(FTarget.ObjKind, KIND_OBJECT) then
    Refuse('%s is inherited or in a frame: its fields belong to another form', [FTarget.Name]);
end;

{ The form and its unit, and the units it uses in its folder: a lookup may name a dataset of a data module. }
procedure TSetupLike.CopyTarget;
var
  VUnit, VFrom, VExt: string;
begin
  FOldDfm := TSourceFile.ReadAllBytes(FOptions.Target.FileName);
  FOldPas := TSourceFile.ReadAllBytes(TargetPas);
  for VUnit in UsedUnitsOf(TSourceFile.DecodeText(FOldPas, TargetPas)) do
  begin
    VFrom := TPath.Combine(ExtractFilePath(FOptions.Target.FileName), VUnit);
    if TFile.Exists(VFrom + EXT_DFM) and TFile.Exists(VFrom + EXT_PAS) then
      for VExt in [EXT_DFM, EXT_PAS] do
        TFile.WriteAllBytes(TPath.Combine(FFolder, VUnit + VExt), TSourceFile.ReadAllBytes(VFrom + VExt));
  end;
  FWork := TPath.Combine(FFolder, ExtractFileName(FOptions.Target.FileName));
  ResetWork;
end;

procedure TSetupLike.ResetWork;
begin
  TFile.WriteAllBytes(FWork, FOldDfm);
  TFile.WriteAllBytes(ChangeFileExt(FWork, EXT_PAS), FOldPas);
end;

procedure TSetupLike.CopyRepository;
begin
  FRepo := TPath.Combine(FFolder, 'like.dlrepo');
  if FOptions.RepoPath = '' then
    CreateRepository(FRepo)
  else
  begin
    TFile.WriteAllBytes(FRepo, TFile.ReadAllBytes(FOptions.RepoPath)); // not Copy: it may be read-only
    MigrateRepository(FRepo, True); // the user's file keeps its version
  end;
end;

{ ---- the grid views ---- }

{ The view of a place: the named one, or the only one that shows the dataset. False = there is none. }
function FindView(const pPlace: TFslPlace; const pFlag: string; out pForm: TFrGridReadForm; out pView: TFrGridReadView): Boolean;
var
  VIsBinary: Boolean;
  VView: TFrGridReadView;
  VNames: TArray<string>;
begin
  pView := Default(TFrGridReadView);
  pForm := ReadGridForm(DfmTextBytes(pPlace.FileName, VIsBinary), pPlace.FileName, pPlace.View);
  VNames := nil;
  for VView in pForm.Views do
    if SameText(VView.Dataset, pPlace.Dataset) then
    begin
      VNames := VNames + [VView.ViewName];
      pView := VView;
    end;
  Result := VNames <> nil;
  if (pPlace.View <> '') and not Result then
    raise EFslRefused.CreateFmt('%s of %s does not show %s', [pPlace.View, ExtractFileName(pPlace.FileName), pPlace.Dataset]);
  if Length(VNames) > 1 then
    raise EFslRefused.CreateFmt('%s is shown by %d grids of %s (%s): name one with %s, or leave the grid out with %4:s %5:s',
      [pPlace.Dataset, Length(VNames), ExtractFileName(pPlace.FileName), string.Join(', ', VNames), pFlag, FSL_NO_VIEW]);
end;

procedure TSetupLike.FindViews;
var
  VForm: TFrGridReadForm;
  VHasSource, VHasTarget, VIsBinary: Boolean;
begin
  FHasGrid := False;
  FGrid.Form := ReadGridForm(DfmTextBytes(FOptions.Source.FileName, VIsBinary), FOptions.Source.FileName, '');
  if SameText(FOptions.Source.View, FSL_NO_VIEW) or SameText(FOptions.Target.View, FSL_NO_VIEW) then
  begin
    FOptions.Source.View := '';
    FOptions.Target.View := '';
    Exit;
  end;
  VHasSource := FindView(FOptions.Source, '--view', FGrid.Form, FGrid.View);
  VHasTarget := FindView(FOptions.Target, '--to-view', VForm, FTargetView);
  if not (VHasSource and VHasTarget) then
  begin
    Note(Format('no grid columns: %s has no grid that shows %s', [ExtractFileName(if VHasSource then FOptions.Target.FileName else FOptions.Source.FileName),
      if VHasSource then FOptions.Target.Dataset else FOptions.Source.Dataset]));
    FGrid.View := Default(TFrGridReadView);
    FOptions.Source.View := '';
    FOptions.Target.View := '';
    Exit;
  end;
  if FGrid.View.ViewClass <> FTargetView.ViewClass then
    Refuse('%s is a %s and %s a %s: columns are taken over between grids of one kind only; leave the grid out with --view %s',
      [FGrid.View.ViewName, FrViewClassName(FGrid.View.ViewClass), FTargetView.ViewName, FrViewClassName(FTargetView.ViewClass), FSL_NO_VIEW]);
  if FGrid.View.Columns = nil then
  begin
    Note(Format('no grid columns: %s of %s has none', [FGrid.View.ViewName, ExtractFileName(FOptions.Source.FileName)]));
    FGrid.View := Default(TFrGridReadView);
    FOptions.Source.View := '';
    FOptions.Target.View := '';
    Exit;
  end;
  FOptions.Source.View := FGrid.View.ViewName;
  FOptions.Target.View := FTargetView.ViewName;
  FHasGrid := True;
end;

{ ---- reading the source ---- }

procedure TSetupLike.ClearStated(pRepo: TFDConnection);
begin
  ExecWide(pRepo, SQL_CLEAR, [FTable]);
  if RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_PROVENANCE then
    ExecWide(pRepo, SQL_CLEAR_PROVENANCE, [FTable]);
  SetRepoMeta(pRepo, REPO_META_VISIBLE_STATED, '1');
end;

{ ---- the match of the two datasets ---- }

type
  { What is known about the table of one side. }
  TSideTable = record
    TableName: string;
    How: string;  // what says so
    Why: string;  // no table: the sentence for the user
    IsNamed: Boolean;
  end;

{ The table of a dataset: as its form says, or as the user says when the form does not. Refused when the two differ, and when the form
  reads several tables and the user names none. }
function TableOf(pRepo: TFDConnection; const pPlace: TFslPlace; const pTables: TArray<TFslNamedTable>): TSideTable;
var
  VReport: TDfmrDatasetReport;
  VNamed: TFslNamedTable;
  VForm: string;
begin
  VForm := ExtractFileName(pPlace.FileName);
  Result := Default(TSideTable);
  for VNamed in pTables do
    if SameText(VNamed.Dataset, pPlace.Dataset) then
      Result.TableName := UpperCase(VNamed.TableName);
  VReport := PlanDfmRead(pRepo, [pPlace.FileName], pPlace.Dataset).Datasets[0];
  if OwnTable(VReport) <> '' then
  begin
    if (Result.TableName <> '') and not SameText(Result.TableName, VReport.TableName) then
      Refuse('%s of %s is on table %s, not on %s', [pPlace.Dataset, VForm, VReport.TableName, Result.TableName]);
    Result.TableName := VReport.TableName;
    Result.How := if VReport.Via = '' then 'as its form states' else 'by ' + VReport.Via;
    Exit;
  end;
  Result.IsNamed := Result.TableName <> '';
  if Result.IsNamed then
  begin
    Result.How := 'as named with --table';
    Exit;
  end;
  VReport := PlanDfmRead(pRepo, [pPlace.FileName], pPlace.Dataset).Datasets[0];
  if VReport.JoinTables <> nil then
    Refuse('%s of %s reads several tables (%s): which table a field belongs to is not clear in the other dataset',
      [pPlace.Dataset, VForm, string.Join(', ', VReport.JoinTables)]);
  Result.Why := if VReport.Home <> '' then Format('%s of %s names no table', [pPlace.Dataset, VForm])
    else Format('the table of %s of %s is not known: %s', [pPlace.Dataset, VForm, VReport.Unresolved]);
end;

{ Number of field names two datasets have both; pOther = how many of them have another class. }
function CommonFields(const pA, pB: TDfmrDataset; out pOther: Integer): Integer;
var
  VA, VB: TDfmrField;
begin
  Result := 0;
  pOther := 0;
  for VA in pA.Fields do
    for VB in pB.Fields do
      if SameText(VA.FieldName, VB.FieldName) then
      begin
        Inc(Result);
        if not SameText(VA.FieldClass, VB.FieldClass) then
          Inc(pOther);
        Break;
      end;
end;

{ The datasets of a form that have the most field names in common with one dataset, and of these the ones with the fewest other fields;
  pNames limits them to these names. }
function BestByNames(const pSource: TDfmrDataset; const pForm, pExcept: string; const pNames: TArray<string>; out pCommon: Integer): TArray<string>;
var
  VDataset: TDfmrDataset;
  VCommon, VOther, VExtra: Integer;
begin
  Result := nil;
  pCommon := 0;
  VExtra := 0;
  for VDataset in LoadDfmForm(pForm).Datasets do
  begin
    if SameText(VDataset.Name, pExcept) or not MatchText(VDataset.Name, pNames) then
      Continue;
    VCommon := CommonFields(pSource, VDataset, VOther);
    if (VCommon = 0) or (VCommon < pCommon) or ((VCommon = pCommon) and (Length(VDataset.Fields) - VCommon > VExtra)) then
      Continue;
    if (VCommon > pCommon) or (Length(VDataset.Fields) - VCommon < VExtra) then
      Result := nil;
    pCommon := VCommon;
    VExtra := Length(VDataset.Fields) - VCommon;
    Result := Result + [VDataset.Name];
  end;
end;

{ The datasets of a form on one table; pTable = '' means those that name none. }
function DatasetsOn(pRepo: TFDConnection; const pForm, pExcept, pTable: string): TArray<string>;
var
  VReport: TDfmrDatasetReport;
begin
  Result := nil;
  for VReport in PlanDfmRead(pRepo, [pForm], '').Datasets do
    if not SameText(VReport.Dataset, pExcept) and (VReport.JoinTables = nil) and SameText(OwnTable(VReport), pTable) then
      Result := Result + [VReport.Dataset];
end;

{ No target was named: the one dataset on the table of the source, or the one that fits best by field names. }
procedure TSetupLike.FindTarget(pRepo: TFDConnection);
var
  VTable, VForm, VExcept: string;
  VFound: TArray<string>;
  VCommon: Integer;
begin
  VForm := ExtractFileName(FOptions.Target.FileName);
  VExcept := if SameText(FOptions.Source.FileName, FOptions.Target.FileName) then FSource.Name else '';
  VTable := TableOf(pRepo, FOptions.Source, FOptions.Tables).TableName;
  if VTable <> '' then
  begin
    VFound := DatasetsOn(pRepo, FOptions.Target.FileName, VExcept, VTable);
    if VFound = nil then
      Refuse('no dataset of %s is on table %s: name one with --to-dataset', [VForm, VTable]);
    if Length(VFound) > 1 then
      Refuse('%s of %s are on table %s: name one with --to-dataset', [string.Join(' and ', VFound), VForm, VTable]);
  end
  else
  begin
    VFound := BestByNames(FSource, FOptions.Target.FileName, VExcept, DatasetsOn(pRepo, FOptions.Target.FileName, VExcept, ''), VCommon);
    if VCommon * 2 < Length(FSource.Fields) then
      Refuse('no dataset of %s without a table has half of the field names of %s%s: name one with --to-dataset', [VForm, FSource.Name,
        if VFound = nil then '' else Format(' (best: %s, %d of %d)', [string.Join(' and ', VFound), VCommon, Length(FSource.Fields)])]);
    if Length(VFound) > 1 then
      Refuse('%s of %s fit %s equally well (%d of %d field names): name one with --to-dataset', [string.Join(' and ', VFound), VForm,
        FSource.Name, VCommon, Length(FSource.Fields)]);
  end;
  FOptions.Target.Dataset := VFound[0];
  CheckTarget;
end;

{ Neither dataset names a table. }
procedure TSetupLike.MatchByNames;
var
  VOther, VBest: Integer;
  VRival: string;
  VRivals: TArray<string>;
  VDataset: TDfmrDataset;
begin
  if FTarget.Fields = nil then
    Refuse('%s of %s has no persistent fields, so its field names say nothing: name the table of both datasets with --table',
      [FTarget.Name, ExtractFileName(FOptions.Target.FileName)]);
  FMatch.Basis := fsbFieldNames;
  FMatch.Common := CommonFields(FSource, FTarget, VOther);
  if FMatch.Common = 0 then
    Refuse('neither dataset names a table, and no field name of %s is in %s', [FSource.Name, FTarget.Name]);
  FMatch.Text := Format('field names only: %d of the %d fields of %s are in %s, which has %d', [FMatch.Common, Length(FSource.Fields), FSource.Name,
    FTarget.Name, Length(FTarget.Fields)]);
  if VOther > 0 then
    FMatch.Text := FMatch.Text + Format('; %d of them %s another class', [VOther, if VOther = 1 then 'has' else 'have']);
  VRivals := nil;
  for VDataset in LoadDfmForm(FOptions.Target.FileName).Datasets do
    if not SameText(VDataset.Name, FTarget.Name) and
      not (SameText(VDataset.Name, FSource.Name) and SameText(FOptions.Source.FileName, FOptions.Target.FileName)) then
    begin
      VBest := CommonFields(FSource, VDataset, VOther);
      if (VBest > FMatch.Common) or ((VBest = FMatch.Common) and (Length(VDataset.Fields) <= Length(FTarget.Fields))) then
        VRivals := VRivals + [VDataset.Name];
    end;
  VRival := string.Join(' and ', VRivals);
  if VRival <> '' then
    FMatch.Text := FMatch.Text + '; ' + VRival + (if Length(VRivals) = 1 then ' fits' else ' fit') + ' as well';
  FTable := TABLE_OF_NAMES;
end;

{ Finds what the two datasets have to do with each other: a table, or field names. }
procedure TSetupLike.MatchDatasets;
var
  VRepo: TFDConnection;
  VFrom, VTo: TSideTable;
  VNamed: TFslNamedTable;
begin
  VRepo := OpenRepository(FRepo, True);
  try
    if FOptions.Target.Dataset = '' then
      FindTarget(VRepo);
    for VNamed in FOptions.Tables do
      if not MatchText(VNamed.Dataset, [FSource.Name, FTarget.Name]) then
        Refuse('--table names %s, which is no dataset of this run (%s, %s)', [VNamed.Dataset, FSource.Name, FTarget.Name]);
    VFrom := TableOf(VRepo, FOptions.Source, FOptions.Tables);
    VTo := TableOf(VRepo, FOptions.Target, FOptions.Tables);
  finally
    VRepo.Free;
  end;
  if (VFrom.TableName = '') and (VTo.TableName = '') then
  begin
    MatchByNames;
    Exit;
  end;
  if VFrom.TableName = '' then
    Refuse('%s; %s is on table %s: if %s holds rows of it, add --table %3:s=%2:s', [VFrom.Why, FTarget.Name, VTo.TableName, FSource.Name]);
  if VTo.TableName = '' then
    Refuse('%s; %s is on table %s: if %s holds rows of it, add --table %3:s=%2:s', [VTo.Why, FSource.Name, VFrom.TableName, FTarget.Name]);
  if not SameText(VFrom.TableName, VTo.TableName) then
    Refuse('%s is on table %s and %s on table %s', [FSource.Name, VFrom.TableName, FTarget.Name, VTo.TableName]);
  FTable := VFrom.TableName;
  FMatch.Basis := if VFrom.IsNamed or VTo.IsNamed then fsbNamed else fsbTable;
  var VOther: Integer;
  FMatch.Common := CommonFields(FSource, FTarget, VOther);
  FMatch.Text := Format('table %s: %s %s, %s %s', [FTable, FSource.Name, VFrom.How, FTarget.Name, VTo.How]);
end;

{ The planners read the table from the form: they are told it where the form does not have it. }
procedure TSetupLike.StateTables(const pFiles: array of string);
var
  VFile: string;
begin
  ForgetDfmTables;
  if FMatch.Basis = fsbTable then
    Exit;
  for VFile in pFiles do
  begin
    if SameText(VFile, FOptions.Source.FileName) then
      StateDfmTable(VFile, FSource.Name, FTable);
    if not SameText(VFile, FOptions.Source.FileName) or SameText(VFile, FOptions.Target.FileName) then
      StateDfmTable(VFile, FTarget.Name, FTable);
  end;
  if SameText(FOptions.Source.FileName, FOptions.Target.FileName) then
    StateDfmTable(FWork, FSource.Name, FTable);
end;

function TSetupLike.Table: string;
begin
  Result := if FMatch.Basis = fsbFieldNames then '' else FTable;
end;

procedure TSetupLike.ReadSource;
var
  VRepo: TFDConnection;
  VPlan: TDfmrPlan;
  VChange: TFrChange;
  VChosen: TArray<TFrChange>;
  VLine: string;
begin
  VRepo := OpenRepository(FRepo, False);
  try
    ClearStated(VRepo);
    VPlan := PlanDfmRead(VRepo, [FOptions.Source.FileName], FOptions.Source.Dataset);
    VChosen := nil;
    for VChange in VPlan.ChangeSet.Changes do
      if VChange.Checked and (VChange.Blocked = '') then
        VChosen := VChosen + [VChange]
      else if VChange.Op <> fcoDelete then
        Note(Format('source: %s %s is not taken over: %s', [VChange.Target, VChange.Prop,
          if VChange.Blocked <> '' then VChange.Blocked else 'it is not clear which value is meant']));
    if VChosen <> nil then
      ApplyDfmRead(VRepo, VPlan, VChosen);
    for VLine in VPlan.Warnings do
      Note('source: ' + VLine);
    if FHasGrid then
      ReadGrid(VRepo);
  finally
    VRepo.Free;
  end;
end;

procedure TSetupLike.ReadGrid(pRepo: TFDConnection);
var
  VRead: TDfmrPlan;
  VReport: TDfmrDatasetReport;
  VItem: TDfmrChangeItem;
  VPair: TFrDatasetTable;
  VTables: TArray<TFrDatasetTable>;
  VEvents: TArray<TFrLayoutEventChange>;
  VPlan: TFrGridReadPlan;
  VLine: string;
  VIsBinary: Boolean;
begin
  VRead := PlanDfmRead(pRepo, [FOptions.Source.FileName], '');
  VTables := nil;
  VEvents := nil;
  for VReport in VRead.Datasets do
  begin
    VPair.Dataset := VReport.Dataset;
    VPair.TableName := VReport.TableName;
    VTables := VTables + [VPair];
  end;
  for VItem in VRead.Items do
    if VItem.RowTable = REPO_TABLE_LAYOUT_EVENTS then
      VEvents := VEvents + [VItem.LayoutEvent];
  FGrid.Form := ReadGridForm(DfmTextBytes(FOptions.Source.FileName, VIsBinary), FOptions.Source.FileName, FOptions.Source.View);
  ReadViewEventCode(FGrid.Form, ChangeFileExt(FOptions.Source.FileName, EXT_PAS));
  VPlan := PlanGridRead(pRepo, FGrid.Form, VTables, VEvents);
  ApplyGridRead(pRepo, VPlan, GridReadDefaultChanges(VPlan));
  for VLine in VPlan.Warnings do
    Note('source: ' + VLine);
end;

{ Properties the source columns state that no command stores. }
procedure TSetupLike.NoteLeftOut;
var
  VDoc: TDfmDocument;
  VColumn: TFrGridColumnInfo;
  VProp: TDfmwProp;
  VKnown, VName: string;
  VNames: TArray<string>;
  VObject: Integer;
  VIsBinary, VIsRead: Boolean;
begin
  if not FHasGrid or (FGrid.View.ViewClass = fgvDBGrid) then
    Exit;
  VNames := nil;
  VDoc := TDfmDocument.Create(DfmTextBytes(FOptions.Source.FileName, VIsBinary), FOptions.Source.FileName);
  try
    for VColumn in FGrid.View.Columns do
    begin
      VObject := VDoc.FindObject(VColumn.Column.ColumnName, '');
      if VObject < 0 then
        Continue;
      for VProp in VDoc.Objects[VObject].Props do
      begin
        VIsRead := VProp.Name.Substring(VProp.Name.LastIndexOf('.') + 1).StartsWith('On');
        for VKnown in READ_COLUMN_PROPS do
          VIsRead := VIsRead or SameText(VKnown, VProp.Name) or (VKnown.EndsWith('.') and StartsText(VKnown, VProp.Name));
        VName := VColumn.Column.ColumnName + '.' + VProp.Name;
        if not VIsRead and not SameText(VProp.Name, PROP_READ_ONLY) then
          VNames := VNames + [VName];
      end;
    end;
  finally
    VDoc.Free;
  end;
  if VNames <> nil then
    Note('not taken over, set it by hand: ' + string.Join(', ', VNames));
end;

{ What a field of the target states and its counterpart does not: it stays. }
procedure TSetupLike.NoteKept;
var
  VOwn, VLike: TDfmrField;
  VPair: TDfmrPair;
  VName: string;
  VNames, VKept: TArray<string>;
begin
  VKept := nil;
  for VOwn in FTarget.Fields do
    for VLike in FSource.Fields do
    begin
      if not SameText(VOwn.FieldName, VLike.FieldName) then
        Continue;
      VNames := PropNamesOf(VLike.Props);
      for VPair in VLike.Stated do
        VNames := VNames + [VPair.Name];
      for VPair in VOwn.Stated do
        if IndexOfName(VPair.Name, VNames) < 0 then
          VKept := VKept + [VOwn.CompName + ' ' + VPair.Name];
      for VName in PropNamesOf(VOwn.Props) do
        if IndexOfName(VName, VNames) < 0 then
          VKept := VKept + [VOwn.CompName + ' ' + VName];
    end;
  if VKept <> nil then
    Note('the source does not state it, so it stays: ' + string.Join(', ', VKept));
end;

{ ---- the steps ---- }

procedure TSetupLike.RunSteps;
begin
  FRows.Clear;
  StepFields;
  if FHasGrid then
    StepColumns;
  StepEvents;
  if FHasGrid and (FGrid.View.ViewClass <> fgvDBGrid) then
    StepGridEvents;
  StepOrder;
end;

function TSetupLike.WorkForm: TGridCopyForm;
begin
  Result := Default(TGridCopyForm);
  Result.DfmFile := FWork;
  Result.DfmBytes := TSourceFile.ReadAllBytes(FWork);
  Result.UnitFile := ChangeFileExt(FWork, EXT_PAS);
  Result.UnitBytes := TSourceFile.ReadAllBytes(Result.UnitFile);
end;

{ Adds a change with the next id. True = this run carries it out. }
function TSetupLike.Add(const pChange: TFrChange; pPart: TFslPart; const pKey, pNote: string): Boolean;
var
  VRow: TFslRow;
begin
  VRow := Default(TFslRow);
  VRow.Change := pChange;
  VRow.Change.Id := FRows.Count + 1;
  VRow.Change.Checked := pChange.Checked and (pChange.Blocked = '');
  Result := VRow.Change.Checked; // what the steps behind this one see
  if FMatch.Basis = fsbFieldNames then
    VRow.Change.Checked := False; // that the datasets belong together is for the user to say
  VRow.Part := pPart;
  VRow.Key := LowerCase(PART_NAMES[pPart] + KEY_BREAK + pKey);
  VRow.Note := pNote;
  FRows.Add(VRow);
  if FChosen <> nil then
    Result := FChosen.ContainsKey(VRow.Key) and (VRow.Change.Blocked = '');
end;

{ Id of the change that brings a component; 0 = the target has it already. }
function TSetupLike.InsertOf(pPart: TFslPart; const pTarget: string): Integer;
var
  VRow: TFslRow;
begin
  Result := 0;
  for VRow in FRows do
    if (VRow.Part = pPart) and SameText(VRow.Change.Target, pTarget) then
      Exit(VRow.Change.Id);
end;

{ The last change needs change pId; 0 = nothing. What needs a blocked change is blocked with it. }
procedure TSetupLike.Require(pId: Integer);
var
  VRow: TFslRow;
begin
  VRow := FRows.Last;
  if (pId = 0) or (pId = VRow.Change.Id) or (TArray.IndexOf<Integer>(VRow.Requires, pId) >= 0) then
    Exit;
  VRow.Requires := VRow.Requires + [pId];
  if (FRows[pId - 1].Change.Blocked <> '') and (VRow.Change.Blocked = '') then
  begin
    VRow.Change.Blocked := Format('it needs change %d, which is blocked', [pId]);
    VRow.Change.Checked := False;
  end;
  FRows[FRows.Count - 1] := VRow;
end;

{ The last change needs the changes that bring the components its code names. }
procedure TSetupLike.RequireNames(const pNames: TArray<string>);
var
  VRow: TFslRow;
begin
  for VRow in FRows.ToArray do
    if (VRow.Part in [fspField, fspColumn]) and MatchText(ComponentOf(VRow.Change.Target), pNames) then
      Require(VRow.Change.Id);
end;

{ Place of a field in the source dataset, -1 = it has no such field. }
function TSetupLike.SourceIndex(const pField: string): Integer;
begin
  for Result := 0 to High(FSource.Fields) do
    if SameText(FSource.Fields[Result].FieldName, pField) then
      Exit;
  Result := -1;
end;

{ The field name of a planned block. }
function FieldNameOfBlock(const pBlock: TArray<string>): string;
const
  FRONT = 'FieldName = ';
var
  VLine: string;
begin
  Result := '';
  for VLine in pBlock do
    if Trim(VLine).StartsWith(FRONT) then
      Exit(DfmLiteralText(Trim(VLine).Substring(Length(FRONT))));
end;

{ Indexes of the changes about fields of the source: new fields in the order of the source, then the properties. Events have a
  step of their own, and nothing is ever deleted. }
function TSetupLike.FieldItems(const pPlan: TDfmwPlan): TArray<Integer>;
var
  VI, VPlace: Integer;
  VItem: TDfmwItem;
  VField: TDfmrField;
  VNew: TArray<Integer>;
begin
  Result := nil;
  SetLength(VNew, Length(FSource.Fields));
  for VPlace := 0 to High(VNew) do
    VNew[VPlace] := -1;
  for VI := 0 to High(pPlan.Items) do
  begin
    VItem := pPlan.Items[VI];
    if not SameText(VItem.Dataset, FTarget.Name) then
      Continue;
    if VItem.Action = dwaInsert then
    begin
      VPlace := SourceIndex(FieldNameOfBlock(VItem.Block));
      if VPlace >= 0 then
        VNew[VPlace] := VI;
    end
    else if VItem.Action in [dwaSet, dwaRemove, dwaKind] then
      for VField in FTarget.Fields do
        if SameText(VField.CompName, VItem.Component) and (SourceIndex(VField.FieldName) >= 0) then
          Result := Result + [VI];
  end;
  for VPlace := High(VNew) downto 0 do
    if VNew[VPlace] >= 0 then
      Result := [VNew[VPlace]] + Result;
end;

{ A new Visible that the source form states. write-dfm leaves hiding a field to the user, because a repository may be wrong about it;
  a form is not. }
function TSetupLike.IsHiddenInSource(const pItem: TDfmwItem): Boolean;
var
  VOwn: TDfmrField;
  VPair: TDfmrPair;
begin
  Result := False;
  if (pItem.Action = dwaSet) and SameText(pItem.PropName, PROP_VISIBLE) then
    for VOwn in FTarget.Fields do
      if SameText(VOwn.CompName, pItem.Component) then
        for VPair in FSource.Fields[SourceIndex(VOwn.FieldName)].Stated do
          Result := Result or SameText(VPair.Name, PROP_VISIBLE);
end;

{ True when a text class follows from the character set of the connection: TStringField with a narrow one, TWideStringField with any
  one the planner gives it for. TStringField with UTF8 or none can also mean that the character set of the column is not known. }
function TSetupLike.IsClassOfConnection(const pClass: string): Boolean;
begin
  Result := (FOptions.Bde.Charset <> '') and (SameText(pClass, CLASS_WIDE_STRING) or (ConnCharsetOf(FOptions.Bde.Charset).Kind = cckNarrow));
end;

{ The repository knows the kind of value, the source the exact class: a TSmallintField stays one. Only between datasets of one
  class, which give the same classes for the same column. }
procedure TSetupLike.TakeSourceClass(var pPlan: TDfmwPlan; pItem: Integer);
var
  VClass, VOld: string;
begin
  VOld := pPlan.Items[pItem].FieldClass;
  VClass := FSource.Fields[SourceIndex(FieldNameOfBlock(pPlan.Items[pItem].Block))].FieldClass;
  if SameText(VOld, VClass) then
    Exit;
  if IsStringClass(VOld) and IsStringClass(VClass) and IsClassOfConnection(VOld) then
  begin
    Note(Format('%s is a %s where the source has a %s: the connection has the character set %s', [pPlan.Items[pItem].Component, VOld, VClass,
      UpperCase(FOptions.Bde.Charset)]));
    Exit;
  end;
  if not SameText(FSource.DatasetClass, FTarget.DatasetClass) then
  begin
    Note(Format('%s is a %s where the source has a %s: the datasets are of different classes', [pPlan.Items[pItem].Component, VOld, VClass]));
    Exit;
  end;
  pPlan.Items[pItem].FieldClass := VClass;
  pPlan.Items[pItem].Block[0] := pPlan.Items[pItem].Block[0].Replace(': ' + VOld, ': ' + VClass);
  pPlan.ChangeSet.Changes[pItem].NewValue := VClass + pPlan.ChangeSet.Changes[pItem].NewValue.Substring(Length(VOld));
end;

{ One warning when a new text field has the class of the source although the target connection can ask for the other one. }
procedure TSetupLike.NoteTextDoubt(const pPlan: TDfmwPlan);
var
  VLine: string;
  VItem: TDfmwItem;
  VIsText, VIsDoubt: Boolean;
begin
  VIsText := False;
  for VItem in pPlan.Items do
    VIsText := VIsText or ((VItem.Action = dwaInsert) and IsStringClass(VItem.FieldClass));
  { without a repository the planner knows no column, so it cannot say this itself }
  VIsDoubt := (FOptions.RepoPath = '') and (FOptions.Bde.Charset <> '') and (ConnCharsetOf(FOptions.Bde.Charset).Kind <> cckNarrow);
  for VLine in pPlan.Warnings do
    VIsDoubt := VIsDoubt or VLine.StartsWith(DFMW_TEXT_DOUBT);
  if VIsText and VIsDoubt then
    Note('new text fields have the class of the source (TStringField or TWideStringField); a connection with another character set asks for the other one. '
      + (if FOptions.Bde.Charset = '' then 'The character set is not known: state it with --charset <name|none>, or as CharacterSet in the Params of the TFDConnection'
        else 'The character set of a column is not known: give --repo with a repository filled from the database or its script'));
end;

procedure TSetupLike.StepFields;
var
  VRepo: TFDConnection;
  VRules: TDfmwBdeRules;
  VPlan: TDfmwPlan;
  VField: TDfmrField;
  VNames: TArray<string>;
  VChosen: TArray<TFrChange>;
  VChange: TFrChange;
  VItem: TDfmwItem;
  VI, VNeeded: Integer;
  VPolicy: TFunc<string, TDfmwBdePolicy>;
  VTarget: string;
  VIsFirst: Boolean;
begin
  VRules := FOptions.Bde;
  VPolicy := FOptions.Bde.PolicyOf;
  VTarget := FOptions.Target.FileName;
  if Assigned(VPolicy) then
    VRules.PolicyOf :=
      function(pFile: string): TDfmwBdePolicy
      begin
        Result := VPolicy(VTarget); // the private copy has the policy of the form
      end;
  VNames := nil;
  for VField in FSource.Fields do
    VNames := VNames + [UpperCase(VField.FieldName)];
  VRepo := OpenRepository(FRepo, True);
  try
    VPlan := PlanDfmWriteWithRules(VRepo, [FWork], FTarget.Name, VNames, VRules);
  finally
    VRepo.Free;
  end;
  NoteTextDoubt(VPlan);
  VIsFirst := FTarget.Fields = nil;
  VChosen := nil;
  for VI in FieldItems(VPlan) do
  begin
    VItem := VPlan.Items[VI];
    if VItem.Action = dwaInsert then
      TakeSourceClass(VPlan, VI);
    VChange := VPlan.ChangeSet.Changes[VI];
    { the planner leaves the first fields of a dataset to the user: here they are what he asked for }
    VChange.Checked := VChange.Checked or (VItem.Action = dwaInsert) or IsHiddenInSource(VItem);
    if Add(VChange, if VItem.Action = dwaInsert then fspField else fspProperty, VItem.Component + KEY_BREAK + VChange.Prop, '') then
      VChosen := VChosen + [VPlan.ChangeSet.Changes[VI]];
  end;
  for VI := 0 to FRows.Count - 1 do
    for VItem in VPlan.Items do
      if (FRows[VI].Part = fspField) and SameText(VItem.Component, ComponentOf(FRows[VI].Change.Target)) and (VItem.Action = dwaInsert) then
        for VNeeded in VItem.Requires do
        begin
          var VRow := FRows[VI];
          VRow.Requires := VRow.Requires + [InsertOf(fspField, VPlan.ChangeSet.Changes[VNeeded - 1].Target)];
          FRows[VI] := VRow;
        end;
  if VIsFirst and (VChosen <> nil) then
    Note(FTarget.Name + ' has no persistent field yet. With the first one only persistent fields exist at run time: a column of its SQL that gets none is gone for code and controls');
  if VChosen <> nil then
    Save(RenderDfmWrite(VPlan, VChosen));
end;

{ `TcxGridDBColumn QTY (calculated)`, `TcxGridDBColumn (graphic NAME)`, `QTY` of a TDBGrid -> QTY, NAME, QTY. }
function FieldOfColumn(const pNewValue: string): string;
var
  VWords: TArray<string>;
begin
  VWords := pNewValue.Split([' ']);
  if (Length(VWords) > 1) and StartsText('T', VWords[0]) and not VWords[1].StartsWith('(') then
    Exit(VWords[1]);
  Result := if (Length(VWords) > 2) and VWords[1].StartsWith('(') then VWords[2].TrimRight([')']) else VWords[0];
end;

{ Remarks of write-grid and gen-events that say only that there is nothing to do. }
function IsNothingToDo(const pRemark: string): Boolean;
begin
  Result := pRemark.EndsWith(' already') or pRemark.EndsWith('its region is current') or pRemark.StartsWith('no column of ')
    or pRemark.StartsWith('the repository holds no ');
end;

{ What a new column shows besides its field: the change itself names only the field. }
function ColumnNote(const pRow: TGridWriteRow): string;
begin
  Result := if pRow.Caption = '' then '' else 'caption ' + QuotedStr(pRow.Caption);
  if pRow.Width > 0 then
    Result := Result + (if Result = '' then '' else ', ') + 'width ' + IntToStr(pRow.Width);
  if pRow.EditorClass <> '' then
    Result := Result + (if Result = '' then '' else ', ') + 'editor ' + pRow.EditorClass;
end;

procedure TSetupLike.StepColumns;
var
  VRepo: TFDConnection;
  VForm: TGridCopyForm;
  VRequest: TGridWriteRequest;
  VRow: TGridWriteRow;
  VPlan: TGridWritePlan;
  VProp: TGridWritePropRow;
  VColumn: TFrGridColumnInfo;
  VShown, VNote, VKey, VField: string;
  VAdded: TArray<string>; // the fields of the new columns
  VIds: TArray<Integer>;
  VI, VNeeded, VStart: Integer;
  VPart: TFslPart;
  VChange: TFrChange;
  VStarts: TDictionary<Integer, Integer>;
begin
  VForm := WorkForm;
  VRequest := Default(TGridWriteRequest);
  VRequest.View := FOptions.Target.View;
  VRequest.TableName := FTable;
  VRepo := OpenRepository(FRepo, True);
  try
    { the rows of the source view, in its order; the columns get names of the target view }
    for VRow in LoadGridWriteRows(VRepo, FGrid.Form.FormName, FOptions.Source.View, FTable) do
      if VRow.Stored then
      begin
        var VOne := VRow;
        VOne.ColumnName := '';
        if VOne.CaptionSource <> SOURCE_CAPTION then
          VOne.Caption := ''; // the column shows the caption of its field, as in the source
        if VOne.WidthSource <> SOURCE_WIDTH then
          VOne.Width := 0;
        VRequest.Rows := VRequest.Rows + [VOne];
      end;
    if FGrid.View.ViewClass in [fgvCxGridDBBandedTableView, fgvCxGridDBLayoutView] then
      VRequest.Containers := LoadGridWriteContainers(VRepo, FGrid.Form.FormName, FOptions.Source.View);
  finally
    VRepo.Free;
  end;
  for VColumn in FTargetView.Columns do
    for VRow in VRequest.Rows do
      if (VRow.FieldName <> '') and SameText(VRow.FieldName, VColumn.Column.FieldName) then
        VRequest.Columns := VRequest.Columns + [VRow.FieldName];
  VPlan := PlanGridWrite(VForm, VRequest);
  VIds := nil;
  VAdded := nil;
  VStarts := TDictionary<Integer, Integer>.Create;
  try
    for VI := 0 to High(VPlan.Changes) do
    begin
      VChange := VPlan.Changes[VI];
      VNote := VPlan.Notes[VI];
      VPart := if VChange.Op = fcoInsert then fspColumn else fspColumnProperty;
      VShown := VChange.NewValue;
      VField := FieldOfColumn(VShown);
      VKey := VField;
      for VProp in VPlan.PropRows do
        if VProp.Id = VChange.Id then
        begin
          VPart := fspColumnProperty;
          VKey := VProp.Column + KEY_BREAK + VProp.PropertyName;
          VChange.Checked := VProp.Blocked = ''; // write-grid leaves them to the user; here the source decides
        end;
      if VPart = fspColumnProperty then
        VField := ''
      else
        for VRow in VRequest.Rows do
          if SameText(VRow.FieldName, VField) and (VNote = '') then
            VNote := ColumnNote(VRow);
      if VPart = fspColumnProperty then
        VKey := if VKey = VField then VChange.Target + KEY_BREAK + VChange.Prop else VKey;
      if Add(VChange, VPart, VKey, VNote) then
      begin
        VIds := VIds + [VPlan.Changes[VI].Id];
        if VField <> '' then
          VAdded := VAdded + [VField];
      end;
      VStarts.Add(VPlan.Changes[VI].Id, FRows.Count);
      if VField <> '' then
        for var VNew in FRows.ToArray do
          if (VNew.Part = fspField) and VNew.Change.NewValue.Contains('FieldName = ' + QuotedStr(VField)) then
            Require(VNew.Change.Id);
      for VProp in VPlan.PropRows do
        if VProp.Id = VPlan.Changes[VI].Id then
          for VNeeded in VProp.Requires do
            if VStarts.TryGetValue(VNeeded, VStart) then
              Require(VStart);
    end;
  finally
    VStarts.Free;
  end;
  for VNote in VPlan.Remarks do
    if not IsNothingToDo(VNote) then
      Note(FOptions.Target.View + ': ' + VNote);
  if VIds = nil then
    Exit;
  Save(ApplyGridWrite(VPlan, VIds));
  AddLeftOutEditors(VRequest, VAdded);
end;

{ An editor that a new column cannot get (no item of the form uses it) is a blocked change in this run too, as it is in the next one. }
procedure TSetupLike.AddLeftOutEditors(const pRequest: TGridWriteRequest; const pAdded: TArray<string>);
var
  VRequest: TGridWriteRequest;
  VPlan: TGridWritePlan;
  VProp: TGridWritePropRow;
  VChange: TFrChange;
  VRow: TFslRow;
  VIds: TDictionary<Integer, Integer>; // id in the plan of the grid -> id of this run
  VNeeded, VId: Integer;
begin
  if pAdded = nil then
    Exit;
  VRequest := pRequest;
  VRequest.Columns := pAdded;
  VPlan := PlanGridWrite(WorkForm, VRequest);
  VIds := TDictionary<Integer, Integer>.Create;
  try
    for VProp in VPlan.PropRows do
      for VChange in VPlan.Changes do
        if (VChange.Id = VProp.Id) and (VProp.Blocked <> '') then
        begin
          Add(VChange, fspColumnProperty, VProp.Column + KEY_BREAK + VProp.PropertyName, '');
          VIds.Add(VProp.Id, FRows.Count);
          for VRow in FRows.ToArray do
            if (VRow.Part = fspColumn) and SameText(ComponentOf(VRow.Change.Target), VProp.Column) then
              Require(VRow.Change.Id);
          for VNeeded in VProp.Requires do
            if VIds.TryGetValue(VNeeded, VId) then
              Require(VId);
        end;
  finally
    VIds.Free;
  end;
end;

{ ---- the code of the events ---- }

{ The text of a unit; '' = there is none. }
function UnitText(const pFile: string): string;
begin
  Result := if TFile.Exists(pFile) then TEncoding.UTF8.GetString(EnsureUtf8Bytes(TSourceFile.ReadAllBytes(pFile), pFile)) else '';
end;

type
  { Event code with the names of the target. }
  TTakenCode = record
    Code: string;
    Names: TArray<string>; // names of components and of the source unit it uses, renamed ones under their new name
    Why: string;           // a name without a counterpart: the code cannot be taken over; '' = it can
  end;

  { What the names of the source are called in the target: dataset, its fields, grid view, its columns and the form class. }
  TSourceNames = class
  strict private
    FNew, FWhy: TDictionary<string, string>;
    FDeclared: TArray<string>;
    FFormName, FFormClass: string;
    FView: TFrGridReadView;
    procedure MapFields(const pFrom, pTo: TFslPlace);
    procedure MapColumn(const pColumn: TFrGridColumnInfo);
  public
    constructor Create(const pSource: TFrGridReadForm; const pView: TFrGridReadView; const pFrom, pTo: TFslPlace);
    destructor Destroy; override;
    function Take(const pCode, pParams: string): TTakenCode;
    function FieldOfTarget(const pComponent: string): string;
  end;

{ pTo.FileName is the work copy: the columns and fields this run adds are in it. }
constructor TSourceNames.Create(const pSource: TFrGridReadForm; const pView: TFrGridReadView; const pFrom, pTo: TFslPlace);
var
  VUnit: TDfmrUnit;
  VTarget: TFrGridReadForm;
  VColumn: TFrGridColumnInfo;
  VIsBinary: Boolean;
begin
  inherited Create;
  FNew := TDictionary<string, string>.Create;
  FWhy := TDictionary<string, string>.Create;
  FFormName := pSource.FormName;
  FFormClass := pSource.FormClass;
  VUnit := TDfmrUnit.CreateFromText(UnitText(ChangeFileExt(pFrom.FileName, EXT_PAS)), pFrom.FileName);
  try
    FDeclared := FormDeclaredNames(VUnit, FFormClass, pSource.Components);
  finally
    VUnit.Free;
  end;
  if pView.ViewName = '' then
    VTarget := ReadGridForm(DfmTextBytes(pTo.FileName, VIsBinary), pTo.FileName, '') // the grids are no part of the run
  else
    FindView(pTo, '--to-view', VTarget, FView);
  FNew.AddOrSetValue(UpperCase(FFormClass), VTarget.FormClass);
  FNew.AddOrSetValue(UpperCase(pFrom.Dataset), pTo.Dataset);
  if pView.ViewName <> '' then
    FNew.AddOrSetValue(UpperCase(pView.ViewName), FView.ViewName);
  MapFields(pFrom, pTo);
  for VColumn in pView.Columns do
    MapColumn(VColumn);
end;

destructor TSourceNames.Destroy;
begin
  FWhy.Free;
  FNew.Free;
  inherited;
end;

procedure TSourceNames.MapFields(const pFrom, pTo: TFslPlace);
var
  VField, VOther: TDfmrField;
  VTarget: TDfmrDataset;
begin
  VTarget := DatasetOf(pTo);
  for VField in DatasetOf(pFrom).Fields do
  begin
    FWhy.AddOrSetValue(UpperCase(VField.CompName), Format('%s has no field %s', [pTo.Dataset, VField.FieldName]));
    for VOther in VTarget.Fields do
      if SameText(VOther.FieldName, VField.FieldName) then
      begin
        FWhy.Remove(UpperCase(VField.CompName));
        FNew.AddOrSetValue(UpperCase(VField.CompName), VOther.CompName);
      end;
  end;
end;

{ A column of the source is the one that shows the same field; of several ones only the one of the same name is clear. }
procedure TSourceNames.MapColumn(const pColumn: TFrGridColumnInfo);
var
  VColumn: TFrGridColumnInfo;
  VFound: TArray<string>;
  VName, VField: string;
begin
  VName := pColumn.Column.ColumnName;
  VField := pColumn.Column.FieldName;
  VFound := nil;
  for VColumn in FView.Columns do
    if SameText(VColumn.Column.FieldName, VField) and ((VField <> '') or SameText(VColumn.Column.ColumnName, VName)) then
      VFound := VFound + [VColumn.Column.ColumnName];
  if (Length(VFound) = 1) or MatchText(VName, VFound) then
    FNew.AddOrSetValue(UpperCase(VName), if Length(VFound) = 1 then VFound[0] else VName)
  else if VField = '' then
    FWhy.AddOrSetValue(UpperCase(VName), 'it shows no field')
  else if VFound = nil then
    FWhy.AddOrSetValue(UpperCase(VName), Format('no column of %s shows %s', [FView.ViewName, VField]))
  else
    FWhy.AddOrSetValue(UpperCase(VName), Format('%s is shown by %s', [VField, string.Join(' and ', VFound)]));
end;

{ The field a column of the target shows; '' = it is no such column. }
function TSourceNames.FieldOfTarget(const pComponent: string): string;
var
  VColumn: TFrGridColumnInfo;
begin
  Result := '';
  for VColumn in FView.Columns do
    if SameText(VColumn.Column.ColumnName, pComponent) then
      Exit(VColumn.Column.FieldName);
end;

function TSourceNames.Take(const pCode, pParams: string): TTakenCode;
var
  VUses: TArray<TDfmrNameUse>;
  VUse: TDfmrNameUse;
  VKnown, VReason: string;
  VWhy: TArray<string>;
begin
  VWhy := nil;
  Result.Names := nil;
  if not EventNameUses(pCode, pParams, FFormClass, FFormName, VUses) then
    VWhy := ['the code does not parse: its names cannot be changed'];
  for VUse in VUses do
  begin
    if FWhy.TryGetValue(UpperCase(VUse.Name), VReason) then
    begin
      VReason := Format('the code uses %s, which has no counterpart here: %s', [VUse.Name, VReason]);
      if not MatchStr(VReason, VWhy) then
        VWhy := VWhy + [VReason];
      Continue;
    end;
    if not FNew.TryGetValue(UpperCase(VUse.Name), VKnown) then
      VKnown := if MatchText(VUse.Name, FDeclared) then VUse.Name else '';
    if (VKnown <> '') and not MatchText(VKnown, Result.Names) then
      Result.Names := Result.Names + [VKnown];
  end;
  Result.Why := string.Join('; ', VWhy);
  Result.Code := RenamedEventCode(pCode, VUses,
    function(pName: string): string
    begin
      if not FNew.TryGetValue(UpperCase(pName), Result) then
        Result := '';
    end);
end;

{ The stored code of one event, or of all dataset events, gets the names of the target; the keys are the fields or the events. }
procedure RenameRows(pRepo: TFDConnection; pNames: TSourceNames; const pSelect, pUpdate, pTable: string; const pParamsOf: TFunc<string, string>);
var
  VQuery: TFDQuery;
  VTaken: TTakenCode;
  VRows: TArray<TArray<string>>; // the new code and the key
  VRow: TArray<string>;
begin
  VRows := nil;
  VQuery := TFDQuery.Create(nil);
  try
    VQuery.Connection := pRepo;
    OpenWide(VQuery, pSelect, [pTable]);
    while not VQuery.Eof do
    begin
      VTaken := pNames.Take(VQuery.Fields[1].AsString, pParamsOf(VQuery.Fields[0].AsString));
      if VTaken.Code <> VQuery.Fields[1].AsString then
        VRows := VRows + [[VTaken.Code, VQuery.Fields[0].AsString]];
      VQuery.Next;
    end;
  finally
    VQuery.Free;
  end;
  for VRow in VRows do
    ExecWide(pRepo, pUpdate, [VRow[0], pTable, VRow[1]]);
end;

{ The code of field and dataset events names columns, the view and the dataset too: it gets the names of the target in the working copy of
  the sync. A name without a counterpart stays, and the sync says that the form does not have it. }
procedure TSetupLike.RenameStored(pRepo: TFDConnection);
var
  VNames: TSourceNames;
  VPlace: TFslPlace;
  VEvent: TFrEventColumn;
  VParams: string;
begin
  VPlace := FOptions.Target;
  VPlace.FileName := FWork;
  VNames := TSourceNames.Create(FGrid.Form, FGrid.View, FOptions.Source, VPlace);
  try
    for VEvent in FR_EVENT_COLUMNS do
    begin
      if VEvent.IsGrid then
        Continue; // StepGridEvents
      VParams := VEvent.Params;
      RenameRows(pRepo, VNames, Format(SQL_STORED_CODE, [VEvent.Column]), Format(SQL_NEW_CODE, [VEvent.Column]), FTable,
        function(pField: string): string
        begin
          Result := VParams;
        end);
    end;
    if RepoSchemaVersion(pRepo) >= REPO_SCHEMA_VERSION_DATASET_EVENTS then
      RenameRows(pRepo, VNames, SQL_STORED_DATASET_CODE, SQL_NEW_DATASET_CODE, FTable,
      function(pEvent: string): string
      var
        VType: TFrDatasetEventType;
      begin
        Result := PARAMS_DATASET;
        for VType in FR_DATASET_EVENTS do
          if SameText(VType.Event, pEvent) then
            Result := VType.Params;
      end);
  finally
    VNames.Free;
  end;
end;

{ Names the code of events uses that nobody can say compile in the target; pKnown are reported already. }
function DoubtfulNames(pScope: TEventNameScope; const pEvents: TArray<TFrEventSide>; const pFormClass: string; const pKnown: TArray<string>;
  out pUsed: TArray<string>): string;
var
  VEvent: TFrEventSide;
  VUses: TArray<TDfmrNameUse>;
  VUse: TDfmrNameUse;
  VAsked, VMembers: TArray<string>;
  VParams: string;
begin
  pUsed := nil;
  VAsked := nil;
  VMembers := nil;
  for VEvent in pEvents do
  begin
    VParams := FieldEventParams(VEvent.Event);
    EventNameUses(VEvent.Code, if VParams = '' then PARAMS_DATASET else VParams, pFormClass, '', VUses);
    for VUse in VUses do
      if not MatchText(VUse.Name, pUsed) then
      begin
        pUsed := pUsed + [VUse.Name];
        if not MatchText(VUse.Name, pKnown) then
          VAsked := VAsked + [VUse.Name];
      end;
    VMembers := VMembers + pScope.UnknownMembers(VEvent.Code);
  end;
  Result := string.Join(', ', pScope.Unknown(VAsked) + VMembers);
end;

{ The handlers of the target dataset and its fields, OnCalcFields among them; the other datasets of the form get nothing. }
procedure TSetupLike.StepEvents;
var
  VOptions: TFesOptions;
  VTarget: TFesTarget;
  VSync: TEventSync;
  VRow: TFesRow;
  VOwn: TArray<string>;
  VDataset: TDfmrDataset;
  VField: TDfmrField;
  VChosen: TArray<TFrChange>;
  VNote, VComponent, VDoubt: string;
  VEvent: TFrEventSide;
  VScope: TEventNameScope;
  VForm: TDfmrForm;
  VUsed: TArray<string>;
  VChange: TFrChange;
begin
  VOwn := [FTarget.Name];
  VForm := LoadDfmForm(FWork);
  for VDataset in VForm.Datasets do
    if SameText(VDataset.Name, FTarget.Name) then
      for VField in VDataset.Fields do
        VOwn := VOwn + [VField.CompName];
  VOptions := Default(TFesOptions);
  VOptions.Source := FOptions.Source.FileName;
  VOptions.Dataset := FOptions.Source.Dataset;
  VOptions.Bde := FOptions.Bde;
  if Assigned(FOptions.Bde.PolicyOf) then
  begin
    var VPolicy := FOptions.Bde.PolicyOf(FOptions.Target.FileName);
    VOptions.Bde.PolicyOf :=
      function(pFile: string): TDfmwBdePolicy
      begin
        Result := VPolicy;
      end;
  end;
  VTarget.FileName := FWork;
  VTarget.Side := EVENT_SIDE_CLIENT;
  VOptions.Targets := [VTarget];
  VOptions.Prepare := RenameStored;
  VScope := nil;
  VSync := TEventSync.Create(FRepo, VOptions);
  try
    VScope := TEventNameScope.Create(UnitText(ChangeFileExt(FWork, EXT_PAS)), VForm.FormClass,
      UnitText(ChangeFileExt(FOptions.Source.FileName, EXT_PAS)), LoadDfmForm(FOptions.Source.FileName).FormClass, FOptions.UnitsOf);
    VChosen := nil;
    for VRow in VSync.Rows do
    begin
      VComponent := ComponentOf(VRow.Change.Target);
      if (VRow.Kind = fesRepository) or (IndexOfName(VComponent, VOwn) < 0) then
        Continue;
      VNote := if VRow.Missing = nil then '' else 'the form does not have: ' + string.Join(', ', VRow.Missing);
      VChange := VRow.Change;
      VDoubt := DoubtfulNames(VScope, VRow.Events, VForm.FormClass, VRow.Missing, VUsed);
      if (VDoubt <> '') and (VChange.Blocked = '') then
      begin
        VChange.Checked := False;
        VNote := VNote + (if VNote = '' then '' else '; ') + EVENT_NOTE_UNCHECKED + VDoubt;
      end;
      if Add(VChange, fspEvent, VComponent + KEY_BREAK + VRow.Change.Prop, VNote) then
        VChosen := VChosen + [VRow.Change];
      Require(InsertOf(fspField, VRow.Change.Target));
      RequireNames(VUsed);
    end;
    for VEvent in VSync.Events do
      if VEvent.Side = EVENT_SIDE_SERVER then
        Note(Format('%s.%s %s runs on the server only (repo event-side): not taken over', [VEvent.Owner, VEvent.Item, VEvent.Event]));
    if VChosen <> nil then
      VSync.Apply(VChosen);
    if VSync.Errors <> nil then
      raise EDfmWriteError.Create(VSync.Errors[0]);
  finally
    VScope.Free;
    VSync.Free;
  end;
end;

{ True when the source view has the event in the column of the field. }
function SourceColumnHas(const pView: TFrGridReadView; const pField, pEvent: string): Boolean;
var
  VColumn: TFrGridColumnInfo;
  VEvent: TFrColumnEvent;
begin
  Result := False;
  for VColumn in pView.Columns do
    if SameText(VColumn.Column.FieldName, pField) then
      for VEvent in VColumn.Events do
        if SameText(VEvent.Event, pEvent) then
          Exit(True);
end;

type
  { The code of the grid events of a request in the names of the target. }
  TTakenEvents = class
  strict private
    FNames: TSourceNames;
    FCodes: TDictionary<string, TTakenCode>; // field, KEY_BREAK, event in capitals; no field = the view
  public
    constructor Create(pNames: TSourceNames);
    destructor Destroy; override;
    procedure TakeAll(var pRequest: TEventGenRequest);
    function CodeOf(const pChange: TFrChange): TTakenCode;
  end;

{ pNames belongs to this object then. }
constructor TTakenEvents.Create(pNames: TSourceNames);
begin
  inherited Create;
  FNames := pNames;
  FCodes := TDictionary<string, TTakenCode>.Create;
end;

destructor TTakenEvents.Destroy;
begin
  FCodes.Free;
  FNames.Free;
  inherited;
end;

procedure TTakenEvents.TakeAll(var pRequest: TEventGenRequest);
var
  VI: Integer;
  VType: TFrViewEventType;
  VCode: TTakenCode;
begin
  for VI := 0 to High(pRequest.Rows) do
  begin
    VCode := FNames.Take(pRequest.Rows[VI].Body, EventGenParams(pRequest.Rows[VI].Event));
    pRequest.Rows[VI].Body := VCode.Code;
    pRequest.Rows[VI].Names := string.Join(VIEW_EVENT_NAME_SEPARATOR, VCode.Names);
    FCodes.AddOrSetValue(UpperCase(pRequest.Rows[VI].FieldName + KEY_BREAK + pRequest.Rows[VI].Event), VCode);
  end;
  for VI := 0 to High(pRequest.ViewEvents) do
    if FindViewEventType(pRequest.ViewEvents[VI].Event, VType) then
    begin
      VCode := FNames.Take(pRequest.ViewEvents[VI].Code, VType.Params);
      pRequest.ViewEvents[VI].Code := VCode.Code;
      pRequest.ViewEvents[VI].Names := string.Join(VIEW_EVENT_NAME_SEPARATOR, VCode.Names);
      FCodes.AddOrSetValue(UpperCase(KEY_BREAK + pRequest.ViewEvents[VI].Event), VCode);
    end;
end;

function TTakenEvents.CodeOf(const pChange: TFrChange): TTakenCode;
begin
  if not FCodes.TryGetValue(UpperCase(FNames.FieldOfTarget(ComponentOf(pChange.Target)) + KEY_BREAK + pChange.Prop), Result) then
    Result := Default(TTakenCode);
end;

procedure TSetupLike.StepGridEvents;
var
  VPlace: TFslPlace;
  VTaken: TTakenEvents;
  VCode: TTakenCode;
  VRepo: TFDConnection;
  VForm: TGridCopyForm;
  VRequest: TEventGenRequest;
  VRow: TEventGenRow;
  VPlan: TEventGenPlan;
  VFormName, VLayout, VLine: string;
  VIds: TArray<Integer>;
  VI: Integer;
begin
  VForm := WorkForm;
  VRequest := Default(TEventGenRequest);
  VRequest.FromUnit := UnitText(ChangeFileExt(FOptions.Source.FileName, EXT_PAS));
  VRequest.FromClass := FGrid.Form.FormClass;
  VRequest.UnitsOf := FOptions.UnitsOf;
  VRequest.View := FOptions.Target.View;
  VRequest.TableName := FTable;
  EventGenTableOf(VForm, FOptions.Target.View, VFormName, VLayout);
  VRepo := OpenRepository(FRepo, True);
  try
    for VRow in LoadEventGenRows(VRepo, FTable, VLayout) do
      if SourceColumnHas(FGrid.View, VRow.FieldName, VRow.Event) then
        VRequest.Rows := VRequest.Rows + [VRow];
    VRequest.Fields := LoadEventGenFields(VRepo, FTable);
    VRequest.ViewEvents := LoadViewEvents(VRepo, FGrid.Form.FormName, FOptions.Source.View);
  finally
    VRepo.Free;
  end;
  if (VRequest.Rows = nil) and (VRequest.ViewEvents = nil) then
    Exit;
  VPlace := FOptions.Target;
  VPlace.FileName := FWork;
  VIds := nil;
  VTaken := TTakenEvents.Create(TSourceNames.Create(FGrid.Form, FGrid.View, FOptions.Source, VPlace));
  try
    VTaken.TakeAll(VRequest);
    VPlan := PlanEventGen(VForm, VRequest);
    for VI := 0 to High(VPlan.Changes) do
    begin
      VCode := VTaken.CodeOf(VPlan.Changes[VI]);
      if VCode.Why <> '' then
        VPlan.Changes[VI].Blocked := VCode.Why;
      if Add(VPlan.Changes[VI], fspGridEvent, ComponentOf(VPlan.Changes[VI].Target) + KEY_BREAK + VPlan.Changes[VI].Prop, VPlan.Notes[VI]) then
        VIds := VIds + [VPlan.Changes[VI].Id];
      Require(InsertOf(fspColumn, VPlan.Changes[VI].Target));
      RequireNames(VCode.Names);
    end;
  finally
    VTaken.Free;
  end;
  for VLine in VPlan.Remarks do
    if not IsNothingToDo(VLine) then
      Note(FOptions.Target.View + ': ' + VLine);
  if VIds <> nil then
    Save(ApplyEventGen(VPlan, VIds));
end;

{ A new calculated field gets its value in OnCalcFields. When that code does not come over, the field stays empty: it is not ticked,
  and its note says why. }
procedure TSetupLike.MarkEmptyCalc;
var
  VRow, VEvent: TFslRow;
  VI: Integer;
  VWhy: string;
begin
  VWhy := '';
  for VEvent in FRows do
    if (VEvent.Part = fspEvent) and SameText(VEvent.Change.Prop, EVENT_CALC_FIELDS) and SameText(ComponentOf(VEvent.Change.Target), FTarget.Name) then
      if VEvent.Change.Blocked <> '' then
        VWhy := Format(WHY_EMPTY, [VEvent.Change.Id, FTarget.Name, 'blocked'])
      else if not VEvent.Change.Checked and (FMatch.Basis <> fsbFieldNames) then
        VWhy := Format(WHY_EMPTY, [VEvent.Change.Id, FTarget.Name, 'not ticked']);
  if VWhy = '' then
    Exit;
  for VI := 0 to FRows.Count - 1 do
  begin
    VRow := FRows[VI];
    if (VRow.Part <> fspField) or not VRow.Change.NewValue.Contains(KIND_CALCULATED) then
      Continue;
    VRow.Note := VRow.Note + (if VRow.Note = '' then '' else '; ') + VWhy;
    VRow.Change.Checked := False;
    FRows[VI] := VRow;
  end;
end;

{ What needs a change that is not ticked is not ticked either: the ticked changes are a choice that can be applied. }
procedure TSetupLike.UntickDependants;
var
  VRow: TFslRow;
  VI, VNeeded: Integer;
  VIsChanged: Boolean;
begin
  repeat
    VIsChanged := False;
    for VI := 0 to FRows.Count - 1 do
      for VNeeded in FRows[VI].Requires do
        if FRows[VI].Change.Checked and not FRows[VNeeded - 1].Change.Checked then
        begin
          VRow := FRows[VI];
          VRow.Change.Checked := False;
          VRow.Note := VRow.Note + (if VRow.Note = '' then '' else '; ') + Format('change %d is not ticked', [VNeeded]);
          FRows[VI] := VRow;
          VIsChanged := True;
        end;
  until not VIsChanged;
end;

{ ---- the order ---- }

type
  { One child object with whole lines of its own. }
  TBlock = record
    Name: string;
    From, Upto: Integer; // bytes, Upto exclusive
    Rank: Integer;       // place in the source, -1 = the source has none
  end;

{ The line of pPos starts at the result; other text before pPos is refused. }
function BlockStart(const pBytes: TBytes; pPos: Integer; const pName: string): Integer;
begin
  Result := pPos;
  while (Result > 0) and (pBytes[Result - 1] <> LINE_FEED) do
  begin
    Dec(Result);
    if pBytes[Result] > BLANK then
      raise EDfmWriteError.Create(pName + ' shares its first line with other text');
  end;
end;

{ The byte after the line end behind pPos. }
function BlockEnd(const pBytes: TBytes; pPos: Integer; const pName: string): Integer;
begin
  Result := pPos;
  while Result < Length(pBytes) do
  begin
    if pBytes[Result] = LINE_FEED then
      Exit(Result + 1);
    if pBytes[Result] > BLANK then
      raise EDfmWriteError.Create(pName + ' shares its last line with other text');
    Inc(Result);
  end;
  raise EDfmWriteError.Create(pName + ' has no line end');
end;

{ The bytes with the blocks at the places of pBlocks in the order of pNew; everything between them stays. }
function Rearranged(const pBytes: TBytes; const pBlocks, pNew: TArray<TBlock>): TBytes;
var
  VI, VDone: Integer;
begin
  Result := nil;
  VDone := 0;
  for VI := 0 to High(pBlocks) do
  begin
    Result := Result + Copy(pBytes, VDone, pBlocks[VI].From - VDone) + Copy(pBytes, pNew[VI].From, pNew[VI].Upto - pNew[VI].From);
    VDone := pBlocks[VI].Upto;
  end;
  Result := Result + Copy(pBytes, VDone, Length(pBytes) - VDone);
end;

{ The blocks the source knows, sorted as there, in the places these blocks have; the others keep their place. }
function SortedBlocks(const pBlocks: TArray<TBlock>): TArray<TBlock>;
var
  VI, VJ: Integer;
  VOne: TBlock;
begin
  Result := Copy(pBlocks);
  for VI := 0 to High(Result) do
    for VJ := VI + 1 to High(Result) do
      if (Result[VI].Rank >= 0) and (Result[VJ].Rank >= 0) and (Result[VJ].Rank < Result[VI].Rank) then
      begin
        VOne := Result[VI];
        Result[VI] := Result[VJ];
        Result[VJ] := VOne;
      end;
end;

{ pWanted = field names in the order of the source. }
procedure TSetupLike.OrderChildren(const pParent, pWhat: string; const pWanted: TArray<string>; pChecked: Boolean);
var
  VBytes, VNew: TBytes;
  VDoc: TDfmDocument;
  VBlocks, VSorted: TArray<TBlock>;
  VBlock: TBlock;
  VParent, VI: Integer;
  VField, VOld: string;
  VNames, VBefore: TArray<string>;
  VChange: TFrChange;
begin
  VBytes := TSourceFile.ReadAllBytes(FWork);
  VBlocks := nil;
  VChange := Default(TFrChange);
  VDoc := TDfmDocument.Create(VBytes, ExtractFileName(FWork), FWork);
  try
    VParent := VDoc.FindObject(pParent, '');
    try
      for VI := VParent + 1 to High(VDoc.Objects) do
        if (VDoc.Objects[VI].Parent = VParent) and (VDoc.TryProp(VI, 'FieldName', VField) or VDoc.TryProp(VI, 'DataBinding.FieldName', VField)) then
        begin
          VBlock.Name := VDoc.Objects[VI].Name;
          VBlock.Rank := IndexOfName(VField, pWanted);
          VBlock.From := BlockStart(VBytes, VDoc.Objects[VI].Start, VBlock.Name);
          VBlock.Upto := BlockEnd(VBytes, VDoc.Objects[VI].Finish, VBlock.Name);
          VBlocks := VBlocks + [VBlock];
          VOld := TSourcePage.ByteText(VBytes, VDoc.Objects[VI].Start, VDoc.Objects[VI].HeaderEnd - VDoc.Objects[VI].Start);
          if not SameText(VDoc.Objects[VI].Kind, KIND_OBJECT) or VOld.Contains('[') then
            raise EDfmWriteError.Create(VBlock.Name + ' has a place that another form gives it');
        end;
    except
      on E: EDfmWriteError do
        VChange.Blocked := E.Message;
    end;
  finally
    VDoc.Free;
  end;
  VSorted := SortedBlocks(VBlocks);
  VNames := nil;
  VBefore := nil;
  for VI := 0 to High(VBlocks) do
  begin
    VBefore := VBefore + [VBlocks[VI].Name];
    VNames := VNames + [VSorted[VI].Name];
  end;
  VOld := string.Join(', ', VBefore);
  if VOld = string.Join(', ', VNames) then
    Exit;
  VChange.Op := fcoUpdate;
  VChange.Target := ExtractFileName(FWork) + ' ' + pParent;
  VChange.Prop := pWhat;
  VChange.OldValue := VOld;
  VChange.NewValue := string.Join(', ', VNames);
  VChange.Checked := pChecked;
  if not Add(VChange, fspOrder, pWhat, if pChecked then '' else 'code that counts the fields by number (Fields[0]) would read other ones') then
    Exit;
  VNew := Rearranged(VBytes, VBlocks, VSorted);
  VDoc := TDfmDocument.Create(VNew, ExtractFileName(FWork), FWork); // Delphi reads the new text here
  try
    if (Length(VNew) <> Length(VBytes)) or (VDoc.FindObject(pParent, '') < 0) then
      raise EDfmWriteError.CreateFmt('%s: the new order does not read back', [ExtractFileName(FWork)]);
  finally
    VDoc.Free;
  end;
  TFile.WriteAllBytes(FWork, VNew);
end;

procedure TSetupLike.StepOrder;
var
  VField: TDfmrField;
  VColumn: TFrGridColumnInfo;
  VWanted: TArray<string>;
begin
  VWanted := nil;
  for VField in FSource.Fields do
    VWanted := VWanted + [VField.FieldName];
  OrderChildren(FTarget.Name, 'order of the fields', VWanted, FTarget.Fields = nil);
  if not FHasGrid then
    Exit;
  if FGrid.View.ViewClass <> fgvCxGridDBTableView then
  begin
    if FTargetView.Columns <> nil then
      Note(FOptions.Target.View + ': the columns it has keep their places, new ones stand behind them'); // bands and collections have an order of their own
    Exit;
  end;
  VWanted := nil;
  for VColumn in FGrid.View.Columns do
    VWanted := VWanted + [VColumn.Column.FieldName];
  OrderChildren(FOptions.Target.View, 'order of the columns', VWanted, True);
end;

{ ---- the plan and its end ---- }

procedure TSetupLike.MakePlanId;
var
  VText: TStringBuilder;
  VFile: string;
  VRow: TFslRow;
  VPlace: TFslPlace;
begin
  VText := TStringBuilder.Create;
  try
    VText.Append(FMatch.Text).Append(#10);
    for VPlace in [FOptions.Source, FOptions.Target] do
      VText.Append(VPlace.Dataset).Append(#9).Append(VPlace.View).Append(#10);
    for VFile in [FOptions.Source.FileName, ChangeFileExt(FOptions.Source.FileName, EXT_PAS), FOptions.Target.FileName, TargetPas,
      FOptions.RepoPath, FWork, ChangeFileExt(FWork, EXT_PAS)] do
      if TFile.Exists(VFile) then
        VText.Append(THashSHA2.GetHashStringFromFile(VFile)).Append(#10);
    for VRow in FRows do
      VText.Append(VRow.Key).Append(#10);
    VText.Append(RenderChangeSetJson(ChangeSet));
    FPlanId := THashSHA2.GetHashString(VText.ToString).Substring(0, PLAN_ID_LENGTH);
  finally
    VText.Free;
  end;
end;

function TSetupLike.Rows: TArray<TFslRow>;
begin
  Result := FRows.ToArray;
end;

function TSetupLike.ChangeSet: TFrChangeSet;
var
  VRow: TFslRow;
begin
  Result.Direction := fdRepoToDfm;
  Result.Changes := nil;
  for VRow in FRows do
    Result.Changes := Result.Changes + [VRow.Change];
end;

function TSetupLike.Outputs: TArray<TDfmwOutput>;
var
  VOutput: TDfmwOutput;
begin
  Result := nil;
  VOutput := Default(TDfmwOutput);
  VOutput.FileName := FOptions.Target.FileName;
  VOutput.OldBytes := FOldDfm;
  VOutput.NewBytes := TSourceFile.ReadAllBytes(FWork);
  if not SameBytes(VOutput.OldBytes, VOutput.NewBytes) then
    Result := Result + [VOutput];
  VOutput.FileName := TargetPas;
  VOutput.OldBytes := FOldPas;
  VOutput.NewBytes := TSourceFile.ReadAllBytes(ChangeFileExt(FWork, EXT_PAS));
  if not SameBytes(VOutput.OldBytes, VOutput.NewBytes) then
    Result := Result + [VOutput];
end;

{ The keys of the chosen changes; refused when one is blocked or needs one that is not chosen. }
function TSetupLike.CheckedChoice(const pChosen: TArray<TFrChange>): TDictionary<string, Boolean>;
var
  VChange: TFrChange;
  VNeeded: Integer;
begin
  Result := TDictionary<string, Boolean>.Create;
  try
    for VChange in pChosen do
      Result.AddOrSetValue(FRows[VChange.Id - 1].Key, True);
    for VChange in pChosen do
    begin
      if FRows[VChange.Id - 1].Change.Blocked <> '' then
        Refuse('change %d is blocked: %s', [VChange.Id, FRows[VChange.Id - 1].Change.Blocked]);
      for VNeeded in FRows[VChange.Id - 1].Requires do
        if not Result.ContainsKey(FRows[VNeeded - 1].Key) then
          Refuse('change %d needs change %d (select it too)', [VChange.Id, VNeeded]);
    end;
  except
    Result.Free;
    raise;
  end;
end;

function TSetupLike.Apply(const pChosen: TArray<TFrChange>): TArray<string>;
var
  VPlanned: TArray<TFslRow>;
  VOutputs: TArray<TDfmwOutput>;
  VOutput: TDfmwOutput;
  VRow: TFslRow;
  VDone: TDictionary<string, string>; // key -> why it is not possible, '' = done
  VWhy: string;
  VChange: TFrChange;
begin
  Result := nil;
  FBackups := nil;
  VPlanned := FRows.ToArray;
  FreeAndNil(FChosen);
  FChosen := CheckedChoice(pChosen);
  VDone := TDictionary<string, string>.Create;
  try
    try
      ResetWork;
      RunSteps;
      for VRow in FRows do
        VDone.AddOrSetValue(VRow.Key, VRow.Change.Blocked);
      for VChange in pChosen do
        if not VDone.TryGetValue(VPlanned[VChange.Id - 1].Key, VWhy) then
          Refuse('change %d is not possible without one that was not chosen. Nothing written', [VChange.Id])
        else if VWhy <> '' then
          Refuse('change %d is not possible without one that was not chosen: %s. Nothing written', [VChange.Id, VWhy]);
      VOutputs := Outputs;
    finally
      FRows.Clear;
      FRows.AddRange(VPlanned);
    end;
  finally
    VDone.Free;
  end;
  if VOutputs = nil then
    Exit;
  FBackups := WriteOutputs(VOutputs);
  try
    WriteUndoJournal(SetupLikeJournal(FOptions.Target.FileName), JOURNAL_SCHEMA, VOutputs, FBackups);
  except
    WriteOutputs(ReversedOutputs(VOutputs)); // without the journal there would be no way back
    raise;
  end;
  for VOutput in VOutputs do
    Result := Result + [VOutput.FileName];
end;

end.
