unit uCrProj;

interface

uses
  uCrLib;

type
  TCrProjThing = class(TCrLibBase)
  end;

procedure CrReg(AClass: TCrLibClass);
procedure CrRun;

implementation

procedure CrReg(AClass: TCrLibClass);
begin
end;

procedure CrRun;
begin
  CrReg(TCrProjThing); { cr-proj-class }
  CrReg(TCrLibThing); { cr-lib-class }
  CrLibRegister(TCrProjThing); { cr-libcallee-proj-class }
  CrLibRegister(TCrLibThing); { cr-libcallee-lib-class }
end;

end.