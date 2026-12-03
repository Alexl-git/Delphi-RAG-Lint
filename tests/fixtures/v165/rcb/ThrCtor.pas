unit ThrCtor;

{ v165 RC-B fixture: thread-start-in-constructor. A line marked FIRE must report, every other line stays silent. }

interface

uses
  System.Classes;

type
  TCtorBad = class(TThread)
  private
    FList: TList;
  protected
    procedure Execute; override;
  public
    constructor Create;
    constructor CreateSelf;
    constructor CreateResume;
  end;

  TCtorGood = class(TThread)
  private
    FList: TList;
    FOther: TThread;
  protected
    procedure Execute; override;
  public
    constructor Create;
    constructor CreateOther(AOther: TThread);
    constructor CreateNested;
  end;

  TCtorPlain = class
  private
    FCount: Integer;
  public
    constructor Create;
    procedure Start;
  end;

implementation

procedure TCtorBad.Execute;
begin
  FList.Clear;
end;

constructor TCtorBad.Create;
begin
  inherited Create(True);
  FList:= TList.Create;
  Start; // FIRE thread-start-in-constructor
end;

constructor TCtorBad.CreateSelf;
begin
  inherited Create(True);
  FList:= TList.Create;
  Self.Start; // FIRE thread-start-in-constructor
end;

constructor TCtorBad.CreateResume;
begin
  inherited Create(True);
  FList:= TList.Create;
  if FList <> nil then
    Resume; // FIRE thread-start-in-constructor
end;

procedure TCtorGood.Execute;
begin
  FList.Clear;
end;

constructor TCtorGood.Create;
begin
  inherited Create(False);
  FList:= TList.Create;
end;

constructor TCtorGood.CreateOther(AOther: TThread);
begin
  inherited Create(True);
  FOther:= AOther;
  FOther.Start;
end;

constructor TCtorGood.CreateNested;

  procedure Later;
  begin
    Start;
  end;

begin
  inherited Create(True);
  FList:= TList.Create;
  TThread.Queue(nil, procedure begin Start; end);
end;

constructor TCtorPlain.Create;
begin
  inherited Create;
  Start;
end;

procedure TCtorPlain.Start;
begin
  FCount:= 1;
end;

end.