unit uPiece;

{ A frame has the font of the form it lies on. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TPiece = class(TFrame)
    HitOnFrame: TLabel;
  end;

implementation

{$R *.dfm}

end.
