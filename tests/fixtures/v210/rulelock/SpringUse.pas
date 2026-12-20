unit SpringUse;

{ The Spring lock records: "// FIRE-KIND" lines report lock-release-kind-mismatch, the line after "// FIRE-NEXT"
  reports lock-empty-region, nothing else reports. }

interface

uses
  Spring;

type
  TUser = class
  private
    FLock: Lock;
    FRw: ReadWriteLock;
    FCount: Integer;
  public
    procedure Wrong;
    procedure Empty;
    procedure Right;
  end;

implementation

procedure TUser.Wrong;
begin
  FRw.EnterRead;
  try
    Inc(FCount);
  finally
    FRw.LeaveWrite; // FIRE-KIND
  end;
end;

procedure TUser.Empty;
begin // FIRE-NEXT
  FLock.Enter;
  FLock.Leave;
end;

procedure TUser.Right;
begin
  FRw.EnterWrite;
  Inc(FCount);
  FRw.LeaveWrite;
  FLock.Enter;
  Inc(FCount);
  FLock.Leave;
end;

end.
