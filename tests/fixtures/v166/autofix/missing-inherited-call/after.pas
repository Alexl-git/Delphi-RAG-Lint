unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes;

type
  TAfComp = class(TComponent)
  private
    FReady: Boolean;
  protected
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

procedure TAfComp.Loaded;
begin
  inherited;
  FReady:= True;
end;

procedure TAfComp.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if AComponent = nil then Exit;
  FReady:= False;
end;

procedure RunAll;
var
  C: TAfComp;
begin
  C:= TAfComp.Create(nil);
  C.Free;
end;

end.
