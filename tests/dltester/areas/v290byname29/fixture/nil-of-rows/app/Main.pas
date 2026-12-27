// nil-comparison: 0
unit Main;

{ TRows is an array in Types and a class in the stranger }

interface

uses
  Types;

procedure Show(const ARows: TRows);

implementation

procedure Show(const ARows: TRows);
begin
  if ARows = nil then Writeln('none');
end;

end.
