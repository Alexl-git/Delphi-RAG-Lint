unit uWarnOff;

interface

{$WARN UNIT_PLATFORM OFF}

procedure First;
procedure Second;
procedure Third;
procedure Fourth;

implementation

{$WARN SYMBOL_LIBRARY OFF} { above the first routine: meant for the whole unit }

procedure First;
begin
  Writeln('{$WARN GARBAGE OFF}');
end;

{$WARN SYMBOL_DEPRECATED OFF} // HIT
{$WARN SYMBOL_EXPERIMENTAL OFF}
{$WARN SYMBOL_PLATFORM OFF}
procedure Second;
begin
  {$WARN IMPLICIT_STRING_CAST OFF} // HIT
  Writeln('2');
  {$WARN IMPLICIT_STRING_CAST_LOSS OFF}
  Writeln('2b');
  {$warn implicit_string_cast_loss default}
end;
{$WARN SYMBOL_EXPERIMENTAL ON}
{$IFDEF WIN64}
{$WARN SYMBOL_PLATFORM ERROR}
{$ENDIF}

procedure Third;
begin
  Writeln('3');
end;

{ the next one is written for the last routine, nothing stands below it }
{$WARN COMPARING_SIGNED_UNSIGNED OFF}
procedure Fourth;
begin
  Writeln('4');
end;

end.
