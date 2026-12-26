unit System.Classes;

{ Stand-in for the RTL unit: just the declarations the rule examples need, so that the test needs no library index. }

interface

uses
  System.SysUtils;

type
  TNotifyEvent = procedure(Sender: TObject) of object;
  TThreadMethod = procedure of object;
  TThreadProcedure = reference to procedure;

  TPersistent = class(TObject)
  end;

  TStrings = class(TPersistent)
  private
    FText: string;
    FCount: Integer;
  public
    procedure Assign(ASource: TPersistent);
    procedure LoadFromFile(const AFileName: string; AEncoding: TEncoding);
    property Count: Integer read FCount;
    property Text: string read FText write FText;
  end;

  TStringList = class(TStrings)
  end;

  TComponent = class(TPersistent)
  private
    FName: string;
    FTag: NativeInt;
  public
    constructor Create(AOwner: TComponent); virtual;
  published
    property Name: string read FName write FName;
    property Tag: NativeInt read FTag write FTag;
  end;

  TDataModule = class(TComponent)
  private
    FOnCreate: TNotifyEvent;
  published
    property OnCreate: TNotifyEvent read FOnCreate write FOnCreate;
  end;

  TThread = class
  protected
    procedure Execute; virtual; abstract;
  public
    constructor Create(ACreateSuspended: Boolean);
    class function CreateAnonymousThread(const AProc: TThreadProcedure): TThread; static;
    class procedure Queue(const AThread: TThread; AProc: TThreadProcedure); static;
    procedure Synchronize(AMethod: TThreadMethod);
    procedure Start;
    function WaitFor: Cardinal;
  end;

implementation

procedure TStrings.Assign(ASource: TPersistent);
begin
end;

procedure TStrings.LoadFromFile(const AFileName: string; AEncoding: TEncoding);
begin
  FCount := 0;
end;

constructor TComponent.Create(AOwner: TComponent);
begin
  inherited Create;
end;

constructor TThread.Create(ACreateSuspended: Boolean);
begin
  inherited Create;
end;

class function TThread.CreateAnonymousThread(const AProc: TThreadProcedure): TThread;
begin
  Result := nil;
end;

class procedure TThread.Queue(const AThread: TThread; AProc: TThreadProcedure);
begin
end;

procedure TThread.Synchronize(AMethod: TThreadMethod);
begin
end;

procedure TThread.Start;
begin
end;

function TThread.WaitFor: Cardinal;
begin
  Result := 0;
end;

end.
