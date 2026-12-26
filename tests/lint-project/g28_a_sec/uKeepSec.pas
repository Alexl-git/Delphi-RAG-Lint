unit uKeepSec;

{ The harmless shapes behind the exemptions: each must stay silent. }

interface

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs;

type
  TGate = class
  private
    FCS: TCriticalSection;
    FN: Integer;
  public
    procedure LockState;
    procedure UnlockState;
    procedure LockAll;
  end;
  TGuard = class
  private
    FLock: TCriticalSection;
  public
    constructor Create(ALock: TCriticalSection);
    destructor Destroy; override;
  end;
  TPlaces = class
    function Digit(AIndex: Integer): PInteger;
    function Stop(AWant: Boolean): PInteger;
    function Either(AWant: Boolean): PInteger;
    function Later(ACount: Integer): PInteger;
  end;

procedure Start;
procedure Narrow(AObj: TObject);

implementation

procedure TGate.LockState;
begin
  FCS.Enter; // OK criticalsection-not-released
  Inc(FN);
end;

procedure TGate.UnlockState;
begin
  Dec(FN);
  FCS.Leave;
end;

procedure TGate.LockAll;
begin
  TMonitor.Enter(Self); // HIT criticalsection-not-released
  Inc(FN);
end;

constructor TGuard.Create(ALock: TCriticalSection);
begin
  inherited Create;
  FLock := ALock;
  ALock.Enter; // OK criticalsection-not-released
end;

destructor TGuard.Destroy;
begin
  FLock.Leave;
  inherited;
end;

procedure Start;
var
  Cmd: string;
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  Cmd := 'notepad.exe';
  UniqueString(Cmd);
  FillChar(SI, SizeOf(SI), 0);
  if not CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI) then // OK unsafe-shellexecute
    raise Exception.Create(Cmd);
end;

procedure Narrow(AObj: TObject);
var
  I: Integer;
begin
  {$IFDEF WIN32} // the {$ELSE} part keeps the address
  I := Integer(AObj); // OK win64-pointer-cast
  {$ELSE}
  I := Integer(AObj);
  {$ENDIF}
  if I = 0 then Exit;
end;

function TPlaces.Digit(AIndex: Integer): PInteger;
const
  Zero: Integer = 0;
begin
  Result := @Zero; // OK address-of-local-returned
end;

function TPlaces.Stop(AWant: Boolean): PInteger;
var
  Head: Integer;
begin
  Result := @Head; // OK address-of-local-returned
  if AWant then
  begin
    Result := nil;
    Exit;
  end;
  Result := nil;
end;

function TPlaces.Either(AWant: Boolean): PInteger;
var
  Head: Integer;
begin
  if AWant then
    Result := @Head // OK address-of-local-returned
  else
    Exit;
  Result := nil;
end;

function TPlaces.Later(ACount: Integer): PInteger;
var
  Head, I: Integer;
begin
  for I := 1 to ACount do
    if I = 1 then
      Result := @Head // HIT address-of-local-returned
    else
      Exit;
  Result := nil;
end;

end.
