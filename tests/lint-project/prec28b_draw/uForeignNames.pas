unit uForeignNames;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

{ The types declared in this file were generated: a banner is a comment, it silences nothing. }

interface

uses
  System.Classes;

type
  { written [IgnoreLeaks] }
  IgnoreLeaks = class(TCustomAttribute)
  end;

  { the spelling of the C header }
  jpeg_source_mgr = record
    Next: Pointer;
  end;

  _SecBuffer = record
    Size: Cardinal;
  end;
  LPSECBUFFER = ^_SecBuffer;

  tagPart = packed record
    Size: Cardinal;
  end;

  WSAData = record
    Version: Word;
  end;
  TWSAData = WSAData;

  LastRec = record  // HIT
    Size: Cardinal;
  end;
  LastRef = ^LastRec;  // HIT

  SunRec = record  // HIT
    Lo: Double;
  end;

procedure ReadJpeg(var ASource: jpeg_source_mgr); cdecl; external 'jpeg.dll';

implementation

end.
