unit CommentedOutCodeDocExample;

interface

implementation

// Collapses a short control-statement begin..end block onto one line when it
// fits. Targets the common idiom -- an if/for/while header whose body
// is a begin..end of nothing but simple statements:
//   if X then              ->  if X then begin A := 1; B := 2; end;
//   begin
//     A := 1;
//     B := 2;
//   end;
// Conservative and string-safe by design.
procedure Collapse;
begin
end;

procedure Generated(Q: TObject);
begin
  {$REGION 'DB-RAD 8'}
  WriteLn('load');
  {$ENDREGION 'DB-RAD 8'}
  // CodeSite.Send('after load', [1]);
  WriteLn('done');
end;

procedure HandWritten;
var
  X: Integer;
begin
  // TODO: legacy labels are not available here
  // Label33.Caption := 'x';
  // CodeSite.Send('after load', [1]);
  X := 1;
end;

end.