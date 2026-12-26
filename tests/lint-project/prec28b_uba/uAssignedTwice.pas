unit uAssignedTwice;

{ used-before-assignment: Assigned(X) asked twice (PREC28-B). }

interface

function Merge(ASource, ATarget: TObject): Integer;
function MergeOther(ASource, ATarget: TObject): Integer;

implementation

function Merge(ASource, ATarget: TObject): Integer;
var
  Count: Integer;
begin
  Result := 0;
  if Assigned(ASource) then
    Count := ASource.InstanceSize;
  if ATarget = nil then
    Exit;
  if Assigned(ASource) then
    Result := Count;
end;

function MergeOther(ASource, ATarget: TObject): Integer;
var
  Count: Integer;
begin
  Result := 0;
  if Assigned(ASource) then
    Count := ASource.InstanceSize;
  if Assigned(ATarget) then
    Result := Count; // HIT
end;

end.
