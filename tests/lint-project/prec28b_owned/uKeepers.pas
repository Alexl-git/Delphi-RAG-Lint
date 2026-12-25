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

  TColumnItem = class(TCollectionItem)
  public
    Width: Integer;
  end;
  TColumnClass = class of TColumnItem;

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
procedure AddMark(AFolder: TFolder; AMarked, AUrgent: Boolean);
procedure AddOther(AFolder: TFolder; AMarked, AUrgent: Boolean);
procedure AddColumn(AColumns: TCollection; AClass: TColumnClass);
procedure AddByKind(AFolder: TFolder; AKind: Integer);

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

procedure AddMark(AFolder: TFolder; AMarked, AUrgent: Boolean);
var
  Mark: TLink;
begin
  if AMarked then
    Mark := TLink.Create
  else
    Mark := nil;
  AFolder.Files.Clear;
  if AMarked then
    AFolder.Files.Add(Mark);
end;

procedure AddOther(AFolder: TFolder; AMarked, AUrgent: Boolean);
var
  Mark: TLink;
begin
  if AMarked then
    Mark := TLink.Create // HIT
  else
    Mark := nil;
  AFolder.Files.Clear;
  if AUrgent then
    AFolder.Files.Add(Mark);
end;

function ColumnClassOf(AClass: TColumnClass): TColumnClass;
begin
  Result := AClass;
end;

procedure AddColumn(AColumns: TCollection; AClass: TColumnClass);
var
  Column: TColumnItem;
begin
  Column := ColumnClassOf(AClass).Create(AColumns);
  Column.Width := 4;
end;

procedure AddByKind(AFolder: TFolder; AKind: Integer);
var
  Link: TLink;
begin
  while AKind > 0 do
  begin
    Link := nil;
    if AKind = 3 then
      Link := TLink.Create;
    if AKind = 1 then
      Break
    else
    if Link <> nil then
      AFolder.Files.Add(Link);
    Dec(AKind);
  end;
end;

end.
