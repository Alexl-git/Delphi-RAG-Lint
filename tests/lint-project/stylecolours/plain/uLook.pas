unit uLook;

interface

procedure ApplyLook;

implementation

uses
  Vcl.Themes, uLayout;

procedure ApplyLook;
begin
  TLayoutManager.TrySetStyle('Windows10 Dark');
end;

end.
