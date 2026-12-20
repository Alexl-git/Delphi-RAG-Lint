unit ComHelp;

{ COM initialisation the units of this folder share; no finding of its own. }

interface

uses
  Winapi.ActiveX, System.Classes;

type
  TComThreadBase = class(TThread)
  protected
    procedure Work; virtual; abstract;
    procedure Execute; override;
  end;

  TComGuard = class
  public
    constructor Create;
    destructor Destroy; override;
  end;

procedure StartComHere;

implementation

procedure StartComHere;
begin
  CoInitialize(nil);
end;

procedure TComThreadBase.Execute;
begin
  CoInitialize(nil);
end;

constructor TComGuard.Create;
begin
  CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
end;

destructor TComGuard.Destroy;
begin
  CoUninitialize;
  inherited;
end;

end.
