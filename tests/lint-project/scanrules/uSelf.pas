unit uSelf;

interface

uses
  System.Classes, uSelfOther;

type
  TNote = class(TPersistent)
  private
    FText: string;
    FSize: Integer;
    FMark: Integer;
    FWeekend: Integer;
    function GetWeekend: Integer;
    function GetMark: Integer;
    procedure SetMark(AValue: Integer);
  public
    constructor Create(Size: Integer);
    procedure Assign(Source: TPersistent); override;
    procedure Give(ADest: TPersistent);
    procedure CopyRight(ASource: TNote);
    procedure Pick;
    procedure Refresh;
    procedure Other(AOther: TNote);
    property Text: string read FText write FText;
    property Size: Integer read FSize write FSize;
    property Mark: Integer read GetMark write SetMark;
    property Weekend: Integer read GetWeekend write FWeekend;
  end;

  { its FSize is its own secret }
  TClosed = class
  strict private
    FSize: Integer;
  public
    property Size: Integer read FSize write FSize;
  end;

  { a descendant can give another Level; the Result of a function is no property }
  TOpenLevel = class
  private
    FLevel: Integer;
    FResult: Integer;
  protected
    function GetLevel: Integer; virtual;
  public
    procedure Keep;
    function Work: Integer;
    property Level: Integer read GetLevel;
    property Result: Integer read FResult;
  end;

  { its Text is no Text of TNote }
  TLabelText = class(TPersistent)
  private
    FCaption: string;
  public
    property Text: string read FCaption write FCaption;
  end;

implementation

function TOpenLevel.GetLevel: Integer;
begin
  Result := FLevel;
end;

procedure TOpenLevel.Keep;
begin
  FLevel := Level;
end;

function TOpenLevel.Work: Integer;
begin
  Result := FResult;
end;

constructor TNote.Create(Size: Integer);
begin
  { the parameter }
  FSize := Size;
end;

function TNote.GetMark: Integer;
begin
  Result := FMark;
end;

{ the line of the field ends like the routine }
function TNote.GetWeekend: Integer;
begin
  Result := FWeekend;
end;

procedure TNote.SetMark(AValue: Integer);
begin
  FMark := AValue;
  FSize := 0;
end;

procedure TNote.Assign(Source: TPersistent);
begin
  if Source is TNote then
    with Source as TNote do
    begin
      FText := Text; // SELF
      FSize := Size;
      FMark := Mark;
      FWeekend := Weekend;
    end;
end;

procedure TNote.Give(ADest: TPersistent);
begin
  with TNote(ADest) do
  begin
    Mark := FMark; // SELF
  end;
end;

procedure TNote.CopyRight(ASource: TNote);
var
  Shown: TLabelText;
begin
  with ASource do
  begin
    Self.FText := Text;
    Self.Size := FSize;
  end;
  Shown := TLabelText.Create;
  { Text is the one of Shown, FText the one of this note }
  with Shown do
    Text := FText;
  Shown.Free;
end;

{ the fields of the other classes cannot be seen here: FText and FSize are those of this note }
procedure TNote.Pick;
var
  Closed: TClosed;
  Picker: TPicker;
begin
  Picker := TPicker.Create;
  with Picker do
  begin
    Text := FText;
    Size := FSize;
  end;
  Picker.Free;
  Closed := TClosed.Create;
  with Closed do
    Size := FSize;
  Closed.Free;
end;

procedure TNote.Refresh;
begin
  { runs the setter on purpose }
  Mark := FMark;
  Text := FText; // SELF
  FSize := Size; // SELF
  FMark := FMark; // SELF
end;

procedure TNote.Other(AOther: TNote);
begin
  FText := AOther.Text;
  AOther.Size := FSize;
  AOther.Size := AOther.FSize; // SELF
end;

end.
