unit uNames;

interface

uses
  System.Classes;

type
  TTurner = class(TPanel)
  public
    procedure Turned;
  end;

implementation

{ the fixture reads two names of uKinds: one is a value of an own enumeration without a name }

procedure Ask;
var
  ItemType: (itString, itOther);
begin
  if ItemType = itString then ItemType:= itOther;
end;

procedure TTurner.Turned;
var
  LSide: TOrientation;
begin
  LSide:= Default(TOrientation);
end;

procedure Turn;
begin
  if Ord(orLeft) = 0 then Ask; // HIT
end;

end.