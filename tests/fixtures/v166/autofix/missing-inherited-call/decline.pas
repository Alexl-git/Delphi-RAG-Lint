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
  end;

procedure TAfComp.Loaded;
begin FReady:= True; end;

procedure RunAll;
var
  C: TAfComp;
begin
  C:= TAfComp.Create(nil);
  C.Free;
end;

end.
