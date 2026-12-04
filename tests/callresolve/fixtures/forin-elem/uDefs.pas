unit uDefs;

interface

type
  TInner = class
  public
    procedure Ping;
  end;

  TFoo = class
  public
    Inner: TInner;
    procedure Bar;
  end;

  TMsgs = TArray<TFoo>;
  TMsgs2 = TMsgs;
  TDynFoo = array of TFoo;
  TStaticFoo = array[0..3] of TFoo;

var
  GItems: TArray<TFoo>;
  GLibVar: TArray<TFoo>;
  GDup: TArray<TFoo>;
  GMeth: TArray<TFoo>;

implementation

procedure TInner.Ping; begin end;
procedure TFoo.Bar; begin end;

end.
