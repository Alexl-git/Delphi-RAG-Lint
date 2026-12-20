unit DRagLint.Explorer.Areas;

{ drag-lint 2.0 -- Project Explorer: groups the units into areas. Pure: no database, no files, integer arithmetic only.

  FRAME VERSION: one area with all units. Still to fill: the folder, split and name family rules (design section 6). }

interface

uses
  DRagLint.Explorer.Types;

/// <summary>Puts every unit into exactly one area.</summary>
/// <param name="pModel">A loaded model with at least one unit; Areas and Units[].Area are filled, nothing else changes.</param>
/// <remarks>Reads Units (Name, RelPath) and Links. Every tie goes to the lower unit position, for areas to the lower Id. The
/// folder comes from RelPath, so a model without paths gives the same areas.</remarks>
procedure GroupUnits(var pModel: TExplorerModel);

implementation

uses
  System.Generics.Collections, System.Generics.Defaults;

const
  ROOT_FOLDER = '.';

procedure GroupUnits(var pModel: TExplorerModel);
begin
  var Area:= Default(TExplorerArea);
  Area.Id:= ROOT_FOLDER;
  Area.Name:= pModel.Project;
  Area.Folder:= ROOT_FOLDER;
  Area.Rule:= 'All units of the project.';
  for var U:= 0 to High(pModel.Units) do
  begin
    pModel.Units[U].Area:= 0;
    Area.Units:= Area.Units + [U];
  end;
  var Units:= pModel.Units;
  TArray.Sort<Integer>(Area.Units, TComparer<Integer>.Construct(
    function(const pLeft, pRight: Integer): Integer
    begin
      Result:= Units[pRight].Users - Units[pLeft].Users;
      if Result = 0 then
        Result:= pLeft - pRight;
    end));
  pModel.Areas:= [Area];
end;

end.
