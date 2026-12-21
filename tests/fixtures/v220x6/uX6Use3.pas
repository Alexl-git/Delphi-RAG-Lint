unit uX6Use3;

interface

uses
  X6Leaks;

procedure X6Run3(O: TObject);
procedure X6Run4(O: TObject);

implementation

uses
  X6Low, X6MissingUnit;

procedure X6Run3(O: TObject);
begin
  X6Free(O);
end;

procedure X6Run4(O: TObject);
begin
  X6Free(O);
end;

end.
