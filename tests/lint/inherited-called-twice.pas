unit InheritedCalledTwice;

{ inherited-called-twice fixture (1.68 SCAGAPS, StaticCodeAnalyser SCA093). }

interface

uses
  System.Classes;

type
  TBase = class
  public
    procedure Run(pValue: Integer); virtual;
    procedure Other; virtual;
    function Count: Integer; virtual;
  end;

  TChild = class(TBase)
  public
    procedure Run(pValue: Integer); override;
    procedure Other; override;
    function Count: Integer; override;
  end;

  TBranches = class(TBase)
  public
    procedure Run(pValue: Integer); override;
    procedure Other; override;
    function Count: Integer; override;
  end;

  TMore = class(TBase)
  public
    procedure Run(pValue: Integer); override;
    procedure Other; override;
  end;

implementation

procedure TBase.Run(pValue: Integer);
begin
  Writeln(pValue);
end;

procedure TBase.Other;
begin
end;

function TBase.Count: Integer;
begin
  Result:= 1;
end;

procedure TChild.Run(pValue: Integer);
begin
  inherited;
  Writeln(pValue + 1);
  inherited Run(pValue);
end;

procedure TChild.Other;
begin
  inherited Other;
  if pValueIsSet then
    inherited Other;
end;

function TChild.Count: Integer;
begin
  Result:= inherited Count + inherited Count;
end;

procedure TBranches.Run(pValue: Integer);
begin
  if pValue > 0 then
    inherited Run(pValue)
  else
    inherited Run(-pValue);
  case pValue of
    1: inherited Other;
    2: inherited Other;
  end;
end;

procedure TBranches.Other;
begin
  try
    inherited Other;
  except
    inherited Other;
  end;
end;

function TBranches.Count: Integer;
begin
  Result:= 0;
  inherited Other;
  Result:= inherited Count;
end;

procedure TMore.Run(pValue: Integer);
var
  I: Integer;
begin
  if pValue < 0 then
  begin
    inherited Run(0);
    Exit;
  end;
  for I:= 1 to pValue do
    inherited Run(I);
  inherited Run(pValue);
end;

procedure TMore.Other;
var
  LProc: TProc;
begin
  inherited;
  LProc:= procedure
    begin
      Writeln('later');
    end;
  inherited Run(1);
end;

end.
