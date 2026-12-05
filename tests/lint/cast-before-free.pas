unit cast_before_free;

{ cast-before-free (1.67 RC-P, PRO-GAPS P3.4, SCA123): `TFoo(X).Free` / `(X as TFoo).Free` -- Free is
  TObject's own method, the cast adds nothing. Lines marked FIRE must report; every other call
  stays silent. }

interface

uses
  System.Classes;

type
  TFoo = class
  private
    FHeld: TObject;
  public
    procedure Run;
    procedure DropHeld;
  end;

  TNode = record
    Data: Pointer;
  end;

function GetFoo(pObj: TObject): TFoo;
function TryGet(pObj: TObject): TFoo;
procedure Release(pObj: TObject; pOther: TObject; pThird: TObject);
procedure Untyped(pPtr: Pointer; pList: TList; const pNode: TNode; pIntf: IInterface);

implementation

procedure TFoo.Run;
begin
end;

procedure TFoo.DropHeld;
begin
  TFoo(FHeld).Free;                           // FIRE-DB (a field: its type is known only with an index)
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

{ NEAR-MISS: the operand is not a class reference, so the cast is what makes .Free compile. }
procedure Untyped(pPtr: Pointer; pList: TList; const pNode: TNode; pIntf: IInterface);
begin
  TFoo(pPtr).Free;
  TObject(pList[0]).Free;
  TObject(pList.Items[1]).Free;
  TFoo(pNode.Data).Free;
  (pIntf as TFoo).Free;
end;

end.