unit uTwice;

{ 2.18, double-free: what stands between the free in the try part and its Exit decides whether the except part is reached. }

interface

function OnlyConstants(AList: TObject): Boolean;
function Counted(AList: TObject): Integer;
function CallsBehind(AList: TObject): Boolean;
function GoesOn(AList: TObject): Boolean;

implementation

uses
  System.SysUtils;

function Tell(const AText: string): Boolean;
begin
  if AText = '' then raise Exception.Create('nothing to tell');
  Result:= True;
end;

function OnlyConstants(AList: TObject): Boolean;
var
  List: TStringBuilder;
begin
  List:= TStringBuilder.Create;
  Result:= True;
  try
    if Tell(AList.ClassName) then
    begin
      {$IFNDEF KEEP_LIST}
      List.Free;
      {$ELSE}
      Tell('kept');
      {$ENDIF}
      Result:= False;
      Exit;
    end;
  except
    on E: Exception do
    begin
      List.Free;
      Result:= False;
      Exit;
    end;
  end;
  List.Free;
end;

function Counted(AList: TObject): Integer;
var
  List: TStringBuilder;
begin
  List:= TStringBuilder.Create;
  try
    if Tell(AList.ClassName) then
    begin
      List.Free;
      Result:= -1;
      Exit;
    end;
  except
    List.Free;
    raise;
  end;
  List.Free;
  Result:= 1;
end;

function CallsBehind(AList: TObject): Boolean;
var
  List: TStringBuilder;
begin
  List:= TStringBuilder.Create;
  Result:= True;
  try
    if Tell(AList.ClassName) then
    begin
      List.Free;
      Result:= Tell(AList.UnitName);
      Exit;
    end;
  except
    List.Free; // HIT double-free
    Result:= False;
    Exit;
  end;
  List.Free;
end;

function GoesOn(AList: TObject): Boolean;
var
  List: TStringBuilder;
begin
  List:= TStringBuilder.Create;
  Result:= False;
  try
    List.Free;
    Result:= True;
    Tell(AList.UnitName);
  except
    List.Free; // HIT double-free
  end;
end;

end.