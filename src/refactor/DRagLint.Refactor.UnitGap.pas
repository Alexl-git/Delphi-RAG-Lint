unit DRagLint.Refactor.UnitGap;

/// <summary>Judges a used unit that no index holds: could code in it name a certain routine?</summary>

interface

uses
  System.Generics.Collections;

type
  /// <summary>One entry of a uses clause that neither the project index nor the library resolves.</summary>
  TUnitGap = record
    /// <summary>The unit as the clause writes it.</summary>
    UnitName: string;
    /// <summary>The path behind `in`; '' when there is none.</summary>
    InPath: string;
    /// <summary>The file with the clause.</summary>
    FromPath: string;
    /// <summary>1-based line of the clause entry.</summary>
    Line: Integer;
    /// <summary>`Unit (File.pas:12)`, for a message.</summary>
    function Place: string;
  end;

  /// <summary>What is known of the unit.</summary>
  /// <remarks>gvCannot: its text or its compiled form was read and does not name the routine, nor does a unit it uses. gvMay: the
  /// routine's name is in it. gvNotFound: no source and no compiled unit is in the folders of the project.</remarks>
  TUnitGapVerdict = (gvCannot, gvMay, gvNotFound);

  /// <summary>Reads the units behind gaps.</summary>
  /// <remarks>Not thread-safe. Reads files, writes none. A unit it uses that is not found either is left out: nothing tells that it
  /// belongs to the project.</remarks>
  TUnitGapReader = class
  strict private
    FFolders: TList<string>;
    FFound: TDictionary<string, string>;
    function FileOf(const pUnit: string): string;
  public
    /// <summary>Creates a reader.</summary>
    /// <param name="pFolders">Folders that may hold the unit: those of the indexed files and the search path of the project.</param>
    constructor Create(const pFolders: TArray<string>);
    destructor Destroy; override;
    /// <summary>Judges one gap.</summary>
    /// <param name="pGap">The gap.</param>
    /// <param name="pRoutine">The bare name of the routine.</param>
    /// <param name="pKnown">Units that need no reading: those of the index, in small letters.</param>
    /// <param name="pFile">The file that decided; '' for gvNotFound.</param>
    /// <returns>The verdict.</returns>
    function Judge(const pGap: TUnitGap; const pRoutine: string; pKnown: TDictionary<string, Boolean>; out pFile: string): TUnitGapVerdict;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.DelphiName,
  DRagLint.Core.NameRegEx;

const
  MAX_UNITS = 400; { a chain of unknown units longer than this is taken as "may" }
  EXT_COMPILED = '.dcu';

{ TUnitGap }

function TUnitGap.Place: string;
begin
  Result:= Format('%s (%s:%d)', [UnitName, ExtractFileName(FromPath), Line]);
end;

{ TUnitGapReader }

constructor TUnitGapReader.Create(const pFolders: TArray<string>);
begin
  inherited Create;
  FFolders:= TList<string>.Create;
  FFolders.AddRange(pFolders);
  FFound:= TDictionary<string, string>.Create;
end;

destructor TUnitGapReader.Destroy;
begin
  FFound.Free;
  FFolders.Free;
  inherited;
end;

{ The source of a unit, else its compiled form. }
function TUnitGapReader.FileOf(const pUnit: string): string;
begin
  if FFound.TryGetValue(LowerCase(pUnit), Result) then Exit;
  Result:= '';
  for var Extension: string in ['.pas', EXT_COMPILED] do
    for var Folder: string in FFolders do
      if (Result = '') and TFile.Exists(TPath.Combine(Folder, pUnit + Extension)) then Result:= TPath.Combine(Folder, pUnit + Extension);
  FFound.Add(LowerCase(pUnit), Result);
end;

function TUnitGapReader.Judge(const pGap: TUnitGap; const pRoutine: string; pKnown: TDictionary<string, Boolean>; out pFile: string): TUnitGapVerdict;
begin
  pFile:= '';
  var First: string:= '';
  if pGap.InPath <> '' then
  begin
    First:= TPath.GetFullPath(TPath.Combine(ExtractFilePath(pGap.FromPath), pGap.InPath));
    if not TFile.Exists(First) then First:= '';
  end;
  if First = '' then First:= FileOf(pGap.UnitName);
  if First = '' then Exit(gvNotFound);
  Result:= gvCannot;
  pFile:= First;
  var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var Todo: TQueue<string>:= TQueue<string>.Create;
  try
    Todo.Enqueue(First);
    while Todo.Count > 0 do
    begin
      var Path: string:= Todo.Dequeue;
      if Seen.ContainsKey(LowerCase(Path)) then Continue;
      Seen.Add(LowerCase(Path), True);
      var Text: string:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(Path));
      var Compiled: Boolean:= SameText(ExtractFileExt(Path), EXT_COMPILED);
      if not Compiled then Text:= BlankedCode(Text);
      { a compiled unit holds the names of what it uses as plain text }
      var Named: Boolean:= if Compiled then ContainsText(Text, pRoutine) else TNameRegEx.IsMatch(Text, '(?<!\w)' + TNameRegEx.Escape(pRoutine) + '(?!\w)', [roIgnoreCase]);
      if Named or (Seen.Count > MAX_UNITS) then
      begin
        pFile:= Path;
        Exit(gvMay);
      end;
      if Compiled then Continue;
      for var Clause: TMatch in TNameRegEx.Matches(Text, '\buses\b([^;]*);', [roIgnoreCase]) do
        for var Entry: TMatch in TNameRegEx.Matches(Clause.Groups[1].Value, '[\w.]+', []) do
        begin
          if SameText(Entry.Value, 'in') or pKnown.ContainsKey(LowerCase(Entry.Value)) then Continue;
          var Next: string:= FileOf(Entry.Value);
          if Next <> '' then Todo.Enqueue(Next);
        end;
    end;
  finally
    Todo.Free;
    Seen.Free;
  end;
end;

end.