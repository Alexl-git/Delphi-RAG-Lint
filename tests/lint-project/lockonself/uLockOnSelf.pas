unit uLockOnSelf;

{ Fixture of lock-on-shared-object. A line marked HIT must carry the rule; every other line must not. }

interface

uses
  System.SysUtils, System.Classes;

type
  TSharedSelfHit = class
  private
    FCount: Integer;
  public
    procedure Bump;
    function TryBump: Boolean;
    procedure BumpCast;
    procedure BumpLocal;
    procedure BumpAnon;
  end;

  TOuter = class
  public type
    TInner = class
    public
      procedure Bump;
    end;
  end;

  TPrivateLockGood = class
  private
    FLock: TObject;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Bump;
    procedure BumpField;
    procedure Release;
  end;

implementation

type
  TUnitOnlyGood = class
  public
    procedure Bump;
  end;

procedure TSharedSelfHit.Bump;
begin
  TMonitor.Enter(Self); // HIT
  try
    Inc(FCount);
  finally
    TMonitor.Exit(Self);
  end;
end;

function TSharedSelfHit.TryBump: Boolean;
begin
  Result:= TMonitor.TryEnter(Self); // HIT
  if Result then
    TMonitor.Exit(Self);
end;

procedure TSharedSelfHit.BumpCast;
begin
  MonitorEnter(TObject(Self)); // HIT
  MonitorExit(Self);
end;

procedure TSharedSelfHit.BumpLocal;
var
  LLock: TObject;
begin
  LLock:= TObject.Create;
  try
    TMonitor.Enter(LLock);
    TMonitor.Exit(LLock);
  finally
    LLock.Free;
  end;
end;

procedure TSharedSelfHit.BumpAnon;
var
  LProc: TProc;
begin
  LProc:= procedure
    begin
      TMonitor.Enter(Self); // HIT
      TMonitor.Exit(Self);
    end;
  LProc;
end;

procedure TOuter.TInner.Bump;
begin
  TMonitor.Enter(Self); // HIT
  TMonitor.Exit(Self);
end;

constructor TPrivateLockGood.Create;
begin
  inherited Create;
  FLock:= TObject.Create;
end;

destructor TPrivateLockGood.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TPrivateLockGood.Bump;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TPrivateLockGood.BumpField;
begin
  TMonitor.Enter(Self.FLock);
  TMonitor.Exit(Self.FLock);
end;

procedure TPrivateLockGood.Release;
begin
  TMonitor.Exit(Self);
end;

procedure TUnitOnlyGood.Bump;
begin
  TMonitor.Enter(Self);
  TMonitor.Exit(Self);
end;

end.
