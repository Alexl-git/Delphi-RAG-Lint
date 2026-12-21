unit XrhTieSpring;

{ 2.3 XRES23H fixture: Spring is used last: `TArray` is Spring.TArray; the RTL TArray's helper does not apply to it.
  Never compiled: indexed with the platform library DB. }

interface

procedure RunTieSpring;

implementation

uses
  System.Generics.Collections,
  ArrayHelper,
  Spring;

procedure RunTieSpring;
var
  AI: TArray<Integer>;
begin
  AI:= [];
  if TArray.Contains<Integer>(AI, 1) then AI:= [];
  TArray.Add<Integer>(AI, 1);
end;

end.
