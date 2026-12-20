unit LockCopy;

{ lock-record-copied: every "// FIRE" line reports, nothing else does. }

interface

uses
  Winapi.Windows, System.SyncObjs, Spring;

type
  TGate = TRTLCriticalSection;

  THolder = class
  private
    FRaw: TRTLCriticalSection;
    FSpin: TSpinLock;
    FLight: TLightweightMREW;
    FClass: TCriticalSection;
    FRw: ReadWriteLock;
    FCount: Integer;
    procedure ByValue(pLock: TRTLCriticalSection); // FIRE
    procedure ByValueTwo(pCount: Integer; pA, pB: TLightweightMREW); // FIRE
    procedure SpinConst(const pLock: TSpinLock); // FIRE
    procedure SpringByValue(pLock: ReadWriteLock); // FIRE
    procedure ByAlias(pLock: TGate); // FIRE
    procedure ByRef(var pLock: TRTLCriticalSection);
    procedure ByConst(const pLock: TRTLCriticalSection);
    procedure ByPointer(pLock: PRTLCriticalSection);
    procedure ByClass(pLock: TCriticalSection);
  public
    procedure Copies(pOther: THolder);
    procedure Fine;
  end;

implementation

function NewSpin: TSpinLock;
begin
  Result := TSpinLock.Create(True);
end;

procedure FreeByValue(pLock: TSpinLock); // FIRE
begin
  pLock.Enter;
end;

procedure THolder.ByValue(pLock: TRTLCriticalSection);
begin
  EnterCriticalSection(pLock);
end;

procedure THolder.ByValueTwo(pCount: Integer; pA, pB: TLightweightMREW);
begin
  pA.BeginRead;
  FCount := pCount;
  pA.EndRead;
end;

procedure THolder.SpinConst(const pLock: TSpinLock);
begin
  FCount := 0;
end;

procedure THolder.SpringByValue(pLock: ReadWriteLock);
begin
  FCount := 1;
end;

procedure THolder.ByAlias(pLock: TGate);
begin
  EnterCriticalSection(pLock);
end;

procedure THolder.ByRef(var pLock: TRTLCriticalSection);
begin
  EnterCriticalSection(pLock);
end;

procedure THolder.ByConst(const pLock: TRTLCriticalSection);
begin
  FCount := 2;
end;

procedure THolder.ByPointer(pLock: PRTLCriticalSection);
begin
  EnterCriticalSection(pLock^);
end;

procedure THolder.ByClass(pLock: TCriticalSection);
begin
  pLock.Enter;
end;

procedure THolder.Copies(pOther: THolder);
var
  Local: TRTLCriticalSection;
begin
  Local := FRaw; // FIRE
  FSpin := pOther.FSpin; // FIRE
  FLight := pOther.FLight; // FIRE
  FRw := pOther.FRw; // FIRE
  var Inl := FSpin; // FIRE
  Inl.Enter;
  EnterCriticalSection(Local);
end;

procedure THolder.Fine;
begin
  FSpin := TSpinLock.Create(False);
  FSpin := NewSpin;
  FRaw := Default(TRTLCriticalSection);
  FClass := TCriticalSection.Create;
  ByRef(FRaw);
end;

end.
