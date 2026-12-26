unit uManyKinds;

{ too-many-children: one exception class per kind of error is how a library is written (PREC28-B). }

interface

uses
  System.SysUtils;

type
  EBoxError = class(Exception);
  EBox1 = class(EBoxError);
  EBox2 = class(EBoxError);
  EBox3 = class(EBoxError);
  EBox4 = class(EBoxError);
  EBox5 = class(EBoxError);
  EBox6 = class(EBoxError);
  EBox7 = class(EBoxError);
  EBox8 = class(EBoxError);
  EBox9 = class(EBoxError);
  EBox10 = class(EBoxError);
  EBox11 = class(EBoxError);

  TShapeBase = class(TObject) // HIT
    Width: Integer;
  end;
  TShape1 = class(TShapeBase);
  TShape2 = class(TShapeBase);
  TShape3 = class(TShapeBase);
  TShape4 = class(TShapeBase);
  TShape5 = class(TShapeBase);
  TShape6 = class(TShapeBase);
  TShape7 = class(TShapeBase);
  TShape8 = class(TShapeBase);
  TShape9 = class(TShapeBase);
  TShape10 = class(TShapeBase);
  TShape11 = class(TShapeBase);

implementation

end.
