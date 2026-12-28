unit uSkins;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TSkinForm = class(TForm)
    Skin: TdxSkinController;
    HitSkin: TcxButton;
    OkSkin: TcxButton;
  end;

implementation

{$R *.dfm}

end.
