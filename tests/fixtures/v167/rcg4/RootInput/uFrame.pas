unit uFrame;

{ G4.1 near-miss: a frame is no form; an edit on the frame root stays silent. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TfraRoot = class(TFrame)
    Edit1: TEdit;
  end;

implementation

{$R *.dfm}

end.
