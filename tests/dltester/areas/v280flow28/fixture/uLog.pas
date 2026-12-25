unit uLog;

interface

type
  { Not a thread and not a form, with the same method names. }
  TPlayer = class
  public
    procedure Resume;
    procedure Show;
  end;

procedure LogLine(const S: string);

implementation

procedure LogLine(const S: string);
begin
end;

procedure TPlayer.Resume;
begin
  LogLine('play');
end;

procedure TPlayer.Show;
begin
  LogLine('show');
end;

end.
