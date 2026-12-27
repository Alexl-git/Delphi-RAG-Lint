// with-hides-outer-symbol: 0
unit Main;

{ the field Box of TView is a TBox here; a class TView of the stranger has another field Box }

interface

uses
  Types;

type
  TView = class
    Width: Integer;
    function Box: TBox;
    procedure Resize;
  end;

implementation

function TView.Box: TBox;
begin
  Result:= nil;
end;

procedure TView.Resize;
begin
  with Box do Width:= 5;
  Writeln(Width);
end;

end.
