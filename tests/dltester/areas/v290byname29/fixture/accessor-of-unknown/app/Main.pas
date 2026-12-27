// property-accessor-name: 0
unit Main;

{ TBase comes from a class that no index has, in the stranger it is a plain class }

interface

uses
  Types;

type
  TView = class(TBase)
  private
    FCount: Integer;
    function GetzCount: Integer;
    procedure SetzCount(AValue: Integer);
  public
    property Count: Integer read GetzCount write SetzCount;
  end;

implementation

function TView.GetzCount: Integer;
begin
  Result:= FCount;
end;

procedure TView.SetzCount(AValue: Integer);
begin
  FCount:= AValue;
end;

end.
