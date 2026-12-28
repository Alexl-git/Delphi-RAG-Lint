unit uLocks;

interface

uses
  System.SyncObjs;

const
  SPB_USER = #7;
  SPB_PASSWORD = #8; // OK hardcoded-credential
  S_PASSWORD_GET = '_apr_password_get@12'; // OK hardcoded-credential
  ADMIN_PASSWORD = 'Spring2024x'; // HIT hardcoded-credential

type
  TPool = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Pause;
    procedure Proceed;
    procedure Add;
  end;

implementation

constructor TPool.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TPool.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TPool.Pause;
begin
  FLock.Enter; // OK criticalsection-not-released
end;

procedure TPool.Proceed;
begin
  FLock.Leave;
end;

procedure TPool.Add;
begin
  FLock.Enter; // HIT criticalsection-not-released
  Inc(FCount);
  FLock.Leave;
end;

end.
