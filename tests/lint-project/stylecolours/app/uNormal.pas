unit uNormal;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TNormalForm = class(TForm)
    HitFaint: TEdit;
    OkLarge: TEdit;
    OkName: TPanel;
    OkNoCaption: TPanel;
    HitCaption: TPanel;
    OkOff: TEdit;
  end;

implementation

{$R *.dfm}

end.
