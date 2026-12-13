unit uCrLib;

interface

type
  TCrLibBase = class
  end;

  TCrLibThing = class(TCrLibBase)
  end;

  TCrLibClass = class of TCrLibBase;

procedure CrLibRegister(AClass: TCrLibClass);

implementation

procedure CrLibRegister(AClass: TCrLibClass);
begin
end;

end.