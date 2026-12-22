unit XrhHelp;

{ 2.3 XRESHELP23 fixture: a library unit the project also holds (lib, on the search path) and the test marks a
  project COPY; its helper is declared in the IMPLEMENTATION section, so only this unit sees it. }

interface

uses
  XrhBox;

procedure HelpOwn(B: TXrhBox);

implementation

type
  TXrhBoxHelper = class helper for TXrhBox
  public
    procedure Ping;
    procedure Extra;
  end;

procedure TXrhBoxHelper.Ping;
begin
end;

procedure TXrhBoxHelper.Extra;
begin
end;

procedure HelpOwn(B: TXrhBox);
begin
  B.Ping;
  B.Extra;
end;

end.
