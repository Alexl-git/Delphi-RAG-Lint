// with-hides-outer-symbol: 1
unit Main;

{ the record TBox has a Width in Types and none in the stranger }

interface

uses
  Types;

type
  TView = class
    Width: Integer;
    procedure Resize(ABox: TBox);
  end;

implementation

procedure TView.Resize(ABox: TBox);
begin
  with ABox do Width:= 5;
  Writeln(Width);
end;

end.
