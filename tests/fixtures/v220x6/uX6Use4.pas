unit uX6Use4;

interface

uses
  X6Leaks;

procedure X6Run5(O: TObject);

implementation

uses
  X6Low;

procedure X6Run5(O: TObject);
begin
  X6Free(O);
end;

end.
