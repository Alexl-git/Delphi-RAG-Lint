unit Lib.Arrays;

interface

type
  { a class of the name of the array type, as some libraries declare it }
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
