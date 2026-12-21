unit X6Logging;

interface

type
  IX6Logger = interface
    ['{7C2F3C5B-2D3E-4F60-9BAC-1D2E3F4A5B6C}']
    procedure Info(const AMsg: string);
  end;

function X6Log: IX6Logger; overload;
procedure X6Log(const AMsg: string); overload;

function X6Hide: IX6Logger; overload;

implementation

type
  TX6Logger = class(TInterfacedObject, IX6Logger)
    procedure Info(const AMsg: string);
  end;

procedure TX6Logger.Info(const AMsg: string);
begin
end;

function X6Log: IX6Logger;
begin
  Result:= TX6Logger.Create;
end;

procedure X6Log(const AMsg: string);
begin
end;

function X6Hide: IX6Logger;
begin
  Result:= TX6Logger.Create;
end;

end.
