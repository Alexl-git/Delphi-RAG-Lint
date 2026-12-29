unit Rest;

{ overload choices that 2.12 left open or made otherwise than the compiler }

interface

type
  TPane = class
  end;

  TItemBase = class
  private
    FPane: TPane;
  protected
    property Pane: TPane read FPane;
  end;

  TItem = class(TItemBase)
  published
    property Pane;
  end;

  IMark = interface
    ['{3E2A6F5B-6F1B-4B0C-9C39-6A5D4E0F1A22}']
  end;

  TRaw<T: class> = class(TInterfacedObject, IMark)
  private
    FOwner: T;
  protected
    property Owner: T read FOwner;
  end;

  TProvider<T: TItemBase> = class(TRaw<T>, IMark)
  private
    function GetItem: T;
  protected
    property Item: T read GetItem;
  end;

  TNamedProvider = class(TProvider<TItem>)
  public
    procedure Mark(ALoose: TItem; AMark: IMark);
  end;

function Holds(const AIt: IInterface; ACount: Integer): Boolean; overload;
function Holds(const AIt: TObject; ACount: Integer): Boolean; overload;
function Near(const A, B: Extended; AStep: Extended = 0): Boolean; overload;
function Near(const A, B: Single; AStep: Single = 0): Boolean; overload;
procedure Put(const AText: string; AMark: IMark); overload;
procedure Put(const AText: string; const ALength: Integer = -1; const AIndex: Integer = 1; AMark: IMark = nil); overload;
procedure Run(AMark: IMark; A, B: Single; C, D: Extended);

implementation

const
  STEP = 0.01;

function Holds(const AIt: IInterface; ACount: Integer): Boolean;
begin
  Result := False;
end;

function Holds(const AIt: TObject; ACount: Integer): Boolean;
begin
  Result := True;
end;

function Near(const A, B: Extended; AStep: Extended): Boolean;
begin
  Result := False;
end;

function Near(const A, B: Single; AStep: Single): Boolean;
begin
  Result := True;
end;

procedure Put(const AText: string; AMark: IMark);
begin
end;

procedure Put(const AText: string; const ALength, AIndex: Integer; AMark: IMark);
begin
end;

function TProvider<T>.GetItem: T;
begin
  Result := nil;
end;

procedure TNamedProvider.Mark(ALoose: TItem; AMark: IMark);
begin
  Holds(ALoose.Pane, 1);
  Holds(Item, 1);
  Holds(Item.Pane, 1);
  Holds(Owner.Pane, 1);
  Holds(AMark, 1);
end;

procedure Run(AMark: IMark; A, B: Single; C, D: Extended);
begin
  Near(A, B, STEP);
  Near(C, D, STEP);
  Near(A, B);
  Put('a', AMark{$IFDEF NEVER_ON}, AMark{$ENDIF});
  Put('a', AMark{no condition});
  Put('a', {$IFDEF NEVER_ON}nil{$ELSE}AMark{$ENDIF});
end;

type
  IMarkAgain = type IMark;

  IKid = interface(IMarkAgain)
  end;

procedure Fit(AMark: IMark); overload;
begin
end;

procedure Fit(AMark: IInterface); overload;
begin
end;

procedure RunKid(AKid: IKid; AMark: IMark);
begin
  Fit(AKid);
  Fit(AMark);
end;

{$DEFINE LOCAL_ON}
procedure RunBranches(AMark: IMark; A, B: Single);
begin
  Put('a'{$IFDEF LOCAL_ON}, -1, 1{$ENDIF}, AMark);
  Put('a'{$IFNDEF LOCAL_ON}, -1, 1{$ENDIF}, AMark);
  Put('a', {$IFDEF LOCAL_ON}
    -1, 1, AMark);
    {$ELSE}
    AMark);
    {$ENDIF}
  {$IFDEF LOCAL_ON}Put('a', -1, 1{$ELSE}Put('a'{$ENDIF}, AMark);
  {$IFDEF LOCAL_ON}
  Put('a', -1, 1,
  {$ELSE}
  Put('a',
  {$ENDIF}
    AMark);
  Near(STEP, STEP);
  Near(A, B, 0.01);
end;

end.
