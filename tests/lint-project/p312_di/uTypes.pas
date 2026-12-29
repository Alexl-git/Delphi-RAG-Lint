unit uTypes;

interface

type
  IClock = interface
    ['{0B3F5D0A-6B1C-4E0A-9A51-1F4B6B0F2A11}']
    function Ticks: Integer;
  end;

  TClock = class(TInterfacedObject, IClock)
    function Ticks: Integer;
  end;

  TSlowClock = class(TInterfacedObject, IClock)
    function Ticks: Integer;
  end;

implementation

function TClock.Ticks: Integer;
begin
  Result := 1;
end;

function TSlowClock.Ticks: Integer;
begin
  Result := 2;
end;

end.
