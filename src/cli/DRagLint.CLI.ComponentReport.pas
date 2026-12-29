unit DRagLint.CLI.ComponentReport;

{ drag-lint 2.11: the `component-report` verb -- the components on the forms of a project, the properties that are really set, and
  with --fit whether another class can take their place. Parses its own flags like `font-report`: DRagLint.CLI.ParseArgs returns
  before its flag loop for this verb. The accepted flags are in ONE table named COMPONENT_REPORT_FLAG_NAMES, which the docs-sync guard
  (check 9) reads. }

interface

uses
  DRagLint.Core.Interfaces,
  DRagLint.Report.ComponentCode,
  DRagLint.Report.Components;

type
  /// <summary>The flags `component-report` accepts.</summary>
  TComponentReportFlag = (crfProject, crfRoot, crfDb, crfLibraryDb, crfClass, crfByLibrary, crfByUnit, crfUnits, crfPlaces, crfFit, crfJson, crfHtml, crfOutput,
    crfHelp, crfOutputEncoding);

  /// <summary>The components of a project, read from its files and, where there is one, its index.</summary>
  TComponentInput = record
    /// <summary>What was read: the project file, the folder or the index.</summary>
    Source: string;
    /// <summary>The project index; '' = none, the code was not read.</summary>
    ProjectDb: string;
    /// <summary>The other indexes, the libraries.</summary>
    LibraryDbs: TArray<string>;
    /// <summary>The open indexes, the project first when there is one.</summary>
    Stores: TArray<ISymbolStore>;
    /// <summary>The components of the form files.</summary>
    Forms: TComponentForms;
    /// <summary>The code side; empty without a project index.</summary>
    Code: TComponentCode;
  end;

const
  /// <summary>The spelling of each flag; the docs-sync guard reads this table as the verb's accepted-flag set.</summary>
  COMPONENT_REPORT_FLAG_NAMES: array[TComponentReportFlag] of string = ('--project', '--root', '--db', '--library-db', '--class', '--by-library',
    '--by-unit', '--units', '--places', '--fit', '--json', '--html', '--output', '--help', '--output-encoding');

/// <summary>Runs the `component-report` verb from the process command line (ParamStr(2) onwards).</summary>
/// <returns>0 = written; with --fit: every used property fits. 1 = --fit found a property or event that does not. 2 = usage, an index that
/// cannot be read, a target class that no index has, or the output file cannot be written. 3 = unknown flag.</returns>
function RunComponentReportVerb: Integer;

/// <summary>Reads the components of a project.</summary>
/// <param name="pProject">A project file; '' = none.</param>
/// <param name="pRoot">A folder of form files when there is no project; '' = none.</param>
/// <param name="pDbs">Indexes, the project first; empty = the one that belongs to pProject. Without project and folder the form files are
/// those of the first index.</param>
/// <param name="pLibraryDb">A library index; `none` = no library; '' = the one the settings name.</param>
/// <param name="pClasses">Classes to follow in the code although no form holds them.</param>
/// <param name="pInput">Receives the components.</param>
/// <returns>'' or why an index cannot be read.</returns>
function ReadComponentInput(const pProject, pRoot: string; const pDbs: TArray<string>; const pLibraryDb: string; const pClasses: TArray<string>;
  out pInput: TComponentInput): string;

implementation

uses
  System.SysUtils
, System.IOUtils
, System.StrUtils
, System.JSON
, System.Generics.Collections
, DRagLint.Core.DirWalk
, DRagLint.Core.CliError // dl:unit DRagLint.Core.CliError accepted -- the reason constant travels with the call that formats it
, DRagLint.Core.JsonFile
, DRagLint.CLI.Common
, DRagLint.CLI.ConsumerDbs
, DRagLint.CLI.FontReport
, DRagLint.CLI.HelpText
, DRagLint.CLI.Support
, DRagLint.Report.ComponentFit // dl:unit DRagLint.Report.ComponentFit accepted -- the names of the results travel with the check that gives them
, DRagLint.Report.ComponentDefaults
, DRagLint.Report.ComponentsHtml
, DRagLint.Report.ComponentTable
, DRagLint.Report.Deps
  ;

const
  VERB_NAME = 'component-report';
  EXIT_OK = 0;
  EXIT_NO_FIT = 1;
  EXIT_USAGE = 2;
  EXIT_UNKNOWN_FLAG = 3;
  FIRST_ARG = 2; { ParamStr(1) is the verb }
  JSON_INDENT = 2;
  SCHEMA = 'component-report/1';
  USAGE_LINE = 'usage: drag-lint component-report (--project <x.dproj|x.dpr|x.dpk> | --db <file.sqlite> | --root <folder>) [--library-db <file.sqlite|none>] ' +
    '[--class <A,B>] [--by-library | --by-unit] [--units] [--places] [--fit <class>] [--json | --html] [--output <file>]';
  VALUE_FLAGS = [crfProject, crfRoot, crfDb, crfLibraryDb, crfClass, crfFit, crfOutput, crfOutputEncoding];
  PROJECT_EXTENSIONS: array[0..2] of string = ('.dproj', '.dpr', '.dpk');
  NO_LIBRARY = 'none';
  NOT_KNOWN = 'not known';
  SHORT_LIST = 12;  { properties of a class in the text when no class is asked for }
  MOST_VALUES = 8;  { values of a property in the text }
  LINE_WIDTH = 150;

type
  { The parsed command line of one run. }
  TReportArgs = record
    Project: string;
    Root: string;
    Dbs: TArray<string>;
    LibraryDb: string;
    Classes: TArray<string>;
    Fit: string;
    OutFile: string;
    Given: set of TComponentReportFlag;
  end;

  TClassGroup = record
    Name: string;
    Rows: TArray<TCensusClass>;
  end;

function Usage(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', pWhy);
  Writeln(ErrOutput, '       ', USAGE_LINE);
  Flush(ErrOutput);
  Result:= EXIT_USAGE;
end;

function FlagOf(const pTok: string; out pFlag: TComponentReportFlag): Boolean;
begin
  for var F:= Low(TComponentReportFlag) to High(TComponentReportFlag) do
    if pTok = COMPONENT_REPORT_FLAG_NAMES[F] then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= crfHelp;
  Result:= MatchStr(pTok, ['-h', '/?']);
end;

{ False with pError (and pBadFlag for an unknown flag) set. }
function ParseArgs(out pArgs: TReportArgs; out pError, pBadFlag: string): Boolean;
begin
  pArgs:= Default(TReportArgs);
  pError:= '';
  pBadFlag:= '';
  var I:= FIRST_ARG;
  while I <= ParamCount do
  begin
    var Tok:= ParamStr(I);
    var Flag: TComponentReportFlag;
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
    Include(pArgs.Given, Flag);
    case Flag of
      crfProject: pArgs.Project:= ExpandFileName(Value);
      crfRoot: pArgs.Root:= ExcludeTrailingPathDelimiter(ExpandFileName(Value));
      crfDb: pArgs.Dbs:= pArgs.Dbs + [ExpandFileName(Value)];
      crfLibraryDb: pArgs.LibraryDb:= if SameText(Value, NO_LIBRARY) then NO_LIBRARY else ExpandFileName(Value);
      crfClass:
        for var Name in Value.Split([',', ';'], TStringSplitOptions.ExcludeEmpty) do
          if Name.Trim <> '' then
            pArgs.Classes:= pArgs.Classes + [Name.Trim];
      crfFit: pArgs.Fit:= Value.Trim;
      crfOutput: pArgs.OutFile:= ExpandFileName(Value);
    else
      { the switches are in Given; --output-encoding is consumed before the dispatch }
    end;
    Inc(I);
  end;
  Result:= True;
end;

{ '' when the flags fit together and name something that exists. }
function ArgsProblem(const pArgs: TReportArgs): string;
begin
  Result:= '';
  if pArgs.Given * [crfProject, crfRoot, crfDb] = [] then
    Result:= 'give --project <project file>, --db <index> or --root <folder>'
  else if pArgs.Given * [crfProject, crfRoot] = [crfProject, crfRoot] then
    Result:= '--project and --root exclude each other'
  else if pArgs.Given * [crfByLibrary, crfByUnit] = [crfByLibrary, crfByUnit] then
    Result:= '--by-library and --by-unit exclude each other'
  else if pArgs.Given * [crfJson, crfHtml] = [crfJson, crfHtml] then
    Result:= '--json and --html exclude each other'
  else if (pArgs.Fit <> '') and (Length(pArgs.Classes) = 0) then
    Result:= '--fit needs --class: the classes to replace'
  else if (pArgs.Project <> '') and not MatchText(ExtractFileExt(pArgs.Project), PROJECT_EXTENSIONS) then
    Result:= '--project takes a .dproj, .dpr or .dpk: ' + pArgs.Project
  else if (pArgs.Project <> '') and not FileExists(pArgs.Project) then
    Result:= 'project file not found: ' + pArgs.Project
  else if (pArgs.Root <> '') and not DirectoryExists(pArgs.Root) then
    Result:= 'folder not found: ' + pArgs.Root
  else if (pArgs.LibraryDb <> '') and (pArgs.LibraryDb <> NO_LIBRARY) and not FileExists(pArgs.LibraryDb) then
    Result:= '--library-db does not exist: ' + pArgs.LibraryDb
  else
    for var Db in pArgs.Dbs do
      if not FileExists(Db) then
        Exit('no index: ' + Db);
end;

{ ---------- the input ---------- }

{ The indexes of a run: pProjectDb = '' when the project has none. }
procedure FindIndexes(const pProject: string; const pDbs: TArray<string>; const pLibraryDb: string; out pProjectDb: string; out pLibraries: TArray<string>);
begin
  pProjectDb:= '';
  pLibraries:= nil;
  var Shared:= Default(TArgs);
  Shared.Command:= VERB_NAME;
  Shared.ProjectPath:= pProject;
  Shared.NoCreate:= True;
  if Length(pDbs) > 0 then
  begin
    pProjectDb:= pDbs[0];
    pLibraries:= Copy(pDbs, 1, MaxInt);
  end
  else if pProject <> '' then
  begin
    var Known:= ManifestLibraryDbs;
    for var Db in ResolveConsumerDbs(Shared) do
      if FileExists(Db) and not IsLibrarySectionDb(Known, Db) and (pProjectDb = '') then
        pProjectDb:= Db;
  end;
  if (pLibraryDb <> '') and (pLibraryDb <> NO_LIBRARY) then
    pLibraries:= pLibraries + [pLibraryDb]
  else if (pLibraryDb = '') and (Length(pLibraries) = 0) then
  begin
    var Db:= ResolveLibraryDb(Shared);
    if FileExists(Db) and not SameText(Db, pProjectDb) then
      pLibraries:= [Db];
  end;
end;

{ The form files of an index, without those of libraries. }
function IndexedForms(const pStore: ISymbolStore): TArray<string>;
begin
  Result:= nil;
  for var Id in pStore.GetAllFileIds do
  begin
    var Path:= pStore.GetFilePath(Id);
    if SameText(ExtractFileExt(Path), '.dfm') and not IsLibraryPath(Path) then
      Result:= Result + [Path];
  end;
end;

{ The index holds one of the first units: with --project the only --db can be a library. }
function HoldsProject(const pStore: ISymbolStore; const pFiles: TArray<string>): Boolean;
const
  ENOUGH = 20; { units looked up }
begin
  var Asked:= 0;
  for var Path in pFiles do
    if SameText(ExtractFileExt(Path), '.pas') and (Asked < ENOUGH) then
    begin
      Inc(Asked);
      if Length(pStore.FindSymbolsByFile(Path)) > 0 then
        Exit(True);
    end;
  Result:= Asked = 0;
end;

function ReadComponentInput(const pProject, pRoot: string; const pDbs: TArray<string>; const pLibraryDb: string; const pClasses: TArray<string>;
  out pInput: TComponentInput): string;
begin
  Result:= '';
  pInput:= Default(TComponentInput);
  FindIndexes(pProject, pDbs, pLibraryDb, pInput.ProjectDb, pInput.LibraryDbs);
  pInput.Source:= if pProject <> '' then pProject else if pRoot <> '' then pRoot else pInput.ProjectDb;
  var All:= pInput.LibraryDbs;
  if pInput.ProjectDb <> '' then
    All:= [pInput.ProjectDb] + All;
  for var Db in All do
  begin
    var Readable: Boolean;
    var Store:= OpenReadOnlyStore(Db, Readable);
    if not Readable then
      Exit('the index cannot be read: ' + Db); { the reason is on stderr }
    pInput.Stores:= pInput.Stores + [Store];
  end;
  var Files:= if (pProject <> '') or (pRoot <> '') then FontSourceFiles(pProject, pRoot) else IndexedForms(pInput.Stores[0]);
  if (pInput.ProjectDb <> '') and (pProject <> '') and not HoldsProject(pInput.Stores[0], Files) then
  begin
    pInput.LibraryDbs:= [pInput.ProjectDb] + pInput.LibraryDbs;
    pInput.ProjectDb:= '';
  end;
  pInput.Forms:= ReadComponentForms(Files);
  var Own: TArray<string>:= if pProject <> '' then Files else nil;
  if Length(pInput.Stores) > 0 then
    pInput.Code:= ReadComponentCode(pInput.Stores, pInput.ProjectDb <> '', Own, pInput.Forms, pClasses);
end;

{ ---------- JSON ---------- }

function TextsJson(const pTexts: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Text in pTexts do
    Result.Add(Text);
end;

function PlaceJson(const pPlace: TCensusPlace): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair('file', pPlace.FilePath).AddPair('line', TJSONNumber.Create(pPlace.Line)).AddPair('kind', pPlace.Kind);
  if pPlace.Component <> '' then
    Result.AddPair('component', pPlace.Component);
  if pPlace.Handler <> '' then
    Result.AddPair('handler', pPlace.Handler);
end;

function PlacesJson(const pPlaces: TArray<TCensusPlace>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  for var Place in pPlaces do
    Result.AddElement(PlaceJson(Place));
end;

procedure AddValues(const pItem: TJSONObject; const pProp: TCensusProp);
begin
  if pProp.IsEvent then
    Exit;
  var Values:= TJSONArray.Create;
  pItem.AddPair('values', Values);
  for var Value in pProp.Values do
    Values.AddElement(TJSONObject.Create.AddPair('value', Value.Text).AddPair('count', TJSONNumber.Create(Value.Count)));
  if pProp.NotSet = NOT_COUNTED then
    Exit;
  pItem.AddPair('not_set', TJSONNumber.Create(pProp.NotSet));
  if pProp.DefaultText = '' then
    Exit;
  pItem.AddPair('default', pProp.DefaultText);
  if pProp.DefaultMayDiffer then
    pItem.AddPair('default_may_differ', TJSONBool.Create(True));
end;

function ClassJson(const pRow: TCensusClass; pPlaces: Boolean): TJSONObject;
const
  STATES: array[TComponentState] of string = ('not-known', 'yes', 'no');
begin
  Result:= TJSONObject.Create.AddPair('class', pRow.Name).AddPair('unit', pRow.Origin.UnitName).AddPair('library', pRow.Origin.Library_);
  Result.AddPair('is_component', if pRow.Components > 0 then STATES[csYes] else STATES[pRow.Origin.State]);
  Result.AddPair('components', TJSONNumber.Create(pRow.Components)).AddPair('forms', TJSONNumber.Create(pRow.Forms));
  Result.AddPair('changed_in_descendant_forms', TJSONNumber.Create(pRow.Overrides)).AddPair('created_in_code', TJSONNumber.Create(pRow.Creates));
  var Props:= TJSONArray.Create;
  var Events:= TJSONArray.Create;
  Result.AddPair('properties', Props).AddPair('events', Events);
  for var Prop in pRow.Props do
  begin
    var Item:= TJSONObject.Create.AddPair('name', Prop.Path).AddPair('components', TJSONNumber.Create(Prop.Components));
    Item.AddPair('code_sets', TJSONNumber.Create(Prop.CodeSets)).AddPair('code_reads', TJSONNumber.Create(Prop.CodeReads));
    AddValues(Item, Prop);
    if pPlaces then
      Item.AddPair('places', PlacesJson(Prop.Places));
    (if Prop.IsEvent then Events else Props).AddElement(Item);
  end;
  if pPlaces then
    Result.AddPair('places', PlacesJson(pRow.Places));
end;

function UnitJson(const pRow: TUsedUnitRow): TJSONObject;
begin
  Result:= TJSONObject.Create.AddPair('unit', pRow.UnitName).AddPair('library', pRow.Library_).AddPair('known', TJSONBool.Create(pRow.Known));
  Result.AddPair('used_in', TJSONNumber.Create(pRow.Files));
  var Idle:= TJSONArray.Create;
  Result.AddPair('no_component_or_type', Idle);
  for var Use in pRow.Idle do
    Idle.AddElement(TJSONObject.Create.AddPair('file', Use.FilePath).AddPair('line', TJSONNumber.Create(Use.Line))
      .AddPair('other_names', TJSONNumber.Create(Use.OtherNames)));
end;

function FitJson(const pTarget: string; const pFits: TArray<TClassFit>; pPlaces: Boolean): TJSONObject;
begin
  var Classes:= TJSONArray.Create;
  Result:= TJSONObject.Create.AddPair('target', pTarget).AddPair('classes', Classes);
  for var Fit in pFits do
  begin
    var Rows:= TJSONArray.Create;
    Classes.AddElement(TJSONObject.Create.AddPair('class', Fit.ClassName).AddPair('qualified_name', Fit.QName)
      .AddPair('types_compared', TJSONBool.Create(Fit.QName <> '')).AddPair('components', TJSONNumber.Create(Fit.Components))
      .AddPair('does_not_fit', TJSONNumber.Create(Fit.BreakCount)).AddPair('properties', Rows));
    for var Row in Fit.Rows do
    begin
      var Item:= TJSONObject.Create.AddPair('name', Row.Path).AddPair('status', FIT_STATUS_NAMES[Row.Status]).AddPair('detail', Row.Detail);
      Item.AddPair('components', TJSONNumber.Create(Row.Components)).AddPair('code_places', TJSONNumber.Create(Row.CodePlaces));
      Rows.AddElement(Item);
      if not (pPlaces or Row.Breaks) then
        Continue;
      var Places:= TJSONArray.Create;
      Item.AddPair('places', Places);
      for var Place in Row.Places do
        Places.AddElement(TJSONObject.Create.AddPair('file', Place.FilePath).AddPair('line', TJSONNumber.Create(Place.Line)).AddPair('component', Place.Component));
    end;
  end;
end;

{ What this run could not find out, one sentence each. }
function NotKnown(const pInput: TComponentInput; const pRows: TArray<TCensusClass>): TArray<string>;
begin
  Result:= nil;
  if pInput.ProjectDb = '' then
    Result:= Result + ['no project index: properties set in code, classes created only in code and units of the uses clauses are not known ' +
      '(drag-lint index --project <project file>)'];
  if Length(pInput.LibraryDbs) = 0 then
    Result:= Result + ['no library index: unit and library are known only for classes the project index resolves'];
  var Without: TArray<string>:= nil;
  for var Row in pRows do
    if (Row.Origin.Library_ = '') and (Row.Components > 0) then
      Without:= Without + [Row.Name];
  if Length(Without) > 0 then
    Result:= Result + [Format('library not known: %d class(es): %s', [Length(Without), string.Join(', ', Without)])];
  if pInput.Code.UnknownSets > 0 then
    Result:= Result + [Format('%d assignment(s) in code to a member of something whose class the index does not know', [pInput.Code.UnknownSets])];
  var Units:= 0;
  for var Row in pInput.Code.Units do
    if not Row.Known then
      Inc(Units);
  if Units > 0 then
    Result:= Result + [Format('%d used unit(s) are in no index: whether they give a component or a type is not known', [Units])];
end;

function ReportJson(const pArgs: TReportArgs; const pInput: TComponentInput; const pRows: TArray<TCensusClass>; const pFits: TArray<TClassFit>): string;
begin
  var Places:= crfPlaces in pArgs.Given;
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('source', pInput.Source).AddPair('project_db', pInput.ProjectDb).AddPair('library_dbs', TextsJson(pInput.LibraryDbs));
    var Total:= 0;
    for var Row in pRows do
      Inc(Total, Row.Components);
    Root.AddPair('summary', TJSONObject.Create.AddPair('forms_read', TJSONNumber.Create(Length(pInput.Forms.Forms)))
      .AddPair('binary_forms', TJSONNumber.Create(pInput.Forms.BinaryCount)).AddPair('code_files_read', TJSONNumber.Create(pInput.Code.FilesRead))
      .AddPair('classes', TJSONNumber.Create(Length(pRows))).AddPair('components', TJSONNumber.Create(Total)));
    var Classes:= TJSONArray.Create;
    Root.AddPair('classes', Classes);
    for var Row in pRows do
      Classes.AddElement(ClassJson(Row, Places));
    if pArgs.Fit <> '' then
      Root.AddPair('fit', FitJson(pArgs.Fit, pFits, Places));
    if Length(pArgs.Classes) = 0 then
    begin
      var Units:= TJSONArray.Create;
      Root.AddPair('units', Units);
      for var Row in pInput.Code.Units do
        Units.AddElement(UnitJson(Row));
    end;
    Root.AddPair('not_known', TextsJson(NotKnown(pInput, pRows))).AddPair('problems', TextsJson(pInput.Forms.Problems));
    Result:= JsonDocText(Root, JSON_INDENT) + sLineBreak;
  finally
    Root.Free;
  end;
end;

{ ---------- text ---------- }

{ The items behind a heading, on as many lines as they need. }
procedure AddList(const pText: TStringBuilder; const pHeading: string; const pItems: TArray<string>);
begin
  if Length(pItems) = 0 then
    Exit;
  var Line:= pHeading;
  for var I:= 0 to High(pItems) do
  begin
    var Item:= pItems[I] + (if I < High(pItems) then ', ' else '');
    if (Line.Length + Item.Length > LINE_WIDTH) and (I > 0) then
    begin
      pText.AppendLine(Line.TrimRight);
      Line:= StringOfChar(' ', pHeading.Length);
    end;
    Line:= Line + Item;  // dl:ok concat-in-loop@cbb2 -- 2026-12-27 CENSUS311: one screen line
  end;
  pText.AppendLine(Line);
end;

function PlaceLine(const pPlace: TCensusPlace; const pWhat: string): string;
begin
  Result:= Format('      %s:%d  %s', [pPlace.FilePath, pPlace.Line, if pPlace.Component = '' then pPlace.Kind else pPlace.Component]);
  if pWhat <> '' then
    Result:= Result + '  ' + pWhat;
  if pPlace.Handler <> '' then
    Result:= Result + ' = ' + pPlace.Handler;
end;

procedure AddClass(const pText: TStringBuilder; const pRow: TCensusClass; pAll, pPlaces: Boolean);
begin
  var Head:= if pRow.Components > 0 then Format('%s  %d in %d form(s)', [pRow.Name, pRow.Components, pRow.Forms]) else pRow.Name + '  on no form';
  if pRow.Overrides > 0 then
    Head:= Head + Format(', changed %d time(s) in descendant forms', [pRow.Overrides]);
  if pRow.Creates > 0 then
    Head:= Head + Format(', created %d time(s) in code', [pRow.Creates]);
  if (pRow.Components = 0) and (pRow.Creates > 0) and (pRow.Origin.State = csUnknown) then
    Head:= Head + ' with an owner (probably a component)';
  Head:= Head + '   ' + (if pRow.Origin.UnitName = '' then 'unit ' + NOT_KNOWN else pRow.Origin.UnitName);
  if pRow.Origin.Library_ <> '' then
    Head:= Head + ' [' + pRow.Origin.Library_ + ']';
  pText.AppendLine(Head);
  var Props: TArray<string>:= nil;
  var Events: TArray<string>:= nil;
  var Code: TArray<string>:= nil;
  var Values: TArray<string>:= nil;
  for var Prop in pRow.Props do
  begin
    var Item:= Format('%s %d', [Prop.Path, Prop.Components]);
    if Prop.IsEvent then
      Events:= Events + [Item]
    else if pAll and (Prop.Components > 0) then
      Values:= Values + [Format('      %s: %s', [Item, ValuesText(Prop, MOST_VALUES)])]
    else if Prop.Components > 0 then
      Props:= Props + [Item];
    if Prop.CodeSets + Prop.CodeReads > 0 then
      Code:= Code + [Format('%s %d/%d', [Prop.Path, Prop.CodeSets, Prop.CodeReads])];
  end;
  if not pAll and (Length(Props) > SHORT_LIST) then
    Props:= Copy(Props, 0, SHORT_LIST) + [Format('... %d more (--class %s)', [Length(Props) - SHORT_LIST, pRow.Name])];
  if not pAll and (Length(Code) > SHORT_LIST) then
    Code:= Copy(Code, 0, SHORT_LIST) + [Format('... %d more', [Length(Code) - SHORT_LIST])];
  if Values <> nil then
    pText.AppendLine('    set in forms:').AppendLine(string.Join(sLineBreak, Values));
  AddList(pText, '    set in forms: ', Props);
  AddList(pText, '    events:       ', Events);
  AddList(pText, '    code set/read: ', Code);
  if not pPlaces then
    Exit;
  for var Place in pRow.Places do
    pText.AppendLine(PlaceLine(Place, if Place.Kind = 'inherited' then Place.Kind else ''));
  for var Prop in pRow.Props do
    for var Place in Prop.Places do
      pText.AppendLine(PlaceLine(Place, Prop.Path));
end;

function GroupsOf(const pRows: TArray<TCensusClass>; pByUnit: Boolean): TArray<TClassGroup>;
begin
  Result:= nil;
  for var Row in pRows do
  begin
    var Name:= if pByUnit then Row.Origin.UnitName else Row.Origin.Library_;
    if Name = '' then
      Name:= NOT_KNOWN;
    var At:= -1;
    for var I:= 0 to High(Result) do
      if SameText(Result[I].Name, Name) then
        At:= I;
    if At < 0 then
    begin
      At:= Length(Result);
      SetLength(Result, At + 1);
      Result[At].Name:= Name;
    end;
    Result[At].Rows:= Result[At].Rows + [Row];
  end;
end;

{ Different form files over all classes of a group. }
function FormsOf(const pRows: TArray<TCensusClass>): Integer;
begin
  var Files:= TDictionary<string, Boolean>.Create;
  try
    for var Row in pRows do
      for var Place in Row.Places do
        if Place.Kind = 'dfm' then
          Files.AddOrSetValue(LowerCase(Place.FilePath), True);
    Result:= Files.Count;
  finally
    Files.Free;
  end;
end;

procedure AddFits(const pText: TStringBuilder; const pTarget: string; const pFits: TArray<TClassFit>; pPlaces: Boolean);
begin
  pText.AppendLine.AppendLine('fit: can ' + pTarget + ' take their place?');
  for var Fit in pFits do
  begin
    pText.AppendLine.AppendFormat('%s (%d component(s)): %d of %d used properties and events do not fit', [Fit.ClassName, Fit.Components, Fit.BreakCount, Length(Fit.Rows)]).AppendLine;
    if Fit.QName = '' then
      pText.AppendLine('    (the class is in no index: types and event parameters are not compared)');
    var Fitting: TArray<string>:= nil;
    for var Row in Fit.Rows do
    begin
      if Row.Status = fsFits then
      begin
        Fitting:= Fitting + [Row.Path];
        Continue;
      end;
      pText.AppendFormat('    %-28s %-18s set in %d component(s), %d place(s) in code%s', [Row.Path, FIT_STATUS_WORDS[Row.Status], Row.Components, Row.CodePlaces,
        if Row.Detail = '' then '' else '   ' + Row.Detail]).AppendLine;
      if pPlaces then
        for var Place in Row.Places do
          pText.AppendFormat('      %s:%d  %s', [Place.FilePath, Place.Line, Place.Component]).AppendLine;
    end;
    AddList(pText, '    fits: ', Fitting);
  end;
end;

procedure AddUnits(const pText: TStringBuilder; const pInput: TComponentInput; pList: Boolean);
begin
  var Count:= 0;
  for var Row in pInput.Code.Units do
    if Length(Row.Idle) > 0 then
      Inc(Count);
  pText.AppendLine.AppendFormat('units in a uses clause that give no component and no type there: %d of %d%s', [Count, Length(pInput.Code.Units),
    if pList or (Count = 0) then '' else ' (--units lists them)']).AppendLine;
  if not pList then
    Exit;
  pText.AppendLine('(a unit can be needed all the same: for a routine, a constant, or what it does when the program starts)');
  for var Row in pInput.Code.Units do
    if Length(Row.Idle) > 0 then
    begin
      pText.AppendFormat('  %s%s: %d of %d uses clause(s)', [Row.UnitName, if Row.Library_ = '' then '' else ' [' + Row.Library_ + ']', Length(Row.Idle), Row.Files]).AppendLine;
      for var Use in Row.Idle do
        pText.AppendFormat('      %s:%d  %s', [Use.FilePath, Use.Line, if Use.OtherNames = 0 then 'nothing of it found' else Format('%d other name(s) used', [Use.OtherNames])]).AppendLine;
    end;
end;

function ReportText(const pArgs: TReportArgs; const pInput: TComponentInput; const pRows: TArray<TCensusClass>; const pFits: TArray<TClassFit>): string;
begin
  var All:= Length(pArgs.Classes) > 0;
  var Places:= crfPlaces in pArgs.Given;
  var Text:= TStringBuilder.Create;
  try
    Text.AppendFormat('%s: %s', [VERB_NAME, pInput.Source]).AppendLine;
    Text.AppendFormat('read: %d form(s), %d of them binary; %d code file(s)', [Length(pInput.Forms.Forms), pInput.Forms.BinaryCount, pInput.Code.FilesRead]).AppendLine;
    var Total:= 0;
    for var Row in pRows do
      Inc(Total, Row.Components);
    Text.AppendFormat('%d component(s) of %d class(es)', [Total, Length(pRows)]).AppendLine;
    Text.AppendLine('(a number behind a property = components whose form file sets it; code set/read = places in code)');
    if not All then
      Text.AppendLine('(--class <name> shows the values of the properties)');
    Text.AppendLine;
    if pArgs.Given * [crfByLibrary, crfByUnit] = [] then
      for var Row in pRows do
        AddClass(Text, Row, All, Places)
    else
      for var Group in GroupsOf(pRows, crfByUnit in pArgs.Given) do
      begin
        var Sum:= 0;
        for var Row in Group.Rows do
          Inc(Sum, Row.Components);
        Text.AppendFormat('== %s: %d component(s) of %d class(es) in %d form(s)', [Group.Name, Sum, Length(Group.Rows), FormsOf(Group.Rows)]).AppendLine;
        for var Row in Group.Rows do
          AddClass(Text, Row, All, Places);
        Text.AppendLine;
      end;
    if pArgs.Fit <> '' then
      AddFits(Text, pArgs.Fit, pFits, Places);
    if (pInput.ProjectDb <> '') and (not All or (crfUnits in pArgs.Given)) then
      AddUnits(Text, pInput, crfUnits in pArgs.Given);
    var Open:= NotKnown(pInput, pRows);
    if Length(Open) > 0 then
      Text.AppendLine.AppendLine('not known:');
    for var Item in Open do
      Text.AppendLine('  ' + Item);
    for var Problem in pInput.Forms.Problems do
      Text.AppendLine('could not be read: ' + Problem);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

{ ---------- the page ---------- }

function ReportPage(const pArgs: TReportArgs; const pInput: TComponentInput; const pRows: TArray<TCensusClass>; const pFits: TArray<TClassFit>): string;
begin
  var Data:= Default(TComponentPageData);
  Data.Source:= pInput.Source;
  Data.Forms:= pInput.Forms;
  Data.Code:= pInput.Code;
  if (Length(pArgs.Classes) > 0) and (crfUnits not in pArgs.Given) then
    Data.Code.Units:= nil;
  Data.Classes:= pRows;
  Data.Target:= pArgs.Fit;
  Data.Fits:= pFits;
  Data.NotKnown:= NotKnown(pInput, pRows);
  Data.AllPlaces:= crfPlaces in pArgs.Given;
  Result:= ComponentReportHtml(Data);
end;

{ ---------- the run ---------- }

{ '' with pArgs.Fit set to the qualified name, or why there is no target. }
function FindTarget(var pArgs: TReportArgs; const pInput: TComponentInput): string;
begin
  if Length(pInput.Stores) = 0 then
    Exit('--fit needs an index that holds ' + pArgs.Fit + ' (--library-db)');
  var Names:= ClassCandidates(pInput.Stores, pArgs.Fit);
  Result:= ClassNotFoundText(pInput.Stores, pArgs.Fit, COMPONENT_REPORT_FLAG_NAMES[crfFit]);
  if pArgs.Fit.Contains('.') then
  begin
    if MatchText(pArgs.Fit, Names) then
      Result:= '';
  end
  else if Length(Names) = 1 then
  begin
    pArgs.Fit:= Names[0];
    Result:= '';
  end;
end;

function Execute(const pGiven: TReportArgs): Integer;
begin
  Result:= EXIT_OK;
  var Args:= pGiven;
  try
    var Input: TComponentInput;
    var Why:= ReadComponentInput(Args.Project, Args.Root, Args.Dbs, Args.LibraryDb, Args.Classes, Input);
    if (Why = '') and (Args.Fit <> '') then
      Why:= FindTarget(Args, Input);
    if Why <> '' then
    begin
      Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', Why);
      Flush(ErrOutput);
      Exit(EXIT_USAGE);
    end;
    var Fits: TArray<TClassFit>:= nil;
    if Args.Fit <> '' then
      Fits:= CheckComponentFit(Input.Stores, Args.Fit, Args.Classes, Input.Forms, Input.Code);
    for var Fit in Fits do
      if Fit.BreakCount > 0 then
        Result:= EXIT_NO_FIT;
    var Rows:= CountComponents(Input.Forms, Input.Code, Args.Classes);
    if (Args.Given * [crfJson, crfHtml] <> []) or (Args.Classes <> nil) then
      FindDefaults(Input.Stores, Input.Forms, Rows); { the short text shows no values }
    var Text:= if crfJson in Args.Given then ReportJson(Args, Input, Rows, Fits) else if crfHtml in Args.Given then ReportPage(Args, Input, Rows, Fits)
      else ReportText(Args, Input, Rows, Fits);
    if Args.OutFile = '' then
      Write(Text)
    else
    begin
      CreateFolderOf(Args.OutFile);
      TFile.WriteAllBytes(Args.OutFile, TEncoding.UTF8.GetBytes(Text));
      Writeln(Format('%s: %d class(es) in %d form(s) -> %s', [VERB_NAME, Length(Rows), Length(Input.Forms.Forms), Args.OutFile]));
    end;
    for var Problem in Input.Forms.Problems do
      Writeln(ErrOutput, 'WARNING: ', VERB_NAME, ': could not be read: ', Problem);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: ', VERB_NAME, ': ', E.Message);
      Result:= EXIT_USAGE;
    end;
  end;
  Flush(ErrOutput);
end;

function RunComponentReportVerb: Integer;
var
  Args: TReportArgs;
  Error, BadFlag: string;
begin
  if not ParseArgs(Args, Error, BadFlag) then
  begin
    if BadFlag = '' then
      Exit(Usage(Error));
    WriteUnknownOption(BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if crfHelp in Args.Given then
  begin
    WriteVerbHelp(VERB_NAME);
    Exit(EXIT_OK);
  end;
  Error:= ArgsProblem(Args);
  Result:= if Error <> '' then Usage(Error) else Execute(Args);
end;

end.
