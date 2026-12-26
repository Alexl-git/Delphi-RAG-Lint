unit System.Classes;

interface

type
  TList = class
  end;

  TStrings = class
  public
    function Add(const S: string): Integer; virtual;
  end;

  TStringList = class(TStrings)
  public
    function Add(const S: string): Integer; override;
  end;

  TReader = class
  end;

implementation

function TStrings.Add(const S: string): Integer;
begin
  Result := 0;
end;

function TStringList.Add(const S: string): Integer;
begin
  Result := 0;
end;

end.