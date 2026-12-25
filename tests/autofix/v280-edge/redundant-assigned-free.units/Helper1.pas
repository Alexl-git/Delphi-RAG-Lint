unit Helper1;

interface

type
  TBase = class
    Name: string;
  end;

  { a class helper: every descendant of TBase gets this Free }
  TBaseHelper = class helper for TBase
    procedure Free;
  end;

  TPlain = class
    Name: string;
    destructor Destroy; override;
  end;

  TNumbers = array of Integer;

  TNumbersHelper = record helper for TNumbers
    procedure Free;
  end;

implementation

procedure TBaseHelper.Free;
begin
  if Self = nil then
    Writeln('helper was given nil')
  else
  begin
    Writeln('helper frees ', Name);
    inherited Free;
  end;
end;

destructor TPlain.Destroy;
begin
  Writeln('plain gone');
  inherited;
end;

procedure TNumbersHelper.Free;
begin
  Writeln('numbers ', Length(Self));
  Self:= nil;
end;

end.