unit uP22Raise;

{ PERF22A fixture: four raise shapes the doc miners resolve through the store --
  a dotted constructor (EP22One.Create), a dotted class-method factory
  (TP22Maker.MakeError), and a bare factory call (P22Factory). }

interface

type
  EP22Base = class
  public
    Msg: string;
  end;

  EP22One = class(EP22Base)
  public
    constructor Create(const AMsg: string);
  end;

  EP22Two = class(EP22Base)
  public
    constructor Create(const AMsg: string);
  end;

  TP22Maker = class
  public
    class function MakeError(const AMsg: string): EP22Two;
  end;

function P22Factory(const AMsg: string): EP22One;
procedure P22A;
procedure P22B;
procedure P22C;
procedure P22D;

implementation

constructor EP22One.Create(const AMsg: string);
begin
  inherited Create;
  Msg:= AMsg;
end;

constructor EP22Two.Create(const AMsg: string);
begin
  inherited Create;
  Msg:= AMsg;
end;

class function TP22Maker.MakeError(const AMsg: string): EP22Two;
begin
  Result:= EP22Two.Create(AMsg);
end;

function P22Factory(const AMsg: string): EP22One;
begin
  Result:= EP22One.Create(AMsg);
end;

procedure P22A;
begin
  raise EP22One.Create('a');
end;

procedure P22B;
begin
  raise EP22Two.Create('b');
end;

procedure P22C;
begin
  raise TP22Maker.MakeError('c');
end;

procedure P22D;
begin
  raise P22Factory('d');
end;

end.