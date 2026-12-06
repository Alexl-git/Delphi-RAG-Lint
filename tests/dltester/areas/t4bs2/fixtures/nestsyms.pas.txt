unit nestsyms;

interface

function OuterOne(const A: string): Integer;
procedure TwinHost;
procedure TwinGuest;

implementation

function OuterOne(const A: string): Integer;
var
  OuterLocal: Integer;
  ResolvedYadf: string ;

  function NestedHelper(const S: string): Integer;
  var
    NestedLocal: Integer;
    NestedOther: Boolean;
  begin
    var InlineOne: Integer := Length(S);
    for var LoopVar := 0 to 1 do NestedLocal := LoopVar;
    NestedOther := InlineOne > 0;
    Result := NestedLocal;
  end;

begin
  OuterLocal := 1;
  ResolvedYadf := A;
  Result := NestedHelper(A) + OuterLocal;
end;

procedure TwinHost;

  function SharedName(const HostArg: string): Boolean;
  var
    HostOnly: Integer;
  begin
    HostOnly := Length(HostArg);
    Result := HostOnly > 0;
  end;

begin
  if SharedName('x') then Exit;
end;

procedure TwinGuest;

  function SharedName(const GuestArg: Integer): Boolean;
  var
    GuestOnly: Integer;
  begin
    GuestOnly := GuestArg;
    Result := GuestOnly > 0;
  end;

begin
  if SharedName(1) then Exit;
end;

end.
