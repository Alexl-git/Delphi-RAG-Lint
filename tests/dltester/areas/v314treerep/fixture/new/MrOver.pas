unit MrOver;

interface

procedure Put(pValue: Int64); overload;
procedure Put(pValue: Integer); overload;
procedure Put(const pValue: string); overload;
procedure Wipe(); overload;
procedure Wipe(pAll: Boolean); overload;

implementation

procedure Put(pValue: Int64);
begin
end;

procedure Put(pValue: Integer);
begin
end;

procedure Put(const pValue: string);
begin
end;

procedure Wipe();
begin
end;

procedure Wipe(pAll: Boolean);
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
  Wipe(True); // edited_call
end;

end.
