unit uHeirs;

{ FALSE318B: empty heirs. TPartAccess and TPartKeptAccess only open protected methods, the others are classes of their own. }

interface

uses
  uBases;

procedure Go(APart: TPart; AKept: TPartKept; AObject: TObject);

implementation

type
  TPartAccess = class(TPart);

  TPartKeptAccess = class(TPartKept)
  end;

  TMadeHeir = class(TMade);

  TAskedHeir = class(TAsked);

  TGrownHeir = class(TGrown)
    procedure More;
  end;

  TIdleHeir = class(TIdle);

  TSignedHeir = class(TSigned);

var
  GCount: Integer;

procedure TGrownHeir.More;
begin
  GCount:= 1;
end;

function Signed(ASigned: TSigned): TSignedHeir;
begin
  Result:= TSignedHeir(ASigned); // HIT unsafe-typecast-without-is
end;

procedure Go(APart: TPart; AKept: TPartKept; AObject: TObject);
var
  Kept: TPartKeptAccess;
begin
  TPartAccess(APart).Hidden;
  Kept:= TPartKeptAccess(AKept);
  Kept.Hidden;
  var Made: TMade:= TMadeHeir.Create;
  Made.Go;
  if AObject is TAskedHeir then TAskedHeir(AObject).Go;
  TGrownHeir(AObject).More;
  Signed(nil).Go;
end;

end.
