unit System;

{ Stand-in for the RTL unit: some rules answer only when the library has it. }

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
