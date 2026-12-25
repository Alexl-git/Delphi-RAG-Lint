unit uCreateOther;

interface

uses
  uCreateOpen;

type
  TCursor = class
  public
    procedure Show;
  end;

function MakeCursor: TCursor;

implementation

procedure TCursor.Show;
begin
  Writeln(ClassName);
end;

function MakeCursor: TCursor;
begin
  Result := TCursor.Create;
end;

end.
