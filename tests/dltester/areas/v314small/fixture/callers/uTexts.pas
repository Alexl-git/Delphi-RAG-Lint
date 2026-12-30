unit uTexts;

interface

type
  TReader = class
  public
    function First(const AText: string): Char; virtual;
  end;

  TTextProc = function(const AText: string): Char;

function OkLiteral(const AText: string): Char;
function OkTested(const AText: string): Char;
function OkSecond(ANumber: Integer; const AText: string): Char;
function HitOneOpen(const AText: string): Char;
function HitEmpty(const AText: string): Char;
function HitNoCaller(const AText: string): Char;
function HitTaken(const AText: string): Char;
function HitWeakLook(const AText: string): Char;
function HitLocal: Char;
function HitChanged(AText: string): Char;

implementation

function TReader.First(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function OkLiteral(const AText: string): Char;
begin
  Result:= AText[1];
end;

function OkTested(const AText: string): Char;
begin
  Result:= AText[Length(AText)];
end;

function OkSecond(ANumber: Integer; const AText: string): Char;
begin
  Result:= AText[1];
end;

function HitOneOpen(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function HitEmpty(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function HitNoCaller(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function HitTaken(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function HitWeakLook(const AText: string): Char;
begin
  Result:= AText[1]; // HIT
end;

function HitLocal: Char;
var
  LText: string;
begin
  LText:= ParamStr(1);
  Result:= LText[1]; // HIT
end;

function HitChanged(AText: string): Char;
begin
  Delete(AText, 1, 1);
  Result:= AText[1]; // HIT
end;

end.
