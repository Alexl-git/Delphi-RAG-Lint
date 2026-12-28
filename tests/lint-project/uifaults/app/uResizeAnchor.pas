unit uResizeAnchor;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Grids;

type
  TAnchorForm = class(TForm)
    OkGrid: TStringGrid; // hit unconnected-control

  end;

implementation

{$R *.dfm}


end.
