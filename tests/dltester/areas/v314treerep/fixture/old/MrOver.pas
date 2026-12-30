unit MrOver;

interface

procedure Put(pValue: Int64); overload;
procedure Put(const pValue: string); overload;
procedure Wipe;

implementation

procedure Put(pValue: Int64);
begin
end;

procedure Put(const pValue: string);
begin
end;

procedure Wipe;
begin
end;

procedure Go;
var
  Count: Integer;
begin
  Count:= 1;
  Put(Count); // new_overload
  Put('a'); // same_overload
  Wipe; // empty_brackets
end;

procedure Edited;
begin
  Wipe; // edited_call
end;

end.
