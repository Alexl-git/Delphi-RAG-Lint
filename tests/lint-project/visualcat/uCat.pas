unit uCat;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, System.Classes, Vcl.Controls;

type
  TCatForm = class(TForm)
    NameLabel: TLabel;
    NameEdit: TEdit;
    CityEdit: TEdit;
    StreetEdit: TEdit;
    TwinEdit: TEdit;
  end;

implementation

{$R *.dfm}

end.
