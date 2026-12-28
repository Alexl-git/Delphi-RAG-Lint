unit uScaled;

{ A form saved at 120 dpi: 13 pixels are 8 points. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TScaledForm = class(TForm)
    OkEightPoints: TLabel;
    HitSevenPoints: TLabel;
  end;

implementation

{$R *.dfm}

end.
