unit DRagLint.Explorer.Tour;

{ drag-lint 2.0 -- Project Explorer: plans the guided tour. Pure: no database, no markup.

  The steps, in this order; a step without data is left out:
    about   the README, the size of the project          base   the units that most units use
    start   the project file and the forms it creates    data   the tables that most routines use
    main    the main window, or how to look for it       care   the routines with most decision points
    area    up to AREA_STEPS areas, most used next       rest   the areas the walk did not reach

  A sentence is a fixed template filled with names and counts of the model. Other text is only the README and the
  comments of the code, and a comment that is not the item's own says where it comes from.

  The uses clause of the project file lists the members of the project; it does not say what needs what. So the walk counts it only
  when no other unit leads on. }

interface

uses
  DRagLint.Explorer.Types;

const
  /// <summary>Kind of the step that has one fact for each table of TExplorerFacts.Tables, in the same order.</summary>
  TOUR_DATA = 'data';

/// <summary>Fills pModel.Tour with at most EXPLORER_TOUR_STEPS steps.</summary>
/// <param name="pModel">A model whose areas and maps are final; only Tour changes.</param>
/// <remarks>
/// Reads Units, Links, Areas, Maps and Facts. A step without data is left out. Every name and number in a step comes
/// from the model or is counted in it. Equal counts go to the lower position, so the same model gives the same tour. Kind is one
/// of about, start, main, area, base, data, care, rest. A step has at most five links: what to open next.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Tour.TTourPlanner.Create, DRagLint.Explorer.Tour.TTourPlanner.Plan</para>
/// <seealso cref="DRagLint.Explorer.Tour.TTourPlanner.Create"/>
/// <seealso cref="DRagLint.Explorer.Tour.TTourPlanner.Plan"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PlanTour(var pModel: TExplorerModel);

/// <summary>The units of a table as the end of its sentence in the data step.</summary>
/// <param name="pModel">The model the table belongs to.</param>
/// <param name="pTable">The table.</param>
/// <returns>'Store, Book.'; '' for a table without units. TourHtml puts the same names in as links.</returns>
function TableUnitNames(const pModel: TExplorerModel; const pTable: TExplorerTable): string;

implementation

uses
  System.SysUtils, System.Generics.Collections, System.Generics.Defaults;

const
  AREA_STEPS = 7;
  STEP_LINKS = 5;
  AREA_UNITS = 3;
  AREA_CLASSES = 2;
  AREA_CLASS_LINKS = 1; { with the area itself and its units: STEP_LINKS }

type
  TTourPlanner = class  // dl:ok high-response@726f -- REVIEWED 2026-12-20 one method for each kind of step over one model; splitting it would only spread the steps
  strict private
    FModel: TExplorerModel;
    FSteps: TArray<TExplorerTourStep>;
    FVisited: TArray<Boolean>;
    FMain: TExplorerForm; { UnitIndex = EXPLORER_NONE: not found }
    FWindows: Integer;    { forms the project file creates, without data modules }
    function UnitLink(pUnit: Integer; const pText: string = ''): TExplorerTourLink;
    function AreaLink(pArea: Integer): TExplorerTourLink;
    function UnitFact(pUnit: Integer): string;
    function CallTargets(pUnit: Integer): TArray<Integer>;
    function FormFact(const pForm: TExplorerForm): string;
    function UsedAreas(pArea: Integer; pIncoming: Boolean): Integer;
    function MapRow(pArea: Integer): string;
    function FirstArea(out pWhy: string): Integer;
    function NextArea(out pWhy: string): Integer;
    procedure AddClasses(pArea: Integer; var pStep: TExplorerTourStep);
    procedure AddAbout;
    procedure AddStart;
    procedure AddNoMain;
    procedure AddMain;
    procedure AddArea(pArea: Integer; const pWhy: string);
    procedure AddAreas;
    procedure AddBase;
    procedure AddData;
    procedure AddCare;
    procedure AddRest;
  public
    constructor Create(const pModel: TExplorerModel);
    function Plan: TArray<TExplorerTourStep>;
  end;

function Counted(pCount: Integer; const pOne: string; const pMany: string = ''): string;
begin
  Result:= IntToStr(pCount) + ' ' + (if pCount = 1 then pOne else if pMany <> '' then pMany else pOne + 's');
end;

{ the positions with a key above 0, largest key first, equal keys by position }
function TopPositions(const pKeys: TArray<Integer>; pMost: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var I:= 0 to High(pKeys) do
    if pKeys[I] > 0 then
      Result:= Result + [I];
  var Keys:= pKeys;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= Keys[pRight] - Keys[pLeft];
      if Result = 0 then
        Result:= pLeft - pRight;
    end));
  if Length(Result) > pMost then
    SetLength(Result, pMost);
end;

{ the text of a comment as a sentence of its own, with its origin }
function Described(const pSummary: TExplorerSummary): string;
begin
  case pSummary.Kind of
    eskDoc: Result:= ' ' + pSummary.Text;
    eskClass: Result:= ' ' + pSummary.Text + ' (from class ' + pSummary.Source + ')';
    eskHeader: Result:= ' ' + pSummary.Text + ' (header comment)';
  else
    Result:= '';
  end;
end;

function FileOf(const pUnit: TExplorerUnit): string;
begin
  Result:= pUnit.RelPath.Substring(pUnit.RelPath.LastIndexOf('/') + 1);
end;

{ '2 classes, 1 interface'; '' without any }
function TypeCounts(const pUnits: TArray<TExplorerUnit>): string;
begin
  var Interfaces:= 0;
  var Classes:= 0;
  for var U in pUnits do
    for var C in U.Classes do
      if C.Kind = 'interface' then
        Inc(Interfaces)
      else
        Inc(Classes);
  Result:= if Classes > 0 then Counted(Classes, 'class', 'classes') else '';
  if Interfaces > 0 then
    Result:= Result + (if Result <> '' then ', ' else '') + Counted(Interfaces, 'interface');
end;

{ what a unit without a comment can say about itself; '' without a class that has members }
function LargestClass(const pUnit: TExplorerUnit): string;
begin
  var Members: TArray<Integer>;
  for var C in pUnit.Classes do
    Members:= Members + [C.Members];
  Result:= '';
  for var P in TopPositions(Members, 1) do
    Result:= Format(' Largest: %s with %s.', [pUnit.Classes[P].Name, Counted(Members[P], 'member')]);
end;

function NewStep(const pKind, pTitle, pWhy: string): TExplorerTourStep;
begin
  Result:= Default(TExplorerTourStep);
  Result.Kind:= pKind;
  Result.Title:= pTitle;
  Result.Why:= pWhy;
end;

constructor TTourPlanner.Create(const pModel: TExplorerModel);
begin
  inherited Create;
  FModel:= pModel;
  SetLength(FVisited, Length(pModel.Areas));
  var Events: TArray<Integer>;
  SetLength(Events, Length(pModel.Facts.CreatedForms));
  for var F:= 0 to High(Events) do
    if not pModel.Facts.CreatedForms[F].IsDataModule then
    begin
      Events[F]:= pModel.Facts.CreatedForms[F].WiredEvents + 1; { a form without events is still a form }
      Inc(FWindows);
    end;
  var Top:= TopPositions(Events, 1);
  FMain.UnitIndex:= EXPLORER_NONE;
  if Top <> nil then
    FMain:= pModel.Facts.CreatedForms[Top[0]]
  else if pModel.Facts.ShownForms <> nil then
    FMain:= pModel.Facts.ShownForms[0];
end;

function TTourPlanner.UnitLink(pUnit: Integer; const pText: string): TExplorerTourLink;
begin
  Result.Text:= if pText <> '' then pText else FModel.Units[pUnit].Name;
  Result.Target:= extUnit;
  Result.Index:= pUnit;
end;

function TTourPlanner.AreaLink(pArea: Integer): TExplorerTourLink;
begin
  Result.Text:= FModel.Areas[pArea].Name;
  Result.Target:= extArea;
  Result.Index:= pArea;
end;

function TTourPlanner.UnitFact(pUnit: Integer): string;
begin
  var Item:= FModel.Units[pUnit];
  Result:= Item.Name + ': ' + (if Item.Users > 0 then 'used by ' + Counted(Item.Users, 'unit') else 'no unit uses it');
  var Types:= TypeCounts([Item]);
  if Types <> '' then
    Result:= Result + ', ' + Types;
  Result:= Result + '.' + (if Item.Summary.Kind <> eskNone then Described(Item.Summary) else LargestClass(Item));
end;

{ the units that pUnit calls, most calls first }
function TTourPlanner.CallTargets(pUnit: Integer): TArray<Integer>;
begin
  var Calls: TArray<Integer>;
  SetLength(Calls, Length(FModel.Units));
  for var L in FModel.Links do
    if L.FromUnit = pUnit then
      Calls[L.ToUnit]:= L.Calls;
  Result:= TopPositions(Calls, STEP_LINKS - 1);
end;

function TTourPlanner.FormFact(const pForm: TExplorerForm): string;
begin
  Result:= Format('%s in %s: %s.', [pForm.Name, FModel.Units[pForm.UnitIndex].Name, Counted(pForm.WiredEvents, 'wired event')]);
  for var C in FModel.Units[pForm.UnitIndex].Classes do
    if SameText(C.Name, pForm.Name) then
      Exit(Result + Described(C.Summary));
end;

procedure TTourPlanner.AddAbout;
begin
  var Step:= NewStep('about', 'What ' + FModel.Project + ' is', Format('First the size: %s of its own code in %s.',
    [Counted(Length(FModel.Units), 'unit'), Counted(Length(FModel.Areas), 'area')]));
  var Readme:= FModel.Facts;
  if (Readme.ReadmeTitle <> '') and (Readme.ReadmeText <> '') then
    Step.Facts:= [Format('%s, %s: %s', [Readme.ReadmeFile, Readme.ReadmeTitle, Readme.ReadmeText])]
  else if Readme.ReadmeTitle + Readme.ReadmeText <> '' then
    Step.Facts:= [Readme.ReadmeFile + ': ' + Readme.ReadmeTitle + Readme.ReadmeText];
  var Types:= TypeCounts(FModel.Units);
  if Types <> '' then
    Step.Facts:= Step.Facts + ['It declares ' + Types + '.'];
  if FModel.Facts.FormCount > 0 then
    Step.Facts:= Step.Facts + [Counted(FModel.Facts.FormCount, 'form, frame or data module', 'forms, frames and data modules') + '.'];
  if FModel.Facts.ProgramUnit <> EXPLORER_NONE then
    Step.Links:= [UnitLink(FModel.Facts.ProgramUnit, FileOf(FModel.Units[FModel.Facts.ProgramUnit]))];
  FSteps:= [Step];
end;

procedure TTourPlanner.AddStart;
begin
  var Root:= FModel.Facts.ProgramUnit;
  if Root = EXPLORER_NONE then
    Exit;
  var Named:= 0;
  for var L in FModel.Links do
    if (L.FromUnit = Root) and (L.UsesCount > 0) then
      Inc(Named);
  var Forms:= FModel.Facts.CreatedForms;
  var FileName:= FileOf(FModel.Units[Root]);
  var Step:= NewStep('start', 'Where it starts: ' + FileName, Format('%s is the project file: it names %d of the %s',
    [FileName, Named, Counted(Length(FModel.Units) - 1, 'other unit')]));
  if FModel.Units[Root].Summary.Kind <> eskNone then
    Step.Facts:= [FModel.Units[Root].Name + ':' + Described(FModel.Units[Root].Summary)];
  if Forms <> nil then
  begin
    Step.Why:= Step.Why + ' and creates ' + Counted(Length(Forms), 'form') + (if Length(Forms) > 1 then ', ' + Forms[0].Name + ' first.' else '.');
    for var F:= 0 to High(Forms) do
      if F < STEP_LINKS then
      begin
        Step.Links:= Step.Links + [UnitLink(Forms[F].UnitIndex, Forms[F].Name)];
        Step.Facts:= Step.Facts + [FormFact(Forms[F])];
      end;
    if Length(Forms) > STEP_LINKS then
      Step.Facts:= Step.Facts + [Counted(Length(Forms) - STEP_LINKS, 'more form') + '.'];
  end
  else
  begin
    var Called:= CallTargets(Root);
    Step.Why:= Step.Why + (if Called <> nil then '. These are the units it calls.' else '.');
    for var U in Called do
    begin
      Step.Links:= Step.Links + [UnitLink(U)];
      Step.Facts:= Step.Facts + [UnitFact(U)];
    end;
    { often the project file calls one unit only: go one call further }
    if Length(Called) = 1 then
      for var U in CallTargets(Called[0]) do
        if U <> Root then
        begin
          Step.Links:= Step.Links + [UnitLink(U)];
          Step.Facts:= Step.Facts + [FModel.Units[Called[0]].Name + ' calls ' + UnitFact(U)];
        end;
  end;
  FSteps:= FSteps + [Step];
  { an area with nothing but the project file is done with this step }
  var Area:= FModel.Units[Root].Area;  // dl:ok index-possibly-out-of-range@a528 -- REVIEWED 2026-12-20 an area position of the model: GroupUnits puts every unit in one area and FVisited has one entry for each area
  FVisited[Area]:= Length(FModel.Areas[Area].Units) = 1;
end;

{ a project with forms whose main window is not certain says so }
procedure TTourPlanner.AddNoMain;
begin
  if FModel.Facts.FormCount = 0 then
    Exit;
  var Root:= FModel.Facts.ProgramUnit;
  var Step:= NewStep('main', 'Which window opens first', 'The project has forms, but the index has no project file that shows which one opens first.');
  if Root <> EXPLORER_NONE then
  begin
    var FileName:= FileOf(FModel.Units[Root]);
    Step.Why:= Format('The project has forms, but %s does not show which one opens first. To find it, follow the calls from there.', [FileName]);
    Step.Links:= [UnitLink(Root, FileName)];
    for var U in CallTargets(Root) do
      Step.Links:= Step.Links + [UnitLink(U)];
  end;
  FSteps:= FSteps + [Step];
end;

procedure TTourPlanner.AddMain;
begin
  if FMain.UnitIndex = EXPLORER_NONE then
  begin
    AddNoMain;
    Exit;
  end;
  var Form:= FMain;
  var Why:= 'It is the only form the project file creates.';
  if FWindows = 0 then
    Why:= 'The project file creates no form with Application.CreateForm; this is the first one it shows or runs.'
  else if FWindows > 1 then
    Why:= if Form.WiredEvents > 0 then Format('Of the %d forms the project file creates, none has more wired events (%d). Taken as the main window for that.',
      [FWindows, Form.WiredEvents]) else Format('None of the %d forms the project file creates has wired events, and this one is created first.',
      [FWindows]);
  var Step:= NewStep('main', 'The main window: ' + Form.Name, Why);
  Step.Facts:= [FormFact(Form)];
  Step.Links:= [UnitLink(Form.UnitIndex, Form.Name)];
  for var U in CallTargets(Form.UnitIndex) do
  begin
    Step.Links:= Step.Links + [UnitLink(U)];
    Step.Facts:= Step.Facts + ['It calls ' + UnitFact(U)];
  end;
  FSteps:= FSteps + [Step];
end;

{ how many other areas use pArea, or are used by it }
function TTourPlanner.UsedAreas(pArea: Integer; pIncoming: Boolean): Integer;
begin
  var Seen: TArray<Boolean>;
  SetLength(Seen, Length(FModel.Areas));
  Result:= 0;
  for var L in FModel.Links do
  begin
    var Near:= FModel.Units[if pIncoming then L.ToUnit else L.FromUnit].Area;
    var Far:= FModel.Units[if pIncoming then L.FromUnit else L.ToUnit].Area;
    if (L.UsesCount > 0) and (Near = pArea) and (Far <> pArea) and not Seen[Far] then
    begin
      Seen[Far]:= True;
      Inc(Result);
    end;
  end;
end;

{ the layer of the area on the first map; '' when that map has one layer only }
function TTourPlanner.MapRow(pArea: Integer): string;
begin
  Result:= '';
  if FModel.Maps = nil then
    Exit;
  var Rows:= 1;
  var Row:= 0;
  for var Box in FModel.Maps[0].Boxes do
  begin
    if Box.Layer >= Rows then
      Rows:= Box.Layer + 1;
    if TArray.Contains<Integer>(Box.Areas, pArea) then
      Row:= Box.Layer + 1;
  end;
  if (Rows > 1) and (Row > 0) then
    Result:= Format('Row %d of %d on the map, counted from the foundation at the bottom.', [Row, Rows]);
end;

function TTourPlanner.FirstArea(out pWhy: string): Integer;
begin
  if FMain.UnitIndex <> EXPLORER_NONE then
  begin
    pWhy:= 'The walk through the areas begins here, because ' + FMain.Name + ' is in this area.';
    Exit(FModel.Units[FMain.UnitIndex].Area);
  end;
  if FModel.Facts.ProgramUnit <> EXPLORER_NONE then
  begin
    Result:= FModel.Units[FModel.Facts.ProgramUnit].Area;
    if FVisited[Result] then
      Exit(NextArea(pWhy));
    pWhy:= 'The walk through the areas begins here, because the project file is in this area.';
    Exit;
  end;
  var Sizes: TArray<Integer>;
  for var A in FModel.Areas do
    Sizes:= Sizes + [Length(A.Units)];
  pWhy:= 'The index has no project file to start from, so the walk begins with the largest area.';
  Result:= TopPositions(Sizes, 1)[0];
end;

{ the area left that the visited areas use most; EXPLORER_NONE when nothing leads on }
function TTourPlanner.NextArea(out pWhy: string): Integer;
begin
  pWhy:= '';
  var Entries, Named: TArray<Integer>;
  SetLength(Entries, Length(FModel.Areas));
  SetLength(Named, Length(FModel.Areas));
  for var L in FModel.Links do
  begin
    var Target:= FModel.Units[L.ToUnit].Area;  // dl:ok index-possibly-out-of-range@15f3 -- REVIEWED 2026-12-20 an area position of the model: GroupUnits puts every unit in one area and FVisited has one entry for each area
    if FVisited[Target] then
      Continue;
    if L.FromUnit = FModel.Facts.ProgramUnit then
      Inc(Named[Target], L.UsesCount)
    else if FVisited[FModel.Units[L.FromUnit].Area] then
      Inc(Entries[Target], L.UsesCount);
  end;
  var Top:= TopPositions(Entries, 1);
  if Top <> nil then
  begin
    pWhy:= Format('Used %s by the areas you have seen; no area left is used more.', [Counted(Entries[Top[0]], 'time')]);
    Exit(Top[0]);
  end;
  Top:= TopPositions(Named, 1);
  if Top = nil then
    Exit(EXPLORER_NONE);
  pWhy:= Format('The areas you have seen use none of the areas left. The project file names %s of this one, and no area left has more.',
    [Counted(Named[Top[0]], 'unit')]);
  Result:= Top[0];
end;

{ the classes of an area with most members }
procedure TTourPlanner.AddClasses(pArea: Integer; var pStep: TExplorerTourStep);
begin
  var Owners, Places, Members: TArray<Integer>;
  for var U:= 0 to High(FModel.Units) do
    if FModel.Units[U].Area = pArea then
      for var C:= 0 to High(FModel.Units[U].Classes) do
      begin
        Owners:= Owners + [U];
        Places:= Places + [C];
        Members:= Members + [FModel.Units[U].Classes[C].Members];
      end;
  var Top:= TopPositions(Members, AREA_CLASSES);
  for var T:= 0 to High(Top) do
  begin
    var P:= Top[T];
    var Item:= FModel.Units[Owners[P]].Classes[Places[P]];
    if T < AREA_CLASS_LINKS then
      pStep.Links:= pStep.Links + [UnitLink(Owners[P], Item.Name)];
    pStep.Facts:= pStep.Facts + [Format('%s: %s with %s in %s.', [Item.Name, Item.Kind, Counted(Item.Members, 'member'),
      FModel.Units[Owners[P]].Name]) + Described(Item.Summary)];
  end;
end;

procedure TTourPlanner.AddArea(pArea: Integer; const pWhy: string);
begin
  FVisited[pArea]:= True;  // dl:ok index-possibly-out-of-range@d9e4 -- REVIEWED 2026-12-20 an area position of the model: GroupUnits puts every unit in one area and FVisited has one entry for each area
  var Area:= FModel.Areas[pArea];
  var Step:= NewStep('area', 'Area: ' + Area.Name, pWhy);
  Step.Facts:= [Counted(Length(Area.Units), 'unit') + '.'];
  if Length(FModel.Areas) > 1 then
    Step.Facts[0]:= Step.Facts[0] + Format(' It uses %s and is used by %d.', [Counted(UsedAreas(pArea, False), 'other area'),
      UsedAreas(pArea, True)]);
  Step.Links:= [AreaLink(pArea)]; { its rule stands there }
  var Row:= MapRow(pArea);
  if Row <> '' then
    Step.Facts:= Step.Facts + [Row];
  for var I:= 0 to High(Area.Units) do
    if I < AREA_UNITS then
    begin
      Step.Links:= Step.Links + [UnitLink(Area.Units[I])];
      Step.Facts:= Step.Facts + [UnitFact(Area.Units[I])];
    end;
  AddClasses(pArea, Step);
  FSteps:= FSteps + [Step];
end;

procedure TTourPlanner.AddAreas;
begin
  if FModel.Areas = nil then
    Exit;
  var Why: string;
  var Area:= FirstArea(Why);
  if Length(FModel.Areas) = 1 then
    Why:= 'The whole project is one area. Its most used units come first.';
  var Count:= 0;
  while (Area <> EXPLORER_NONE) and (Count < AREA_STEPS) do
  begin
    AddArea(Area, Why);
    Inc(Count);
    Area:= NextArea(Why);
  end;
end;

procedure TTourPlanner.AddBase;
begin
  if Length(FModel.Areas) = 1 then
    Exit; { its area step lists the same units }
  var Users: TArray<Integer>;
  for var U in FModel.Units do
    Users:= Users + [U.Users];
  var Top:= TopPositions(Users, STEP_LINKS);
  if Top = nil then
    Exit;
  var First:= FModel.Units[Top[0]];
  var Step:= NewStep('base', 'What everything rests on', Format('%s is used by %d of the %s; no unit is used by more.',
    [First.Name, First.Users, Counted(Length(FModel.Units) - 1, 'other unit')]));
  for var U in Top do
  begin
    Step.Links:= Step.Links + [UnitLink(U)];
    Step.Facts:= Step.Facts + [UnitFact(U)];
  end;
  FSteps:= FSteps + [Step];
end;

procedure TTourPlanner.AddData;
begin
  var Tables:= FModel.Facts.Tables;
  if Tables = nil then
    Exit;
  var Step:= NewStep(TOUR_DATA, 'The data', Format('The database table %s is read or written by %s; no table by more.',
    [Tables[0].Name, Counted(Tables[0].Routines, 'routine')]));
  for var T in Tables do
    Step.Facts:= Step.Facts + [T.Name + ': ' + Counted(T.Routines, 'routine') + (if T.Units = nil then '.'
      else if Length(T.Units) < EXPLORER_TABLE_UNITS then ', in ' + TableUnitNames(FModel, T)
      else ', mainly in ' + TableUnitNames(FModel, T))];
  { the first unit of every table, then the second ones; each unit once }
  var Named: TArray<Boolean>;
  SetLength(Named, Length(FModel.Units));
  for var Place:= 0 to EXPLORER_TABLE_UNITS - 1 do
    for var T in Tables do
      if (Place < Length(T.Units)) and (Length(Step.Links) < STEP_LINKS) and not Named[T.Units[Place]] then
      begin
        Named[T.Units[Place]]:= True;
        Step.Links:= Step.Links + [UnitLink(T.Units[Place])];
      end;
  FSteps:= FSteps + [Step];
end;

procedure TTourPlanner.AddCare;
begin
  var Routines:= FModel.Facts.Routines;
  if Routines = nil then
    Exit;
  var Step:= NewStep('care', 'Handle with care', Format('%s has %s; no routine has more.',
    [Routines[0].Name, Counted(Routines[0].DecisionPoints, 'decision point')]));
  for var R in Routines do
  begin
    Step.Links:= Step.Links + [UnitLink(R.UnitIndex, R.Name)];
    Step.Facts:= Step.Facts + [Format('%s: %s, line %d.', [R.Name, Counted(R.DecisionPoints, 'decision point'), R.Line])];
  end;
  FSteps:= FSteps + [Step];
end;

procedure TTourPlanner.AddRest;
begin
  var Sizes: TArray<Integer>;
  var Left:= 0;
  for var A:= 0 to High(FModel.Areas) do
  begin
    Sizes:= Sizes + [if FVisited[A] then 0 else Length(FModel.Areas[A].Units)];
    if not FVisited[A] then
      Inc(Left);
  end;
  if Left = 0 then
    Exit;
  var Step:= NewStep('rest', 'Go on alone', Format('The tour did not stop at %d of the %s. The largest come first.',
    [Left, Counted(Length(FModel.Areas), 'area')]));
  for var A in TopPositions(Sizes, STEP_LINKS) do
  begin
    Step.Links:= Step.Links + [AreaLink(A)];
    Step.Facts:= Step.Facts + [FModel.Areas[A].Name + ': ' + Counted(Sizes[A], 'unit') + '.'];
  end;
  if Left > STEP_LINKS then
    Step.Facts:= Step.Facts + [Counted(Left - STEP_LINKS, 'more area') + '.'];
  FSteps:= FSteps + [Step];
end;

function TTourPlanner.Plan: TArray<TExplorerTourStep>;
begin
  AddAbout;
  AddStart;
  AddMain;
  AddAreas;
  AddBase;
  AddData;
  AddCare;
  AddRest;
  Result:= FSteps;
end;

function TableUnitNames(const pModel: TExplorerModel; const pTable: TExplorerTable): string;
begin
  var Names: TArray<string>;
  for var U in pTable.Units do
    Names:= Names + [pModel.Units[U].Name];
  Result:= if Names = nil then '' else string.Join(', ', Names) + '.';
end;

procedure PlanTour(var pModel: TExplorerModel);
begin
  pModel.Tour:= nil;
  if pModel.Units = nil then
    Exit;
  var Planner:= TTourPlanner.Create(pModel);
  try
    pModel.Tour:= Planner.Plan;
  finally
    Planner.Free;
  end;
end;

end.
