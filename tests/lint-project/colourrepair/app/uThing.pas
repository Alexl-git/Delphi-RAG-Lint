unit uThing;

interface

uses
  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids;

type
  TThingForm = class(TForm)
    StayThing: TMyThing;
  end;

var
  ThingForm: TThingForm;

implementation

{$R *.dfm}


end.
