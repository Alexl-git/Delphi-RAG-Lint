unit DLT.V300writers.Watch;

/// <summary>2.10 R5: looks at one run of a writing command from the side. What the command reports before (its preview or diff) is
/// compared with what it wrote, byte for byte; what compiled before has to compile after; a second run has to change nothing.</summary>
/// <remarks>No unit of the engine is used. The comparison with an ASCII twin is in DLT.V290encproof.Core; this is the second oracle, which
/// also sees a fault that does the same to ASCII text (a tab, a trailing blank, a line end).</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DLT.V290encproof.Core;

type
  /// <summary>What a watch does beside looking at the files.</summary>
  TWatchPart = (
    /// <summary>Asks the command for its preview and compares it with the result.</summary>
    wpPreview,
    /// <summary>Compiles the units before and after.</summary>
    wpCompile,
    /// <summary>Runs the command a second time.</summary>
    wpAgain);
  /// <summary>A choice of parts.</summary>
  TWatchParts = set of TWatchPart;

  /// <summary>The watch of one run; made for one run and freed by its maker.</summary>
  TWriterWatch = class(TEncWatch)
  strict private
    type
      TState = TDictionary<string, TBytes>;
    var
      FRun: TEncRunner;
      FIndexStep: string;
      FParts: TWatchParts;
      FBefore: TState;
      FBroken: TDictionary<string, string>;
      FHunks: TObjectDictionary<string, TStringList>;
      FReported: Boolean;
      FFault: string;
      FRepeats: Boolean;
      FRepeated: string;
      FCompiled, FCompared: Integer;
    procedure Preview(const pDir: string; const pArgs: TArray<string>);
    procedure ReadJson(const pText, pDir: string);
    procedure ReadDiff(const pText, pDir: string);
    procedure CompareReported(const pNow: TState);
    procedure CompareAgain(const pDir: string; const pArgs: TArray<string>; const pNow: TState);
    procedure CompareBuilds(const pDir: string);
  public
    /// <summary>Makes a watch.</summary>
    /// <param name="pRun">The engine.</param>
    /// <param name="pIndexStep">The index call of the case, before a second run; '' = none.</param>
    /// <param name="pParts">What is done.</param>
    constructor Create(const pRun: TEncRunner; const pIndexStep: string; pParts: TWatchParts);
    /// <summary>Frees the records of the run.</summary>
    destructor Destroy; override;
    /// <summary>Reads the files, the preview and the state of the build.</summary>
    procedure Before(const pDir: string; const pArgs: TArray<string>); override;
    /// <summary>Compares.</summary>
    procedure After(const pDir: string; const pArgs: TArray<string>); override;
    /// <summary>The first fault, '' = none.</summary>
    property Fault: string read FFault;
    /// <summary>The second run changed something again.</summary>
    property Repeats: Boolean read FRepeats;
    /// <summary>The file the second run changed, '' = none.</summary>
    property Repeated: string read FRepeated;
    /// <summary>Files whose bytes were compared with the reported edits.</summary>
    property Compared: Integer read FCompared;
    /// <summary>Units that compiled before and were compiled again.</summary>
    property Compiled: Integer read FCompiled;
  end;

/// <summary>Compares two forms of a file with the hunks of a unified diff: a line outside them, or a context line, has the same bytes and
/// the same line end; a line is taken out or put in only where a hunk says so.</summary>
/// <param name="pOld">The bytes before.</param>
/// <param name="pNow">The bytes after.</param>
/// <param name="pHunks">Diff lines: `@@ -a,b +c,d @@`, then ` `, `-` and `+` lines.</param>
/// <returns>'' or the first difference.</returns>
function OutsideOfEdits(const pOld, pNow: TBytes; const pHunks: TStrings): string;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.V300writers.Compile;

const
  APPLY = '--apply';
  NO_BACKUP = '--no-backup';
  SOURCES = '.pas.dpr.dpk.dfm.inc.dproj';
  { verbs that answer --preview-json with refactor-preview/1; lint answers --diff }
  PREVIEWS: array[0..12] of string = ('rename', 'create-enum-helper', 'safe-delete', 'change-signature', 'extract-method', 'unwith', 'create-overload',
    'extract-interface', 'extract-superclass', 'lazy-init', 'move-member', 'narrow-param', 'font-replace');
  SHOWN_LEN = 90;
  { a batch of fixes leaves out what overlaps or is nested, the next run takes it: it has to come to rest within so many more runs }
  RESTS_WITHIN = 5;
  LINT_VERB = 'lint'; // and lint-all

{ lossless: a UTF-16 file as its text, any other one with a character for each byte }
function Units(const pBytes: TBytes): string;
begin
  if (Length(pBytes) > 1) and (pBytes[0] = $FF) and (pBytes[1] = $FE) then Exit(TEncoding.Unicode.GetString(pBytes));
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do Result[I + 1]:= Char(pBytes[I]);
end;

function Shown(const pText: string): string;
begin
  Result:= '';
  for var C: Char in Copy(pText, 1, SHOWN_LEN) do Result:= Result + (if (C < ' ') or (C > '~') then '<' + IntToHex(Ord(C), 2) + '>' else string(C));  // dl:ok concat-in-loop@c841 -- a short text
end;

function AsciiOnly(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText.TrimRight([#13]), '[^\x20-\x7E]', '');
end;

function OutsideOfEdits(const pOld, pNow: TBytes; const pHunks: TStrings): string;  // dl:ok too-many-exit-points@aee0, cyclomatic-complexity@1b1c -- one guard for each kind of diff line, read from top to bottom
begin
  Result:= '';
  var Old: TArray<string>:= Units(pOld).Split([#10]);
  var New: TArray<string>:= Units(pNow).Split([#10]);
  var O: Integer:= 0;
  var N: Integer:= 0;
  var Fault: string:= '';
  { lines with a lone LF beside lines with CRLF }
  var Mixed: Boolean:= Units(pOld).Contains(#13#10) and TRegEx.IsMatch(Units(pOld), '(^|[^\r])\n');
  var EndMoved: Boolean:= False; // the next line of the report is taken out: its line end stays behind this one

  var Same: TFunc<Boolean>:=
    function: Boolean
    begin
      Result:= (O <= High(Old)) and (N <= High(New)) and ((Old[O] = New[N]) or EndMoved and (Old[O].TrimRight([#13]) = New[N].TrimRight([#13])));
      if not Result then Fault:= Format('old line %d [%s], new line %d [%s]', [O + 1, Shown(if O <= High(Old) then Old[O] else '(end)'), N + 1, Shown(if N <= High(New) then New[N] else '(end)')]);
      Inc(O);
      Inc(N);
    end;

  for var I: Integer:= 0 to pHunks.Count - 1 do
  begin
    var Line: string:= pHunks[I];
    { an empty line before new lines that begin with an empty line: a diff cannot say which of the two is the old one }
    EndMoved:= (I < pHunks.Count - 1) and (pHunks[I + 1].StartsWith('-') or Mixed and (Line.Trim = '') and pHunks[I + 1].StartsWith('+'));
    if Line.StartsWith('@@') then
    begin
      var Head: TMatch:= TRegEx.Match(Line, '^@@ -(\d+)(?:,(\d+))? ');  // dl:ok regex-created-in-loop@a2a8 -- a few hunks
      if not Head.Success then Exit('no hunk: ' + Line);
      var First: Integer:= StrToInt(Head.Groups[1].Value);
      if (Head.Groups.Count > 2) and (Head.Groups[2].Value = '0') then Inc(First); // an empty old side names the line before it
      while O < First - 1 do
        if not Same() then Exit('outside of the reported edits: ' + Fault);
      Continue;
    end;
    if Line.StartsWith('-') then
    begin
      if (O > High(Old)) or (AsciiOnly(Old[O]) <> AsciiOnly(Line.Substring(1))) then Exit(Format('the report takes out [%s], line %d is another one', [Shown(Line), O + 1]));
      Inc(O);
    end
    else if Line.StartsWith('+') then
    begin
      if (N > High(New)) or (AsciiOnly(New[N]) <> AsciiOnly(Line.Substring(1))) then
        Exit(Format('the report puts in [%s], the file has [%s]', [Shown(Line), Shown(if N <= High(New) then New[N] else '(end)')]));
      { a new line ends like the others; a file with mixed line ends has no such rule, and the last piece of a file has no end }
      if (N < High(New)) and (O > 0) and (O < High(Old)) and not Mixed and (New[N].EndsWith(#13) <> Old[O].EndsWith(#13)) then
        Exit(Format('new line %d [%s] has another line end than the lines beside it', [N + 1, Shown(New[N])]));
      Inc(N);
    end
    else if not Line.StartsWith('\') and ((O <= High(Old)) or (N <= High(New))) and not Same() then Exit('a line the report keeps: ' + Fault);
  end;
  EndMoved:= False;
  while (O <= High(Old)) or (N <= High(New)) do
    if not Same() then Exit('behind the reported edits: ' + Fault);
end;

function ReadSources(const pDir: string): TDictionary<string, TBytes>;
begin
  Result:= TDictionary<string, TBytes>.Create;
  for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
    if (ExtractFileExt(F) <> '') and SOURCES.Contains(LowerCase(ExtractFileExt(F))) then Result.Add(LowerCase(Copy(F, Length(pDir) + 2)), TFile.ReadAllBytes(F));
end;

function SameFile(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(Pointer(pA), Pointer(pB), Length(pA));
end;

constructor TWriterWatch.Create(const pRun: TEncRunner; const pIndexStep: string; pParts: TWatchParts);
begin
  inherited Create;
  FRun      := pRun;
  FIndexStep:= pIndexStep;
  FParts    := pParts;
  FHunks    := TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
end;

destructor TWriterWatch.Destroy;
begin
  FBefore.Free;
  FBroken.Free;
  FHunks.Free;
  inherited;
end;

{ a path of a report as the key of a file }
function KeyOf(const pPath, pDir: string): string;
begin
  Result:= LowerCase(pPath.Replace('/', '\'));
  if Result.StartsWith(LowerCase(pDir) + '\') then Result:= Result.Substring(Length(pDir) + 1);
end;

procedure TWriterWatch.ReadJson(const pText, pDir: string);
begin
  var First: Integer:= Pos('{', pText);
  if First = 0 then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(Copy(pText, First, Length(pText)));
  try
    var Files: TJSONArray;
    if (Root = nil) or (Root.FindValue('refused') <> nil) or not Root.TryGetValue<TJSONArray>('files', Files) then Exit;
    FReported:= True;
    for var F: TJSONValue in Files do
    begin
      var Lines: TStringList:= TStringList.Create;
      var Key: string:= KeyOf(F.GetValue<string>('path', ''), pDir);
      var MovedTo: string:= F.GetValue<string>('moved_to', '');
      if MovedTo <> '' then
      begin
        { the file gets another name: its old text is what the new file is compared with }
        var Old: TBytes;
        if FBefore.TryGetValue(Key, Old) then FBefore.AddOrSetValue(KeyOf(MovedTo, pDir), Old);
        Key:= KeyOf(MovedTo, pDir);
      end;
      FHunks.AddOrSetValue(Key, Lines);
      var Hunks: TJSONArray;
      if not F.TryGetValue<TJSONArray>('hunks', Hunks) then Continue;
      for var H: TJSONValue in Hunks do
      begin
        Lines.Add(Format('@@ -%d,%d +%d,%d @@', [H.GetValue<Integer>('old_start', 0), H.GetValue<Integer>('old_lines', 0), H.GetValue<Integer>('new_start', 0), H.GetValue<Integer>('new_lines', 0)]));
        for var Line: string in H.GetValue<string>('text', '').Split([#10]) do Lines.Add(Line);
      end;
    end;
  finally
    Root.Free;
  end;
end;

procedure TWriterWatch.ReadDiff(const pText, pDir: string);
begin
  var Lines: TStringList:= nil;
  var Left: Integer:= 0; // lines the open hunk still has, old and new side together
  for var Line: string in pText.Replace(#13#10, #10).Split([#10]) do
    if (Left <= 0) and Line.StartsWith('+++ ') then
    begin
      Lines:= TStringList.Create;
      FHunks.AddOrSetValue(KeyOf(Line.Substring(Length('+++ ')).Trim, pDir), Lines);
      FReported:= True;
    end
    else if (Left <= 0) and Line.StartsWith('@@') and (Lines <> nil) then
    begin
      var Head: TMatch:= TRegEx.Match(Line, '^@@ -\d+(?:,(\d+))? \+\d+(?:,(\d+))?');  // dl:ok regex-created-in-loop@1fda -- a few hunks
      Left:= StrToIntDef(Head.Groups[1].Value, 1) + (if Head.Groups.Count > 2 then StrToIntDef(Head.Groups[2].Value, 1) else 1);
      Lines.Add(Line);
    end
    else if Left > 0 then
    begin
      Lines.Add(Line);
      Dec(Left, if Line.StartsWith('-') or Line.StartsWith('+') then 1 else 2);
    end;
end;

procedure TWriterWatch.Preview(const pDir: string; const pArgs: TArray<string>);
begin
  if not MatchStr(APPLY, pArgs) then Exit;
  var Ask: TArray<string>:= nil;
  for var A: string in pArgs do
    if not MatchStr(A, [APPLY, NO_BACKUP]) then Ask:= Ask + [A];
  if MatchStr(pArgs[0], PREVIEWS) then ReadJson(FRun(Ask + ['--preview-json'], pDir).Text, pDir)
  else if pArgs[0] = 'lint' then ReadDiff(FRun(Ask + ['--diff', '--output-encoding', 'utf8'], pDir).Text, pDir); // else \uXXXX for a character outside ASCII
end;

procedure TWriterWatch.Before(const pDir: string; const pArgs: TArray<string>);
begin
  FBefore:= ReadSources(pDir);
  if wpCompile in FParts then FBroken:= BrokenUnits(pDir);
  if wpPreview in FParts then Preview(pDir, pArgs);
end;

procedure TWriterWatch.CompareReported(const pNow: TState);
begin
  for var F: TPair<string, TBytes> in pNow do
  begin
    var Old: TBytes;
    var IsNew: Boolean:= not FBefore.TryGetValue(F.Key, Old);
    var Hunks: TStringList;
    if not FHunks.TryGetValue(F.Key, Hunks) then
    begin
      if not IsNew and SameFile(Old, F.Value) then Continue;
      FFault:= F.Key + ' was changed and the report does not name it';
      Exit;
    end;
    Inc(FCompared);
    if IsNew then Continue; // a new file has nothing to keep
    var Said: string:= OutsideOfEdits(Old, F.Value, Hunks);
    if Said <> '' then
    begin
      FFault:= F.Key + ' ' + Said;
      Exit;
    end;
  end;
end;

procedure TWriterWatch.CompareBuilds(const pDir: string);
begin
  var Now: TDictionary<string, string>:= BrokenUnits(pDir);
  try
    for var F: TPair<string, TBytes> in FBefore do
    begin
      if not MatchStr(ExtractFileExt(F.Key), ['.pas', '.dpr']) or FBroken.ContainsKey(F.Key) then Continue;
      Inc(FCompiled);
      var Said: string;
      if (FFault = '') and Now.TryGetValue(F.Key, Said) then FFault:= F.Key + ' compiled before and does not now: ' + Said;
    end;
  finally
    Now.Free;
  end;
end;

{ '' or a file that is not the same in both states }
function Difference(const pWas, pNow: TDictionary<string, TBytes>): string;
begin
  Result:= if pWas.Count <> pNow.Count then 'the number of files' else '';
  for var F: TPair<string, TBytes> in pNow do
  begin
    var Old: TBytes;
    if not pWas.TryGetValue(F.Key, Old) or not SameFile(Old, F.Value) then Exit(F.Key);
  end;
end;

procedure TWriterWatch.CompareAgain(const pDir: string; const pArgs: TArray<string>; const pNow: TState);
begin
  var Runs: Integer:= if StartsText(LINT_VERB, pArgs[0]) then RESTS_WITHIN else 1;
  var Was: TState:= TState.Create(pNow);
  try
    repeat
      if FIndexStep <> '' then FRun(FIndexStep.Replace('{D}', pDir).Split(['|']), pDir);
      FRun(pArgs, pDir);
      var Later: TState:= ReadSources(pDir);
      FRepeated:= Difference(Was, Later);
      Was.Free;
      Was:= Later;
      Dec(Runs);
    until (FRepeated = '') or (Runs = 0);
    FRepeats:= FRepeated <> '';
  finally
    Was.Free;
  end;
end;
procedure TWriterWatch.After(const pDir: string; const pArgs: TArray<string>);
begin
  var Now: TState:= ReadSources(pDir);
  try
    var Changed: Boolean:= Now.Count <> FBefore.Count;
    for var F: TPair<string, TBytes> in Now do
    begin
      var Was: TBytes;
      Changed:= Changed or not FBefore.TryGetValue(F.Key, Was) or not SameFile(Was, F.Value);
    end;
    if not Changed then Exit;
    if FReported then CompareReported(Now);
    if wpCompile in FParts then CompareBuilds(pDir);
    if wpAgain in FParts then CompareAgain(pDir, pArgs, Now);
  finally
    Now.Free;
  end;
end;

end.
