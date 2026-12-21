unit uLs2Calls;

{ Fixture of DLTester area v210lintspeed2: routines whose calls the index cannot place (no library
  index), with and without a receiver, beside calls it does place (call_edges rows). }

interface

uses
  System.SysUtils, System.Classes, System.IOUtils;

type
  TLs2Worker = class
  private
    FList: TStringList;
    procedure Placed;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Run(const AName: string);
  end;

procedure Ls2Free(const APath: string);

implementation

constructor TLs2Worker.Create;
begin
  inherited Create;
  FList:= TStringList.Create;
end;

destructor TLs2Worker.Destroy;
begin
  FList.Free;
  inherited Destroy;
end;

procedure TLs2Worker.Placed;
begin
  FList.Clear;
end;

procedure TLs2Worker.Run(const AName: string);
var
  S: string;
begin
  Placed;
  FList.Add(AName);
  S:= TPath.Combine(AName, ExtractFileName(AName));
  FList.Values[S]:= UpperCase(S);
  Writeln(Format('%s=%d', [S, FList.Count]));
  FList.Sort;
end;

procedure Ls2Free(const APath: string);
var
  W: TLs2Worker;
begin
  W:= TLs2Worker.Create;
  try
    W.Run(ChangeFileExt(APath, '.txt'));
    Writeln(ExtractFilePath(APath));
  finally
    W.Free;
  end;
end;

end.
