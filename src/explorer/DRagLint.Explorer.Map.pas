unit DRagLint.Explorer.Map;

{ drag-lint 2.0 -- Project Explorer: which boxes and arrows the maps draw, and in which layer. Pure: no database, no markup.

  One map for the project. With more than EXPLORER_MAP_BOXES areas its boxes are folders, and a folder of two or more areas
  opens a map of its own, built by the same rule (design section 6, "Map size"). Boxes are in the order "most units first,
  then name", which is also the order that MeasureLayers needs to break a tie. }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Fills pModel.Maps from the areas and the links.</summary>
/// <param name="pModel">A model whose areas are final; only Maps changes.</param>
/// <remarks>
/// Maps[0] always exists. No map has more than EXPLORER_MAP_BOXES boxes, and every area can be reached from Maps[0]
/// through OpensMap or a box that lists its areas. The layers follow the rule of `arch-diagram` (MeasureLayers). Two maps have
/// the same Folder when a folder holds both sub-folders and several areas of its own.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Explorer.BuildExplorerModel (DRagLint.CLI.Explorer.pas)</para>
/// <para>Calls: DRagLint.Explorer.Map.TMapBuilder.AddMap, DRagLint.Explorer.Map.TMapBuilder.Create, DRagLint.Explorer.Map.TMapBuilder.Maps</para>
/// <seealso cref="DRagLint.Explorer.Map.TMapBuilder.AddMap"/>
/// <seealso cref="DRagLint.Explorer.Map.TMapBuilder.Create"/>
/// <seealso cref="DRagLint.Explorer.Map.TMapBuilder.Maps"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure LayOutMap(var pModel: TExplorerModel);

implementation

uses
  System.SysUtils, System.Math, System.Generics.Collections, System.Generics.Defaults, DRagLint.Charts.ArchDiagram;

const
  ROOT_FOLDER = '.';
  ROOT_NAME = 'top folder';
  OWN_UNITS = '%s (own units)';
  REST_NAME = 'other areas (%d)';
  ARROW_KIND: array[TArchEdgeKind] of TExplorerArrowKind = (eakForward, eakBack, eakTangle);

type
  TMapBuilder = class
  private
    FModel: TExplorerModel;
    FMaps: TList<TExplorerMap>;
    function UnitCount(const pAreas: TArray<Integer>): Integer;
    function FolderAt(pArea, pLevel: Integer): string;
    function Grouped(const pAreas: TArray<Integer>; pLevel: Integer): TArray<TExplorerBox>;
    function BoxesOf(const pAreas: TArray<Integer>): TArray<TExplorerBox>;
    function ShownName(const pBox: TExplorerBox; const pFolder: string): string;
    procedure SortBoxes(var pBoxes: TArray<TExplorerBox>);
    procedure AddArrows(var pMap: TExplorerMap);
  public
    constructor Create(const pModel: TExplorerModel);
    destructor Destroy; override;
    procedure AddMap(const pFolder: string; const pAreas: TArray<Integer>);
    function Maps: TArray<TExplorerMap>;
  end;

function MakeBox(const pName: string; const pAreas: TArray<Integer>): TExplorerBox;
begin
  Result:= Default(TExplorerBox);
  Result.Name:= pName;
  Result.Area:= if Length(pAreas) = 1 then pAreas[0] else EXPLORER_NONE;
  Result.OpensMap:= EXPLORER_NONE;
  Result.Areas:= pAreas;
end;

constructor TMapBuilder.Create(const pModel: TExplorerModel);
begin
  inherited Create;
  FModel:= pModel;
  FMaps:= TList<TExplorerMap>.Create;
end;

destructor TMapBuilder.Destroy;
begin
  FMaps.Free;
  inherited Destroy;
end;

function TMapBuilder.Maps: TArray<TExplorerMap>;
begin
  Result:= FMaps.ToArray;
end;

function TMapBuilder.UnitCount(const pAreas: TArray<Integer>): Integer;
begin
  Result:= 0;
  for var A in pAreas do
    Inc(Result, Length(FModel.Areas[A].Units));
end;

{ the first pLevel parts of the folder of an area }
function TMapBuilder.FolderAt(pArea, pLevel: Integer): string;
begin
  var Parts:= FModel.Areas[pArea].Folder.Split(['/']);
  SetLength(Parts, Min(Length(Parts), pLevel));
  Result:= string.Join('/', Parts);
end;

{ one box for each folder at pLevel, named by that folder }
function TMapBuilder.Grouped(const pAreas: TArray<Integer>; pLevel: Integer): TArray<TExplorerBox>;
begin
  Result:= [];
  var Members:= TDictionary<string, TArray<Integer>>.Create;
  try
    var Folders: TArray<string>:= [];
    for var A in pAreas do
    begin
      var Folder:= FolderAt(A, pLevel);
      var Known: TArray<Integer>;
      if not Members.TryGetValue(Folder, Known) then
        Folders:= Folders + [Folder];
      Members.AddOrSetValue(Folder, Known + [A]);
    end;
    for var Folder in Folders do
      Result:= Result + [MakeBox(Folder, Members[Folder])];
  finally
    Members.Free;
  end;
end;

{ The deepest folder level that gives 2 to EXPLORER_MAP_BOXES boxes; else the first level that gives more; else one box for
  each area. With two or more boxes each holds fewer areas than pAreas, so the recursion of AddMap ends. }
function TMapBuilder.BoxesOf(const pAreas: TArray<Integer>): TArray<TExplorerBox>;
begin
  Result:= [];
  if Length(pAreas) > EXPLORER_MAP_BOXES then
  begin
    var Deepest:= 0;
    for var A in pAreas do
      Deepest:= Max(Deepest, Length(FModel.Areas[A].Folder.Split(['/'])));
    for var Level:= 1 to Deepest do
    begin
      var Boxes:= Grouped(pAreas, Level);
      if (Length(Boxes) > 1) and ((Length(Boxes) <= EXPLORER_MAP_BOXES) or (Result = nil)) then
        Result:= Boxes;
    end;
  end;
  if Result = nil then
    for var A in pAreas do
      Result:= Result + [MakeBox('', [A])];
end;

{ pFolder is the folder of the map the box stands on }
function TMapBuilder.ShownName(const pBox: TExplorerBox; const pFolder: string): string;
begin
  if pBox.Area <> EXPLORER_NONE then
    Exit(FModel.Areas[pBox.Area].Name);
  if pBox.Name = ROOT_FOLDER then
    Exit(ROOT_NAME);
  Result:= if pBox.Name = pFolder then Format(OWN_UNITS, [pFolder]) else pBox.Name;
end;

procedure TMapBuilder.SortBoxes(var pBoxes: TArray<TExplorerBox>);
begin
  TArray.Sort<TExplorerBox>(pBoxes, TComparer<TExplorerBox>.Construct(
    function(const pA, pB: TExplorerBox): Integer
    begin
      Result:= UnitCount(pB.Areas) - UnitCount(pA.Areas);
      if Result = 0 then
        Result:= CompareStr(pA.Name, pB.Name);
      if Result = 0 then
        Result:= pA.Areas[0] - pB.Areas[0];
    end));
end;

{ True when there were too many boxes: the last one then lists the areas of all that did not fit }
function CutBoxes(var pBoxes: TArray<TExplorerBox>): Boolean;
begin
  Result:= Length(pBoxes) > EXPLORER_MAP_BOXES;
  if not Result then
    Exit;
  var Rest: TArray<Integer>:= [];
  for var B:= EXPLORER_MAP_BOXES - 1 to High(pBoxes) do
    Rest:= Rest + pBoxes[B].Areas;
  TArray.Sort<Integer>(Rest);
  SetLength(pBoxes, EXPLORER_MAP_BOXES);
  pBoxes[High(pBoxes)]:= MakeBox(Format(REST_NAME, [Length(Rest)]), Rest);
end;

procedure TMapBuilder.AddArrows(var pMap: TExplorerMap);
begin
  var N:= Length(pMap.Boxes);
  var BoxOfArea: TArray<Integer>;
  SetLength(BoxOfArea, Length(FModel.Areas));
  for var A:= 0 to High(BoxOfArea) do
    BoxOfArea[A]:= EXPLORER_NONE;
  var Names: TArray<string>;
  SetLength(Names, N);
  for var B:= 0 to N - 1 do
  begin
    Names[B]:= pMap.Boxes[B].Name;
    for var A in pMap.Boxes[B].Areas do
      BoxOfArea[A]:= B;
  end;
  var Weight: TArray<TArray<Integer>>;
  SetLength(Weight, N, N);
  for var Link in FModel.Links do
  begin
    var FromBox:= BoxOfArea[FModel.Units[Link.FromUnit].Area];
    var ToBox:= BoxOfArea[FModel.Units[Link.ToUnit].Area];
    if (FromBox <> EXPLORER_NONE) and (ToBox <> EXPLORER_NONE) and (FromBox <> ToBox) then
      Inc(Weight[FromBox][ToBox], Link.UsesCount);
  end;
  var Layers:= MeasureLayers(Names, Weight);
  for var B:= 0 to N - 1 do
  begin
    pMap.Boxes[B].Layer:= Layers.Layer[B];
    pMap.Boxes[B].Order:= Layers.Order[B];
    for var T:= 0 to N - 1 do
      if Weight[B][T] > 0 then
      begin
        var Arrow: TExplorerArrow;
        Arrow.FromBox:= B;
        Arrow.ToBox:= T;
        Arrow.UsesCount:= Weight[B][T];
        Arrow.Kind:= ARROW_KIND[Layers.Kind[B][T]];
        pMap.Arrows:= pMap.Arrows + [Arrow];
      end;
  end;
end;

procedure TMapBuilder.AddMap(const pFolder: string; const pAreas: TArray<Integer>);
begin
  var Map:= Default(TExplorerMap);
  Map.Folder:= pFolder;
  Map.Boxes:= BoxesOf(pAreas);
  SortBoxes(Map.Boxes);
  var HasRest:= CutBoxes(Map.Boxes);
  var Place:= FMaps.Add(Map);
  for var B:= 0 to High(Map.Boxes) do
  begin
    var Folder:= Map.Boxes[B].Name;
    var IsRest:= HasRest and (B = High(Map.Boxes));
    if not IsRest then
      Map.Boxes[B].Name:= ShownName(Map.Boxes[B], pFolder);
    if (Map.Boxes[B].Area <> EXPLORER_NONE) or IsRest then
      Continue;
    Map.Boxes[B].OpensMap:= FMaps.Count;  // dl:ok assignment-narrows@9d86 -- REVIEWED 2026-12-20 v200 SELFLINT: a map index of one project, far below High(Integer)
    AddMap(Folder, Map.Boxes[B].Areas);
  end;
  AddArrows(Map);
  FMaps[Place]:= Map;
end;

procedure LayOutMap(var pModel: TExplorerModel);
begin
  var All: TArray<Integer>;
  SetLength(All, Length(pModel.Areas));
  for var A:= 0 to High(All) do
    All[A]:= A;
  var Builder:= TMapBuilder.Create(pModel);
  try
    Builder.AddMap(ROOT_FOLDER, All);
    pModel.Maps:= Builder.Maps;
  finally
    Builder.Free;
  end;
end;

end.
