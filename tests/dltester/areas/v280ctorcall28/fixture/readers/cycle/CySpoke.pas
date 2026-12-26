unit CySpoke;

interface

uses
  CyHub;

type
  TSpoke = class
  private
    function GetSize: Integer;
  public
    FHub: THub;
    function Total: Integer;
    property Size: Integer read GetSize;
  end;

function SpokeFree: Integer;

implementation

function TSpoke.GetSize: Integer;
begin
  Result:= 1;
end;

function TSpoke.Total: Integer;
begin
  Result:= 1;
end;

function SpokeFree: Integer;
begin
  Result:= 1;
end;

end.
