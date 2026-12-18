unit UseCls;

interface

uses
  Classes;

procedure Hi(P: Pointer);

implementation

procedure Hi(P: Pointer);
begin
  TComp(P).Hello;
end;

end.
