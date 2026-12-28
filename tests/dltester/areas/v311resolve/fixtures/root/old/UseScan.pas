unit UseScan;

interface

uses
  Scan, Gone, Plat;

type
  TLost = class(TGone)
  end;

procedure Go(AScan: TScan; ALost: TLost);

implementation

procedure Go(AScan: TScan; ALost: TLost);
begin
  AScan.Free;
  ALost.Free;
  LoadPlat('a');
end;

end.
