unit uSingle;

{ 2.18, speculative-generality: a class laid out for C++ and a base with a test double are no speculation. }

interface

type
  TStatusTable = class
    Count: Integer;
  end;

  IForeign = class
    vTable: TStatusTable;
  end;

  IForeignStatus = class(IForeign)
    function State: Integer;
  end;

  IForeignStatusImpl = class(IForeignStatus)
    procedure Init; virtual; abstract;
  end;

  TStore = class
    function Load: Integer; virtual;
  end;

  TFakeStore = class(TStore)
    function Load: Integer; override;
  end;

  IClock = interface
    function Now: Integer;
  end;

  TClockStub = class(TInterfacedObject, IClock)
    function Now: Integer;
  end;

  TMockery = class // HIT speculative-generality
    function Laugh: Integer; virtual;
  end;

  TMockeryOfAll = class(TMockery)
    function Laugh: Integer; override;
  end;

implementation

function IForeignStatus.State: Integer;
begin
  Result:= vTable.Count;
end;

function TStore.Load: Integer;
begin
  Result:= 1;
end;

function TFakeStore.Load: Integer;
begin
  Result:= 2;
end;

function TClockStub.Now: Integer;
begin
  Result:= 3;
end;

function TMockery.Laugh: Integer;
begin
  Result:= 4;
end;

function TMockeryOfAll.Laugh: Integer;
begin
  Result:= 5;
end;

end.