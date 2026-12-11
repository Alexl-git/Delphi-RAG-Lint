unit LockFields;

{ v169 RC-H-1 fixture of inconsistent-lock-protection (#28). Needs an index: lock and field types are read from it.
  FIRE lines must report, NEAR-MISS lines must stay silent. }

interface

uses
  System.SyncObjs;

type
  TCounter = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
    FName: string;
    FTotal: Int64;
    FFlags: set of Byte;
    FSafe: Integer;
    FMonVal: Integer;
    FPlain: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure Add;
    procedure Reset;
    procedure Rename(const AName: string);
    procedure SetName(const AName: string);
    procedure Bump;
    procedure MonitorSet;
    procedure MonitorClear;
    procedure Both;
    procedure NoteLocked;
  end;

  TOther = class
  private
    FCount: Integer;
  public
    procedure Clear;
  end;

implementation

constructor TCounter.Create;
begin
  FLock := TCriticalSection.Create;
  FCount := 0; // NEAR-MISS constructor
end;

destructor TCounter.Destroy;
begin
  FCount := 0; // NEAR-MISS destructor
  FLock.Free;
  inherited;
end;

procedure TCounter.AfterConstruction;
begin
  inherited;
  FTotal := 0; // NEAR-MISS AfterConstruction
end;

procedure TCounter.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
    FName := 'x';
    FTotal := FTotal + 1;
    Include(FFlags, 1);
    FSafe := 1;
    NoteLocked;
  finally
    FLock.Leave;
  end;
end;

procedure TCounter.Reset;
begin
  FCount := 0; // FIRE inconsistent-lock-protection
  FCount := 1; // NEAR-MISS a second unlocked write in the same method reports once
  Self.FTotal := 0; // FIRE inconsistent-lock-protection
  Exclude(FFlags, 1); // FIRE inconsistent-lock-protection
  FPlain := 0; // NEAR-MISS never written under a lock anywhere
end;

procedure TCounter.Rename(const AName: string);
begin
  FLock.Acquire;
  try
    FName := AName; // NEAR-MISS locked with Acquire / Release
  finally
    FLock.Release;
  end;
  FSafe := 2; // FIRE inconsistent-lock-protection
end;

procedure TCounter.SetName(const AName: string);
var
  FName: string;
begin
  FName := AName; // NEAR-MISS a local hides the field
end;

procedure TCounter.Bump;
begin
  Dec(FCount); // FIRE inconsistent-lock-protection
end;

procedure TCounter.MonitorSet;
begin
  TMonitor.Enter(Self);
  try
    FMonVal := 1; // NEAR-MISS locked with TMonitor
  finally
    TMonitor.Exit(Self);
  end;
end;

procedure TCounter.MonitorClear;
begin
  FMonVal := 0; // FIRE inconsistent-lock-protection
end;

procedure TCounter.Both;
begin
  FLock.Enter;
  FName := 'a'; // NEAR-MISS between Enter and Leave without try
  FLock.Leave;
  FName := 'b'; // FIRE inconsistent-lock-protection
end;

procedure TCounter.NoteLocked;
begin
  FCount := 5; // NEAR-MISS only ever called with the lock held
end;

procedure TOther.Clear;
begin
  FCount := 0; // NEAR-MISS a field of another class
end;

end.
