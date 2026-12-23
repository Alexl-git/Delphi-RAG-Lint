unit uFxOwnedObj;

{ free-of-owned-item: POSITIVE CONTROL -- a TObjectList has no free notification, Add then Free is a real double free. }

interface

uses
  System.Classes, System.Contnrs;

procedure KeepOrFree(AKeep: Boolean);

implementation

procedure KeepOrFree(AKeep: Boolean);
var
  L    : TObjectList;
  Chart: TObject;
begin
  L:= TObjectList.Create;
  try
    Chart:= TObject.Create;
    L.Add(Chart);
    if not AKeep then
      Chart.Free;
  finally
    L.Free;
  end;
end;

end.
