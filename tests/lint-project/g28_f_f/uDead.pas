unit uDead;

interface

uses
  System.Classes, System.SysUtils;

type
  ISink = interface
    procedure Push(AValue: Integer);
  end;

  TCounter = class
  private
    FCount: Integer;
    FName: string;
    procedure Push(AValue: Integer);
  public
    function Show: string;
    procedure Run;
  end;

  TJob = class
  public
    procedure Start(ASender: TObject; ACount: Integer);
    procedure Refuse(const AMessage: string);
    procedure Reset(AValue: Integer);
    procedure Other;
    procedure Worked(ASender: TObject; ACount: Integer);
    procedure SetLimit(AValue: Integer);
    property Limit: Integer write SetLimit;
  end;

implementation

var
  GOne: TCounter;

procedure Dump;
begin
  Writeln(GOne.FName);
end;

procedure TCounter.Push(AValue: Integer);
begin
  Writeln(FCount);
end;

function TCounter.Show: string;
begin
  Result := FName;
end;

procedure TCounter.Run;
begin
  Push(1);
end;

procedure TJob.Start(ASender: TObject; ACount: Integer); // HIT unused-parameter
begin
  Writeln(ASender.ClassName);
end;

procedure TJob.Refuse(const AMessage: string); // HIT unused-parameter
begin
  raise Exception.Create('failed');
end;

procedure TJob.Reset(AValue: Integer);
begin
  Start(Self, 3);
  if AValue < 0 then Refuse('negative');
end;

procedure TJob.Worked(ASender: TObject; ACount: Integer); // OK unused-parameter
begin
  Writeln(ASender.ClassName);
end;

procedure TJob.SetLimit(AValue: Integer); // OK unused-parameter
begin
  raise Exception.Create('read only');
end;

procedure TJob.Other;
var
  Reset: Integer;
begin
  Reset := 1;
  Writeln(Reset);
end;

end.
