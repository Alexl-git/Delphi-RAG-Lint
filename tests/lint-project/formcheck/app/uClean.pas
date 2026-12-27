unit uClean;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls;

type
  TCleanForm = class(TForm)
    OkTitle: TLabel;
    OkPages: TPageControl;
    OkOne: TTabSheet;
    OkTwo: TTabSheet;
  end;

implementation

{$R *.dfm}

end.
