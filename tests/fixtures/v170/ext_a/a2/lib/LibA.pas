unit LibA;

interface

type
  TDoc = class
  public
    procedure Add;
  end;

  TDup = class
  public
    procedure Add;
  end;

  TMaker = class
  public
    function Build: TDoc;
    function Over(pN: Integer): TDoc; overload;
    function Over(const pS: string): TDup; overload;
  end;

implementation

procedure TDoc.Add;
begin
end;

procedure TDup.Add;
begin
end;

function TMaker.Build: TDoc;
begin
  Result := nil;
end;

function TMaker.Over(pN: Integer): TDoc;
begin
  Result := nil;
end;

function TMaker.Over(const pS: string): TDup;
begin
  Result := nil;
end;

end.
