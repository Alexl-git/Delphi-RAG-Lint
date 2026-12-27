unit uKeep;

interface

uses
  System.Classes, System.Contnrs;

type
  TItem = class
  public
    Name: string;
  end;

  { the constructor writes the object into a list that owns nothing }
  TNoted = class
  public
    Name: string;
    constructor Create;
    destructor Destroy; override;
  end;

  { the owner frees what is added to it }
  TOwner = class;
  TPart = class
  public
    Name: string;
    constructor Create(AOwner: TOwner);
  end;
  TOwner = class
  private
    FParts: TObjectList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(APart: TPart);
  end;

  IThing = interface
    ['{0C6B2B0E-7E0B-4F0D-9C43-1B5B5B0F1A11}']
    procedure Go;
  end;

procedure UseNoted;
procedure UsePart(AOwner: TOwner);
procedure LocalArray(N: Integer);
procedure KeptArray(AList: TList; N: Integer);
procedure ShowIt(A: TItem);
procedure FreeIt(A: TItem);
procedure FinallyShows;
procedure FinallyFrees;
procedure InBrackets;
procedure InBracketsKept;

implementation

uses
  System.SysUtils;

var
  AllNoted: TList;
  Kept    : TArray<TItem>;

constructor TNoted.Create;
begin
  inherited;
  AllNoted.Add(Self);
end;

destructor TNoted.Destroy;
begin
  AllNoted.Remove(Self);
  inherited;
end;

constructor TPart.Create(AOwner: TOwner);
begin
  inherited Create;
  AOwner.Add(Self);
end;

constructor TOwner.Create;
begin
  inherited;
  FParts:= TObjectList.Create(True);
end;

destructor TOwner.Destroy;
begin
  FParts.Free;
  inherited;
end;

procedure TOwner.Add(APart: TPart);
begin
  FParts.Add(APart);
end;

procedure UseNoted;
var
  N: TNoted;
begin
  N:= TNoted.Create; // HIT maybe-object-leak
  N.Name:= 'a';
end;

procedure UsePart(AOwner: TOwner);
var
  P: TPart;
begin
  P:= TPart.Create(AOwner); // OK object-leak // OK maybe-object-leak
  P.Name:= 'a';
end;

procedure LocalArray(N: Integer);
var
  X   : TItem;
  Slot: array[1..3] of TItem;
  I   : Integer;
begin
  X:= TItem.Create; // HIT maybe-object-leak
  for I:= 1 to N do Slot[I]:= X;
end;

procedure KeptArray(AList: TList; N: Integer);
var
  X   : TItem;
  Slot: array[1..3] of TItem;
  I   : Integer;
begin
  X:= TItem.Create; // OK object-leak // OK maybe-object-leak
  for I:= 1 to N do Slot[I]:= X;
  AList.Add(Slot[2]);
end;

procedure ShowIt(A: TItem);
begin
  Writeln(A.Name);
end;

procedure FreeIt(A: TItem);
begin
  A.Free;
end;

procedure FinallyShows;
var
  X: TItem;
begin
  X:= TItem.Create; // HIT object-leak
  try
    X.Name:= 'a';
  finally
    ShowIt(X);
  end;
end;

procedure FinallyFrees;
var
  X: TItem;
begin
  X:= TItem.Create; // OK object-leak // OK maybe-object-leak
  try
    X.Name:= 'a';
  finally
    FreeIt(X);
  end;
end;

procedure InBrackets;
var
  X: TItem;
begin
  X:= TItem.Create;
  Writeln(Format('%p', [X]));
end;

procedure InBracketsKept;
var
  X: TItem;
begin
  X:= TItem.Create; // OK object-leak // OK maybe-object-leak
  Kept:= Kept + [X];
end;

initialization
  AllNoted:= TList.Create;

finalization
  AllNoted.Free;

end.
