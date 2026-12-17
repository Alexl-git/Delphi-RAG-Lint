unit LibRx;

interface

type
  TMt = class
  public
    procedure Go;
  end;

  TOtherMt = class
  public
    procedure Go;
  end;

  TRx = class
  public
    class function Match(const pS: string): TMt;
    class function All(const pS: string): TArray<TMt>;
    class function Over(pN: Integer): TMt; overload;
    class function Over(const pS: string): TOtherMt; overload;
  end;

  TLibDoc = class
  public
    function Sub: TMt;
  end;

implementation

procedure TMt.Go;
begin
end;

procedure TOtherMt.Go;
begin
end;

class function TRx.Match(const pS: string): TMt;
begin
  Result := nil;
end;

class function TRx.All(const pS: string): TArray<TMt>;
begin
  Result := nil;
end;

class function TRx.Over(pN: Integer): TMt;
begin
  Result := nil;
end;

class function TRx.Over(const pS: string): TOtherMt;
begin
  Result := nil;
end;

function TLibDoc.Sub: TMt;
begin
  Result := nil;
end;

end.
