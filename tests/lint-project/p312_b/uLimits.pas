unit uLimits;

interface

uses
  Classes;

type
  TCoder = class
  public
    function Decode(const AText: string): string; overload;
    procedure Decode(AStream: TStream); overload; virtual; abstract;
    procedure Again(const AText: string); overload;
    procedure Again(AStream: TStream); overload; virtual; abstract;
  end;
  TWidths = array[32..254] of Integer;

procedure CopyWidths(var AWidths: array of Integer; const ASource: TWidths);
procedure ClearWidths(var AWidths: TWidths);
procedure OpenLog(var AFile: Text; const AFolder, AName: string);
procedure Drain;

implementation

uses
  SysUtils, Messages, Windows;

function TCoder.Decode(const AText: string): string;
var
  Stream: TStringStream;
begin
  Stream := TStringStream.Create(AText);
  try
    Decode(Stream); // OK unconditional-recursion
    Result := Stream.DataString;
  finally
    Stream.Free;
  end;
end;

procedure TCoder.Again(const AText: string);
begin
  Again(AText); // HIT unconditional-recursion
end;

procedure CopyWidths(var AWidths: array of Integer; const ASource: TWidths);
var
  I: Integer;
  Known: array[32..254] of Integer;
begin
  Known := ASource;
  for I := 24 to 255 do
    if (I >= 32) and (I <= 254) then
      AWidths[I - 24] := Known[I]; // OK loop-index-exceeds-static-array
end;

procedure ClearWidths(var AWidths: TWidths);
var
  I: Integer;
  Widths: array[32..254] of Integer;
begin
  for I := 24 to 255 do
    Widths[I] := 0; // HIT loop-index-exceeds-static-array
  AWidths := Widths;
end;

procedure OpenLog(var AFile: Text; const AFolder, AName: string);
begin
  AssignFile(AFile, ExtractFilePath(ParamStr(0)) + 'result.txt'); // OK path-traversal
  AssignFile(AFile, AFolder + '\' + FormatDateTime('yyyy', Now) + '.log'); // OK path-traversal
  AssignFile(AFile, 'docs\' + ExtractFileName(AName)); // OK path-traversal
  AssignFile(AFile, 'docs\' + AName); // HIT path-traversal
end;

procedure Drain;
var
  Msg: TMsg;
begin
  while PeekMessage(Msg, 0, WM_MOUSEFIRST, WM_MOUSELAST, PM_REMOVE) do
    ; // OK empty-loop-body @uLimits.pas:79
    { release the button }
  while PeekMessage(Msg, 0, WM_KEYFIRST, WM_KEYLAST, PM_REMOVE) do; // HIT empty-loop-body
    DispatchMessage(Msg);
end;

end.
