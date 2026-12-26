unit uProvedLeak;

interface

uses
  System.Classes,
  Vendor.Mocks;

type
  TPart = class
  private
    FSize : Integer;
    FNext : TPart;
    FOnEnd: TNotifyEvent;
    FOwner: TObject;
    procedure SetNext(AValue: TPart);
    procedure SetSize(AValue: Integer);
  public
    constructor Create;
    procedure Work(Sender: TObject);
    procedure JoinTo(AList: TList);
    procedure Leave;
    procedure Tell;
    function Me: TPart;
    function Total: Integer;
    property Next: TPart read FNext write SetNext;
    property Size: Integer read FSize write SetSize;
    property OnEnd: TNotifyEvent read FOnEnd write FOnEnd;
  end;

  { frees itself when its work is over }
  TJob = class
    procedure Run;
    procedure Finish;
  end;

  { puts itself into a list of its own unit }
  TListed = class
    constructor Create;
  end;

  { its parent frees it; the parent is given to a property }
  TLeaf = class
  private
    FParent: TPart;
    procedure SetParent(AValue: TPart);
  public
    constructor Create(AParent: TPart);
    property Parent: TPart read FParent write SetParent;
  end;

  { the parent goes up through several constructors }
  TLeaf1 = class(TLeaf)
    constructor Create(AParent: TPart);
  end;
  TLeaf2 = class(TLeaf1)
    constructor Create(AParent: TPart);
  end;
  TLeaf3 = class(TLeaf2)
    constructor Create(AParent: TPart);
  end;
  TLeaf4 = class(TLeaf3)
    constructor Create(AParent: TPart);
  end;

  TServer = class;

  TReply = class
  private
    FServer: TServer;
  public
    constructor Create(AServer: TServer);
  end;

  { a part of its own knows it, and so does one that everybody can reach }
  TServer = class
  private
    FReply: TReply;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Publish;
    function Count: Integer;
  end;

  { the same with a method called by Self }
  TStem = class
  private
    procedure Join;
  public
    constructor Create;
  end;

  { keeps a reference to itself in itself and in a part it makes }
  TRing = class
  private
    FHead: TRing;
    FPart: TPart;
    FSize: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Check(AIndex: Integer);
    property Size: Integer read FSize;
  end;

  { everybody reads the class variable }
  TSingle = class
  private
    class var FOnly: TSingle;
  public
    constructor Create;
  end;

  TPiece = class(TComponent)
  public
    constructor Create(AOwner: TComponent); override;
    function Count: Integer;
  end;

  TWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

  TOwn = class
  private
    FPart : TPart;
    FOnEnd: TNotifyEvent;
  public
    function Never: Integer;
    function EarlyWayOut(AStop: Boolean): Integer;
    function RaiseWayOut(AStop: Boolean): Integer;
    function InLoop(ACount: Integer): Integer;
    function Twice: Integer;
    function OnCondition(AKeep: Boolean): Integer;
    procedure Stored;
    function Returned: TPart;
    procedure Linked;
    procedure MethodPointer;
    procedure Fluent;
    procedure Joined(AList: TList);
    procedure Told;
    procedure Jobs;
    procedure Listed;
    procedure Threads;
    procedure Handled;
    function OuterHandler: Integer;
    procedure InClosure;
    procedure Tested;
    procedure OtherBuild;
    procedure Dropped;
    procedure WithBody;
    function Read(APart: TPart): Integer;
    function Lent: Integer;
    function Ring: Integer;
    procedure Single;
    procedure SingleAgain;
    function NoOwner: Integer;
    function HasOwner(AOwner: TComponent): Integer;
    function EitherClass(AKind: Integer): Integer;
    procedure Homonym;
    procedure Parented(AParent: TPart);
    procedure Joining;
    procedure Published;
    function Unpublished: Integer;
  end;

var
  AllListed: TList;

implementation

uses
  System.SysUtils;

constructor TPart.Create;
begin
  inherited Create;
  FSize := 1;
end;

procedure TPart.SetNext(AValue: TPart);
begin
  FNext := AValue;
  if AValue <> nil then AValue.FNext := Self;
end;

procedure TPart.SetSize(AValue: Integer);
begin
  if AValue <> FSize then FSize := AValue;
end;

procedure TPart.Work(Sender: TObject);
begin
  Inc(FSize);
end;

procedure TPart.JoinTo(AList: TList);
begin
  AList.Add(Self);
end;

procedure TPart.Leave;
begin
  Free;
end;

procedure TPart.Tell;
begin
  if Assigned(FOnEnd) then FOnEnd(Self);
end;

function TPart.Me: TPart;
begin
  Result := Self;
end;

function TPart.Total: Integer;
begin
  Result := FSize * 2;
end;

procedure TJob.Run;
begin
  Finish;
end;

procedure TJob.Finish;
begin
  Free;
end;

constructor TListed.Create;
begin
  inherited Create;
  AllListed.Add(Self);
end;

constructor TLeaf.Create(AParent: TPart);
begin
  inherited Create;
  Parent := AParent;
end;

constructor TLeaf1.Create(AParent: TPart);
begin
  inherited;
end;

constructor TLeaf2.Create(AParent: TPart);
begin
  inherited;
end;

constructor TLeaf3.Create(AParent: TPart);
begin
  inherited;
end;

constructor TLeaf4.Create(AParent: TPart);
begin
  inherited;
end;

procedure TLeaf.SetParent(AValue: TPart);
begin
  FParent := AValue;
  AllListed.Add(Self);
end;

constructor TReply.Create(AServer: TServer);
begin
  inherited Create;
  FServer := AServer;
end;

constructor TServer.Create;
begin
  inherited Create;
  FReply := TReply.Create(Self);
end;

destructor TServer.Destroy;
begin
  FReply.Free;
  inherited Destroy;
end;

procedure TServer.Publish;
begin
  AllListed.Add(TReply.Create(Self));
end;

function TServer.Count: Integer;
begin
  Result := 1;
end;

constructor TStem.Create;
begin
  inherited Create;
  Self.Join;
end;

procedure TStem.Join;
begin
  AllListed.Add(Self);
end;

constructor TRing.Create;
begin
  inherited Create;
  FHead := Self;
  FPart := TPart.Create;
  FPart.FOwner := Self;
end;

destructor TRing.Destroy;
begin
  FPart.Free;
  inherited Destroy;
end;

procedure TRing.Check(AIndex: Integer);
begin
  if AIndex > FSize then raise EListError.CreateFmt('%s: %d', [Self.ClassName, AIndex]);
end;

constructor TSingle.Create;
begin
  inherited Create;
  FOnly := Self;
end;

constructor TPiece.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
end;

function TPiece.Count: Integer;
begin
  Result := 1;
end;

procedure TWorker.Execute;
begin
end;

function TOwn.Never: Integer;
var
  Part: TPart;
begin
  Part := TPart.Create; // HIT
  Part.Size := 4;
  Result := Part.Total;
end;

function TOwn.EarlyWayOut(AStop: Boolean): Integer;
var
  Part: TPart;
begin
  Part := TPart.Create; // HIT
  Result := Part.Total;
  if AStop then Exit;
  Part.Free;
end;

function TOwn.RaiseWayOut(AStop: Boolean): Integer;
var
  Part: TPart;
begin
  Part := TPart.Create; // HIT
  if AStop then raise EAbort.Create('stop');
  Result := Part.Total;
  Part.Free;
end;

function TOwn.InLoop(ACount: Integer): Integer;
var
  Part: TPart;
begin
  Result := 0;
  while ACount > Result do
  begin
    Part := TPart.Create; // HIT
    Result := Result + Part.Total;
  end;
end;

{ the second object is freed, the first is lost }
function TOwn.Twice: Integer;
var
  Part: TPart;
begin
  Part := TPart.Create;
  Result := Part.Total;
  Part := TPart.Create;
  Part.Free;
end;

function TOwn.OnCondition(AKeep: Boolean): Integer;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  Result := Part.Total;
  if AKeep then FPart := Part;
end;

procedure TOwn.Stored;
var
  Part: TPart;
begin
  Part := TPart.Create;
  Part.Size := 2;
  FPart := Part;
end;

function TOwn.Returned: TPart;
var
  Part: TPart;
begin
  Part := TPart.Create;
  Exit(Part);
end;

procedure TOwn.Linked;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  Part.Next := FPart;
end;

procedure TOwn.MethodPointer;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  FOnEnd := Part.Work;
end;

procedure TOwn.Fluent;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  FPart := Part.Me;
end;

procedure TOwn.Joined(AList: TList);
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  Part.JoinTo(AList);
end;

{ the receiver of an event may well free the sender later }
procedure TOwn.Told;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  Part.OnEnd := FOnEnd;
  Part.Leave;
end;

procedure TOwn.Jobs;
var
  Job: TJob;
begin
  Job := TJob.Create; // MAYBE
  Job.Run;
end;

procedure TOwn.Listed;
var
  Item: TListed;
begin
  Item := TListed.Create;
end;

procedure TOwn.Threads;
var
  Worker: TWorker;
begin
  Worker := TWorker.Create(True);
  Worker.FreeOnTerminate := True;
  Worker.Start;
end;

procedure TOwn.Handled;
var
  Part: TPart;
begin
  Part := TPart.Create;
  try
    Part.Size := 1;
  finally
    Part.Free;
  end;
end;

function TOwn.OuterHandler: Integer;
var
  Part: TPart;
begin
  Part := nil;
  Result := 0;
  try
    Part := TPart.Create; // MAYBE
    if Part.Total > 1 then raise EAbort.Create('stop');
    Part.Free;
  except
    Part.Free;
  end;
end;

procedure TOwn.InClosure;
var
  Part: TPart;
begin
  Part := TPart.Create;
  TThread.Queue(nil,
    procedure
    begin
      Part.Free;
    end);
end;

procedure TOwn.Tested;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  if Part = nil then Exit;
  Part.Free;
end;

procedure TOwn.OtherBuild;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  Part.Size := 1;
  {$IFDEF VENDOR_BUILD}
  Part.Free;
  {$ENDIF}
end;

procedure TOwn.Dropped;
begin
  TPart.Create; // HIT
  TListed.Create; // MAYBE
end;

procedure TOwn.WithBody;
var
  Part: TPart;
begin
  Part := TPart.Create; // MAYBE
  with Part do
  begin
    Size := 1;
    Free;
  end;
end;

function TOwn.Read(APart: TPart): Integer;
begin
  Result := APart.Size;
end;

function TOwn.Lent: Integer;
var
  Part: TPart;
begin
  Part := TPart.Create;
  Result := Read(Part);
end;

function TOwn.Ring: Integer;
var
  Item: TRing;
begin
  Item := TRing.Create; // HIT
  Item.Check(1);
  Result := Item.Size;
end;

procedure TOwn.Single;
var
  Item: TSingle;
begin
  Item := TSingle.Create; // MAYBE
end;

{ the answer about a class is kept: it has to be the same the second time }
procedure TOwn.SingleAgain;
var
  Item: TSingle;
begin
  Item := TSingle.Create; // MAYBE
end;

function TOwn.NoOwner: Integer;
var
  Item: TPiece;
begin
  Item := TPiece.Create(nil); // HIT
  Result := Item.Count;
end;

{ the owner frees it }
function TOwn.HasOwner(AOwner: TComponent): Integer;
var
  Item: TPiece;
begin
  Item := TPiece.Create(AOwner);
  Result := Item.Count;
end;

function TOwn.EitherClass(AKind: Integer): Integer;
var
  Item: TObject;
begin
  if AKind = 1 then
    Item := TPart.Create // HIT
  else
    Item := TRing.Create;
  Result := Item.InstanceSize;
end;

{ Vendor.Mocks is not indexed; the class of this name in Other.Mocks is another one }
procedure TOwn.Homonym;
var
  Mock: TMockPart;
begin
  Mock := TMockPart.Create; // MAYBE
  Mock.Setup;
end;

procedure TOwn.Parented(AParent: TPart);
var
  Leaf: TLeaf;
  Deep: TLeaf4;
begin
  Leaf := TLeaf.Create(AParent); // MAYBE
  Leaf.FParent.Size := 1;
  Deep := TLeaf4.Create(AParent); // MAYBE
  Deep.FParent.Size := 1;
end;

procedure TOwn.Joining;
begin
  TStem.Create; // MAYBE
end;

procedure TOwn.Published;
var
  Server: TServer;
begin
  Server := TServer.Create; // MAYBE
  Server.Publish;
end;

function TOwn.Unpublished: Integer;
var
  Server: TServer;
begin
  Server := TServer.Create; // HIT
  Result := Server.Count;
end;

end.