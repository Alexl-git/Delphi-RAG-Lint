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

  TMtEnum = class
  private
    function GetCurrent: TMt;
  public
    function MoveNext: Boolean;
    property Current: TMt read GetCurrent;
  end;

  TMts = class
  public
    function GetEnumerator: TMtEnum;
  end;

  TRx = class
  public
    class function Many(const pS: string): TMts;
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

function TMtEnum.GetCurrent: TMt;
begin
  Result := nil;
end;

function TMtEnum.MoveNext: Boolean;
begin
  Result := False;
end;

function TMts.GetEnumerator: TMtEnum;
begin
  Result := nil;
end;

class function TRx.Many(const pS: string): TMts;
begin
  Result := nil;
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
