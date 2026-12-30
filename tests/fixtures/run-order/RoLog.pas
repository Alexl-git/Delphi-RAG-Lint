unit RoLog;

interface

type
  ILogged = interface
  end;

  TLogged = class(TInterfacedObject, ILogged)
  private
    FName: string;
  public
    constructor Create(const pName: string);
    destructor Destroy; override;
  end;

procedure Log(const pText: string);

implementation

procedure Log(const pText: string);
begin
  Writeln(pText);
end;

constructor TLogged.Create(const pName: string);
begin
  inherited Create;
  FName:= pName;
end;

destructor TLogged.Destroy;
begin
  Log('globals ' + FName);
  inherited Destroy;
end;

initialization
  Log('init RoLog');
finalization
  Log('final RoLog');
end.
