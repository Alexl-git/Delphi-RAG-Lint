unit FsUse;

interface

uses
  FsTypes;

procedure Run(ABox: TFooBox; const AArr: TFooArr; const AObjs: array of TObject);

implementation

procedure Run(ABox: TFooBox; const AArr: TFooArr; const AObjs: array of TObject);
var
  F: TFoo;
  I: Integer;
begin
  I := 0;
  F := TFoo(AArr[I]);
  F := TFoo(ABox[I]);
  F := TFoo(ABox.List[I]);
  F := TFoo(ABox.Items[I]);
  F := TBar(AArr[I]);
  F := TFoo(AObjs[I]);
  F := TFoo(ABox.Head);
  Writeln(F.Tag);
end;

end.
