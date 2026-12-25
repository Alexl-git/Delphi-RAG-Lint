unit System.Classes;

/// <summary>Stand-in for the platform library in the claim tests: own declarations, only what the marks need.</summary>

interface

type
  TPersistent = class(TObject)
  end;

  TStrings = class(TPersistent)
  private
    function Get(Index: Integer): string;
    procedure Put(Index: Integer; const S: string);
  public
    function Add(const S: string): Integer;
    procedure Clear;
    property Strings[Index: Integer]: string read Get write Put; default;
  end;

  TStringList = class(TStrings)
  end;

implementation

function TStrings.Get(Index: Integer): string;
begin
  Result:= '';
end;

procedure TStrings.Put(Index: Integer; const S: string);
begin
end;

function TStrings.Add(const S: string): Integer;
begin
  Result:= 0;
end;

procedure TStrings.Clear;
begin
end;

end.