unit Fixture;

interface

procedure Run;

implementation

type
  TBox = class
  private
    FDead: Integer;
    FAlt: Integer;
    procedure Alt;
    {$IFNDEF ALT}
    procedure Dead;
    {$ENDIF}
    procedure Part;
  public
    procedure Show;
  end;

procedure TBox.Alt;
begin
  FAlt:= 1;
  Writeln('alt ', FAlt);
end;

{$IFNDEF ALT}
procedure TBox.Dead;
begin
  Writeln('dead');
end;
{$ENDIF}

procedure TBox.Part;
begin
  {$IFDEF ALT}
  Writeln('part');
  {$ENDIF}
end;

procedure TBox.Show;
begin
  {$IFDEF ALT}
  Alt;
  Part;
  {$ENDIF}
  Writeln('show');
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    B.Show;
  finally
    B.Free;
  end;
end;

end.
