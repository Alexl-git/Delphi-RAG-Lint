unit Dcl;

interface

uses
  System.SysUtils, System.SyncObjs;

type
  TSingle = class
  end;

function Instance: TSingle;
function InstanceB: TSingle;
function InstanceC: TSingle;
function InstanceD: TSingle;

implementation

var
  GInst: TSingle;
  GInstB: TSingle;
  GInstC: TSingle;
  GInstD: TSingle;
  GLock: TCriticalSection;

function Instance: TSingle;
begin
  if GInst = nil then  // FIRE double-checked-locking
  begin
    GLock.Enter;
    try
      if GInst = nil then
        GInst := TSingle.Create;
    finally
      GLock.Leave;
    end;
  end;
  Result := GInst;
end;

function InstanceB: TSingle;
begin
  if not Assigned(GInstB) then  // FIRE double-checked-locking
  begin
    TMonitor.Enter(GLock);
    try
      if not Assigned(GInstB) then
      begin
        GInstB := TSingle.Create;
      end;
    finally
      TMonitor.Exit(GLock);
    end;
  end;
  Result := GInstB;
end;

function InstanceC: TSingle;
begin
  GLock.Enter;
  try
    if GInstC = nil then
      GInstC := TSingle.Create;
  finally
    GLock.Leave;
  end;
  Result := GInstC;
end;

function InstanceD: TSingle;
var
  New: TSingle;
begin
  if GInstD = nil then
  begin
    New := TSingle.Create;
    if TInterlocked.CompareExchange(Pointer(GInstD), Pointer(New), nil) <> nil then
      New.Free;
  end;
  Result := GInstD;
end;

end.
