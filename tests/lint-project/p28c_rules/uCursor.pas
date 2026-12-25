unit uCursor;

interface

type
  TDataSet = class
  public
    procedure Open;
    procedure Close;
  end;

  TReader = class
  public
    constructor Create(pData: TDataSet);
  end;

function OpenedData: TDataSet;
function OpenedReader: TReader;
procedure LeavesOpen;

implementation

procedure TDataSet.Open;
begin
  Writeln('open');
end;

procedure TDataSet.Close;
begin
  Writeln('close');
end;

constructor TReader.Create(pData: TDataSet);
begin
  inherited Create;
  pData.Close;
end;

function OpenedData: TDataSet;
var
  Data: TDataSet;
begin
  Data := TDataSet.Create;
  Data.Open;
  Result := Data;
end;

function OpenedReader: TReader;
var
  Data: TDataSet;
begin
  Data := TDataSet.Create;
  Data.Open;
  Result := TReader.Create(Data);
end;

procedure LeavesOpen;
var
  Data: TDataSet;
begin
  Data := TDataSet.Create;
  Data.Open; // HIT
  Writeln('work');
  Data.Close;
end;

end.
