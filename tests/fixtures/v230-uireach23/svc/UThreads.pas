unit UThreads;

{ A TThread look-alike: the constructor runs ThreadProc, which calls the virtual Execute, so every
  Execute override is reachable from the base constructor over a dispatch link. Only the
  TUiThread family shows a dialog. }

interface

type
  TWorkThread = class
  protected
    procedure Execute; virtual; abstract;
  public
    constructor Create;
  end;

  TUiThread = class(TWorkThread)
  protected
    procedure Execute; override;
  end;

  TUiChild = class(TUiThread)
  end;

  TQuietThread = class(TWorkThread)
  protected
    procedure Execute; override;
  end;

  TQuietChild = class(TQuietThread)
  public
    constructor Create;
  end;

procedure ThreadProc(AThread: TWorkThread);

implementation

uses
  Vcl.Dialogs;

procedure ThreadProc(AThread: TWorkThread);
begin
  AThread.Execute;
end;

constructor TWorkThread.Create;
begin
  ThreadProc(Self);
end;

procedure TUiThread.Execute;
begin
  ShowMessage('ui thread');
end;

procedure TQuietThread.Execute;
begin
  Sleep(1);
end;

constructor TQuietChild.Create;
begin
  inherited Create;
end;

end.
