unit XrhLibScope;

{ 2.3 XRES23H fixture: System.Generics.Collections is the LAST used unit declaring TArray, so `TArray` names the RTL
  type here (Spring.TArray, used earlier, is hidden) and the visible library helper ArrayHelper.TArrayHelper applies. }

interface

procedure RunLibScope;

implementation

uses
  XrhOwnArr, Spring, { Spring.TArray: a second LIBRARY TArray, used before System.Generics.Collections }
  ArrayHelper,
  System.Generics.Collections;

procedure RunLibScope;
var
  AI: TArray<Integer>;
begin
  AI:= [];
  TArray.Add<Integer>(AI, 1);
  if TArray.Contains<Integer>(AI, 1) then AI:= [];
  TArray.Sort<Integer>(AI);
  TArray.NoSuch<Integer>(AI);
end;

end.
