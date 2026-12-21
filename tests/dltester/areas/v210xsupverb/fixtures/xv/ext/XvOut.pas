unit XvOut;

interface

type
  TOutBase = class
  public
    function Base: Integer; virtual;
  end;

  TOutGold = class(TOutBase)
  protected
    FOutCount: Integer;
  public
    procedure Bump;
  end;

function RunXvOut: Integer;

implementation

function TOutBase.Base: Integer;
begin
  Result:= 0;
end;

procedure TOutGold.Bump;
begin
  FOutCount:= FOutCount + 1;
end;

function RunXvOut: Integer;
begin
  var G:= TOutGold.Create;
  try
    G.Bump;
    Result:= G.Base;
  finally
    G.Free;
  end;
end;

end.