unit uHk.Plan;

interface

type
  THkHook = function(APlan: TObject): Boolean;

  THkPlan = class
  public
    procedure EditForm;
    procedure ViewForm;
  end;

var
  HkEditHook: THkHook;
  HkViewHook: THkHook;

implementation

procedure THkPlan.EditForm;
begin
  if Assigned(HkEditHook) then
    HkEditHook(Self);
end;

procedure THkPlan.ViewForm;
begin
  if Assigned(HkViewHook) then
    HkViewHook(Self);
end;

end.