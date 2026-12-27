unit uWide;

{ All of it can be seen at its own size of 300 x 100. }

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  TWidePart = class(TFrame)
    NearButton: TButton;
    FarButton: TButton;
    FarEdit: TEdit;
  end;

implementation

{$R *.dfm}

end.
