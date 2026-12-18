unit webroutes;

// Fixture of rule web-route-any-method, form-file side: the sibling webroutes.dfm streams the action items; the items
// named Fire* have no MethodType line (mtAny, the default, is not streamed) and must report at their item line, every
// other item must stay silent.

interface

uses
  System.Classes, Web.HTTPApp;

type
  TWebModuleRoutes = class(TWebModule)
    procedure FireAnyAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
  end;

var
  WebModuleRoutes: TWebModuleRoutes;

implementation

{$R *.dfm}

procedure TWebModuleRoutes.FireAnyAction(Sender: TObject; Request: TWebRequest; Response: TWebResponse; var Handled: Boolean);
begin
  Handled := True;
end;

end.