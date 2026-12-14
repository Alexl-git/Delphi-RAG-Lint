unit uSrHost;

{ STORE-REQ fixture (1.69): the host side of the four FORMS-REACH-2 store requests.
  R4: a procedure-variable hook declared here, bound in uSrImpl through a unit-qualified
      write (uSrHost.SrEditHook:= SrShowEditor) and called here (SrEditHook(Self)).
  R4b: the same shape, bound WITHOUT the unit qualifier (SrViewHook:= SrShowViewer). }

interface

type
  TSrEditHook = function(APlan: TObject): Boolean;

  TSrKindBase = class
  protected
    FKind: TClass;
  end;

  TSrPlan = class
  public
    procedure EditForm;
    procedure ViewForm;
  end;

var
  SrEditHook: TSrEditHook;
  SrViewHook: TSrEditHook;

implementation

procedure TSrPlan.EditForm;
begin
  if Assigned(SrEditHook) then
    SrEditHook(Self);
end;

procedure TSrPlan.ViewForm;
begin
  if Assigned(SrViewHook) then
    SrViewHook(Self);
end;

end.
