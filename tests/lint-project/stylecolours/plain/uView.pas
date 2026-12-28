unit uView;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls;

type
  TViewForm = class(TForm)
    LostColour: TEdit;
  end;
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

{$R *.dfm}

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= clWindow;
  Canvas.FillRect(ClientRect);
end;

end.
