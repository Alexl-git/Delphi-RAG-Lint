unit uDrawing;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;

type
  { no command of this form works: a drawing of a form }
  TDrawingForm = class(TForm)
    OkFirst: TButton;
    OkSecond: TButton;
  end;

implementation

{$R *.dfm}

end.
