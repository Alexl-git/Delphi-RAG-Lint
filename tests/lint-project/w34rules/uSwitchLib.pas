unit uSwitchLib;

interface

uses
  System.Types, Winapi.Messages, Winapi.Windows;

type
  TPrinterForm = class
    procedure P1(ADir: TDirection);
    procedure P2(ADir: TDirection);
    procedure P3(ADir: TDirection);
    procedure M1(var Msg: TMsg);
    procedure M2(var Msg: TMsg);
    procedure M3(var Msg: TMsg);
  end;

implementation

procedure TPrinterForm.P1(ADir: TDirection);
begin
  case ADir of // HIT library enum, one shared label chain
    FromBeginning: Writeln('a');
    FromEnd: Writeln('b');
  end;
end;

procedure TPrinterForm.P2(ADir: TDirection);
begin
  case ADir of // HIT
    FromBeginning: Writeln('a');
  end;
end;

procedure TPrinterForm.P3(ADir: TDirection);
begin
  case ADir of // HIT
    FromEnd: Writeln('a');
  end;
end;

procedure TPrinterForm.M1(var Msg: TMsg);
begin
  case Msg.message of // SPLIT
    WM_KEYDOWN: Writeln('a');
  end;
end;

procedure TPrinterForm.M2(var Msg: TMsg);
begin
  case Msg.message of // SPLIT
    WM_PAINT: Writeln('a');
  end;
end;

procedure TPrinterForm.M3(var Msg: TMsg);
begin
  case Msg.message of // SPLIT
    WM_SIZE: Writeln('a');
  end;
end;

end.