unit Lib.Cond;

interface

type
  TCondList<T: class> = class(TObject)
  private
    FCount: Integer;
  public
    procedure Add(const AValue: T);
    {$IFOPT Q+}
    procedure Check;
    {$ENDIF}
  end;

implementation

procedure TCondList<T>.Add(const AValue: T);
begin
  {$IFOPT Q+}
  Check;
  {$ENDIF}
  Inc(FCount);
end;

{$IFOPT Q+}
procedure TCondList<T>.Check;
begin
end;
{$ENDIF}

end.
