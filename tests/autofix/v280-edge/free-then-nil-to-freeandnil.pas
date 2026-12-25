unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

type
  TOwner = class;

  TPart = class
  private
    FOwner: TOwner;
  public
    constructor Create(AOwner: TOwner);
    destructor Destroy; override;
  end;

  TOwner = class
  private
    FPart: TPart;
  public
    procedure KeepDestructorReadsTheField;
  end;

implementation

uses
  System.SysUtils, System.Classes;

type
  TTeller = class
    destructor Destroy; override;
  end;
  TBad = class
    destructor Destroy; override;
  end;
  TOwnFree = class
    procedure Free;
  end;
  TKeeper = class
  private
    FList: TStringList;
    FTold: TStringList;
    procedure Changed(Sender: TObject);
  public
    procedure FixLibPlainListField;
    procedure KeepListWithAHandler;
  end;

var
  GTeller: TTeller;

constructor TPart.Create(AOwner: TOwner);
begin
  inherited Create;
  FOwner:= AOwner;
end;

destructor TPart.Destroy;
begin
  Writeln('owner sees a part: ', FOwner.FPart <> nil);
  inherited;
end;

destructor TTeller.Destroy;
begin
  Writeln('global set: ', GTeller <> nil);
  inherited;
end;

destructor TBad.Destroy;
begin
  inherited;
  raise Exception.Create('bad');
end;

procedure TOwnFree.Free;
begin
  Writeln('own free');
end;

procedure TOwner.KeepDestructorReadsTheField;
begin
  FPart:= TPart.Create(Self);
  FPart.Free;
  FPart:= nil;
end;

procedure TKeeper.Changed(Sender: TObject);
begin
  Writeln('list set: ', FTold <> nil);
end;

procedure TKeeper.FixLibPlainListField;
begin
  FList:= TStringList.Create;
  FList.Add('x');
  FList.Free;
  FList:= nil;
end;

procedure TKeeper.KeepListWithAHandler;
begin
  FTold:= TStringList.Create;
  FTold.Add('x');
  FTold.OnChange:= Changed;
  FTold.Free;
  FTold:= nil;
end;

procedure FixLocal;
var
  T: TTeller;
begin
  T:= TTeller.Create;
  T.Free;
  T:= nil;
  Writeln(T = nil);
end;

procedure KeepGlobal;
begin
  GTeller:= TTeller.Create;
  GTeller.Free;
  GTeller:= nil;
end;

procedure KeepExceptReadsIt;
var
  B: TBad;
begin
  B:= TBad.Create;
  try
    B.Free;
    B:= nil;
  except
    Writeln('still set: ', B <> nil);
  end;
end;

procedure KeepNestedRoutineReadsIt;
var
  T: TTeller;

  procedure Look;
  begin
    Writeln('seen: ', T <> nil);
  end;

begin
  T:= TTeller.Create;
  Look;
  T.Free;
  T:= nil;
  Look;
end;

procedure KeepOwnFree;
var
  O: TOwnFree;
  K: TObject;
begin
  O:= TOwnFree.Create;
  K:= O;
  O.Free;
  O:= nil;
  K.Free;
  Writeln(O = nil);
end;

procedure KeepVarParam(var T: TTeller);
begin
  T.Free;
  T:= nil;
end;

procedure KeepAddressTaken;
var
  T: TTeller;
  P: ^TTeller;
begin
  P:= @T;
  T:= TTeller.Create;
  T.Free;
  T:= nil;
  Writeln(P^ = nil);
end;

procedure Run;
var
  W: TOwner;
  K: TKeeper;
begin
  W:= TOwner.Create;
  K:= TKeeper.Create;
  try
    W.KeepDestructorReadsTheField;
    K.FixLibPlainListField;
    K.KeepListWithAHandler;
  finally
    K.Free;
    W.Free;
  end;
  FixLocal;
  KeepGlobal;
  KeepExceptReadsIt;
  KeepNestedRoutineReadsIt;
  KeepOwnFree;
  GTeller:= TTeller.Create;
  KeepVarParam(GTeller);
  KeepAddressTaken;
end;

end.