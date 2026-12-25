# Rule examples: bug patterns, N-R

All groups: [Rule examples](Rule-Examples).

## randomize-in-loop

Randomize inside a loop

Randomize seeds the generator from the clock. Called in a tight loop it sets the same seed again and again, so the "random" values repeat.

Default: ON, hint.

**Wrong**

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  for I := Low(ARolls) to High(ARolls) do
  begin
    Randomize;
    ARolls[I] := Random(6) + 1;
  end;
end;
```

**Right**

```pascal
procedure FillDice(var ARolls: array of Integer);
var
  I: Integer;
begin
  Randomize;
  for I := Low(ARolls) to High(ARolls) do
    ARolls[I] := Random(6) + 1;
end;
```

## raw-record-write

Record with alignment holes or pointers written to a file, stream or pipe as raw bytes

A record written as raw bytes carries its alignment holes, which hold whatever was in memory. A string or other pointer field writes an address that is worthless to the reader.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader, SizeOf(AHeader));
end;
```

**Right**

```pascal
type
  THeader = record
    Kind: Byte;
    Size: Integer;
  end;

procedure SaveHeader(AStream: TStream; const AHeader: THeader);
begin
  AStream.WriteBuffer(AHeader.Kind, SizeOf(AHeader.Kind));
  AStream.WriteBuffer(AHeader.Size, SizeOf(AHeader.Size));
end;
```

## record-key-compared-as-bytes

Dictionary with a record key and no comparer: strings and alignment holes are compared as bytes

Without a comparer the dictionary compares a record key byte by byte. Two equal strings at different addresses are then different keys, and the lookup misses.

Default: ON, warning. The code uses `System.SysUtils, System.Generics.Collections, System.Generics.Defaults, System.Hash`.

**Wrong**

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create;
end;
```

**Right**

```pascal
type
  TPartKey = record
    Code: string;
    Revision: Integer;
  end;

function NewStock: TDictionary<TPartKey, Integer>;
begin
  Result := TDictionary<TPartKey, Integer>.Create(TEqualityComparer<TPartKey>.Construct(
    function(const ALeft, ARight: TPartKey): Boolean
    begin
      Result := (ALeft.Code = ARight.Code) and (ALeft.Revision = ARight.Revision);
    end,
    function(const AKey: TPartKey): Integer
    begin
      Result := THashBobJenkins.GetHashValue(AKey.Code) xor AKey.Revision;
    end));
end;
```

**Delphi 5**

Delphi 5 has no generic collections. Keep the keys as text in a sorted TStringList, for example Code + '|' + IntToStr(Revision).

## recursive-delete-of-root-folder

TDirectory.Delete(.., True) or DelTree on a shared root folder itself: the temp, home or documents folder, the current folder, the folder of the program, a drive root or a Windows folder (CWE-73). Reported only when the argument is such a folder, directly or through a local variable assigned once

A recursive delete of the temp folder itself removes the files of every other program too, not only your own.

Default: ON, error. The code uses `System.IOUtils`.

**Wrong**

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.GetTempPath;
  TDirectory.Delete(Folder, True);
end;
```

**Right**

```pascal
procedure ClearWorkFiles;
var
  Folder: string;
begin
  Folder := TPath.Combine(TPath.GetTempPath, 'ReportBuilder');
  if TDirectory.Exists(Folder) then
    TDirectory.Delete(Folder, True);
end;
```

## regex-class-suspicious-range

Regular-expression character-class range spans characters of different kinds (\[A-z], \[a-Z], \[+-.]) -- it silently matches punctuation too

The range A-z also holds the characters between Z and a, such as the underscore and the brackets.

Default: OFF, warning. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-z]+$');
end;
```

**Right**

```pascal
function IsWord(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^[A-Za-z]+$');
end;
```

## repeated-else-if-condition

The same condition repeats in an if/else-if chain -- the later branch is unreachable

The second branch with the same condition can never run. One of the two conditions is a copy that was not edited.

Default: ON, warning.

**Wrong**

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'open' then
    Result := 2
  else
    Result := 0;
end;
```

**Right**

```pascal
function CommandCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'close' then
    Result := 2
  else
    Result := 0;
end;
```

## repeated-word

A small word written twice in a row in a comment or a text: the the

A doubled word in a comment is a small editing slip that stays for years because nobody rereads it.

Default: ON, hint.

**Wrong**

```pascal
// Returns the the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

**Right**

```pascal
// Returns the area of a rectangle.
function Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```

## replace-without-effect

Replacement with an empty pattern, or of a text by itself: the result is the input

Replacing a text by itself changes nothing. One of the two arguments is wrong.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #10, [rfReplaceAll]);
end;
```

**Right**

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #13#10, [rfReplaceAll]);
end;
```

## reraise-loses-stack

'raise E;' resets the stack trace -- use a bare 'raise;' to re-raise and preserve the original origin.

'raise E' raises the object again as a new exception: the address now points at the handler, not at the line that failed.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on E: EAbort do
      raise E;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

**Right**

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on EAbort do
      raise;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## reserved-word-identifier

Reserved word used as a variable, field, parameter, constant or type name (dcc E2029)

A reserved word cannot be a name. The compiler stops with E2029 and a message that often points past the real cause.

Default: ON, warning.

**Wrong**

```pascal
type
  TOptions = record
    Library: string;
    Count: Integer;
  end;
```

**Right**

```pascal
type
  TOptions = record
    LibraryName: string;
    Count: Integer;
  end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
