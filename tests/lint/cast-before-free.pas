unit cast_before_free;

{ cast-before-free (1.67 RC-P, PRO-GAPS P3.4, SCA123): `TFoo(X).Free` / `(X as TFoo).Free` -- Free is
  TObject's own method, the cast adds nothing. Lines marked FIRE must report; every other call
  stays silent. }

interface

type
  TFoo = class
  public
    procedure Run;
  end;

function GetFoo(pObj: TObject): TFoo;
function TryGet(pObj: TObject): TFoo;
procedure Release(pObj: TObject; pOther: TObject; pThird: TObject);

implementation

procedure TFoo.Run;
begin
end;

function GetFoo(pObj: TObject): TFoo;
begin
  Result := pObj as TFoo;
end;

function TryGet(pObj: TObject): TFoo;
begin
  Result := nil;
  if pObj is TFoo then
    Result := TFoo(pObj);
end;

procedure Plain(pObj: TObject);
begin
  pObj.Free;
end;

procedure Release(pObj: TObject; pOther: TObject; pThird: TObject);
begin
  if pObj is TFoo then
    TFoo(pObj).Run;
  GetFoo(pObj).Free;
  TryGet(pObj).Free;
  if pObj is TFoo then TFoo(pObj).Free;       // FIRE
  (pOther as TFoo).Free;                      // FIRE
  if pThird is TFoo then TFoo(pThird).Destroy; // FIRE
end;

end.