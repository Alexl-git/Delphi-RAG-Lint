unit W42Comments;

interface

procedure RunAll;

implementation

procedure Note(AValue: Integer);
begin
  Writeln(AValue);
end;

function Compute: Integer;
begin
  Result:= ParamCount;
end;

procedure Fetch(out AValue: Integer);
begin
  AValue:= ParamCount;
end;

function TakenPlain: Integer;
var
  V: Integer;
begin
  Note(1);
  // no hit yet
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function TakenTwoLines: Integer;
var
  V: Integer;
begin
  Note(1);

  // no hit yet,
  // the search comes later
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function TakenBraces: Integer;
var
  V: Integer;
begin
  Note(1);
  { no hit yet,
    the search comes later }
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function TakenOldBraces: Integer;
var
  V: Integer;
begin
  Note(1);
  (* no hit yet *)
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function TakenEach: Integer;
var
  V: Integer;
begin
  // no hit yet
  V:= 0;
  // the search
  V:= Compute;
  Result:= V;
end;

function TakenOut: Integer;
var
  V: Integer;
begin
  Note(1);
  // no hit yet
  V:= 0;

  Fetch(V);
  Result:= V;
end;

function TakenTwo: Integer;
var
  V, W: Integer;
begin
  Note(1);

  // no hit yet
  V:= 0;
  // no place yet
  W:= 0;

  W:= Compute;
  V:= W;
  Result:= V;
end;

function TakenLast: Integer;
var
  V: Integer;
begin
  if ParamCount > 1 then
  begin
    Note(1);
    // no hit yet
    V:= 0;
  end;
  V:= Compute;
  Result:= V;
end;

function KeptOnly: Integer;
var
  V: Integer;
begin
  if ParamCount > 1 then
  begin
    // nothing to look for
    V:= 0;
  end;
  V:= Compute;
  Result:= V;
end;

function KeptNextMarker: Integer;
var
  V: Integer;
begin
  Note(1);
  // both start values
  V:= 0;
  // dl:ok magic-literal -- the protocol says so
  Note(7);

  V:= Compute;
  Result:= V;
end;

function KeptDoc: Integer;
var
  V: Integer;
begin
  Note(1);
  /// no hit yet
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptBlock: Integer;
var
  V: Integer;
begin
  Note(1);
  // both start values
  V:= 0;
  Note(2);
  V:= Compute;
  Result:= V;
end;

function KeptOverwriter: Integer;
var
  V: Integer;
begin
  Note(1);
  // the number of hits
  V:= 0;
  V:= Compute;
  Result:= V;
end;

function KeptGap: Integer;
var
  V: Integer;
begin
  Note(1);
  // the search

  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptFirst: Integer;
var
  V: Integer;
begin
  // looks for hits
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptMarker: Integer;
var
  V: Integer;
begin
  Note(1);
  // dl:ok magic-literal -- the protocol says so
  V:= 7;

  V:= Compute;
  Result:= V;
end;

function KeptMarkerInGroup: Integer;
var
  V: Integer;
begin
  Note(1);
  // no hit yet
  // dl:ok magic-literal -- the protocol says so
  V:= 7;

  V:= Compute;
  Result:= V;
end;

function KeptOtherMarker: Integer;
var
  V: Integer;
begin
  Note(1);
  //NOSONAR
  V:= 7;

  V:= Compute;
  Result:= V;
end;

function KeptTodo: Integer;
var
  V: Integer;
begin
  Note(1);
  // TODO: ask for the start value
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptDirective: Integer;
var
  V: Integer;
begin
  Note(1);
  // needed by old compilers
  {$HINTS OFF}
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptRegion: Integer;
var
  V: Integer;
begin
  Note(1);
  {$REGION 'start'}
  // start values
  V:= 0;

  {$ENDREGION}
  V:= Compute;
  Result:= V;
end;

function KeptRegionEnd: Integer;
var
  V: Integer;
begin
  Note(1);
  {$REGION 'start'}
  Note(2);
  // start values
  V:= 0;
  {$ENDREGION}
  V:= Compute;
  Result:= V;
end;

function KeptBanner: Integer;
var
  V: Integer;
begin
  Note(1);
  // ---------- search ----------
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptHeading: Integer;
var
  V: Integer;
begin
  Note(1);
  // search:
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptOldCode: Integer;
var
  V: Integer;
begin
  Note(1);
  // V:= 1;
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptTailComment: Integer;
var
  V: Integer;
begin
  Note(1);  // counts the calls
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptOuter: Integer;
var
  V: Integer;
begin
  Note(1);
// all that follows is the search
  V:= 0;

  V:= Compute;
  Result:= V;
end;

function KeptOwnTail: Integer;
var
  V: Integer;
begin
  Note(1);
  // no hit yet
  V:= 0;  // nothing

  V:= Compute;
  Result:= V;
end;

procedure RunAll;
begin
  Note(TakenPlain);
  Note(TakenTwoLines);
  Note(TakenBraces);
  Note(TakenOldBraces);
  Note(TakenEach);
  Note(TakenOut);
  Note(TakenTwo);
  Note(TakenLast);
  Note(KeptOnly);
  Note(KeptNextMarker);
  Note(KeptDoc);
  Note(KeptBlock);
  Note(KeptOverwriter);
  Note(KeptGap);
  Note(KeptFirst);
  Note(KeptMarker);
  Note(KeptMarkerInGroup);
  Note(KeptOtherMarker);
  Note(KeptTodo);
  Note(KeptDirective);
  Note(KeptRegion);
  Note(KeptRegionEnd);
  Note(KeptBanner);
  Note(KeptHeading);
  Note(KeptOldCode);
  Note(KeptTailComment);
  Note(KeptOuter);
  Note(KeptOwnTail);
end;

end.
