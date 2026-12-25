unit uStartValue;

{ start-value-lost-in-trygetvalue: a value set before a TryGetValue whose result is ignored: a missing key replaces it. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TShade = (shNone, shDark, shLight);
  TKeeper = class
    function TryGetValue(const AKey: string; var AValue: Integer): Boolean;
  end;
  TDepths = class(TDictionary<string, Integer>)
  end;

function Depth(AMap: TDictionary<string, Integer>; const AKey: string): Integer;
procedure Several(AMap: TDictionary<string, Integer>; AShades: TDictionary<string, TShade>; ATexts: TDictionary<string, string>; const AKey: string);
procedure Silent(AMap: TDictionary<string, Integer>; AShades: TDictionary<string, TShade>; ATexts: TDictionary<string, string>; AKeeper: TKeeper;
  const AKey: string);

implementation

const
  ZERO  = 0;
  FIRST = 1;

function TKeeper.TryGetValue(const AKey: string; var AValue: Integer): Boolean;
begin
  Result:= AKey = '';
  if Result then AValue:= 5;
end;

function Depth(AMap: TDictionary<string, Integer>; const AKey: string): Integer;
begin
  Result:= -1;
  AMap.TryGetValue(AKey, Result); // HIT
end;

procedure Several(AMap: TDictionary<string, Integer>; AShades: TDictionary<string, TShade>; ATexts: TDictionary<string, string>; const AKey: string);
var
  LLine, LPort: Integer;
  LShade: TShade;
  LText: string;
  LDepths: TDepths;
begin
  LLine:= 1;
  AMap.TryGetValue(AKey, LLine); // HIT
  var LInline: Integer:= FIRST;
  AMap.TryGetValue(AKey, LInline); // HIT
  LShade:= shDark;
  Writeln(AKey);
  if AKey <> '' then AShades.TryGetValue(AKey, LShade); // HIT
  LText:= AKey;
  ATexts.TryGetValue('x', LText); // HIT
  LPort:= 8080;
  TryStrToInt(AKey, LPort);
  Writeln(LLine, LInline, Ord(LShade), LText, LPort);
  LPort:= 8080;
  System.SysUtils.TryStrToInt(AKey, LPort);
  Writeln(LPort);
  LDepths:= TDepths.Create;
  try
    LPort:= 3;
    LDepths.TryGetValue(AKey, LPort); // HIT
    Writeln(LPort);
  finally
    LDepths.Free;
  end;
end;

procedure Silent(AMap: TDictionary<string, Integer>; AShades: TDictionary<string, TShade>; ATexts: TDictionary<string, string>; AKeeper: TKeeper;
  const AKey: string);
var
  LLine, LOther: Integer;
  LShade: TShade;
  LText: string;
  LRatio: Double;
  LFlag: Boolean;
begin
  LLine:= 0;
  AMap.TryGetValue(AKey, LLine);
  LOther:= ZERO;
  AMap.TryGetValue(AKey, LOther);
  Writeln(LLine, LOther);
  LShade:= shNone;
  AShades.TryGetValue(AKey, LShade);
  LText:= '';
  ATexts.TryGetValue(AKey, LText);
  Writeln(Ord(LShade), LText);
  LText:= Default(string);
  ATexts.TryGetValue(AKey, LText);
  Writeln(LText);
  LLine:= 1;
  if not AMap.TryGetValue(AKey, LLine) then LLine:= 1;
  Writeln(LLine);
  LLine:= 1;
  Writeln(LLine);
  AMap.TryGetValue(AKey, LLine);
  Writeln(LLine);
  LLine:= 7;
  AKeeper.TryGetValue(AKey, LLine);
  Writeln(LLine);
  LRatio:= 1.5;
  TryStrToFloat(AKey, LRatio);
  LFlag:= True;
  TryStrToBool(AKey, LFlag);
  Writeln(LRatio, LFlag);
  LText:= AKey;
  ATexts.TryGetValue(LText, LText);
  Writeln(LText);
  LLine:= 1;
  AMap.TryGetValue(AKey, LLine);
  LLine:= 2;
  Writeln(LLine);
end;

end.