unit XrhTieGen;

{ 2.3 XRES23H fixture: System.Generics.Collections is used last: `TArray` is the RTL type, its helper ArrayHelper.TArrayHelper applies.
  Never compiled: indexed with the platform library DB. }

interface

procedure RunTieGen;

implementation

uses
  Spring,
  ArrayHelper,
  System.Generics.Collections;

procedure RunTieGen;
var
  AI: TArray<Integer>;
begin
  AI:= [];
  TArray.Add<Integer>(AI, 1);
  if TArray.Contains<Integer>(AI, 1) then AI:= [];
end;

end.
