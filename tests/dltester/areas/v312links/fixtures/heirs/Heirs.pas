unit Heirs;

interface

uses
  Flows;

type
  TFlowHelper = class helper for TFlow
    procedure PutInt(AValue: Integer);
    procedure Lock;
  end;

  TThing = class
    Count: Integer;
  end;

  TThingClass = class of TThing;

procedure Work(ADeep: TDeepFlow; APlain: TFlow; AKind: TThingClass);

implementation

procedure Work(ADeep: TDeepFlow; APlain: TFlow; AKind: TThingClass);
begin
  APlain.PutInt(1);
  ADeep.PutInt(2);
  ADeep.Lock;
  if AKind.ClassName = '' then Exit;
end;

end.