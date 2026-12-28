unit UseOdd;

interface

uses
  Lib.Odd;

procedure Run(AValue: TObject);

implementation

procedure Run(AValue: TObject);
begin
  if Assigned(AValue) then Exit;
end;

end.