unit uUser;

interface

procedure RunAll(const AText: string; ACount: Cardinal);

implementation

uses
  System.SysUtils, uTexts, uCounts;

procedure WeakLooks(const AText: string; ACount, ALimit: Cardinal);
begin
  if DirectoryExists('C:\' + AText) then Writeln(uTexts.HitWeakLook(AText));
  if ACount <= ALimit then uCounts.HitWeakLook(ACount);
end;

procedure RunAll(const AText: string; ACount: Cardinal);
var
  Reader: TReader;
  Taken: TTextProc;
begin
  Writeln(OkLiteral('abc'));
  Writeln(OkLiteral('x' + ParamStr(1)));
  Writeln(HitOneOpen('abc'));
  Writeln(HitOneOpen(ParamStr(1)));
  Writeln(HitEmpty(''));
  Writeln(HitChanged('a'));
  Writeln(HitTaken('a'));
  Taken:= HitTaken;
  Writeln(Taken(''));
  Reader:= TReader.Create;
  Writeln(Reader.First('abc'));
  Reader.Free;
  OkNumber(5);
  HitZero(0);
  HitOpen(ACount);
  if ACount > 0 then OkCompared(ACount);
  if AText <> '' then
  begin
    Writeln(OkTested(AText));
    Writeln(OkSecond(2, AText));
  end;
end;

end.
