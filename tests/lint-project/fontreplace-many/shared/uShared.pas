unit uShared;

interface

uses
  Vcl.Graphics;

procedure SetTitle(AFont: TFont);

implementation

procedure SetTitle(AFont: TFont);
begin
  AFont.Name:= 'Segoe UI Semibold';
end;

end.
