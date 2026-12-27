// with-hides-outer-symbol: 1
unit Main;

{ CurrentBox is one function here and another in the stranger }

interface

uses
  Types;

type
  TView = class
    Width: Integer;
    procedure Resize;
  end;

implementation

procedure TView.Resize;
begin
  with CurrentBox do Width:= 5;
  Writeln(Width);
end;

end.
