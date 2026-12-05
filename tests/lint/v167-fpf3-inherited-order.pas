unit V167FpF3InheritedOrder;

{ FP-F3 (1.67): a TThread descendant's destructor calls inherited FIRST on purpose -- TThread.Destroy terminates the
  thread and waits for Execute, which still uses the members (MEASURE-ON: 4/4 FP). The ancestry is read from the unit,
  then from the index when the chain leaves it. }

interface

uses
  System.Classes;

type
  TWorker = class(TThread)
  private
    FEvent: TObject;
  public
    destructor Destroy; override;
  end;

  TSubWorker = class(TWorker)
  private
    FMore: TObject;
  public
    destructor Destroy; override;
  end;

  TQualified = class(System.Classes.TThread)
  private
    FIo: TObject;
  public
    destructor Destroy; override;
  end;

  TPlain = class
  private
    FList: TObject;
  public
    destructor Destroy; override;
  end;

implementation

destructor TWorker.Destroy;
begin
  inherited Destroy;
  FEvent.Free;
end;

destructor TSubWorker.Destroy;
begin
  inherited;
  FMore.Free;
end;

destructor TQualified.Destroy;
begin
  inherited Destroy;
  FreeAndNil(FIo);
end;

destructor TPlain.Destroy;
begin
  inherited;
  FList.Free;
end;

end.
