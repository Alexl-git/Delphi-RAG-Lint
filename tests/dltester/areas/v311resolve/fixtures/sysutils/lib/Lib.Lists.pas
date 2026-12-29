unit Lib.Lists;

interface

type
  { a class of the name of the array type, a second one }
  TArray = class(TObject)
  public
    procedure Sort;
    {$IFOPT Q+}
    procedure Check;
    {$ENDIF}
  end;

implementation

procedure TArray.Sort;
begin
end;

{$IFOPT Q+}
procedure TArray.Check;
begin
end;
{$ENDIF}

end.
