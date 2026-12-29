unit uCastTarget;

{ A cast is a target too: NoRefCount(FParent) := X stores into FParent. }

interface

type
  NoRefCount = Pointer;

  TNode = class
  private
    FParent: IInterface;
    FOwner: TObject;
    FNever: TObject; // HIT read-never-assigned
  public
    procedure Link(const AParent: IInterface; AOwner: TObject);
    function Parent: IInterface;
    function Owner: TObject;
    function Never: TObject;
  end;

implementation

procedure TNode.Link(const AParent: IInterface; AOwner: TObject);
begin
  NoRefCount(FParent):= NoRefCount(AParent); // OK read-never-assigned
  NoRefCount(Self.FOwner) := AOwner;
end;

function TNode.Parent: IInterface;
begin
  Result:= FParent;
end;

function TNode.Owner: TObject;
begin
  Result:= FOwner;
end;

function TNode.Never: TObject;
begin
  Result:= NoRefCount(FNever);
end;

end.