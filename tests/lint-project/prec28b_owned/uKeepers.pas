unit uKeepers;

{ object-leak: who takes a new object (PREC28-B). A constructor of a library class or a helper routine of the constructor
  files it, a loop links it into its neighbours, a later raise throws it. }

interface

uses
  System.SysUtils,
  System.Classes,
  Vendor.Frames;

type
  TFolder = class
  public
    Files: TList;
  end;

  TEntry = class
  private
    procedure AttachTo(AFolder: TFolder);
    procedure Measure(AFolder: TFolder);
  public
    Name: string;
    constructor Create(AFolder: TFolder);
  end;

  TLoose = class(TObject)
  private
    procedure Measure(AFolder: TFolder);
  public
    Name: string;
    constructor Create(AFolder: TFolder);
  end;

  TLink = class
  public
    Next: array[1..4] of TLink;
  end;

procedure ColourFrame(AFrame: TFrame);
procedure AddEntry(AFolder: TFolder; const AName: string);
procedure AddLoose(AFolder: TFolder; const AName: string);
procedure InsertLink(AHead: TLink; ALevel: Integer);
procedure InsertSometimes(AHead: TLink; ALevel: Integer);
procedure FailLater(const AText: string);

implementation

procedure TEntry.AttachTo(AFolder: TFolder);
begin
  if AFolder <> nil then
    AFolder.Files.Add(Self);
end;

procedure TEntry.Measure(AFolder: TFolder);
begin
  Name := AFolder.Files.Count.ToString;
end;

constructor TEntry.Create(AFolder: TFolder);
begin
  inherited Create;
  Measure(AFolder);
  AttachTo(AFolder);
end;

procedure TLoose.Measure(AFolder: TFolder);
begin
  Name := AFolder.Files.Count.ToString;
end;

constructor TLoose.Create(AFolder: TFolder);
begin
  inherited Create;
  Measure(AFolder);
end;

procedure ColourFrame(AFrame: TFrame);
var
  Mark: TColourMark;
begin
  Mark := TColourMark.Create(AFrame);
  Mark.Colour := 4;
end;

procedure AddEntry(AFolder: TFolder; const AName: string);
var
  Entry: TEntry;
begin
  Entry := TEntry.Create(AFolder);
  Entry.Name := AName;
end;

procedure AddLoose(AFolder: TFolder; const AName: string);
var
  Loose: TLoose;
begin
  Loose := TLoose.Create(AFolder); // HIT
  Loose.Name := AName;
end;

procedure InsertLink(AHead: TLink; ALevel: Integer);
var
  Link: TLink;
begin
  Link := TLink.Create;
  for var I := 1 to ALevel do
  begin
    Link.Next[I] := AHead.Next[I];
    AHead.Next[I] := Link;
  end;
end;

procedure InsertSometimes(AHead: TLink; ALevel: Integer);
var
  Link: TLink;
begin
  Link := TLink.Create; // HIT
  for var I := 1 to ALevel do
    if AHead.Next[I] = nil then
      AHead.Next[I] := Link;
end;

procedure FailLater(const AText: string);
var
  Problem: Exception;
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    Problem := EInvalidOpException.Create(Lines[0]);
  finally
    Lines.Free;
  end;
  raise Problem;
end;

end.
