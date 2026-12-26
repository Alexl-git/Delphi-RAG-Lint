unit uNeverSet;

{ referenced-never-set: a private field written elsewhere in its unit is set (PREC28-B). }

interface

type
  TConn = class
  private
    FFetches: Integer;
    FEncoding: string;
    FIsStatic: Boolean; // HIT
  public
    function Report: string;
  end;
  TList0 = class
  private
    FClosed: Boolean;
  public
    function IsOpen: Boolean;
  end;
  TReader = class(TList0)
  public
    procedure CloseReader;
  end;
  TCommand = class
  private
    FConn: TConn;
  public
    constructor Create(AConn: TConn);
    procedure Execute;
  end;

procedure UpdateEncoding(AConn: TConn; const AName: string);

implementation

function TConn.Report: string;
begin
  Result:= FEncoding;
  if FFetches = 0 then Result:= Result + ' idle';
  if FIsStatic then Result:= Result + ' static';
end;

function TList0.IsOpen: Boolean;
begin
  Result:= not FClosed;
end;

procedure TReader.CloseReader;
begin
  FClosed:= True;
end;

constructor TCommand.Create(AConn: TConn);
begin
  inherited Create;
  FConn:= AConn;
end;

procedure TCommand.Execute;
begin
  Inc(FConn.FFetches);
end;

procedure UpdateEncoding(AConn: TConn; const AName: string);
begin
  with AConn do
    FEncoding:= AName;
end;

end.