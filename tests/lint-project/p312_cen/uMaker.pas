unit uMaker;

interface

uses
  uK;  // OK uses-global-census

function MakeThing: TThingOfK;

implementation

function MakeThing: TThingOfK;
begin
  Result := TThingOfK.Create;
end;

end.
