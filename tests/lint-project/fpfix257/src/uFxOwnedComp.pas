unit uFxOwnedComp;

{ free-of-owned-item: a TComponentList extracts a freed component (FreeNotification); the else-branch Free after Add is no double free (the SelectedCharts / OperationAnalysis shape). }

interface

uses
  System.Classes, System.Contnrs;

procedure KeepOrFree(AKeep: Boolean);

implementation

procedure KeepOrFree(AKeep: Boolean);
var
  L    : TComponentList;
  Chart: TComponent;
begin
  L:= TComponentList.Create;
  try
    Chart:= TComponent.Create(nil);
    L.Add(Chart);
    if not AKeep then
      Chart.Free;
  finally
    L.Free;
  end;
end;

end.
