unit DLT.V260ps2610a.Registry;

/// <summary>Reads, compares and puts back the values of one HKCU key, for the "owner plugin settings untouched" guard of the v260ps2610a twin.</summary>
/// <remarks>Values only; subkeys are neither compared nor touched. Restore writes only what differs. The self-tests use their own key (named with the process id) and never the live one.</remarks>

interface

type
  /// <summary>One registry value: name, type and raw bytes.</summary>
  TPs2610aRegValue = record
    /// <summary>Value name ('' = the default value).</summary>
    Name: string;
    /// <summary>Registry type (REG_SZ, REG_DWORD, ...).</summary>
    Kind: Cardinal;
    /// <summary>Raw data.</summary>
    Data: TArray<Byte>;
    /// <summary>One comparable line: name=kind:hex.</summary>
    /// <returns>The line.</returns>
    function Line: string;
  end;

  /// <summary>The values of one key at one moment.</summary>
  TPs2610aRegKey = record
    /// <summary>Whether the key was there.</summary>
    Existed: Boolean;
    /// <summary>Its values; empty for a missing key.</summary>
    Values: TArray<TPs2610aRegValue>;
    /// <summary>Every value as a comparable line.</summary>
    /// <returns>The lines.</returns>
    function Lines: TArray<string>;
  end;

  /// <summary>Snapshot helpers over HKEY_CURRENT_USER.</summary>
  TPs2610aReg = class
  public
    /// <summary>Reads the values of a key.</summary>
    /// <param name="pKey">Path below HKCU.</param>
    /// <returns>The snapshot; Existed = False when the key is missing.</returns>
    /// <exception cref="EOSError">The key exists but cannot be read.</exception>
    class function Read(const pKey: string): TPs2610aRegKey;
    /// <summary>What differs between two line lists.</summary>
    /// <param name="pBefore">First list.</param>
    /// <param name="pAfter">Second list.</param>
    /// <returns>'was ...' for a line only in the first, 'now ...' for one only in the second.</returns>
    class function DiffLines(const pBefore, pAfter: TArray<string>): TArray<string>;
    /// <summary>What differs between two snapshots.</summary>
    /// <param name="pBefore">First snapshot.</param>
    /// <param name="pAfter">Second snapshot.</param>
    /// <returns>As DiffLines; a missing key equals an empty one.</returns>
    class function Diff(const pBefore, pAfter: TPs2610aRegKey): TArray<string>;
    /// <summary>Puts a key back to a snapshot: rewrites its values, removes added ones, removes a key that was not there.</summary>
    /// <param name="pKey">Path below HKCU.</param>
    /// <param name="pTo">The snapshot.</param>
    /// <exception cref="EOSError">The key cannot be written.</exception>
    class procedure Restore(const pKey: string; const pTo: TPs2610aRegKey);
    /// <summary>Proves the comparison on made-up snapshots.</summary>
    /// <param name="pWhy">The four counts.</param>
    /// <returns>True when equal and empty give 0, a changed value 2 and an added one 1 difference.</returns>
    class function SelfTestDiff(out pWhy: string): Boolean;
    /// <summary>Proves the restore on a scratch key.</summary>
    /// <param name="pWhy">What was seen.</param>
    /// <returns>True when a changed and an added value are undone and a key that was absent is absent again.</returns>
    class function SelfTestRestore(out pWhy: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections;

procedure CheckReg(pCode: Integer);
begin
  if pCode <> ERROR_SUCCESS then
    RaiseLastOSError(pCode);
end;

function TPs2610aRegValue.Line: string;
begin
  var Hex: string;
  SetLength(Hex, Length(Data) * SizeOf(Char));
  BinToHex(PByte(Data), PChar(Hex), Length(Data));
  Result:= Format('%s=%d:%s', [Name, Kind, Hex]);
end;

function TPs2610aRegKey.Lines: TArray<string>;
begin
  Result:= [];
  for var V: TPs2610aRegValue in Values do
    Result:= Result + [V.Line];
end;

class function TPs2610aReg.Read(const pKey: string): TPs2610aRegKey;
const
  MAX_NAME = 16384;
begin
  Result:= Default(TPs2610aRegKey);
  var Key: HKEY;
  var Code: Integer:= RegOpenKeyEx(HKEY_CURRENT_USER, PChar(pKey), 0, KEY_READ, Key);
  if Code = ERROR_FILE_NOT_FOUND then
    Exit;
  CheckReg(Code);
  try
    Result.Existed:= True;
    var Name: TArray<Char>;
    SetLength(Name, MAX_NAME);
    var Index: Cardinal:= 0;
    repeat
      var NameLen: Cardinal:= MAX_NAME;
      var V: TPs2610aRegValue:= Default(TPs2610aRegValue);
      var Size: Cardinal:= 0;
      Code:= RegEnumValue(Key, Index, PChar(Name), NameLen, nil, @V.Kind, nil, @Size);
      if Code = ERROR_NO_MORE_ITEMS then
        Break;
      CheckReg(Code);
      SetString(V.Name, PChar(Name), NameLen);
      SetLength(V.Data, Size);
      CheckReg(RegQueryValueEx(Key, PChar(V.Name), nil, @V.Kind, PByte(V.Data), @Size));
      SetLength(V.Data, Size);
      Result.Values:= Result.Values + [V];
      Inc(Index);
    until False;
  finally
    RegCloseKey(Key);
  end;
end;

class function TPs2610aReg.DiffLines(const pBefore, pAfter: TArray<string>): TArray<string>;
begin
  Result:= [];
  for var B: string in pBefore do
    if TArray.IndexOf<string>(pAfter, B) < 0 then
      Result:= Result + ['was ' + B];
  for var A: string in pAfter do
    if TArray.IndexOf<string>(pBefore, A) < 0 then
      Result:= Result + ['now ' + A];
end;

class function TPs2610aReg.Diff(const pBefore, pAfter: TPs2610aRegKey): TArray<string>;
begin
  Result:= DiffLines(pBefore.Lines, pAfter.Lines);
end;

{ Writes values into a key, creating it. }
procedure WriteValues(const pKey: string; const pValues: TArray<TPs2610aRegValue>);
begin
  var Key: HKEY;
  CheckReg(RegCreateKeyEx(HKEY_CURRENT_USER, PChar(pKey), 0, nil, REG_OPTION_NON_VOLATILE, KEY_WRITE, nil, Key, nil));
  try
    for var V: TPs2610aRegValue in pValues do
      CheckReg(RegSetValueEx(Key, PChar(V.Name), 0, V.Kind, PByte(V.Data), Length(V.Data)));
  finally
    RegCloseKey(Key);
  end;
end;

{ Removes the values of a key that pKeep does not name. }
procedure RemoveAdded(const pKey: string; const pNow, pKeep: TPs2610aRegKey);
begin
  var Key: HKEY;
  CheckReg(RegOpenKeyEx(HKEY_CURRENT_USER, PChar(pKey), 0, KEY_WRITE, Key));
  try
    for var N: TPs2610aRegValue in pNow.Values do
    begin
      var Known: Boolean:= False;
      for var K: TPs2610aRegValue in pKeep.Values do
        Known:= Known or SameText(K.Name, N.Name);
      if not Known then
        CheckReg(RegDeleteValue(Key, PChar(N.Name)));
    end;
  finally
    RegCloseKey(Key);
  end;
end;

class procedure TPs2610aReg.Restore(const pKey: string; const pTo: TPs2610aRegKey);
begin
  if pTo.Existed then
    WriteValues(pKey, pTo.Values);
  var Now: TPs2610aRegKey:= Read(pKey);
  if not Now.Existed then
    Exit;
  RemoveAdded(pKey, Now, pTo);
  if not pTo.Existed then
    CheckReg(RegDeleteKey(HKEY_CURRENT_USER, PChar(pKey)));
end;

{ A REG_SZ value. }
function Sz(const pName, pText: string): TPs2610aRegValue;
begin
  Result.Name:= pName;
  Result.Kind:= REG_SZ;
  Result.Data:= TEncoding.Unicode.GetBytes(pText + #0);
end;

{ A snapshot of an existing key. }
function KeyOf(const pValues: TArray<TPs2610aRegValue>): TPs2610aRegKey;
begin
  Result.Existed:= True;
  Result.Values:= pValues;
end;

class function TPs2610aReg.SelfTestDiff(out pWhy: string): Boolean;
begin
  var Base: TPs2610aRegKey:= KeyOf([Sz('A', '1'), Sz('B', '0')]);
  var None: TPs2610aRegKey:= Default(TPs2610aRegKey);
  var Equal: Integer:= Length(Diff(Base, Base));
  var Empty: Integer:= Length(Diff(None, None));
  var Changed: Integer:= Length(Diff(Base, KeyOf([Sz('A', '1'), Sz('B', '1')])));
  var Added: Integer:= Length(Diff(None, KeyOf([Sz('A', '1')])));
  pWhy:= Format('equal=%d empty=%d changed=%d added=%d', [Equal, Empty, Changed, Added]);
  Result:= (Equal = 0) and (Empty = 0) and (Changed = 2) and (Added = 1);
end;

class function TPs2610aReg.SelfTestRestore(out pWhy: string): Boolean;
const
  WANT_DIRTY = 3; { A changed counts twice (was / now), C added once }
begin
  var Key: string:= Format('Software\drag-lint\DelphiPlugin.RestoreSelfTest.%d', [GetCurrentProcessId]);
  try
    WriteValues(Key, [Sz('A', '1'), Sz('B', '0')]);
    var Orig: TPs2610aRegKey:= Read(Key);
    WriteValues(Key, [Sz('A', '2'), Sz('C', 'x')]);
    var Dirty: Integer:= Length(Diff(Orig, Read(Key)));
    Restore(Key, Orig);
    var Left: Integer:= Length(Diff(Orig, Read(Key)));
    RegDeleteKey(HKEY_CURRENT_USER, PChar(Key));
    var Absent: TPs2610aRegKey:= Read(Key);
    WriteValues(Key, [Sz('Z', '1')]);
    Restore(Key, Absent);
    var Gone: Boolean:= not Read(Key).Existed;
    pWhy:= Format('existed=%s dirty=%d restored=%d absentBefore=%s absentGone=%s', [BoolToStr(Orig.Existed, True), Dirty, Left, BoolToStr(not Absent.Existed, True), BoolToStr(Gone, True)]);
    Result:= Orig.Existed and (Dirty = WANT_DIRTY) and (Left = 0) and (not Absent.Existed) and Gone;
  finally
    RegDeleteKey(HKEY_CURRENT_USER, PChar(Key));
  end;
end;

end.
