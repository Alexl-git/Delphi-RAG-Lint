  FKept := STEP;
  Total := Total + ALimit;
  Say(Total);
  Spare;
  Outer(FKept);
{$IFDEF NEVERSET}
  Lost;
{$ENDIF}
  Writeln(Seen);
  ALimit := ALimit + Seen;
