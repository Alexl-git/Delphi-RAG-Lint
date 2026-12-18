unit FixpointHidden;

{ 1.70 SMALLROWS fixture: Target has six callers (one over the Called-from cap) and C1 is also named
  in an inactive branch, so this build may hide a call to it. A first `document` writes the capped
  list; the block it writes takes part in reconciliation (an entry this index cannot vouch for).
  Pass 1 must already write what pass 2 would: the whole, tagged list. }

interface

procedure Target;
procedure C1;
procedure C2;
procedure C3;
procedure C4;
procedure C5;
procedure C6;

implementation

procedure Target;
begin
end;

procedure C1;
begin
  Target;
end;

procedure C2;
begin
  Target;
end;

procedure C3;
begin
  Target;
end;

procedure C4;
begin
  Target;
end;

procedure C5;
begin
  Target;
end;

procedure C6;
begin
  Target;
end;

{$IFDEF FIXPOINT_NEVER_DEFINED}
procedure Legacy;
begin
  C1;
end;
{$ENDIF}

end.