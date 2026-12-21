unit uX6Use2;

interface

uses
  X6Leaks, X6Rtl;

procedure X6Run2(O: TObject);

implementation

procedure X6Run2(O: TObject);
begin
  X6Free(O);
end;

end.
