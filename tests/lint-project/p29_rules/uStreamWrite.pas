unit uStreamWrite;

interface

uses
  System.Classes, Vcl.Forms;

implementation

type
  PHeader = ^THeader;

  THeader = record
    Size: Word;
  end;

procedure Save(const AName: string; AHead: PHeader; AText: PAnsiChar);
begin
  with TFileStream.Create(AName, fmCreate) do
  try
    Write(AHead^, HeadSize);
    Write(AHead^.Size, 2);
    Write(AText^, StrLen(AText) + 1);
  finally
    Free;
  end;
  Write('ready', 2); // HIT
  WriteLn(AName); // HIT
end;

end.
