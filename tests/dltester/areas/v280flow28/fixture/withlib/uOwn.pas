unit uOwn;

interface

uses
  Classes;

type
  TdmOwn = class(TDataModule)
    procedure OwnCreate(Sender: TObject);
  public
    procedure MakeIt;
    procedure StartIt;
    procedure ResumeIt;
  end;

  TOwnThread = class(TThread)
  protected
    procedure Execute; override;
    procedure ShowState;
    procedure ShowLater;
  end;

var
  dmOwn: TdmOwn;

implementation

{$R *.DFM}

procedure TdmOwn.OwnCreate(Sender: TObject);
begin
  StartIt;
end;

procedure TdmOwn.MakeIt;
begin
  Application.CreateForm(TdmOwn, dmOwn);
end;

procedure TdmOwn.StartIt;
begin
  TOwnThread.Create(False);
end;

procedure TdmOwn.ResumeIt;
var
  T: TOwnThread;
begin
  T:= TOwnThread.Create(True);
  T.Resume;
end;

procedure TOwnThread.Execute;
begin
  Synchronize(ShowState);
  Queue(ShowLater);
end;

procedure TOwnThread.ShowState;
begin
end;

procedure TOwnThread.ShowLater;
begin
end;

end.
