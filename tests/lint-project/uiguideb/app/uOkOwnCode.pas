unit uOkOwnCode;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, Vcl.Menus, Vcl.ActnList;

type
  TOkOwnCode = class(TForm)
    constructor Create(AOwner: TComponent); override;
  end;

var
  OkOwnCode: TOkOwnCode;

implementation

{$R *.dfm}

constructor TOkOwnCode.Create(AOwner: TComponent);
begin
  inherited;
  Position:= poScreenCenter;
end;

end.
