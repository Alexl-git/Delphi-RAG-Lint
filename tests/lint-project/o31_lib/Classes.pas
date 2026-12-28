unit Classes;

interface

type
  TComponent = class(TObject)
  end;
  TComponentClass = class of TComponent;

procedure RegisterComponents(const APage: string; const AClasses: array of TComponentClass);

implementation

procedure RegisterComponents(const APage: string; const AClasses: array of TComponentClass);
begin
end;

end.