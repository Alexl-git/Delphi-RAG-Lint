// index-possibly-out-of-range: 0
unit Main;

{ TNames is a list, which checks its index, in Types and an array in the stranger }

interface

uses
  Types;

procedure Show(ANames: TNames; AStart: Integer);

implementation

procedure Show(ANames: TNames; AStart: Integer);
var
  Flags: TArray<Boolean>;
  K: Integer;
begin
  SetLength(Flags, ANames.Count);
  K:= AStart + 1;
  while (K < ANames.Count) and (ANames[K] = 'a') do
  begin
    Flags[K]:= True;
    Inc(K);
  end;
end;

end.
