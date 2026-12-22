unit XrhUse;

{ 2.3 XRESHELP23 fixture: a project unit using the copy; the copy's implementation-section helper is not in scope. }

interface

uses
  XrhBox, XrhHelp;

procedure UseIt(B: TXrhBox);

implementation

procedure UseIt(B: TXrhBox);
begin
  B.Ping;
  B.Extra;
end;

end.
