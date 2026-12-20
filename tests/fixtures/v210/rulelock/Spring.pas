unit Spring;

{ Stand-in with the two lock records of the library unit of this name. }

interface

type
  Lock = record
  private
    fCriticalSection: IInterface;
  public
    procedure Enter;
    procedure Leave;
  end;

  ReadWriteLock = record
  private
    fLock: IInterface;
  public
    procedure EnterRead;
    procedure LeaveRead;
    procedure EnterWrite;
    procedure LeaveWrite;
  end;

implementation

procedure Lock.Enter;
begin
  fCriticalSection := nil;
end;

procedure Lock.Leave;
begin
  fCriticalSection := nil;
end;

procedure ReadWriteLock.EnterRead;
begin
  fLock := nil;
end;

procedure ReadWriteLock.LeaveRead;
begin
  fLock := nil;
end;

procedure ReadWriteLock.EnterWrite;
begin
  fLock := nil;
end;

procedure ReadWriteLock.LeaveWrite;
begin
  fLock := nil;
end;

end.
