unit uDeadStores;

{ PREC28-B: stores a reader sees on a way the flow graph does not have. }

interface

procedure CallBeforeTry;
function Released(ACount: Integer): Integer;
function NotReleased(ACount: Integer): Integer;
function OtherBuild(ACount: Integer): Integer;
function ThisBuild(ACount: Integer): Integer;

implementation

uses
  System.Classes, System.SysUtils;

{ silent: the finally frees both, whatever stands between the nil and the try }
procedure CallBeforeTry;
var
  Values, Names: TStringList;
begin
  Values := nil;
  Beep;
  Names := TStringList.Create;
  try
    Values := TStringList.Create;
    Names.Assign(Values);
  finally
    FreeAndNil(Values);
    FreeAndNil(Names);
  end;
end;

{ silent: the raise runs through the outer finally }
function Released(ACount: Integer): Integer;
var
  Failed: Boolean;
begin
  Failed := False;
  try
    try
      Result := 100 div ACount;
      Failed := Result > 2;
    except
      Failed := True;
      raise;
    end;
  finally
    if Failed then Beep;
  end;
end;

{ fires: that finally asks nothing }
function NotReleased(ACount: Integer): Integer;
var
  Failed: Boolean;
begin
  Failed := ACount = 0;
  if Failed then Beep;
  try
    try
      Result := 100 div ACount;
    except
      Failed := True;  // HIT
      raise;
    end;
  finally
    Beep;
  end;
end;

{ silent: a build with TRACESTEPS reads the last value }
function OtherBuild(ACount: Integer): Integer;
var
  Step: Integer;
begin
  Step := ACount + 1;
  Result := Step * 2;
  Step := Result + 1;
  {$IFDEF TRACESTEPS}
  WriteLn(Step);
  {$ENDIF}
end;

{ fires: no build reads it }
function ThisBuild(ACount: Integer): Integer;
var
  Step: Integer;
begin
  Step := ACount + 1;
  Result := Step * 2;
  Step := Result + 1;  // HIT
  {$IFDEF TRACESTEPS}
  WriteLn(ACount);
  {$ENDIF}
end;

end.
