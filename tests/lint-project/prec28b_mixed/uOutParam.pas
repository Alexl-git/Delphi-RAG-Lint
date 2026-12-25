unit uOutParam;

{ out-param-not-set: a bare inherited hands the parameters on (PREC28-B). }

interface

type
  TBase = class
    function Find(const AKey: string; out AValue: Integer): Boolean; virtual;
  end;
  TChild = class(TBase)
    function Find(const AKey: string; out AValue: Integer): Boolean; override;
    function Peek(const AKey: string; out AValue: Integer): Boolean;
  end;

implementation

function TBase.Find(const AKey: string; out AValue: Integer): Boolean;
begin
  AValue:= Length(AKey);
  Result:= AValue > 0;
end;

function TChild.Find(const AKey: string; out AValue: Integer): Boolean;
begin
  Result:= inherited;
end;

function TChild.Peek(const AKey: string; out AValue: Integer): Boolean; // HIT
begin
  Result:= AKey <> '';
end;

end.