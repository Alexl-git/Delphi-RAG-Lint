unit Heirs;
interface
uses
  Bases;
type
  THeir = class(TBase)
  public
    procedure Twice;
  end;
  TWatcher = class(TObject, IObserver)
  private
    FRefs: Integer;
  public
    constructor Create;
    function QueryInterface(const IID: TGUID; out Obj): HResult; stdcall;
    function _AddRef: Integer; stdcall;
    function _Release: Integer; stdcall;
    procedure Changed;
  end;
implementation
procedure THeir.Twice;
begin
  FCount:= 1;
  FCount:= 2;
end;
constructor TWatcher.Create;
begin
  RegisterObserver(Self);
end;
function TWatcher.QueryInterface(const IID: TGUID; out Obj): HResult;
begin
  Result:= 0;
end;
function TWatcher._AddRef: Integer;
begin
  Inc(FRefs);
  Result:= FRefs;
end;
function TWatcher._Release: Integer;
begin
  Dec(FRefs);
  Result:= FRefs;
  if Result = 0 then Destroy;
end;
procedure TWatcher.Changed;
begin
end;
end.
