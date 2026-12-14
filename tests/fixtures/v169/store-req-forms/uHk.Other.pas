unit uHk.Other;

interface

implementation

uses
  uHk.Plan;

function ShowNothing(APlan: TObject): Boolean;
begin
  Result:= APlan <> nil;
end;

initialization
  uHk.Plan.HkViewHook:= ShowNothing;

end.