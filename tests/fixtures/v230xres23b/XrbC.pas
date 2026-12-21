unit XrbC;

{ 2.3 XRES23B fixture: an own routine WITHOUT `overload` hides the used unit's set. }

interface

procedure XrbSolo(const S: string);
procedure XrbHide;

implementation

uses
  XrbA;

procedure XrbSolo(const S: string);
begin
end;

procedure XrbHide;
begin
  XrbSolo('c', 4);
end;

end.