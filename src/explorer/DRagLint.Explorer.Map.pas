unit DRagLint.Explorer.Map;

{ drag-lint 2.0 -- Project Explorer: which boxes and arrows the maps draw, and in which layer. Pure: no database, no markup.

  FRAME VERSION: one map, one box for each area, all in layer 0, no arrows. Still to fill: the layers, the arrows and the
  folder boxes of a project with more than EXPLORER_MAP_BOXES areas (design section 6, "Map size"). }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Fills pModel.Maps from the areas and the links.</summary>
/// <param name="pModel">A model whose areas are final; only Maps changes.</param>
/// <remarks>Maps[0] always exists. No map has more than EXPLORER_MAP_BOXES boxes, and every area can be reached from Maps[0]
/// through OpensMap or a box that lists its areas. The layers follow the rule of `arch-diagram`.</remarks>
procedure LayOutMap(var pModel: TExplorerModel);

implementation

const
  ROOT_FOLDER = '.';

procedure LayOutMap(var pModel: TExplorerModel);
begin
  var Map:= Default(TExplorerMap);
  Map.Folder:= ROOT_FOLDER;
  for var A:= 0 to High(pModel.Areas) do
  begin
    var Box:= Default(TExplorerBox);
    Box.Name:= pModel.Areas[A].Name;
    Box.Area:= A;
    Box.OpensMap:= EXPLORER_NONE;
    Box.Areas:= [A];
    Box.Order:= A;
    Map.Boxes:= Map.Boxes + [Box];
  end;
  pModel.Maps:= [Map];
end;

end.
