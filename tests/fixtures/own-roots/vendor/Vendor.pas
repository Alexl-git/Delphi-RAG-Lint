unit Vendor;

interface

procedure RunReport(const APath: string);

implementation

uses System.SysUtils, System.Classes;

procedure RunReport(const APath: string);
var
  SL : TStringList;
  I  : Integer    ;
  Acc: Integer    ;
begin
  SL:= TStringList.Create;
  try
    SL.LoadFromFile(APath);
    Acc:= 0;
    for I:= 0 to SL.Count - 1 do
    begin
      if Trim(SL[I]) = '' then Continue;
      if StartsText('#', Trim(SL[I])) then Continue;
      if Length(SL[I]) > 80 then Inc(Acc, 2) else Inc(Acc);
    end;
    if Acc > 100 then Writeln('large: ', Acc)
    else if Acc > 10 then Writeln('medium: ', Acc)
    else Writeln('small: ', Acc);
  finally
    SL.Free;
  end;
end;

procedure ScanLines(const APath: string; var ACount: Integer);
var
  SL : TStringList;
  I  : Integer;
  Up : Integer;
begin
  SL:= TStringList.Create;
  try
    SL.LoadFromFile(APath);
    ACount:= 0;
    Up:= 0;
    for I:= 0 to SL.Count - 1 do
    begin
      if Trim(SL[I]) = '' then Continue;
      if StartsText('//', Trim(SL[I])) then Inc(Up);
      if Length(SL[I]) > 120 then Inc(ACount, 3) else Inc(ACount);
      if Up > ACount then ACount:= Up;
    end;
    if ACount > 200 then Writeln('long: ', ACount)
    else if ACount > 20 then Writeln('mid: ', ACount)
    else Writeln('short: ', ACount);
  finally
    SL.Free;
  end;
end;

end.
