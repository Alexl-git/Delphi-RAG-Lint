unit CMImpls;

{ Fixture v165 CH1a: the implementations. }

interface

uses
  CMIntf;

type
  TSvcA = class(TInterfacedObject, ISvcA)
    procedure DoA;
  end;

  TSvcB = class(TInterfacedObject, ISvcB)
    procedure DoB;
  end;

  TSvcB2 = class(TInterfacedObject, ISvcB)
    procedure DoB;
  end;

  TSvcD = class(TInterfacedObject, ISvcD)
    procedure DoD;
  end;

implementation

procedure TSvcA.DoA;
begin
end;

procedure TSvcB.DoB;
begin
end;

procedure TSvcB2.DoB;
begin
end;

procedure TSvcD.DoD;
begin
end;

end.