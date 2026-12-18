unit RttiU;

interface

type
  TCtx = record
    function GetType(AClass: TClass): Integer; overload;
    function GetType(AInfo: Pointer): Integer; overload;
  end;

implementation

function TCtx.GetType(AClass: TClass): Integer;
begin
  Result := 1;
end;

function TCtx.GetType(AInfo: Pointer): Integer;
begin
  Result := 2;
end;

end.
