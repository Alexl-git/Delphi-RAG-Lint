unit Fixture;

interface

type
  TBox = class
  private
    procedure Dead;
    procedure Dead2; procedure Alive;
    procedure Dead3; // a note
  public
    procedure Show;
  end;

procedure Run;

implementation

procedure Lone;
begin
end;

procedure Noted;
begin
  // to do
end;

procedure Same; begin end; procedure Other;
begin
  Writeln('other');
end;

{$IFDEF ALT}
procedure Cond;
begin
  Writeln('cond');
end;
{$ELSE}
procedure Cond;
begin
end;
{$ENDIF}

procedure Inside;
begin
  {$IFDEF ALT}
  Writeln('inside');
  {$ENDIF}
end;

procedure TBox.Dead;
begin
end;

procedure TBox.Dead2;
begin
end;

procedure TBox.Alive;
begin
  Writeln('alive');
end;

procedure TBox.Dead3;
begin
end; procedure Another;
begin
  Writeln('another');
end;

procedure TBox.Show;
begin
  Alive;
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Show;
    Other;
    Another;
    {$IFDEF ALT} Cond; Inside; {$ENDIF}
  finally
    B.Free;
  end;
end;

end.
