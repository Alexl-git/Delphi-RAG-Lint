unit uBuffers;

interface

uses
  Winapi.Windows, System.SysUtils;

implementation

type
  TTextControl = class
    function GetTextBuf(Buffer: PChar; BufSize: Integer): Integer;
  end;

function TTextControl.GetTextBuf(Buffer: PChar; BufSize: Integer): Integer;
begin
  Result := BufSize;
end;

function ModuleName: string;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(0, Buf, SizeOf(Buf)); // HIT
  Result := Buf;
end;

function InSetString: string;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  SetString(Result, Buf, GetModuleFileName(0, Buf, SizeOf(Buf))); // HIT
end;

procedure Copied(const S: string);
var
  Buf: array[0..63] of Char;
begin
  StrPLCopy(Buf, S, SizeOf(Buf) - 1); // HIT
  Writeln(Buf);
end;

procedure WindowText(H: HWND);
var
  Buf: array[0..255] of WideChar;
begin
  GetWindowTextW(H, @Buf[0], SizeOf(Buf)); // HIT
  Writeln(Buf);
end;

procedure OfControl(C: TTextControl);
var
  Buf: array[0..255] of Char;
begin
  C.GetTextBuf(Buf, SizeOf(Buf)); // HIT
  Writeln(Buf);
end;

procedure WithPred(H: HWND);
var
  Buf: array[0..255] of Char;
begin
  GetWindowText(H, PChar(@Buf), Pred(SizeOf(Buf))); // HIT
  Writeln(Buf);
end;

{ the number of characters }
function RightLength: string;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(0, Buf, Length(Buf));
  Result := Buf;
end;

{ turned into characters }
function Divided: string;
var
  Buf: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(0, Buf, SizeOf(Buf) div SizeOf(Char));
  Result := Buf;
end;

{ one byte for each character }
function OfBytes: AnsiString;
var
  Buf: array[0..MAX_PATH] of AnsiChar;
begin
  GetModuleFileNameA(0, Buf, SizeOf(Buf));
  Result := Buf;
end;

{ FillChar and Move count bytes }
procedure InBytes;
var
  Buf: array[0..63] of Char;
begin
  FillChar(Buf, SizeOf(Buf), 0);
  Writeln(Buf);
end;

end.