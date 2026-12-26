unit System.Classes;

{ Stand-in for the RTL unit. }

interface

type
  TStrings = class
  public
    procedure LoadFromFile(const AFileName: string); virtual;
    procedure SaveToFile(const AFileName: string); virtual;
  end;

  TStringList = class(TStrings)
  end;

  TProc = reference to procedure;

  TThread = class
  public
    class procedure Queue(const AProc: TProc); static;
  end;

implementation

procedure TStrings.LoadFromFile(const AFileName: string);
begin
end;

procedure TStrings.SaveToFile(const AFileName: string);
begin
end;

class procedure TThread.Queue(const AProc: TProc);
begin
end;

end.
