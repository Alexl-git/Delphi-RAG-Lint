unit uX4;

interface

uses
  LibCls;

procedure Run(O: TObject; L: TLibList);

implementation

procedure Run(O: TObject; L: TLibList);
begin
  L.Add('pc');
  TLibList(O).Add('x4');
  TLibList(O).Clear;
  TLibList(L).Clear;
  (O as TLibList).Add('as');
end;

end.