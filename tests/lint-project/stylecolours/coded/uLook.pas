unit uLook;

interface

procedure ApplyLook;

implementation

uses
  Vcl.Themes;

procedure ApplyLook;
begin
  TStyleManager.TrySetStyle('Windows10 Dark');
end;

end.
