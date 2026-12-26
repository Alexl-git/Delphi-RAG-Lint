unit uCallback;

interface

uses
  Winapi.Windows, System.SysUtils;

type
  EStop = class(Exception);
  TStep = function(AValue: Integer): Integer; stdcall;

procedure ListWindows;

implementation

procedure Check(AParam: LPARAM);
begin
  if AParam = 0 then
    raise EStop.Create('no list');
end;

procedure CheckTwice(AParam: LPARAM);
begin
  Check(AParam);
end;

procedure CheckQuietly(AParam: LPARAM);
begin
  try
    Check(AParam);
  except
    OutputDebugString('no list');
  end;
end;

function RaisesItself(AWnd: HWND; AParam: LPARAM): BOOL; stdcall; // HIT
begin
  if AParam = 0 then
    raise EStop.Create('no list');
  Result := True;
end;

function RaisesBelow(AWnd: HWND; AParam: LPARAM): BOOL; stdcall; // HIT
begin
  try
    CheckTwice(AParam);
  finally
    Result := True;
  end;
end;

function CatchesAll(AWnd: HWND; AParam: LPARAM): BOOL; stdcall;
begin
  try
    CheckTwice(AParam);
    if AWnd = 0 then
      raise EStop.Create('no window');
    Result := True;
  except
    Result := False;
  end;
end;

function CatchesBelow(AWnd: HWND; AParam: LPARAM): BOOL; stdcall;
begin
  CheckQuietly(AParam);
  Result := True;
end;

{ its address goes to a routine of this project: Delphi code may let an exception through }
function ForDelphi(AValue: Integer): Integer; stdcall;
begin
  if AValue = 0 then
    raise EStop.Create('no value');
  Result := AValue;
end;

{ its address stays in a variable: who calls it is not known }
function ForVariable(AValue: Integer): Integer; stdcall;
begin
  if AValue = 0 then
    raise EStop.Create('no value');
  Result := AValue;
end;

{ its address goes into a record that Windows reads }
function InRecord(AWnd: HWND; AMessage: UINT; AParam: WPARAM; ALong: LPARAM): LRESULT; stdcall; // HIT
begin
  if AParam = 0 then
    raise EStop.Create('no value');
  Result := DefWindowProc(AWnd, AMessage, AParam, ALong);
end;

{ its address goes to Windows by way of a local variable }
function ByWayOfLocal(AWnd: HWND; AParam: LPARAM): BOOL; stdcall; // HIT
begin
  CheckTwice(AParam);
  Result := True;
end;

var
  Step: TStep = ForVariable;
  Other: TStep;

{ nobody takes its address }
function NotGiven(AValue: Integer): Integer; stdcall;
begin
  if AValue = 0 then
    raise EStop.Create('no value');
  Result := AValue;
end;

function RunStep(AStep: Pointer): Integer;
begin
  Result := TStep(AStep)(NotGiven(1));
end;

procedure ListWindows;
var
  Data: TWndClass;
  Proc: Pointer;
begin
  Proc := @ByWayOfLocal;
  EnumWindows(Proc, 1);
  Data.lpfnWndProc := @InRecord;
  RegisterClass(Data);
  Other := ForVariable;
  EnumWindows(@RaisesItself, 1);
  EnumWindows(@RaisesBelow, 1);
  EnumWindows(@CatchesAll, 1);
  EnumWindows(@CatchesBelow, 1);
  RunStep(@ForDelphi);
end;

end.
