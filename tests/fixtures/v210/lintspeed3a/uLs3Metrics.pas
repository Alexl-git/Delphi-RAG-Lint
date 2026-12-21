unit uLs3Metrics;

{ Fixture of DLTester area v210lintspeed3a (lane N25): two measured classes and two
  helpers in ONE file, so the per-file caches of TClassMetrics.Run (refs, defProc
  nodes) are shared by several classes. TAlpha: two field groups (LCOM4 2), calls
  through FHelp; TBeta: a middle man (3 of 4 methods forward to FImpl). }

interface

uses
  System.Classes;

type
  THelperA = class
  public
    procedure Run;
    function Value: Integer;
  end;

  THelperB = class
  public
    procedure Go;
  end;

  TAlpha = class
  private
    FA: Integer;
    FB: Integer;
    FHelp: THelperA;
  public
    procedure UseA;
    procedure UseB;
    procedure CallsHelp;
    function GetA: Integer;
  end;

  TBeta = class
  private
    FImpl: THelperA;
    FOther: THelperB;
  public
    procedure DoRun;
    function DoValue: Integer;
    procedure DoRun2;
    procedure Own;
  end;

implementation

procedure THelperA.Run;
begin
end;

function THelperA.Value: Integer;
begin
  Result:= 1;
end;

procedure THelperB.Go;
begin
end;

procedure TAlpha.UseA;
begin
  FA:= 1;
end;

procedure TAlpha.UseB;
begin
  FB:= 2;
end;

procedure TAlpha.CallsHelp;
begin
  FHelp.Run;
  UseA;
end;

function TAlpha.GetA: Integer;
begin
  Result:= FA;
end;

procedure TBeta.DoRun;
begin
  FImpl.Run;
end;

function TBeta.DoValue: Integer;
begin
  Result:= FImpl.Value;
end;

procedure TBeta.DoRun2;
begin
  FImpl.Run;
end;

procedure TBeta.Own;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  L.Free;
  FOther.Go;
end;

end.
