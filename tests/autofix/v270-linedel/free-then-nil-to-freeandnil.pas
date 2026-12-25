unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Work(N: Integer);
var
  A, B, C, D, E, F: TObject;
begin
  A:= TObject.Create;
  B:= TObject.Create;
  C:= TObject.Create;
  D:= TObject.Create;
  E:= TObject.Create;
  F:= TObject.Create;
  A.Free;
  A:= nil;
  B.Free; B:= nil; Writeln('two on a line');
  C.Free; // a note
  C:= nil; // another
  D.Free;
  {$IFDEF ALT}
  Writeln('alt');
  {$ENDIF}
  D:= nil;
  if N > 1 then
    E.Free;
  E:= nil;
  if N > 0 then
  begin
    F.Free;
    F:= nil; end;
  Writeln(Assigned(A), Assigned(B), Assigned(C), Assigned(D), Assigned(E), Assigned(F));
end;

procedure Run;
begin
  Work(1);
  Work(2);
end;

end.
