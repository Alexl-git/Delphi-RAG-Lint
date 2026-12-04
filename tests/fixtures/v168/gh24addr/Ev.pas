unit Ev;

interface

type
  TNotify = procedure(Sender: TObject) of object;
  TRunner = class
  private
    FOnPage: TNotify;
  public
    procedure Execute;
    procedure Attach(const pHandler: TNotify);
    property OnPage: TNotify read FOnPage write FOnPage;
  end;
  TOwner = class
  private
    FCount: Integer;
  public
    procedure Run;
    procedure Run2;
    procedure Run4;
    procedure HandlePage(Sender: TObject);
    procedure Save;
    function GetValue: Integer;
  end;

implementation

procedure TRunner.Execute;
begin
  if Assigned(FOnPage) then
    FOnPage(Self);
end;

procedure TRunner.Attach(const pHandler: TNotify);
begin
  FOnPage := pHandler;
end;

procedure TOwner.Run;
var
  R: TRunner;
begin
  R := TRunner.Create;
  R.OnPage := HandlePage;
  R.Execute;
end;

procedure TOwner.Run2;
var
  R: TRunner;
begin
  R := TRunner.Create;
  R.Attach(HandlePage);
end;

procedure TOwner.Run4;
var
  V: Integer;
begin
  V := GetValue;
  FCount := V + FCount;
end;

procedure TOwner.HandlePage(Sender: TObject);
begin
  Save;
end;

procedure TOwner.Save;
begin
end;

function TOwner.GetValue: Integer;
begin
  Result := 1;
end;

end.
