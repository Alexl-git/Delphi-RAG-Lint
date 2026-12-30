unit RoAlpha;

interface

uses
  RoLog;

type
  TKilo = class
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Touch;
  end;

  TZulu = class
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Touch;
  end;

  TAble = class
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Touch;
  end;

  TNeverUsed = class
  public
    class constructor Create;
    class destructor Destroy;
  end;

procedure AlphaWork;

implementation

uses
  RoBeta, RoGamma;

var
  GHeld: ILogged;

class constructor TZulu.Create;
begin
  Log('classinit RoAlpha.TZulu');
end;

class destructor TZulu.Destroy;
begin
  Log('classfinal RoAlpha.TZulu');
end;

class procedure TZulu.Touch;
begin
end;

class constructor TAble.Create;
begin
  Log('classinit RoAlpha.TAble');
end;

class destructor TAble.Destroy;
begin
  Log('classfinal RoAlpha.TAble');
end;

class procedure TAble.Touch;
begin
end;

class constructor TNeverUsed.Create;
begin
  Log('classinit RoAlpha.TNeverUsed');
end;

class destructor TNeverUsed.Destroy;
begin
  Log('classfinal RoAlpha.TNeverUsed');
end;

class constructor TKilo.Create;
begin
  Log('classinit RoAlpha.TKilo');
end;

class destructor TKilo.Destroy;
begin
  Log('classfinal RoAlpha.TKilo');
end;

class procedure TKilo.Touch;
begin
end;

procedure AlphaWork;
begin
  BetaWork;
  GammaWork;
end;

initialization
  Log('init RoAlpha');
  GHeld:= TLogged.Create('RoAlpha');
  TKilo.Touch;
  TAble.Touch;
  TZulu.Touch;
finalization
  Log('final RoAlpha');
end.
