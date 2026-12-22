unit XrdCases;

{ 2.3 XRES23D fixture: generic method instantiation, dictionary value / key collections, generic-parameter members. }

interface

uses
  System.SysUtils, System.Generics.Collections, XrdHelper, dxXMLReader;

type
  TXrdItem = class
  public
    procedure Touch;
  end;

  TXrdNode<TKey, TValue> = record
    Key: TKey;
    Value: TValue;
  end;

  TXrdMap<TKey, TValue> = class
  private type
    TItem = TXrdNode<TKey, TValue>;
    TItems = TArray<TItem>;
    PNode = ^TNode;
    TNode = record
      Key: TKey;
      Value: TValue;
    end;
  private
    FItems: Pointer;
    FNode: Pointer;
  public
    function KeyAt(I: Integer): TKey;
  end;

procedure RunCases;

implementation

procedure TXrdItem.Touch;
begin
end;

function TXrdMap<TKey, TValue>.KeyAt(I: Integer): TKey;
begin
  Result:= TItems(FItems)[I].Key;
  Result:= PNode(FNode).Key;
  TItems(FItems)[I].Value.Touch;
  PNode(FNode).Value.Touch;
end;

procedure RunCases;
var
  AI: TArray<Integer>;
  AO: TArray<TXrdItem>;
  D: TDictionary<string, TXrdItem>;
  N: TXrdNode<string, TXrdItem>;
begin
  TArray.Add<Integer>(AI, 1);
  TArray.Drop<Integer>(AI, 0);
  TXrdUtil.Pick<TXrdItem>(AO).Touch;
  TArray.IndexOf<Integer>(AI, 1);
  TArray.NoSuch<Integer>(AI, 1);
  for var S in D.Values do S.Touch;
  for var K in D.Keys do K.ToUpper;
  for var P in D do P.Value.Touch;
  N.Value.Touch;
  for var V in D.Values do V.NoSuch;
  TArray.Hello;
  for var L in TList<TXrdItem>.Create do L.Touch;
  D.Values.ToArray[0].Touch;
  TArray.Contains<Integer>(AI, 1);
  TGUID.NewGuid;
  var E: TEncoding:= TEncoding.UTF8;
  E.Convert(E, E, nil);
  TEncoding.Convert(E, E, nil);
end;

end.
