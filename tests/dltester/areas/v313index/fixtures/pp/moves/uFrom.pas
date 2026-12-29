unit uFrom;
interface
uses uTo;
type
  TKind = (eOne, eTwo);
  TPlain = (pOne, pTwo);
  TBox = class(TBase)
  private
    procedure Secret;
    procedure Open;
  public
    procedure Whole;
    procedure Split;
    procedure Stays;
  end;
  TWide = class
  strict private
    procedure Own;
  public
    procedure Full;
    procedure Half;
    procedure Taken;
  end;
procedure Clean;
procedure Called;
procedure Branched;
procedure Included;
procedure Cut(ANumber: Integer);
implementation
procedure Clean;
begin
  Writeln('clean');
end;
procedure Called;
begin
  Writeln('called');
end;
procedure Hidden;
begin
  Writeln('hidden');
end;
procedure Branched;
begin
  Writeln('branched');
{$IFDEF NEVERSET}
  Hidden;
{$ENDIF}
end;
procedure Included;
begin
  {$I part.inc}
end;
procedure Cut(ANumber: Integer);
var
  Sum: Integer;
begin
  Sum := ANumber;
  Sum := Sum + 1;
  Writeln('cut');
  {$I count.inc}
end;
procedure Loose(ANumber: Integer);
var
  Free: Integer;
begin
  Free := ANumber;
  Free := Free + 1;
  Writeln(Free);
  {$I part.inc}
end;
procedure TBox.Whole;
begin
  Writeln('whole');
end;
procedure TBox.Split;
begin
{$IFDEF NEVERSET}
  Hidden;
{$ELSE}
  Writeln('split');
{$ENDIF}
end;
procedure TBox.Stays;
begin
{$IFDEF NEVERSET}
  Secret;
{$ENDIF}
end;
procedure TWide.Full;
begin
  Writeln('full');
end;
procedure TWide.Half;
begin
  Writeln('half');
{$IFDEF NEVERSET} Own; {$ENDIF}
end;
procedure TWide.Taken;
begin
  {$I part.inc}
end;
procedure TWide.Own;
begin
  Writeln('own');
end;
procedure TBox.Secret;
begin
  Writeln('secret');
end;
procedure TBox.Open;
begin
  Writeln('open');
end;
end.
