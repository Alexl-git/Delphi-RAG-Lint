unit uAst;

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms;

type
  TMatch = class
  public
    Score: Integer;
  end;

  TShared = class
  private
    class var FCount: Integer;
  private
    FName: string;
  public
    class procedure Reset;
  end;

  { the semaphore is only given back, never freed }
  THolder = class
  private
    FGate : TSemaphore;
    FMatch: TMatch;
    FForm : TForm;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Work;
  end;

implementation

class procedure TShared.Reset;
var
  FCount: Integer; // HIT local-shadows-field
  FName : string; // OK local-shadows-field
begin
  FCount:= 0;
  FName:= '';
  Writeln(FCount, FName);
end;

constructor THolder.Create;
begin
  FGate:= TSemaphore.Create(nil, 1, 1, ''); // HIT field-created-not-freed
  FMatch:= TMatch.Create; // HIT field-created-not-freed
  FForm:= TForm.Create(nil); // OK field-created-not-freed
end;

destructor THolder.Destroy;
begin
  FForm.Release;
  inherited;
end;

procedure THolder.Work;
begin
  FGate.Acquire;
  try
    Inc(FMatch.Score);
  finally
    FGate.Release;
  end;
end;

end.
