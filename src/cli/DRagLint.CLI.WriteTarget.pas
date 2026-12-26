unit DRagLint.CLI.WriteTarget;

// ---------------------------------------------------------------------------
// Which file does a writing verb write? (2.9 WRITEPATH29) A unit name is no file: two folders can hold a unit of one
// name, and an index can hold both. The rule, for every verb that takes a unit or a qualified name:
//   a given path is that file and no other; a name that fits several indexed files is refused, naming them.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Core.Interfaces, DRagLint.Core.Model;

const
  /// <summary>The refusal code a preview answer carries for a name that fits several files.</summary>
  WRITE_TARGET_AMBIGUOUS = 'ambiguous-target';

type
  /// <summary>The one indexed file a unit argument names, or why there is none.</summary>
  TWriteTarget = record
    /// <summary>files.id of the row that describes the file; 0 when Error is set.</summary>
    FileId: Int64;
    /// <summary>The file to read and write, with backslashes; '' when Error is set.</summary>
    Path: string;
    /// <summary>'' = resolved; else the complete message for the user. The verb exits 2 and writes nothing.</summary>
    Error: string;
  end;

/// <summary>Resolves a unit argument (a path or a bare unit name) to the one indexed file it names.</summary>
/// <param name="AStore">The open index; must not be nil.</param>
/// <param name="ATarget">A path (it holds a folder part, or is a file of the current folder), or a unit name with or
/// without its extension.</param>
/// <returns>The file, or Error. A path is compared as a full path, by the file on disk (so a junction or an 8.3 spelling
/// is the same file); a namesake in another folder is never taken for it. The one exception is a moved tree: the only
/// indexed namesake is gone from the disk, so its row describes the given file. A bare name that fits several files is
/// an error naming them.</returns>
function ResolveWriteTarget(const AStore: ISymbolStore; const ATarget: string): TWriteTarget;

/// <summary>Refuses a symbol name whose declarations lie in several files.</summary>
/// <param name="AStore">The index the symbols came from; must not be nil.</param>
/// <param name="AName">The name as given, for the message.</param>
/// <param name="ASymbols">Every symbol the name fits.</param>
/// <returns>'' when all lie in one file (overloads, or none at all); else the message naming the files.</returns>
function NamesakeRefusal(const AStore: ISymbolStore; const AName: string; const ASymbols: TArray<TSymbol>): string;

/// <summary>The enums a create-enum-helper argument fits.</summary>
/// <param name="AStore">The open index; must not be nil.</param>
/// <param name="AName">A qualified enum name, or a bare one.</param>
/// <returns>The symbols of that qualified name; when there are none, every enum of that short name.</returns>
function EnumsNamed(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils,
  DRagLint.CLI.Common;

const
  UNIT_EXTENSIONS: array[0..2] of string = ('.pas', '.dpr', '.dpk');
  NOT_INDEXED = 'Not indexed (re-run "drag-lint index"): ';

{ A dot is part of a unit name (Foo.Bar), so only a source extension is taken off. }
function HasUnitExtension(const AName: string): Boolean;
begin
  Result:= MatchText(ExtractFileExt(AName), UNIT_EXTENSIONS);
end;

function StemOf(const APath: string): string;
begin
  Result:= ExtractFileName(APath);
  if HasUnitExtension(Result) then Result:= ChangeFileExt(Result, '');
end;

{ The indexed files of ATarget's name: the same file name when it has an extension, else the same unit name. }
function Namesakes(const AStore: ISymbolStore; const ATarget: string): TArray<Int64>;
begin
  Result:= nil;
  var Leaf: string:= ExtractFileName(ATarget);
  var WithExt: Boolean:= HasUnitExtension(Leaf);
  for var Fid: Int64 in AStore.GetUnitFileIds do
  begin
    var Name: string:= ExtractFileName(ReplaceStr(AStore.GetFilePath(Fid), '/', '\'));
    var Known: string:= if WithExt then Name else StemOf(Name);
    if HasUnitExtension(Name) and SameText(Known, Leaf) then Result:= Result + [Fid];
  end;
end;

function PathsOf(const AStore: ISymbolStore; const AFileIds: TArray<Int64>): TArray<string>;
begin
  Result:= nil;
  for var Fid: Int64 in AFileIds do
  begin
    var Path: string:= ReplaceStr(AStore.GetFilePath(Fid), '/', '\');
    if (Path <> '') and not MatchText(Path, Result) then Result:= Result + [Path];
  end;
end;

function SeveralFiles(const AName: string; const APaths: TArray<string>; const AHint: string): string;
begin
  Result:= Format('%s fits %d indexed files: %s -- nothing written; %s', [AName, Length(APaths), string.Join(', ', APaths), AHint]);
end;

{ The given path AFull against the index. }
function ResolvePath(const AStore: ISymbolStore; const ATarget, AFull: string): TWriteTarget;
begin
  Result:= Default(TWriteTarget);
  if not TFile.Exists(AFull) then
  begin
    Result.Error:= 'Source file not found on disk: ' + AFull;
    Exit;
  end;
  var Same: TArray<Int64>:= Namesakes(AStore, ExtractFileName(AFull));
  for var Fid: Int64 in Same do
  begin
    var Stored: string:= ReplaceStr(AStore.GetFilePath(Fid), '/', '\');
    if TFile.Exists(Stored) and SameFileIdentity(Stored, AFull) then
    begin
      Result.FileId:= Fid;
      Result.Path  := Stored;
      Exit;
    end;
  end;
  if (Length(Same) = 1) and not TFile.Exists(AStore.GetFilePath(Same[0])) then
  begin
    Result.FileId:= Same[0];
    Result.Path  := AFull;
    Exit;
  end;
  Result.Error:= NOT_INDEXED + ATarget;
  if Length(Same) > 0 then
    Result.Error:= Result.Error + ' -- the index holds only its namesake ' + string.Join(', ', PathsOf(AStore, Same)) + ', which is another file; nothing written';
end;

function ResolveWriteTarget(const AStore: ISymbolStore; const ATarget: string): TWriteTarget;
begin
  var Full: string:= ExpandFileName(ReplaceStr(ATarget, '/', '\'));
  if (ExtractFilePath(ReplaceStr(ATarget, '/', '\')) <> '') or (HasUnitExtension(ATarget) and TFile.Exists(Full)) then
    Exit(ResolvePath(AStore, ATarget, Full));

  Result:= Default(TWriteTarget);
  var Same: TArray<Int64>:= Namesakes(AStore, ATarget);
  var Paths: TArray<string>:= PathsOf(AStore, Same);
  case Length(Paths) of
    0: Result.Error:= NOT_INDEXED + ATarget;
    1:
      if TFile.Exists(Paths[0]) then
      begin
        Result.FileId:= Same[0];
        Result.Path  := Paths[0];
      end
      else Result.Error:= 'Source file not found on disk: ' + Paths[0];
  else
    Result.Error:= SeveralFiles(ATarget, Paths, 'give the path of the one you mean');
  end;
end;

function NamesakeRefusal(const AStore: ISymbolStore; const AName: string; const ASymbols: TArray<TSymbol>): string;
begin
  var Ids: TArray<Int64>:= nil;
  for var Sym: TSymbol in ASymbols do Ids:= Ids + [Sym.FileId];
  var Paths: TArray<string>:= PathsOf(AStore, Ids);
  Result:= if Length(Paths) < 2 then '' else SeveralFiles(AName, Paths, 'give the qualified name, or the index (--db) of the project that holds only the one you mean');
end;

function EnumsNamed(const AStore: ISymbolStore; const AName: string): TArray<TSymbol>;
begin
  Result:= AStore.FindSymbolsByQualifiedName(AName);
  if Length(Result) > 0 then Exit;
  for var Sym: TSymbol in AStore.FindSymbolsByExactName(AName) do
    if Sym.Kind = skEnum then Result:= Result + [Sym];
end;

end.
