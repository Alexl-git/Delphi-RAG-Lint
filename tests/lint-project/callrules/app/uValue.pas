unit uValue;

{ parameter-always-same-value. A line that ends with the mark must carry the rule, every other line must not. }

interface

uses
  Winapi.Windows, System.Classes;

const
  LIMIT = 10;

type
  TProc3 = procedure(ACount: Integer);

  TLog = class
  private
    FLines: Integer;
    procedure Step(ADepth: Integer; AQuiet: Boolean); // HIT
  public
    constructor Create(ALines: Integer); // HIT
    class function ForDb(const ATable, ASql: string): Integer; // HIT
    procedure Add(const AText: string; ALevel: Integer = 0); // HIT
    procedure Virt(ACount: Integer); virtual;
    procedure Over(ATimes: Integer); overload; // HIT
    procedure Over(const AText: string); overload;
  end;

procedure Negative(AOffset: Integer); // HIT
procedure Spelled(ALoud: Boolean); // HIT
procedure DefaultPassed(const AText: string; AStrict: Boolean = True); // HIT
procedure Grouped(ALeft: Integer; ARight: Integer; const ANote: string = 'x;y'); // HIT
procedure Different(ACount1: Integer);
procedure WithConstant(ACount2: Integer);
procedure WithExpression(ACount3: Integer);
procedure TwoCalls(ACount4: Integer);
procedure OneSets(const AText: string; AFlag: Boolean = False);
procedure CaseMatters(const AExact: string);
procedure ByReference(var ACount5: Integer);
procedure AsValue(ACount6: Integer);
procedure OtherBuild(ACount7: Integer);
procedure FromVariable(ACount8: Integer);

procedure Place(ACaption: string; ATop, AWidth: Integer);
function ReadText(const ASection, AName: string): string;
function ReadNumber(const ASection, AName: string): Integer;
procedure Owned(AOwner: TComponent);
procedure OnlyTestValue(ASeven: Integer);
procedure KeepsShape(ADummy: Integer);
function RegOpenKeyExView(hKey: HKEY; lpSubKey: PChar; ulOptions: Cardinal; samDesired: Cardinal; var phkResult: HKEY): Integer;
function RegOpenKeyExTimes(hKey: HKEY; lpSubKey: PChar; ATimes: Integer): Integer; // HIT
function OpensNothing(AFlags: Cardinal): Integer; // HIT

procedure RunValues;

implementation

constructor TLog.Create(ALines: Integer);
begin
  inherited Create;
  FLines := ALines;
end;

procedure TLog.Step(ADepth: Integer; AQuiet: Boolean);
begin
  Inc(FLines, ADepth);
  if FLines < LIMIT then Step(FLines, AQuiet);
end;

class function TLog.ForDb(const ATable, ASql: string): Integer;
begin
  Result := Length(ATable) + Length(ASql);
end;

procedure TLog.Add(const AText: string; ALevel: Integer);
begin
  Inc(FLines, ALevel);
  if AText = '' then Exit;
  Step(1, False);
  Step(2, False);
  Step(3, False);
end;

procedure TLog.Virt(ACount: Integer);
begin
  Inc(FLines, ACount);
end;

procedure TLog.Over(ATimes: Integer);
begin
  Inc(FLines, ATimes);
end;

procedure TLog.Over(const AText: string);
begin
  Inc(FLines, Length(AText));
end;

procedure Negative(AOffset: Integer);
begin
  Writeln(AOffset);
end;

procedure Spelled(ALoud: Boolean);
begin
  Writeln(ALoud);
end;

procedure DefaultPassed(const AText: string; AStrict: Boolean);
begin
  Writeln(AText, AStrict);
end;

procedure Grouped(ALeft: Integer; ARight: Integer; const ANote: string);
begin
  Writeln(ALeft, ARight, ANote);
end;

procedure Different(ACount1: Integer);
begin
  Writeln(ACount1);
end;

procedure WithConstant(ACount2: Integer);
begin
  Writeln(ACount2);
end;

procedure WithExpression(ACount3: Integer);
begin
  Writeln(ACount3);
end;

procedure TwoCalls(ACount4: Integer);
begin
  Writeln(ACount4);
end;

procedure OneSets(const AText: string; AFlag: Boolean);
begin
  Writeln(AText, AFlag);
end;

procedure CaseMatters(const AExact: string);
begin
  Writeln(AExact);
end;

procedure ByReference(var ACount5: Integer);
begin
  Inc(ACount5);
end;

procedure AsValue(ACount6: Integer);
begin
  Writeln(ACount6);
end;

procedure OtherBuild(ACount7: Integer);
begin
  Writeln(ACount7);
end;

procedure FromVariable(ACount8: Integer);
begin
  Writeln(ACount8);
end;

procedure Place(ACaption: string; ATop, AWidth: Integer);
begin
  Writeln(ACaption, ATop, AWidth);
end;

function ReadText(const ASection, AName: string): string;
begin
  Result := ASection + AName;
end;

function ReadNumber(const ASection, AName: string): Integer;
begin
  Result := Length(ASection + AName);
end;

procedure KeepsShape(ADummy: Integer);
begin
  Writeln('x');
end;

function RegOpenKeyExView(hKey: HKEY; lpSubKey: PChar; ulOptions: Cardinal; samDesired: Cardinal; var phkResult: HKEY): Integer;
begin
  Result := RegOpenKeyEx(hKey, lpSubKey, ulOptions, samDesired or $100, phkResult);
end;

function RegOpenKeyExTimes(hKey: HKEY; lpSubKey: PChar; ATimes: Integer): Integer;
var
  Key: HKEY;
begin
  Result := RegOpenKeyEx(hKey, lpSubKey, 0, ATimes, Key);
end;

function OpensNothing(AFlags: Cardinal): Integer;
begin
  Result := AFlags + 1;
end;

procedure OnlyTestValue(ASeven: Integer);
begin
  Writeln(ASeven);
end;

procedure Owned(AOwner: TComponent);
begin
  Writeln(AOwner = nil);
end;

procedure RunValues;
var
  Log: TLog;
  Number: Integer;
  Key: HKEY;
  Later: TProc3;
begin
  Log := TLog.Create(5);
  Log := TLog.Create(5);
  Log := TLog.Create(5);
  Number := TLog.ForDb('A', '') + TLog.ForDb('B', '');
  Number := Number + TLog.ForDb('C', '');
  Log.Add('a');
  Log.Add('b');
  Log.Add('c');
  Log.Virt(1);
  Log.Virt(1);
  Log.Virt(1);
  Log.Over(1);
  Log.Over(1);
  Log.Over(1);
  Log.Over('a');
  Log.Over('b');
  Log.Over('c');
  Negative(-1);
  Negative(-1);
  Negative(-1);
  Spelled(True);
  Spelled(true);
  Spelled((TRUE));
  DefaultPassed('a');
  DefaultPassed('b', True);
  DefaultPassed('c');
  Grouped(1, 2);
  Grouped(2, 2);
  Grouped(3, 2);
  Different(1);
  Different(1);
  Different(2);
  WithConstant(LIMIT);
  WithConstant(LIMIT);
  WithConstant(LIMIT);
  WithExpression(1 + 1);
  WithExpression(1 + 1);
  WithExpression(1 + 1);
  TwoCalls(1);
  TwoCalls(1);
  OneSets('a');
  OneSets('b');
  OneSets('c', True);
  CaseMatters('a');
  CaseMatters('a');
  CaseMatters('A');
  ByReference(Number);
  ByReference(Number);
  ByReference(Number);
  Later := AsValue;
  Later(2);
  AsValue(1);
  AsValue(1);
  AsValue(1);
  OtherBuild(1);
  OtherBuild(1);
  OtherBuild(1);
{$IFDEF OTHER_BUILD}
  OtherBuild(2);
{$ENDIF}
  FromVariable(Number);
  FromVariable(1);
  FromVariable(1);
  Place('a', 8, 1);
  Place('b', 8, 2);
  Place('c', 8, 3);
  Writeln(ReadText('Main', 'a'), ReadText('Main', 'b'), ReadText('Main', 'c'));
  Writeln(ReadNumber('Main', 'a'), ReadNumber('Main', 'b'), ReadNumber('Main', 'c'));
  KeepsShape(0);
  KeepsShape(0);
  KeepsShape(0);
  Number := RegOpenKeyExView(1, 'a', 0, 1, Key) + RegOpenKeyExView(2, 'b', 0, 2, Key) + RegOpenKeyExView(3, 'c', 0, 3, Key);
  Number := RegOpenKeyExTimes(1, 'a', 7) + RegOpenKeyExTimes(2, 'b', 7) + RegOpenKeyExTimes(3, 'c', 7);
  Number := OpensNothing(4) + OpensNothing(4) + OpensNothing(4);
  Owned(nil);
  Owned(nil);
  Owned(nil);
  Log.Free;
end;

end.