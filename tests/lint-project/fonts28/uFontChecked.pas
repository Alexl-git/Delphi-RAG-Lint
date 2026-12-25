unit uFontChecked;

interface

uses
  Vcl.StdCtrls;

procedure PickFont(pLabel: TLabel);

implementation

uses
  Vcl.Forms;

const
  FONT_WISH = 'Segoe UI Variable Small';

function FontExists(const pName: string): Boolean;
begin
  Result := Screen.Fonts.IndexOf(pName) >= 0;
end;

procedure PickFont(pLabel: TLabel);
begin
  if Screen.Fonts.IndexOf('Cascadia Code') >= 0 then
    pLabel.Font.Name := 'Cascadia Code'
  else
    pLabel.Font.Name := 'Consolas';
  if Screen.Fonts.IndexOf(FONT_WISH) >= 0 then
    pLabel.Font.Name := FONT_WISH;
  if FontExists('Bierstadt') then
    pLabel.Font.Name := 'Bierstadt';
  pLabel.Font.Name := 'Tenorite'; // OFFICE
end;

end.
