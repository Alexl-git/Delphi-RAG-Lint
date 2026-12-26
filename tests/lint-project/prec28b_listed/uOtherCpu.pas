unit uOtherCpu;

{ PREC28-B: the unit does its work at start-up, on another processor only. }

interface

procedure Prepare;

implementation

procedure Prepare;
begin
  Writeln('ready');
end;

{$IFDEF CPUARM64}
initialization
  Prepare;
{$ENDIF}

end.
