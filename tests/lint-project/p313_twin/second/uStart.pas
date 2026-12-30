unit uStart;

interface

procedure NewStart;
{$IFDEF NEVER_SET_313}
procedure OldStart;
{$ENDIF}

implementation

procedure NewStart;
begin
end;

{$IFDEF NEVER_SET_313}
procedure OldStart;
begin
end;
{$ENDIF}

end.