unit uPart;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.DBCtrls, Vcl.DBCGrids, cxLabel;

type
  TPartFrame = class(TFrame)
    HitPart: TLabel;
    EdPart: TEdit;
  end;

var
  PartFrame: TPartFrame;

implementation

{$R *.dfm}

end.
