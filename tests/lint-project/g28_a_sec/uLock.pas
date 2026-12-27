unit uLock;

interface

uses System.SyncObjs;
type
  TStore = class
  private
    FCS: TCriticalSection;
    FN: Integer;
  public
    procedure UpdateLockState;
    procedure BeginUpdateTotals;
    constructor Create;
  end;
implementation
constructor TStore.Create;
begin
  inherited Create;
  FCS := TCriticalSection.Create;
  FCS.Enter; // HIT criticalsection-not-released
  FN := 1;
end;
procedure TStore.UpdateLockState;
begin
  FCS.Enter; // HIT criticalsection-not-released
  Inc(FN);
end;
procedure TStore.BeginUpdateTotals;
begin
  FCS.Enter; // HIT criticalsection-not-released
  Inc(FN);
end;

end.
