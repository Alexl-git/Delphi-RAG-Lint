unit uX1Log;

interface

type
  IX1Logger = interface
    ['{6B1E2B4A-1C2D-4E5F-8A9B-0C1D2E3F4A5B}']
    function Category(const ACat: string): IX1Logger;
    procedure Info(const AMsg: string);
  end;

function X1Log: IX1Logger; overload;
procedure X1Log(const AMsg: string); overload;
procedure X1Log(const AMsg: string; AValue: Integer); overload;
procedure X1Log(const AMsg: string; const AValue: string); overload;
function X1Log(const AMsg, AFmt, AArg: string): string; overload;

function X1Only: IX1Logger;

function X1Need(const AName: string): IX1Logger; overload;
procedure X1Need; overload;

implementation

type
  TX1Logger = class(TInterfacedObject, IX1Logger)
    function Category(const ACat: string): IX1Logger;
    procedure Info(const AMsg: string);
  end;

function TX1Logger.Category(const ACat: string): IX1Logger;
begin
  Result:= Self;
end;

procedure TX1Logger.Info(const AMsg: string);
begin
end;

function X1Log: IX1Logger;
begin
  Result:= TX1Logger.Create;
end;

procedure X1Log(const AMsg: string);
begin
end;

procedure X1Log(const AMsg: string; AValue: Integer);
begin
end;

procedure X1Log(const AMsg: string; const AValue: string);
begin
end;

function X1Log(const AMsg, AFmt, AArg: string): string;
begin
  Result:= AMsg;
end;

function X1Only: IX1Logger;
begin
  Result:= TX1Logger.Create;
end;

function X1Need(const AName: string): IX1Logger;
begin
  Result:= TX1Logger.Create;
end;

procedure X1Need;
begin
end;

end.
