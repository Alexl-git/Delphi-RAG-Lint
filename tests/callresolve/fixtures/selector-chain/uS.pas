unit uS;

interface

uses
  Spring.Collections;

type
  TItem = class
  public
    V: Integer;
  end;

  TItems = array of TItem;

  TRec = record
    V: Integer;
  end;

  TBag = class
  public
    Items: TItems;
  end;

  THolder = class
  public
    function Get: TBag;
    function GetP(A: Integer): TBag;
  end;

  TRunner = class
  public
    procedure Run;
  end;

  TRunner2 = class
  public
    constructor Create;
    procedure Run;
  end;

  TOwner = class
  var
    FArr: TItems;
  public
    procedure Work(H: THolder; Q: TNotIndexed; D: IDictionary<string, TItem>;
      RD: IReadOnlyDictionary<string, TItem>);
  end;

function MakeItems: TItems;

implementation

function THolder.Get: TBag;
begin
  Result := nil;
end;

function THolder.GetP(A: Integer): TBag;
begin
  Result := nil;
end;

procedure TRunner.Run;
begin
end;

constructor TRunner2.Create;
begin
end;

procedure TRunner2.Run;
begin
end;

function MakeItems: TItems;
begin
  Result := nil;
end;

procedure TOwner.Work(H: THolder; Q: TNotIndexed; D: IDictionary<string, TItem>;
  RD: IReadOnlyDictionary<string, TItem>);
var
  X: Integer;
begin
  X := FArr[0].V; // S1
  X := H.Get.Items[0].V; // S2
  TRunner.Create.Run; // S3
  TRunner2.Create.Run; // S3b
  X := MakeItems()[0].V; // S4
  X := RD['a'].V; // S5
  var Y := Default(TRec);
  X := Y.V; // S6
  X := D['a'].V; // C5
  X := H.GetP.Items[0].V; // N1
  X := Q.Get.Items[0].V; // N2
  if X > 0 then
    Exit;
end;

end.
