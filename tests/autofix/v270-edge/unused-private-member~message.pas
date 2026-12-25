unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TNote = record
    Msg: Cardinal;
    Text: string;
  end;

  TBox = class
  private
    procedure OnNote(var N: TNote); message 1025;
    procedure Spare;
  end;

procedure TBox.OnNote(var N: TNote);
begin
  Writeln(N.Text);
end;

procedure TBox.Spare;
begin
  Writeln('spare');
end;

procedure Run;
var
  B: TBox;
  N: TNote;
begin
  B:= TBox.Create;
  try
    N.Msg:= 1025;
    N.Text:= 'note';
    B.Dispatch(N);
  finally
    B.Free;
  end;
end;

end.
