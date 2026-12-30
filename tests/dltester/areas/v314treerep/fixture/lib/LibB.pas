unit LibB;

interface

uses
  LibA;

type
  TTone = LibA.TTone;

  TJar = record
    Size: Integer;
    Lid: Boolean;
  end;

function Spin(pValue: Integer): Integer;

implementation

function Spin(pValue: Integer): Integer;
begin
  Result:= pValue + 1;
end;

end.
