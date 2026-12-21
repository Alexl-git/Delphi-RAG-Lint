unit XrbB;

{ 2.3 XRES23B fixture: an own-unit overload beside the used unit's; Delphi ranks them as one set. }

interface

procedure XrbPut(const S: string); overload;
procedure XrbBare(const S: string); overload;
procedure XrbRun(V: Variant);

implementation

uses
  XrbA;

procedure XrbPut(const S: string);
begin
end;

procedure XrbBare(const S: string);
begin
end;

procedure XrbRun(V: Variant);
begin
  XrbPut('a', 2);
  XrbPut('own');
  XrbPut(V);
  XrbBare('b', 3);
end;

end.