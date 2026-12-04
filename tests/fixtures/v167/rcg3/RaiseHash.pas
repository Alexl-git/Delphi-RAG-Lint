unit RaiseHash;

interface

uses
  System.SysUtils;

type
  TBox = class
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    function ToString: string; override;
    function ToString(const AFmt: string): string; overload;
  end;

  TBoxOk = class
  public
    function Equals(Obj: TObject): Boolean; override;
  end;

implementation

function TBox.Equals(Obj: TObject): Boolean;
begin
  raise ENotSupportedException.Create('x');  // FIRE raise-in-hash-or-tostring
end;

function TBox.GetHashCode: Integer;
begin
  try
    Result := 1;
  except
    on E: Exception do
      raise;  // FIRE raise-in-hash-or-tostring
  end;
  try
    raise EAbort.Create('caught below');
  except
    Result := 2;
  end;
end;

function TBox.ToString: string;
  procedure Inner;
  begin
    raise EAbort.Create('nested routine');
  end;
begin
  Result := 'box';
end;

function TBox.ToString(const AFmt: string): string;
begin
  raise ENotSupportedException.Create(AFmt);
end;

function TBoxOk.Equals(Obj: TObject): Boolean;
begin
  Result := False;
end;

end.
