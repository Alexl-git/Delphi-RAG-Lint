// unused-guard-interface: 0
unit Main;

{ Lock gives an object of a class of Types, no guard; the IGuard of the stranger is an interface. }

interface

uses
  Types;

type
  TCache = class
  strict private
    FCount: Integer;
    FGuard: IGuard;
  public
    function Lock: IGuard;
    procedure Clear;
    property Count: Integer read FCount;
  end;

implementation

function TCache.Lock: IGuard;
begin
  Result:= FGuard;
end;

procedure TCache.Clear;
begin
  Lock;
  FCount:= 0;
end;

end.
