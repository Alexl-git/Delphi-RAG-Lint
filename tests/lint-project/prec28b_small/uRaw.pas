unit uRaw;

{ managed-type-raw-memory: the elements of an open array, a block straight from New, fields set up by hand (PREC28-B). }

interface

type
  TNote = record
    Name: string;
    Pitch: Integer;
  end;
  PNote = ^TNote;

procedure ClearKey(var AKey: array of Byte);
procedure ClearNames(var ANames: array of string);
function NewNote: PNote;
function RawNote: PNote;
function BadNote: PNote;

implementation

procedure ClearKey(var AKey: array of Byte);
begin
  FillChar(AKey, 6, 0);
end;

procedure ClearNames(var ANames: array of string);
begin
  FillChar(ANames, 8, 0); // HIT
end;

function NewNote: PNote;
begin
  New(Result);
  FillChar(Result^, SizeOf(TNote), 0);
end;

function RawNote: PNote;
var
  Note: PNote;
begin
  GetMem(Note, SizeOf(TNote));
  Note.Pitch := 1;
  Pointer(Note.Name) := nil;
  Result := Note;
end;

function BadNote: PNote;
var
  Note: PNote;
begin
  GetMem(Note, SizeOf(TNote)); // HIT
  Note.Pitch := 1;
  Note.Name := 'a';
  Result := Note;
end;

end.
