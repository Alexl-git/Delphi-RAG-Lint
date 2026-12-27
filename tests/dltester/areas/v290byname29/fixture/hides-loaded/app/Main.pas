// hides-ancestor-virtual: 1
unit Main;

{ TBase is a control in Types and a plain class in the stranger }

interface

uses
  Types;

type
  TView = class(TBase)
  public
    procedure Invalidate;
  end;

implementation

procedure TView.Invalidate;
begin
  Writeln('draw');
end;

end.
