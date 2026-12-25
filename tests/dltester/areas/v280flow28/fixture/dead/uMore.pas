unit uMore;

{ Locks behind methods, in a thread list and in the routine that Synchronize runs. }

interface

uses
  Windows, Classes, Forms, StdCtrls, SyncObjs;

type
  TGuardedThread = class(TThread)
  private
    FGuard: TCriticalSection;
  public
    constructor Create;
    procedure Lock;
    procedure Unlock;
    procedure ShowDone;
  end;

  TWrappedWork = class(TGuardedThread)
  private
    FOwn: TCriticalSection;
    procedure LockOwn;
    procedure UnlockOwn;
  public
    procedure Add;
    procedure Execute; override;
  end;

  TUnwrappedWork = class(TGuardedThread)
  private
    FMine: TCriticalSection;
    procedure LockMine;
    procedure UnlockMine;
  public
    procedure Add;
    procedure Execute; override;
  end;

  TListWork = class(TGuardedThread)
  public
    procedure Execute; override;
  end;

  TCallbackWork = class(TGuardedThread)
  private
    procedure TakeAgain;
  public
    procedure Execute; override;
  end;

  TBranchWork = class(TGuardedThread)
  public
    procedure Execute; override;
  end;

  { Synchronizes under the lock of the base class; the form locks that of a sibling. }
  TSiblingWork = class(TGuardedThread)
  public
    procedure Execute; override;
  end;

  TfrmMore = class(TForm)
    btnWrapped: TButton;
    btnUnwrapped: TButton;
    btnList: TButton;
    btnBranch: TButton;
    btnSibling: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnWrappedClick(Sender: TObject);
    procedure btnUnwrappedClick(Sender: TObject);
    procedure btnListClick(Sender: TObject);
    procedure btnBranchClick(Sender: TObject);
    procedure btnSiblingClick(Sender: TObject);
  private
    FWrapped: TWrappedWork;
    FUnwrapped: TUnwrappedWork;
    FOther: TListWork;
  end;

var
  frmMore: TfrmMore;
  GList: TThreadList;
  GCallback: TCriticalSection;
  GBranch: TCriticalSection;

implementation

{$R *.DFM}

constructor TGuardedThread.Create;
begin
  FGuard:= TCriticalSection.Create;
  inherited Create(False);
end;

procedure TGuardedThread.Lock;
begin
  FGuard.Enter;
end;

procedure TGuardedThread.Unlock;
begin
  FGuard.Leave;
end;

procedure TGuardedThread.ShowDone;
begin
  frmMore.Caption:= 'done';
end;

procedure TWrappedWork.LockOwn;
begin
  FOwn.Enter;
end;

procedure TWrappedWork.UnlockOwn;
begin
  FOwn.Leave;
end;

procedure TWrappedWork.Add;
begin
  FOwn.Enter; // WAIT Wrapped
  FOwn.Leave;
end;

procedure TWrappedWork.Execute;
begin
  LockOwn;
  try
    Synchronize(ShowDone); // NEED Wrapped
  finally
    UnlockOwn;
  end;
end;

procedure TUnwrappedWork.LockMine;
begin
  FMine.Enter;
end;

procedure TUnwrappedWork.UnlockMine;
begin
  FMine.Leave;
end;

procedure TUnwrappedWork.Add;
begin
  LockMine;
  UnlockMine;
end;

procedure TUnwrappedWork.Execute;
begin
  LockMine;
  UnlockMine;
  Synchronize(ShowDone);
end;

procedure TListWork.Execute;
var
  L: TList;
begin
  L:= GList.LockList;
  try
    if L.Count > 0 then Synchronize(ShowDone); // NEED List
  finally
    GList.UnlockList;
  end;
end;

procedure TCallbackWork.TakeAgain;
begin
  GCallback.Enter; // WAIT Callback
  GCallback.Leave;
end;

procedure TCallbackWork.Execute;
begin
  GCallback.Enter;
  Synchronize(TakeAgain); // NEED Callback
  GCallback.Leave;
end;

procedure TBranchWork.Execute;
begin
  GBranch.Enter;
  if Terminated then GBranch.Leave;
  Synchronize(ShowDone);
end;

procedure TSiblingWork.Execute;
begin
  Lock;
  Synchronize(ShowDone);
  Unlock;
end;

procedure TfrmMore.FormCreate(Sender: TObject);
begin
  FWrapped:= TWrappedWork.Create;
  FUnwrapped:= TUnwrappedWork.Create;
  FOther:= TListWork.Create;
  TCallbackWork.Create;
  TBranchWork.Create;
  TSiblingWork.Create;
end;

procedure TfrmMore.btnWrappedClick(Sender: TObject);
begin
  FWrapped.Add;
end;

procedure TfrmMore.btnUnwrappedClick(Sender: TObject);
begin
  FUnwrapped.Add;
end;

procedure TfrmMore.btnListClick(Sender: TObject);
begin
  GList.LockList; // WAIT List
  GList.UnlockList;
end;

procedure TfrmMore.btnBranchClick(Sender: TObject);
begin
  GBranch.Enter;
  GBranch.Leave;
end;

procedure TfrmMore.btnSiblingClick(Sender: TObject);
begin
  FOther.Lock;
  FOther.Unlock;
end;

end.
