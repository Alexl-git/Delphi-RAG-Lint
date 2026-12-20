unit ComThread;

interface

uses
  Winapi.ActiveX, System.Classes, System.Threading, System.Win.ComObj, ComHelp;

type
  TPlain = class(TThread)
  protected
    procedure Execute; override;
  end;

  { initialises in the constructor: that runs on the creating thread }
  TWrongPlace = class(TThread)
  protected
    procedure Execute; override;
  public
    constructor Create;
  end;

  { the COM call is two routines away }
  TIndirect = class(TThread)
  private
    procedure Fill;
    procedure OpenSheet;
  protected
    procedure Execute; override;
  end;

  TInitialised = class(TThread)
  protected
    procedure Execute; override;
  end;

  { the initialising call is in a routine it calls }
  TPrepared = class(TThread)
  private
    procedure Prepare;
  protected
    procedure Execute; override;
  end;

  { a routine of another unit initialises }
  TForeign = class(TThread)
  protected
    procedure Execute; override;
  end;

  { the ancestor's thread code initialises }
  TInherits = class(TComThreadBase)
  protected
    procedure Work; override;
    procedure Execute; override;
  end;

  { hands the COM work to the main thread }
  TMarshalled = class(TThread)
  protected
    procedure Execute; override;
  end;

  { not a thread }
  TDoc = class
  public
    procedure Execute;
  end;

procedure StartAll;

implementation

procedure TPlain.Execute;
begin
  var LExcel: OleVariant := CreateOleObject('Excel.Application'); // FIRE
  LExcel.Visible := True;
  LExcel := CreateOleObject('Word.Application');
end;

constructor TWrongPlace.Create;
begin
  CoInitialize(nil);
  inherited Create(False);
end;

procedure TWrongPlace.Execute;
begin
  var LShell := CreateComObject(TGUID.Empty); // FIRE
  LShell := nil;
end;

procedure TIndirect.Execute;
begin
  Fill;
end;

procedure TIndirect.Fill;
begin
  Self.OpenSheet;
end;

procedure TIndirect.OpenSheet;
begin
  var LExcel := System.Win.ComObj.CreateOleObject('Excel.Application'); // FIRE
  LExcel := Unassigned;
end;

procedure TInitialised.Execute;
begin
  CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    var LExcel := CreateOleObject('Excel.Application');
    LExcel := Unassigned;
  finally
    CoUninitialize;
  end;
end;

procedure TPrepared.Prepare;
begin
  OleInitialize(nil);
end;

procedure TPrepared.Execute;
begin
  Prepare;
  var LExcel := CreateOleObject('Excel.Application');
  LExcel := Unassigned;
end;

procedure TForeign.Execute;
begin
  StartComHere;
  var LExcel := CreateOleObject('Excel.Application');
  LExcel := Unassigned;
end;

procedure TInherits.Work;
begin
  var LExcel := CreateOleObject('Excel.Application');
  LExcel := Unassigned;
end;

procedure TInherits.Execute;
begin
  inherited Execute;
  Work;
end;

procedure TMarshalled.Execute;
begin
  Synchronize(
    procedure
    begin
      var LExcel := CreateOleObject('Excel.Application');
      LExcel := Unassigned;
    end);
end;

procedure TDoc.Execute;
begin
  var LExcel := CreateOleObject('Excel.Application');
  LExcel := Unassigned;
end;

procedure StartAll;
begin
  TTask.Run(
    procedure
    begin
      var LExcel := CreateOleObject('Excel.Application'); // FIRE
      LExcel := Unassigned;
    end);
  TThread.CreateAnonymousThread(
    procedure
    begin
      var LExcel := GetActiveOleObject('Excel.Application'); // FIRE
      LExcel := Unassigned;
    end).Start;
  TThread.CreateAnonymousThread(
    procedure
    begin
      var LGuard := TComGuard.Create;
      var LExcel := GetActiveOleObject('Excel.Application');
      LExcel := Unassigned;
      LGuard.Free;
    end).Start;
  var LMain := CreateOleObject('Excel.Application');
  LMain := Unassigned;
end;

end.
