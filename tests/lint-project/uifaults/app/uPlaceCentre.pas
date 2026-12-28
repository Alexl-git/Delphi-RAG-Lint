unit uPlaceCentre;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TCentreForm = class(TForm)
    { the only button: nobody asks for its answer }
    OkAbout: TButton;
  end;

implementation

{$R *.dfm}


end.
