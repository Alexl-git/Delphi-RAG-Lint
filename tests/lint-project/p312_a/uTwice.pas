unit uTwice;

interface

uses
  Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics;

type
  TFrameImage = class(TImage)
  protected
    procedure Paint; override;
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    procedure KeyPress(var Key: Char);
  end;

implementation

procedure TFrameImage.Paint;
begin
  with inherited Canvas do
    MoveTo(0, 0);
  with inherited Canvas do // OK inherited-called-twice
    LineTo(0, 0);
end;

procedure TFrameImage.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  inherited;
  inherited SetBounds(Left, Top, Height, Height); // OK inherited-called-twice
end;

procedure TFrameImage.KeyPress(var Key: Char);
begin
  inherited;
  inherited KeyPress(Key); // HIT inherited-called-twice
end;

end.
