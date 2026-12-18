unit System;

interface

type
  TObject = class;
  TClass = class of TObject;

  TObject = class
  public
    procedure Free;
    function ClassType: TClass;
  end;

implementation

procedure TObject.Free;
begin
end;

function TObject.ClassType: TClass;
begin
  Result := nil;
end;

end.
