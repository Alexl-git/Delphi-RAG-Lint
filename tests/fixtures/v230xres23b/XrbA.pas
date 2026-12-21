unit XrbA;

{ 2.3 XRES23B fixture: the used unit's half of cross-unit overload sets. }

interface

type
  TXrbA = class
  public
    Tag: Integer;
  end;

procedure XrbPut(I: Integer); overload;
procedure XrbPut(const S: string; N: Integer); overload;
procedure XrbSolo(const S: string; N: Integer); overload;
procedure XrbBare(const S: string; N: Integer);

implementation

procedure XrbPut(I: Integer);
begin
end;

procedure XrbPut(const S: string; N: Integer);
begin
end;

procedure XrbSolo(const S: string; N: Integer);
begin
end;

procedure XrbBare(const S: string; N: Integer);
begin
end;

end.