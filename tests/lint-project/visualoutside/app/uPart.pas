unit uPart;

{ A frame takes the size of the form it lies on. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.DBCGrids;

type
  TPart = class(TFrame)
    OkFrameGrows: TButton;
    HitFrameLeft: TButton;
  end;

var
  Part: TPart;

implementation

{$R *.dfm}


end.
