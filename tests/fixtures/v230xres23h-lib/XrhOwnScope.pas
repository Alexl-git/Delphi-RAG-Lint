unit XrhOwnScope;

{ 2.3 XRES23H fixture: XrhOwnArr is the LAST used unit declaring TArray, so `TArray` names the PROJECT type here;
  the library helper of the RTL TArray does not apply. }

interface

procedure RunOwnScope;

implementation

uses
  ArrayHelper,
  System.Generics.Collections,
  XrhOwnArr;

procedure RunOwnScope;
var
  AI: System.TArray<Integer>;
begin
  AI:= [];
  TArray.Own;
  TArray.Add<Integer>(AI, 1);
end;

end.
