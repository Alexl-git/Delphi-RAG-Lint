unit uPaint;

interface

uses
  System.Types, Vcl.Controls, Vcl.Graphics, Vcl.StdCtrls, Vcl.Themes;

type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;
  TStyledBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

implementation

procedure TBadge.Paint;
begin
  Canvas.Brush.Color:= clWindow; { hit:paint-colour-not-styled }
  Canvas.FillRect(ClientRect);
end;

procedure TStyledBadge.Paint;
begin
  Canvas.Brush.Color:= StyleServices.GetSystemColor(clWindow);
  Canvas.FillRect(ClientRect);
end;

end.
