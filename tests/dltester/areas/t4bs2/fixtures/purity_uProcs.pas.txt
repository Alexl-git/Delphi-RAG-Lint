unit uProcs;

interface

uses System.SysUtils, System.Classes;

type
  TPlainProc = procedure;
  TPlainFunc = function: Integer;
  TObjProc = procedure of object;
  TObjFunc = function: Integer of object;
  THolder = class
    FOnGo: TObjProc;
    FGet: TObjFunc;
  end;

var
  GCount: Integer;
  GProc: TPlainProc;

procedure DoWrite;
function GetOne: Integer;
procedure CallTProc;
function CallTFunc: Integer;
procedure CallMethodPtr;
procedure CallParam(pCb: TProc);
procedure CallDirect;
function PureAdd(A, B: Integer): Integer;
procedure AssignOnly;
procedure BareProc;
function BareFunc: Integer;
procedure BareMethod(pHolder: THolder);
procedure BareGlobal;
function BareMember(pHolder: THolder): Integer;
procedure CompareOnly;

implementation

procedure DoWrite;
begin
  GCount := GCount + 1;
end;

function GetOne: Integer;
begin
  Result := 1;
end;

procedure CallTProc;
var
  P: TProc;
begin
  P := DoWrite;
  P();
end;

function CallTFunc: Integer;
var
  F: TFunc<Integer>;
begin
  F := GetOne;
  Result := F();
end;

procedure CallMethodPtr;
var
  M: TNotifyEvent;
begin
  M := nil;
  M(nil);
end;

procedure CallParam(pCb: TProc);
begin
  pCb();
end;

procedure CallDirect;
begin
  DoWrite;
end;

function PureAdd(A, B: Integer): Integer;
begin
  Result := A + B;
end;

procedure AssignOnly;
var
  P: TProc;
begin
  P := DoWrite;
end;

procedure BareProc;
var
  P: TPlainProc;
begin
  P := DoWrite;
  P;
end;

function BareFunc: Integer;
var
  F: TPlainFunc;
begin
  F := GetOne;
  Result := F;
end;

procedure BareMethod(pHolder: THolder);
begin
  pHolder.FOnGo;
end;

procedure BareGlobal;
begin
  GProc;
end;

function BareMember(pHolder: THolder): Integer;
begin
  Result := pHolder.FGet;
end;

procedure CompareOnly;
var
  P: TPlainProc;
begin
  P := DoWrite;
  if Assigned(P) or (@P <> nil) or (P <> nil) then Exit;
end;

end.
