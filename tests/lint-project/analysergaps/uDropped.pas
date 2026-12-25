unit uDropped;

{ rtl-result-discarded: a line with the mark HIT is reported, every other line is not. }

interface

uses
  System.Classes;

type
  TOwnText = class
  public
    function Trim: string;
    function Replace(const pOld, pNew: string): TOwnText;
  end;

procedure Drop(pText: string; pWhen: TDateTime; pNumber: Integer; pList: TStrings; pOwn: TOwnText);
function UpperCase(const pText: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.DateUtils,
  uDateHelp;

function UpperCase(const pText: string): string;
begin
  Writeln(pText);
  Result := pText;
end;

function TOwnText.Trim: string;
begin
  Result := '';
end;

function TOwnText.Replace(const pOld, pNew: string): TOwnText;
begin
  Writeln(pOld, pNew);
  Result := Self;
end;

procedure Drop(pText: string; pWhen: TDateTime; pNumber: Integer; pList: TStrings; pOwn: TOwnText);
var
  Builder: TStringBuilder;
begin
  Trim(pText); // HIT
  TrimRight(pText); // HIT
  StringReplace(pText, 'a', 'b', [rfReplaceAll]); // HIT
  System.SysUtils.LowerCase(pText); // HIT
  IntToStr(pNumber); // HIT
  IncDay(pWhen); // HIT
  IncMonth(pWhen, 2); // HIT
  ReverseString(pText); // HIT
  if pNumber > 0 then
    IncludeTrailingPathDelimiter(pText); // HIT
  pText.Replace('a', 'b'); // HIT
  pText.Trim; // HIT
  pText.ToUpper(); // HIT
  uDateHelp.IncWeek(pWhen, 2); // HIT
  IncHour(pWhen); // HIT
  System.DateUtils.IncYear(pWhen); // HIT
  uDateHelp.IncYear(pWhen);
  uDateHelp.IncMinute(pWhen);

  pText := Trim(pText);
  Writeln(IntToStr(pNumber));
  UpperCase(pText);
  StrToInt(pText);
  Inc(pNumber);
  pList.Add(Trim(pText));
  pText.Insert(0, 'a');
  pOwn.Trim;
  pOwn.Replace('a', 'b');
  Builder := TStringBuilder.Create(pText);
  try
    Builder.Replace('a', 'b');
    Writeln(Builder.ToString.Trim);
  finally
    Builder.Free;
  end;
end;

end.
