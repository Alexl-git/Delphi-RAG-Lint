unit uThird;

interface

type
  INamed = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1C11}']
    function GetName: string;
  end;
  TNamedBase = class(TFromNowhere)
  end;
  TNamed = class(TNamedBase, INamed)
    function INamed.GetName = GetFooName; // OK unit-missing-from-uses
    procedure Run;
  end;
  TAlone = class
    procedure Run;
  end;

implementation

procedure TNamed.Run;
begin
  OpenGate; // OK unit-missing-from-uses
  if TMissing.Create = nil then Writeln; // HIT unit-missing-from-uses
end;

procedure TAlone.Run;
begin
  OpenGate; // HIT unit-missing-from-uses
end;

procedure Plain;
begin
  OpenGate; // HIT unit-missing-from-uses
end;

end.