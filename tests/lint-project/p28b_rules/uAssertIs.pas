unit uAssertIs;

interface

type
  TAnimal = class
  end;

  TDog = class(TAnimal)
  end;

procedure Check(pDog: TDog);

implementation

procedure Check(pDog: TDog);
begin
  Assert(pDog is TAnimal);
  if pDog is TAnimal then // HIT
    Writeln(pDog.ToString);
end;

end.
