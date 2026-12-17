unit UseRx;

interface

uses
  System.Generics.Collections, LibRx;

type
  TItem = class
  public
    procedure Go;
  end;

  TItemList = class(TObjectList<TItem>)
  end;

  THold = class
  public
    Doc: TLibDoc;
  end;

  TTop = class
  public
    Hold: THold;
    List: TItemList;
  end;

procedure Run(pTop: TTop; pList: TItemList);

implementation

procedure TItem.Go;
begin
end;

procedure Run(pTop: TTop; pList: TItemList);
begin
  var L0: TMt := nil;
  L0.Go;
  var L1 := TRx.Match('a');
  L1.Go;
  var L2 := pTop.Hold.Doc.Sub;
  L2.Go;
  for var L3 in TRx.All('a') do
    L3.Go;
  for var L4 in pList do
    L4.Go;
  for var L5 in pTop.List do
    L5.Go;
  for var L6 in TRx.Many('a') do
    L6.Go;
  for var N3 in TRx.Match('a') do
    N3.Go;
  var N1 := TRx.Over(1);
  N1.Go;
end;

end.
