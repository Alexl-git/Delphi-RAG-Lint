unit TyuVcl;

interface

uses
  LibVcl, LibRtti;

type
  TOwn = class
  end;
  TForm1 = class
    Memo1: TMemo;
    Label1: TLabel;
    Own1: TOwn;
    Val1: TValue;
    Gen1: TList<Integer>;
    Plain1: TList;
    Lost1: TNotDeclared;
  end;
  TBox<TValue> = class
    FItem: TValue;
  end;

implementation

end.