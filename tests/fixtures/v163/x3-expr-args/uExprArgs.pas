unit uExprArgs;

interface

type
  TNum = class(TObject)
  public
    function ToByte: Byte;
  end;

  TStr = class(TObject)
  public
    function Trim: string;
  end;

  TWriter = class(TObject)
  public
    procedure WriteB(const A: Byte); overload;
    procedure WriteB(const A: Integer); overload;
    procedure WriteB(const A: string); overload;
  end;

function GetB: Byte;
procedure UseWriteB(W: TWriter; fX: TNum; S: TStr; a, b: Integer; bVar: Byte);

implementation

function TNum.ToByte: Byte;
begin
  Result := 0;
end;

function TStr.Trim: string;
begin
  Result := '';
end;

procedure TWriter.WriteB(const A: Byte);
begin
end;

procedure TWriter.WriteB(const A: Integer);
begin
end;

procedure TWriter.WriteB(const A: string);
begin
end;

function GetB: Byte;
begin
  Result := 1;
end;

procedure UseWriteB(W: TWriter; fX: TNum; S: TStr; a, b: Integer; bVar: Byte);
begin
  W.WriteB(fX.ToByte);
  W.WriteB(GetB);
  W.WriteB(S.Trim);
  W.WriteB(a + b);
  W.WriteB(bVar);
end;

end.
