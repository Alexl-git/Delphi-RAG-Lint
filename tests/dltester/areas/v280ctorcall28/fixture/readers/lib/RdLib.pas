unit RdLib;

interface

type
  TLibSource = class
    function LibCount: Integer;
  end;

  TRegistry = class
    function CountKeys: Integer;
  end;

function LibTicks: Integer;
function LibSize(ASize: Integer): Integer;

implementation

function TLibSource.LibCount: Integer;
begin
  Result:= 1;
end;

function TRegistry.CountKeys: Integer;
begin
  Result:= 1;
end;

function LibTicks: Integer;
begin
  Result:= 1;
end;

function LibSize(ASize: Integer): Integer;
begin
  Result:= ASize;
end;

end.
