unit uGood;

interface

uses System.SysUtils, System.SyncObjs, System.Classes;
type
  TG = class
  private
    FCS: TCriticalSection;
    FError: string;
    FAct: Boolean;
    procedure SetActive(const Value: Boolean);
  public
    procedure Lock;
    procedure Safe;
    procedure FreeParts(AItem: TObject);
    property Error: string read FError;
    property Active: Boolean read FAct write SetActive;
  end;
implementation
procedure TG.Lock;
begin
  FCS.Enter; // OK criticalsection-not-released
end;
procedure TG.SetActive(const Value: Boolean);
begin
  FAct := Value; // OK property-references-itself
end;
procedure TG.FreeParts(AItem: TObject);
begin
  AItem.Free; // OK free-of-parameter
end;
procedure TG.Safe;
begin
  try
    FreeParts(nil);
  except // OK try-except-swallowed
    on E: Exception do FError := E.Message;
  end;
end;

end.
