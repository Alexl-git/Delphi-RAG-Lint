unit Caster;

interface

uses
  RttiU;

procedure Go(P: Pointer; Obj: TObject);

implementation

procedure Go(P: Pointer; Obj: TObject);
var
  Ctx: TCtx;
begin
  TObject(P).Free;
  Obj.Free;
  Ctx.GetType(Obj.ClassType);
end;

end.
