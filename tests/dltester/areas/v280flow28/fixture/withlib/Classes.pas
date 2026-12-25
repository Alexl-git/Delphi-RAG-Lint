unit Classes;

{ Stands for the library unit: an index can hold the sources of the library too. }

interface

type
  TNotifyEvent = procedure(Sender: TObject) of object;
  TThreadMethod = procedure of object;

  TComponent = class(TObject)
  protected
    procedure Loaded; virtual;
  end;

  TDataModule = class(TComponent)
  private
    FOnCreate: TNotifyEvent;
  protected
    procedure DoCreate; virtual;
  public
    procedure AfterConstruction; override;
    property OnCreate: TNotifyEvent read FOnCreate write FOnCreate;
  end;

  TThread = class(TObject)
  private
    FOnTerminate: TNotifyEvent;
  protected
    procedure Execute; virtual; abstract;
    procedure Synchronize(AMethod: TThreadMethod);
    procedure Queue(AMethod: TThreadMethod);
  public
    constructor Create(ASuspended: Boolean);
    procedure Resume;
    property OnTerminate: TNotifyEvent read FOnTerminate write FOnTerminate;
  end;

implementation

procedure TComponent.Loaded;
begin
end;

procedure TDataModule.DoCreate;
begin
  if Assigned(FOnCreate) then FOnCreate(Self);
end;

procedure TDataModule.AfterConstruction;
begin
  DoCreate;
end;

constructor TThread.Create(ASuspended: Boolean);
begin
  inherited Create;
end;

procedure TThread.Synchronize(AMethod: TThreadMethod);
begin
  AMethod;
end;

procedure TThread.Queue(AMethod: TThreadMethod);
begin
  AMethod;
end;

procedure TThread.Resume;
begin
end;

end.
