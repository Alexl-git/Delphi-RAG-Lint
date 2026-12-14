unit uConstArgUse;

{ 1.69 INBOX3: SCAN_KEY is passed as a call argument at the marked lines (method call on a local,
  in both arms of an if/else, and as an argument of a nested call). usages must list each as a read. }

interface

uses
  uConstArgKeys;

type
  TMetaStore = class
  public
    procedure SetMetaValue(const AKey, AValue: string);
    function GetMetaValue(const AKey: string): string;
  end;

procedure Stamp(AStore: TMetaStore; AIsProject: Boolean);

implementation

procedure TMetaStore.SetMetaValue(const AKey, AValue: string);
begin
end;

function TMetaStore.GetMetaValue(const AKey: string): string;
begin
  Result:= AKey;
end;

procedure Stamp(AStore: TMetaStore; AIsProject: Boolean);
begin
  if AIsProject then
    AStore.SetMetaValue(SCAN_KEY, SCAN_PROJECT) {ARG}
  else
    AStore.SetMetaValue(SCAN_KEY, SCAN_LIBRARY); {ARG}
  AStore.SetMetaValue('copy', AStore.GetMetaValue(SCAN_KEY)); {ARG}
end;

end.