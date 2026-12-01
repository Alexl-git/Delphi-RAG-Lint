unit v162_fporm3c_leak;

{ v162 FP-ORM3C object-leak false positives.

  * RECORD constructors from the RTL the project index does not hold:
    TRttiContext.Create (lane TTOTA, FormApplyOta -- the Create is REQUIRED,
    removing it broke rollback) and TRectF.Create (ORM3 CLIENT
    Blueprint4.PDFImport.pas:1244). Nothing is heap-allocated.
  * A SELF-FREEING THREAD (ORM3 COMMON Pipes.Step2.Threads.pas:1848): the
    constructed class, or an ancestor, sets FreeOnTerminate := True in its
    constructor, so the started thread frees itself; a Free by the caller
    would be the bug.

  Positive controls: a thread class whose constructor chain never sets
  FreeOnTerminate, and a plain class, are still reported. }

interface

uses
  System.Classes, System.Rtti, System.Types;

type
  TBaseWorker = class(TThread)
  public
    constructor Create(AOwner: TObject);
  end;

  TGreeter = class(TBaseWorker)
  public
    constructor Create(AOwner: TObject; ATag: Integer);
  end;

  TKeptThread = class(TThread)
  public
    constructor Create(ATag: Integer);
  end;

procedure UsesRttiContext;
procedure UsesRectF;
procedure StartsSelfFreeingThread;
procedure ControlKeptThread;
procedure ControlPlainClass;

implementation

constructor TBaseWorker.Create(AOwner: TObject);
begin
  inherited Create(True);
  FreeOnTerminate:= True;
end;

constructor TGreeter.Create(AOwner: TObject; ATag: Integer);
begin
  inherited Create(AOwner);
end;

constructor TKeptThread.Create(ATag: Integer);
begin
  inherited Create(True);
  FreeOnTerminate:= False;
end;

procedure UsesRttiContext;
var
  Ctx: TRttiContext;
begin
  Ctx:= TRttiContext.Create;  // LEAK-SILENT-1: TRttiContext is a record
  if Ctx.GetType(TObject) = nil then Exit;
end;

procedure UsesRectF;
var
  R: TRectF;
begin
  R:= TRectF.Create(0, 0, 1, 1);  // LEAK-SILENT-2: TRectF is a record
  if R.Width <= 0 then Exit;
  var P:= TPointF.Create(1, 2);  // LEAK-SILENT-3: TPointF is a record, type inferred
  if P.X <= 0 then Exit;
end;

procedure StartsSelfFreeingThread;
var
  W: TGreeter;
begin
  W:= TGreeter.Create(nil, 1);  // LEAK-SILENT-4: FreeOnTerminate set by the ancestor constructor
  W.Start;
end;

procedure ControlKeptThread;
var
  K: TKeptThread;
begin
  K:= TKeptThread.Create(1);  // LEAK-FIRE-1: never freed, never frees itself
  K.Start;
end;

procedure ControlPlainClass;
var
  L: TStringList;
begin
  L:= TStringList.Create;  // LEAK-FIRE-2: a plain class, never freed
  L.Add('x');
end;

end.
