unit uNarrow;

interface

procedure Show(AX: Double; AWide: Int64);

implementation

procedure Draw(AX: Single);
begin
  if AX > 0 then Halt(1);
end;

procedure Count(AValue: Integer);
begin
  if AValue > 0 then Halt(2);
end;

procedure Show(AX: Double; AWide: Int64);
begin
  Draw(AX); // OK argument-narrows
  Count(AWide); // HIT argument-narrows
end;

end.