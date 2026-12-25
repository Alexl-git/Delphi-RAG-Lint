unit uLockPair;

interface

uses
  System.SyncObjs;

type
  TGuarded = class
  private
    FGate: TCriticalSection;
    FValue: Integer;
  public
    procedure Lock;
    procedure Unlock;
    procedure Add(pValue: Integer);
  end;

implementation

procedure TGuarded.Lock;
begin
  FGate.Enter;
end;

procedure TGuarded.Unlock;
begin
  FGate.Leave;
end;

procedure TGuarded.Add(pValue: Integer);
begin
  FGate.Enter; // HIT
  FValue := FValue + pValue;
  FGate.Leave;
end;

end.
