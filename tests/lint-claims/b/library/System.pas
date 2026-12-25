unit System;

/// <summary>Stand-in for the platform library in the claim tests: own declarations, only what the marks need.</summary>

interface

type
  TObject = class
  public
    constructor Create;
    procedure Free;
    destructor Destroy; virtual;
  end;

  IInterface = interface
    ['{00000000-0000-0000-C000-000000000046}']
  end;

  TInterfacedObject = class(TObject, IInterface)
  end;

implementation

constructor TObject.Create;
begin
end;

procedure TObject.Free;
begin
  if Self <> nil then
    Destroy;
end;

destructor TObject.Destroy;
begin
end;

end.