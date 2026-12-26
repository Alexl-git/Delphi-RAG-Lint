unit System;

{ A small stand-in for the unit of the RTL. }

interface

type
  TObject = class
  public
    constructor Create;
    procedure Free;
  end;

implementation

constructor TObject.Create;
begin
end;

procedure TObject.Free;
begin
end;

end.
