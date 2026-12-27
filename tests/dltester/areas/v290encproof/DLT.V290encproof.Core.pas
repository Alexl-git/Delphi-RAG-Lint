unit DLT.V290encproof.Core;

/// <summary>2.9 ENCPROOF29: black-box proof that a writing verb keeps text outside ASCII. A fixture is written twice: as an
/// ASCII twin with a placeholder word, and with a real word of the same length in one encoding. The same command runs on both;
/// the twin's result with the real word put in must be the real result, byte for byte.</summary>
/// <remarks>No unit of the engine is used here: the engine is reached through the runner the caller gives. The twin is the only
/// oracle, so what the command does is not judged, only whether the encoding changes it.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>How the text outside ASCII is written.</summary>
  TEncKind = (
    /// <summary>UTF-8 without BOM, Latin letters.</summary>
    ekUtf8Latin,
    /// <summary>UTF-8 without BOM, Cyrillic: its bytes hold 81, 98 and 9D, which code page 1252 does not define or maps elsewhere.</summary>
    ekUtf8Cyrillic,
    /// <summary>UTF-8 without BOM, a character outside the BMP.</summary>
    ekUtf8Astral,
    /// <summary>UTF-8 with BOM, Cyrillic.</summary>
    ekBomCyrillic,
    /// <summary>UTF-8 with BOM, a character outside the BMP.</summary>
    ekBomAstral,
    /// <summary>UTF-8 with BOM, and one byte that is not UTF-8 in every word: the file is damaged and has to be refused or kept.</summary>
    ekBomStray,
    /// <summary>Code page 1252 with umlauts.</summary>
    ekAnsi1252,
    /// <summary>Code page 1251 with Cyrillic letters.</summary>
    ekAnsi1251,
    /// <summary>UTF-16 LE with BOM.</summary>
    ekUtf16);

  /// <summary>Which places of the fixture hold the word.</summary>
  TEncPlace = (
    /// <summary>A comment on the first line only: no other line has it.</summary>
    epOther,
    /// <summary>A comment before the code of every line.</summary>
    epBefore,
    /// <summary>A comment after the code of every line.</summary>
    epAfter,
    /// <summary>The end of the first string literal of every line, and a comment on the first line.</summary>
    epLiteral,
    /// <summary>All of them.</summary>
    epAll);

  /// <summary>The line ends of the real file; the twin always has CRLF.</summary>
  TEncEol = (elCrlf, elLf, elMixed);

  /// <summary>What a comparison found.</summary>
  TEncVerdict = (
    /// <summary>The result is the expected one.</summary>
    evSame,
    /// <summary>The twin was not changed: the case proves nothing at this place.</summary>
    evNothing,
    /// <summary>The real files are untouched and the run said why (exit code not 0, or a text about it).</summary>
    evRefused,
    /// <summary>The real files are untouched and the run ended as if all were well.</summary>
    evSilent,
    /// <summary>Some edits are missing; every line there is right.</summary>
    evFewer,
    /// <summary>Wrong text or wrong line ends were written.</summary>
    evWrong);

  /// <summary>One engine call.</summary>
  TEncRun = record
    /// <summary>The exit code.</summary>
    Code: Integer;
    /// <summary>Stdout and stderr.</summary>
    Text: string;
  end;

  /// <summary>Runs the engine: arguments and current folder.</summary>
  TEncRunner = reference to function(const pArgs: TArray<string>; const pDir: string): TEncRun;

  /// <summary>One writing command on one fixture.</summary>
  TEncCase = record
    /// <summary>Name for messages.</summary>
    Name: string;
    /// <summary>Fixture files, `name` = `text`; the text has CRLF ends and no word.</summary>
    Files: TArray<TPair<string, string>>;
    /// <summary>The calls; arguments separated by `|`. {D} = folder, {W} = the word, {C21} = column 21, moved when there is a comment before the code. A step that starts with ? is a query: {L} = the first start_line it reported. !seed|<mask> puts the word into files an earlier step wrote and gives them the encoding of the run. !edit|<file>|<old>|<new> changes ASCII text in a file as a user would. {RUN} = the manifest of the run an earlier step recorded below the folder. The last one is the command under test.</summary>
    Steps: TArray<string>;
    /// <summary>A file that stays pure ASCII (a target that receives the text), or ''.</summary>
    AsciiFile: string;
  end;

  /// <summary>Looks at a run from the side: called with the folder just before and just after the command under test.</summary>
  TEncWatch = class
  public
    /// <summary>Before the command.</summary>
    /// <param name="pDir">The folder; it must be left as it was.</param>
    /// <param name="pArgs">The arguments of the command.</param>
    procedure Before(const pDir: string; const pArgs: TArray<string>); virtual;
    /// <summary>After the command; the folder is not read again.</summary>
    /// <param name="pDir">The folder; it may be changed.</param>
    /// <param name="pArgs">The arguments of the command.</param>
    procedure After(const pDir: string; const pArgs: TArray<string>); virtual;
  end;

  /// <summary>One comparison.</summary>
  TEncResult = record
    /// <summary>What was found.</summary>
    Verdict: TEncVerdict;
    /// <summary>First difference, or what the run said.</summary>
    Detail: string;
    /// <summary>Exit code of the real run.</summary>
    Code: Integer;
  end;

  /// <summary>The proof of one case: keeps the twin of each place.</summary>
  TEncProof = class
  strict private
    type
      TState = TDictionary<string, TBytes>;
      TTwin = class
        Before: TState;  // dl:ok public-field@aad8 -- plain record of one run, used in this unit only
        After: TState;  // dl:ok public-field@fb0a -- plain record of one run, used in this unit only
        Run: TEncRun;  // dl:ok public-field@d8cd -- plain record of one run, used in this unit only
        destructor Destroy; override;
      end;
    var
      FRoot: string;
      FRun: TEncRunner;
      FCase: TEncCase;
      FTwins: TObjectDictionary<TEncPlace, TTwin>;
      FRealWord: string;
      FMixSeed: Integer;
      FTwinWatch, FRealWatch: TEncWatch;
    class var FSerial: Integer; // numbers the scratch folders of one process
    function Execute(pPlace: TEncPlace; const pMake: TFunc<string, string, TBytes>; const pWord: string; pWatch: TEncWatch): TTwin;
    function TwinOf(pPlace: TEncPlace): TTwin;
  public
    /// <summary>Prepares the proof of one case.</summary>
    /// <param name="pRoot">Scratch folder, made by the caller.</param>
    /// <param name="pCase">The case.</param>
    /// <param name="pRun">The engine.</param>
    constructor Create(const pRoot: string; const pCase: TEncCase; const pRun: TEncRunner);
    /// <summary>Frees the twins.</summary>
    destructor Destroy; override;
    /// <summary>Runs the case in one form and compares it with its twin.</summary>
    /// <param name="pKind">Encoding.</param>
    /// <param name="pPlace">Where the word is.</param>
    /// <param name="pEol">Line ends.</param>
    /// <returns>The verdict.</returns>
    function Check(pKind: TEncKind; pPlace: TEncPlace; pEol: TEncEol): TEncResult;
    /// <summary>For a known limit: runs the case on files with mixed line ends and expects one of them to come back with CRLF on
    /// every line and with the right text, byte for byte.</summary>
    /// <param name="pKind">Encoding.</param>
    /// <param name="pPlace">Where the word is.</param>
    /// <param name="pFile">The file, in small letters.</param>
    /// <returns>'' when it is so, else the first difference.</returns>
    function MixedMadeCrlf(pKind: TEncKind; pPlace: TEncPlace; const pFile: string): string;
    /// <summary>The real word in place of EncWord; as many UTF-16 units as ENC_WORD. '' = EncWord.</summary>
    property RealWord: string read FRealWord write FRealWord;
    /// <summary>0 = elMixed changes the line end in a fixed step, else a random order that belongs to this number.</summary>
    property MixSeed: Integer read FMixSeed write FMixSeed;
    /// <summary>Watches the run on the ASCII twin; nil = none. Not owned.</summary>
    property TwinWatch: TEncWatch read FTwinWatch write FTwinWatch;
    /// <summary>Watches the run on the real files; nil = none. Not owned.</summary>
    property RealWatch: TEncWatch read FRealWatch write FRealWatch;
  end;

const
  /// <summary>The ASCII word of the twin; every real word has the same number of UTF-16 units.</summary>
  ENC_WORD = 'Qzqjx';
  /// <summary>Names for messages.</summary>
  ENC_KIND_NAMES: array[TEncKind] of string = ('utf8-latin', 'utf8-cyrillic', 'utf8-astral', 'bom-cyrillic', 'bom-astral', 'bom-stray', 'ansi1252', 'ansi1251', 'utf16');
  /// <summary>Names for messages.</summary>
  ENC_PLACE_NAMES: array[TEncPlace] of string = ('other', 'before', 'after', 'literal', 'all');
  /// <summary>Names for messages.</summary>
  ENC_EOL_NAMES: array[TEncEol] of string = ('crlf', 'lf', 'mixed');
  /// <summary>Names for messages.</summary>
  ENC_VERDICT_NAMES: array[TEncVerdict] of string = ('ok', 'nothing', 'refused', 'SILENT', 'fewer', 'WRONG');

/// <summary>The real word of a kind.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>Five UTF-16 units.</returns>
function EncWord(pKind: TEncKind): string;

/// <summary>A text in the bytes of a kind, its BOM included.</summary>
/// <param name="pText">The text.</param>
/// <param name="pKind">The kind.</param>
/// <returns>The bytes.</returns>
function EncBytes(const pText: string; pKind: TEncKind): TBytes;

/// <summary>Puts ENC_WORD into the places of a source text; the number of lines stays.</summary>
/// <param name="pName">File name; its extension decides which places there are.</param>
/// <param name="pText">Text with CRLF ends.</param>
/// <param name="pPlace">The places.</param>
/// <returns>The seeded text.</returns>
function EncSeed(const pName, pText: string; pPlace: TEncPlace): string;

implementation

uses
  System.Classes,
  System.Hash,
  System.Math,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions;

const
  CP_1252 = 1252;
  CP_1251 = 1251;
  CP_BYTES = 28591;
  { stands for the byte FC, which is no UTF-8 }
  STRAY = #$E000;
  MIXED_STEP = 3;
  DETAIL_LEN = 150;
  KEY_LEN = 9;
  FIRST_NOT_ASCII = $80;
  { suffix of the folder that keeps the indexed state }
  KEPT = '-kept';
  { the braces and the space of a comment before the code }
  BEFORE_EXTRA = 3;
  SEED_STEP = '!seed|';
  EDIT_STEP = '!edit|';
  RUN_MARK = '{RUN}';
  { given to the engine as they are in every form: scripts, chart texts }
  PLAIN = '.sql.md.jsonl';
  PLAIN_FACTS = 'facts.json';
  HEX_LEN = 4;
  REPO_TEXT = '.txt';
  { a saved report: a text of the user, not an export }
  REPORT_NAME = 'report.txt';
  MANIFEST = 'm.json';
  WRITTEN = '.pas.dpr.dpk.dfm.inc.dproj';

function IsRepoText(const pName: string): Boolean;
begin
  Result:= SameText(ExtractFileExt(pName), REPO_TEXT) and not SameText(ExtractFileName(pName), REPORT_NAME);
end;

function EncWord(pKind: TEncKind): string;
begin
  case pKind of
    ekUtf8Latin, ekAnsi1252                  : Result:= 'Gr'#$00F6#$00DF'e';
    ekUtf8Cyrillic, ekBomCyrillic, ekAnsi1251: Result:= #$041D#$0441#$0418#$0440#$044E;
    ekBomStray: Result:= #$041D#$0441 + STRAY + #$0440#$044E;
  else
    Result:= #$041D#$D83D#$DE00'i'#$00E9;
  end;
end;

function CodePageBytes(const pText: string; pPage: Integer): TBytes;
begin
  var Enc: TEncoding:= TEncoding.GetEncoding(pPage);
  try
    Result:= Enc.GetBytes(pText);
  finally
    Enc.Free;
  end;
end;

{ one character per byte }
function Raw(const pBytes: TBytes): string;
begin
  var Enc: TEncoding:= TEncoding.GetEncoding(CP_BYTES);
  try
    Result:= Enc.GetString(pBytes);
  finally
    Enc.Free;
  end;
end;

function EncBytes(const pText: string; pKind: TEncKind): TBytes;
begin
  case pKind of
    ekAnsi1252: Result:= CodePageBytes(pText, CP_1252);
    ekAnsi1251: Result:= CodePageBytes(pText, CP_1251);
    ekUtf16   : Result:= TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(pText);
    ekBomCyrillic, ekBomAstral: Result:= TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText);
    ekBomStray:
      begin
        { byte for byte: 28591 maps every byte to one character }
        Result:= CodePageBytes(Raw(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(pText)).Replace(Raw(TEncoding.UTF8.GetBytes(STRAY)), #$FC), CP_BYTES);
      end;
  else
    Result:= TEncoding.UTF8.GetBytes(pText);
  end;
end;

type
  TLex = (lxCode, lxBrace, lxParen);

{ walks one line; pLex is the state at its start and, after, at its end. pQuote = place of the closing quote of the first literal, 0 = none }
procedure ScanLine(const pLine: string; var pLex: TLex; out pSlashes: Boolean; out pQuote: Integer);
begin
  pSlashes:= False;
  pQuote:= 0;
  var I: Integer:= 1;
  while I <= Length(pLine) do
  begin
    var Pair: string:= Copy(pLine, I, 2);
    case pLex of
      lxBrace: if pLine[I] = '}' then pLex:= lxCode;
      lxParen: if Pair = '*)' then
        begin
          pLex:= lxCode;
          Inc(I);
        end;
    else
      if Pair = '//' then
      begin
        pSlashes:= True;
        Exit;
      end;
      if pLine[I] = '{' then pLex:= lxBrace
      else if Pair = '(*' then
      begin
        pLex:= lxParen;
        Inc(I);
      end
      else if pLine[I] = '''' then
      begin
        var Close: Integer:= PosEx('''', pLine, I + 1);
        if Close = 0 then Exit;
        if (pQuote = 0) and (Close > I + 1) then pQuote:= Close;
        I:= Close;
      end;
    end;
    Inc(I);
  end;
end;

function SeedPascal(const pText: string; pPlace: TEncPlace): string;
begin
  var Lines: TArray<string>:= pText.Split([#13#10]);
  var Lex: TLex:= lxCode;
  var InUses: Boolean:= False;
  for var I: Integer:= 0 to High(Lines) do
  begin
    var Start: TLex:= Lex;
    var Slashes: Boolean;
    var Quote: Integer;
    ScanLine(Lines[I], Lex, Slashes, Quote);
    var Line: string:= Lines[I];
    var Bare: string:= Line.Trim;
    if (Bare = '') or (Start <> lxCode) or Bare.StartsWith('{$') or Bare.Contains('''''''') or Bare.StartsWith('//')  // dl:ok boolean-expression-complexity@226b -- one test for each kind of difference
      or MatchText(Bare, ['interface', 'implementation']) then Continue;
    if SameText(Bare, 'uses') then InUses:= True;
    if (Quote > 0) and not InUses and (pPlace in [epLiteral, epAll]) then Insert(ENC_WORD, Line, Quote);
    if (Lex = lxCode) and ((pPlace in [epAfter, epAll]) or ((I = 0) and (pPlace in [epOther, epLiteral]))) then
      Line:= Line + (if Slashes then ' ' else ' // ') + ENC_WORD;
    if pPlace in [epBefore, epAll] then Insert('{' + ENC_WORD + '} ', Line, Length(Line) - Length(Line.TrimLeft) + 1);
    if Bare.Contains(';') then InUses:= False;
    Lines[I]:= Line;
  end;
  Result:= string.Join(#13#10, Lines);
end;

function EncSeed(const pName, pText: string; pPlace: TEncPlace): string;
begin
  var Ext: string:= LowerCase(ExtractFileExt(pName));
  Result:= pText;
  if MatchStr(Ext, ['.pas', '.dpr', '.dpk', '.inc']) then Exit(SeedPascal(pText, pPlace));
  if (Ext = '.dfm') and (pPlace in [epLiteral, epAll]) then
    Exit(TRegEx.Replace(pText, '(?m)^(\s*(?:Caption|Hint) = ''[^''\r\n]*)''', '$1' + ENC_WORD + ''''));
  if Ext = '.dproj' then
  begin
    var P: Integer:= Pos('>'#13#10, pText, Pos('<Project', pText));
    if P > 0 then Insert('<!-- ' + ENC_WORD + ' -->', Result, P + 1);
  end;
end;

function WithEol(const pText: string; pEol: TEncEol; pMixSeed: Integer): string;
begin
  if pEol = elCrlf then Exit(pText);
  if pEol = elLf then Exit(pText.Replace(#13#10, #10));
  Result:= '';
  var Lines: TArray<string>:= pText.Split([#13#10]);
  for var I: Integer:= 0 to High(Lines) do
    Result:= Result + Lines[I] + (if I = High(Lines) then '' else if (if pMixSeed = 0 then I mod MIXED_STEP = 1 else Odd(THashBobJenkins.GetHashValue(I, SizeOf(I), pMixSeed))) then #10 else #13#10);  // dl:ok concat-in-loop@e468 -- a handful of short texts
end;

{ hashes of lines and new GUIDs depend on the text by design: same length, neutral value }
function Neutral(const pRaw: string): string;
begin
  Result:= TRegEx.Replace(pRaw, '(?<=[a-z]@)[0-9a-f]{4}\b', 'hhhh');
  { the scratch folder: a manifest names it }
  Result:= TRegEx.Replace(Result, '(?<=[\\/])[ic][0-9a-f]{9}(?=[\\/])', 'd');
  Result:= TRegEx.Replace(Result, '\{[0-9A-Fa-f]{8}-[0-9A-Fa-f-]{27}\}', '{guid}');
end;

{ The generated facts of a doc block (who calls it, what it calls, is it free of effects) depend on what the index found and on
  the order of the names, not on how the file is written: such a line is left out as long as every letter outside ASCII in it
  belongs to the word }
function WithoutFacts(const pRaw, pRawWord: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Line: string in pRaw.Split([#10]) do
    if not Line.TrimLeft.StartsWith('/// <para>') or TRegEx.IsMatch(Line.Replace(pRawWord, ''), '[^\x00-\x7F]|\?\?') then Lines:= Lines + [Line];  // dl:ok regex-created-in-loop@0daf -- a short list, read once
  Result:= string.Join(#10, Lines);
end;

function Shown(const pRaw: string): string;
begin
  Result:= '';
  for var C: Char in Copy(pRaw, 1, DETAIL_LEN) do
    Result:= Result + (if (C < ' ') or (C > '~') then '<' + IntToHex(Ord(C), 2) + '>' else string(C));  // dl:ok concat-in-loop@aca0 -- a handful of short texts
end;

procedure TEncWatch.Before(const pDir: string; const pArgs: TArray<string>);
begin
end;

procedure TEncWatch.After(const pDir: string; const pArgs: TArray<string>);
begin
end;

destructor TEncProof.TTwin.Destroy;
begin
  Before.Free;
  After.Free;
  inherited;
end;

constructor TEncProof.Create(const pRoot: string; const pCase: TEncCase; const pRun: TEncRunner);
begin
  inherited Create;
  FRoot := pRoot;
  FCase := pCase;
  FRun  := pRun;
  FTwins:= TObjectDictionary<TEncPlace, TTwin>.Create([doOwnsValues]);
end;

destructor TEncProof.Destroy;
begin
  FTwins.Free;
  inherited;
end;

function TEncProof.Execute(pPlace: TEncPlace; const pMake: TFunc<string, string, TBytes>; const pWord: string; pWatch: TEncWatch): TTwin;

  { files an earlier step wrote in plain ASCII get the word and the encoding of the run }
  procedure SeedFiles(const pDir, pMask: string);
  begin
    for var F: string in TDirectory.GetFiles(pDir, pMask, TSearchOption.soAllDirectories) do
    begin
      var Name: string:= Copy(F, Length(pDir) + 2);
      TFile.WriteAllBytes(F, pMake(Name, EncSeed(Name, TEncoding.ASCII.GetString(TFile.ReadAllBytes(F)), pPlace)));
    end;
  end;

  { pEdit = file, old text, new text; a file in UTF-16 has a zero behind every ASCII character }
  procedure EditFile(const pDir: string; const pEdit: TArray<string>);
  begin
    var Path: string:= TPath.Combine(pDir, pEdit[0]);
    var Bytes: TBytes:= TFile.ReadAllBytes(Path);
    var Enc: TEncoding:= if Raw(Bytes).StartsWith(Raw(TEncoding.Unicode.GetPreamble)) then TEncoding.Unicode else TEncoding.ASCII;
    var Old: string:= Raw(Enc.GetBytes(pEdit[1]));
    if not Raw(Bytes).Contains(Old) then raise EArgumentException.Create(pEdit[0] + ' has no text ' + pEdit[1]);
    TFile.WriteAllBytes(Path, CodePageBytes(Raw(Bytes).Replace(Old, Raw(Enc.GetBytes(pEdit[2]))), CP_BYTES));
  end;

  function RunIn(const pDir: string): string;
  begin
    var Runs: TArray<string>:= TDirectory.GetFiles(pDir, 'manifest.json', TSearchOption.soAllDirectories);
    if Length(Runs) <> 1 then raise EArgumentException.CreateFmt('%d recorded runs below %s', [Length(Runs), pDir]);
    Result:= Runs[0];
  end;

  function ReadAll(const pDir: string): TState;
  begin
    Result:= TState.Create;
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
      if (WRITTEN.Contains(LowerCase(ExtractFileExt(F))) and (ExtractFileExt(F) <> '')) or MatchText(ExtractFileName(F), [MANIFEST, REPORT_NAME]) then Result.Add(LowerCase(Copy(F, Length(pDir) + 2)), TFile.ReadAllBytes(F));
  end;

begin
  var Moved: Integer:= if pPlace in [epBefore, epAll] then Length(ENC_WORD) + BEFORE_EXTRA else 0;
  var Found: string:= '0';
  var Texts: TArray<TPair<string, TBytes>>:= nil;
  var Key: string:= FCase.Steps[0];
  for var F: TPair<string, string> in FCase.Files do
  begin
    var Bytes: TBytes:= pMake(F.Key, EncSeed(F.Key, F.Value, pPlace));
    Texts:= Texts + [TPair<string, TBytes>.Create(F.Key.Replace(ENC_WORD, pWord), Bytes)];
    Key:= Key + F.Key + '|' + Raw(Bytes) + '|'; // a handful of files
  end;
  { an index run takes seconds and holds the paths: files that were indexed before come back into the same folder }
  var Indexed: Boolean:= FCase.Steps[0].StartsWith('index|');
  var Dir: string;
  if Indexed then Dir:= TPath.Combine(FRoot, 'i' + THashSHA1.GetHashString(Key).Substring(0, KEY_LEN))
  else
  begin
    Inc(FSerial);
    Dir:= TPath.Combine(FRoot, Format('c%.9d', [FSerial]));
  end;
  var First: Integer:= 0;
  if Indexed and TDirectory.Exists(Dir + KEPT) then
  begin
    TDirectory.Copy(Dir + KEPT, Dir);
    First:= 1;
  end
  else
    for var T: TPair<string, TBytes> in Texts do
    begin
      var Path: string:= TPath.Combine(Dir, T.Key);
      TDirectory.CreateDirectory(ExtractFileDir(Path));
      TFile.WriteAllBytes(Path, T.Value);
    end;
  Result:= TTwin.Create;
  try
    for var I: Integer:= First to High(FCase.Steps) do
    begin
      if I = High(FCase.Steps) then Result.Before:= ReadAll(Dir);
      var Step: string:= FCase.Steps[I].Replace('{L}', Found);
      var Column: TMatch:= TRegEx.Match(Step, '\{C(\d+)\}');  // dl:ok regex-created-in-loop@bf93 -- at most four steps, each starts an engine
      if Column.Success then Step:= Step.Replace(Column.Value, IntToStr(StrToInt(Column.Groups[1].Value) + Moved));
      if Step.StartsWith('?') then
      begin
        var Hit: TMatch:= TRegEx.Match(FRun(Step.Substring(1).Replace('{D}', Dir).Split(['|']), Dir).Text, '"start_line"\s*:\s*(\d+)');  // dl:ok regex-created-in-loop@e539 -- at most four steps, each starts an engine
        if Hit.Success then Found:= Hit.Groups[1].Value;
        Continue;
      end;
      if Step.StartsWith(SEED_STEP) then
      begin
        SeedFiles(Dir, Step.Substring(SEED_STEP.Length));
        Continue;
      end;
      if Step.StartsWith(EDIT_STEP) then
      begin
        EditFile(Dir, Step.Substring(EDIT_STEP.Length).Split(['|']));
        Continue;
      end;
      if Step.Contains(RUN_MARK) then Step:= Step.Replace(RUN_MARK, RunIn(Dir));
      var Args: TArray<string>:= Step.Replace('{D}', Dir).Replace('{W}', pWord).Split(['|']);
      var Watched: Boolean:= (pWatch <> nil) and (I = High(FCase.Steps));
      if Watched then pWatch.Before(Dir, Args);
      Result.Run:= FRun(Args, Dir);
      if Watched then
      begin
        Result.After:= ReadAll(Dir);
        pWatch.After(Dir, Args);
      end;
      if Indexed and (I = 0) then TDirectory.Copy(Dir, Dir + KEPT);
    end;
    if Result.After = nil then Result.After:= ReadAll(Dir);
    TDirectory.Delete(Dir, True);
  except
    Result.Free;
    raise;
  end;
end;

function TEncProof.TwinOf(pPlace: TEncPlace): TTwin;
begin
  if FTwins.TryGetValue(pPlace, Result) then Exit;
  Result:= Execute(pPlace,
    function(pName, pText: string): TBytes
    begin
      if SameText(pName, FCase.AsciiFile) then pText:= pText.Replace(ENC_WORD, 'plain');
      if IsRepoText(pName) then pText:= pText.Replace(#13#10, #10);
      Result:= TEncoding.ASCII.GetBytes(pText);
    end, ENC_WORD, FTwinWatch);
  FTwins.Add(pPlace, Result);
end;

function SameState(pA, pB: TDictionary<string, TBytes>): Boolean;
begin
  if pA.Count <> pB.Count then Exit(False);
  for var F: TPair<string, TBytes> in pA do
  begin
    var Other: TBytes;
    if not pB.TryGetValue(F.Key, Other) or (Raw(F.Value) <> Raw(Other)) then Exit(False);
  end;
  Result:= True;
end;

{ the first line of pNow that is neither a line of pWant nor of pOld; False when there is none }
function StrangeLine(const pNow, pWant, pOld: string; out pLine: string): Boolean;
begin
  var Known: TStringList:= TStringList.Create;
  try
    Known.CaseSensitive:= True;
    Known.Sorted:= True;
    Known.Duplicates:= dupIgnore;
    Known.AddStrings(pWant.Split([#10]));
    Known.AddStrings(pOld.Split([#10]));
    for var L: string in pNow.Split([#10]) do
      if Known.IndexOf(L) < 0 then
      begin
        pLine:= L;
        Exit(True);
      end;
    Result:= False;
  finally
    Known.Free;
  end;
end;

{ pText is one line of both and has the same lines above it or below it in both; line ends do not count }
function Stays(const pOld, pNow: TArray<string>; const pText: string): Boolean;

  function Near(const pLines: TArray<string>; pAbove: Boolean): string;
  const
    CONTEXT = 3;
  begin
    Result:= '';
    for var I: Integer:= 0 to High(pLines) do
      if pLines[I].TrimRight([#13]) = pText then
      begin
        var First: Integer:= if pAbove then Max(0, I - CONTEXT) else I;
        Exit(string.Join(#10, Copy(pLines, First, if pAbove then I - First else CONTEXT + 1)).Replace(#13, ''));
      end;
  end;

begin
  Result:= (Near(pOld, True) = Near(pNow, True)) or (Near(pOld, False) = Near(pNow, False));
end;

{ '' or the first line that stands once before and once after, between the same lines, and has another line end.
  A line that was moved takes the line end of its new place }
function LineEndChanged(const pOld, pNow: string): string;
begin
  Result:= '';
  var Old: TArray<string>:= pOld.Split([#10]);
  var New: TArray<string>:= pNow.Split([#10]);
  for var I: Integer:= 0 to High(Old) - 1 do
  begin
    var Text: string:= Old[I].TrimRight([#13]);
    if Text.Length < Length(ENC_WORD) then Continue;
    var Hits: TMatchCollection:= TRegEx.Matches(pNow, '(?<=^|\n)' + TRegEx.Escape(Text) + '\r?\n');
    if (Hits.Count = 1) and (TRegEx.Matches(pOld, '(?<=^|\n)' + TRegEx.Escape(Text) + '\r?\n').Count = 1)
      and (Hits[0].Value.EndsWith(#13#10) <> Old[I].EndsWith(#13)) and Stays(Old, New, Text) then Exit(Text);
  end;
end;

{ the first line where the texts part }
function FirstDifference(const pName, pWant, pNow: string): string;
begin
  var A: TArray<string>:= pWant.Split([#10]);
  var B: TArray<string>:= pNow.Split([#10]);
  var I: Integer:= 0;
  while (I <= High(A)) and (I <= High(B)) and (A[I] = B[I]) do Inc(I);
  Result:= Format('%s line %d want [%s] got [%s]', [pName, I + 1, Shown(if I <= High(A) then A[I] else '(end)'), Shown(if I <= High(B) then B[I] else '(end)')]);
end;

{ the word in the twin's place; a fix that writes a literal in capitals or small letters does it for ASCII letters only, as UpperCase does }
function WithWord(const pText, pWord: string): string;
begin
  Result:= pText.Replace(ENC_WORD, pWord).Replace(UpperCase(ENC_WORD), UpperCase(pWord)).Replace(LowerCase(ENC_WORD), LowerCase(pWord));
end;

function TEncProof.MixedMadeCrlf(pKind: TEncKind; pPlace: TEncPlace; const pFile: string): string;
begin
  var Word: string:= EncWord(pKind);
  var Twin: TTwin:= TwinOf(pPlace);
  if SameState(Twin.Before, Twin.After) then Exit('the command changes nothing in the twin');
  var Real: TTwin:= Execute(pPlace,
    function(pName, pText: string): TBytes
    begin
      Result:= EncBytes(WithWord(WithEol(pText, elMixed, FMixSeed), Word), pKind);
    end, Word, nil);
  try
    { the twin has CRLF on every line }
    var Want: string:= Raw(EncBytes(WithWord(TEncoding.ASCII.GetString(Twin.After[pFile]), Word), pKind));
    var Got: string:= Raw(Real.After[pFile]);
    Result:= if Want = Got then '' else FirstDifference(pFile, Want, Got);
  finally
    Real.Free;
  end;
end;

{ \uXXXX for every character }
function Escaped(const pWord: string): string;
begin
  Result:= '';
  for var C: Char in pWord do Result:= Result + '\u' + IntToHex(Ord(C), HEX_LEN); // dl:ok concat-in-loop@4e03 -- one word
end;

function TEncProof.Check(pKind: TEncKind; pPlace: TEncPlace; pEol: TEncEol): TEncResult;  // dl:ok cyclomatic-complexity@cab0 -- the oracle: one guard for each allowed form of a file, read from top to bottom
begin
  Result:= Default(TEncResult);
  var Twin: TTwin:= TwinOf(pPlace);
  if SameState(Twin.Before, Twin.After) then
  begin
    Result.Verdict:= evNothing;
    Result.Code   := Twin.Run.Code;
    Result.Detail := Copy(Twin.Run.Text.Trim.Replace(#13#10, ' / '), 1, DETAIL_LEN * 2);
    Exit;
  end;
  var Word: string:= if FRealWord = '' then EncWord(pKind) else FRealWord;
  { a project file is UTF-8 in every form but UTF-16 }
  var Encode: TFunc<string, string, TBytes>:=
    function(pName, pText: string): TBytes
    begin
      { a text export of a field repository is ASCII with escapes in every form }
      if IsRepoText(pName) then Result:= TEncoding.ASCII.GetBytes(WithWord(pText, Escaped(Word)).Replace(#13#10, #10))
      else if (PLAIN.Contains(LowerCase(ExtractFileExt(pName))) and (ExtractFileExt(pName) <> '')) or SameText(ExtractFileName(pName), PLAIN_FACTS) then Result:= TEncoding.ASCII.GetBytes(pText)
      else if MatchText(ExtractFileExt(pName), ['.dproj', '.json']) and (pKind in [ekAnsi1251, ekAnsi1252, ekUtf16, ekBomStray]) then Result:= EncBytes(WithWord(pText, Word), ekUtf8Latin)
      else if SameText(pName, FCase.AsciiFile) then Result:= TEncoding.ASCII.GetBytes(pText.Replace(ENC_WORD, 'plain'))
      else Result:= EncBytes(WithWord(pText, Word), pKind);
    end;
  var Real: TTwin:= Execute(pPlace,
    function(pName, pText: string): TBytes
    begin
      Result:= Encode(pName, WithEol(pText, pEol, FMixSeed));
    end, Word, FRealWatch);
  try
    Result.Code:= Real.Run.Code;
    if SameState(Real.Before, Real.After) then
    begin
      Result.Verdict:= if ((Result.Code <> 0) and (Real.Run.Text.Trim <> '')) or TRegEx.IsMatch(Real.Run.Text, '(?i)encod|utf-?(8|16)|ascii|not written|refus|declin|skipp') then evRefused else evSilent;
      Result.Detail := Copy(Real.Run.Text.Trim.Replace(#13#10, ' / '), 1, DETAIL_LEN * 2);
      Exit;
    end;
    for var F: TPair<string, TBytes> in Twin.After do
    begin
      var WantText: string:= TEncoding.ASCII.GetString(F.Value);
      var Now: TBytes;
      var Path: string:= F.Key.Replace(LowerCase(ENC_WORD), LowerCase(Word));
      if not Real.After.TryGetValue(Path, Now) then
      begin
        Result.Verdict:= evWrong;
        Result.Detail := F.Key + ' is missing';
        Exit;
      end;
      var Old: TBytes;
      if not Real.Before.TryGetValue(Path, Old) then Old:= nil;
      var WantBytes: TBytes:= if (Old <> nil) and SameText(F.Key, FCase.AsciiFile) and not WantText.Contains(ENC_WORD) then TEncoding.ASCII.GetBytes(WantText) else
        if SameText(F.Key, FCase.AsciiFile) or (Old = nil) then EncBytes(WithWord(WantText, Word), pKind) else Encode(F.Key, WantText);
      { a new file may be UTF-8 with BOM whatever its source was; one that is pure ASCII needs no BOM }
      if (Old = nil) and (Length(Now) > 0) and (Now[0] = $EF) then
        { the engine and the compiler read ANSI bytes in the system's code page, whatever they were meant to be }
        WantBytes:= EncBytes(WithWord(WantText, if pKind = ekAnsi1251 then TEncoding.ANSI.GetString(EncBytes(Word, pKind)) else Word), ekBomCyrillic);
      if (Old = nil) and not WantText.Contains(ENC_WORD) and (Length(Now) > 0) and (Now[0] < FIRST_NOT_ASCII) then WantBytes:= TEncoding.ASCII.GetBytes(WantText);
      { an ASCII file has no encoding yet: the system's code page is right too, when it holds the word }
      if SameText(F.Key, FCase.AsciiFile) and (TEncoding.ANSI.GetString(TEncoding.ANSI.GetBytes(Word)) = Word) and (Length(Now) > 0) and (Now[0] < FIRST_NOT_ASCII) then
        WantBytes:= TEncoding.ANSI.GetBytes(WithWord(WantText, Word));
      var Want: string:= Neutral(Raw(WantBytes));
      var Got : string:= Neutral(Raw(Now));
      var Was : string:= Neutral(Raw(Old));
      if pKind = ekUtf16 then
      begin
        Want:= Want.Replace(#0, '');
        Got := Got.Replace(#0, '');
        Was := Was.Replace(#0, '');
      end;
      if pEol <> elCrlf then
      begin
        var Broken: string:= if Old = nil then '' else LineEndChanged(Was, Got);
        { the pair, not the byte: U+1F60D holds a byte 13 in UTF-16 }
        if (pEol = elLf) and (Old <> nil) and Got.Contains(#13#10) then Broken:= 'a CRLF in an LF file';
        if Broken <> '' then
        begin
          Result.Verdict:= evWrong;
          Result.Detail := F.Key + ' line end changed: ' + Shown(Broken);
          Exit;
        end;
        Want:= Want.Replace(#13, '');
        Got := Got.Replace(#13, '');
        Was := Was.Replace(#13, '');
      end;
      var RawWord: string:= Raw(EncBytes(Word, if pKind in [ekAnsi1251, ekAnsi1252, ekUtf16] then pKind else ekUtf8Latin));
      if pKind = ekUtf16 then RawWord:= RawWord.Substring(Length(TEncoding.Unicode.GetPreamble)).Replace(#0, '');
      Want:= WithoutFacts(Want, RawWord);
      Got := WithoutFacts(Got, RawWord);
      if Want = Got then Continue;
      Result.Detail := FirstDifference(F.Key, Want, Got);
      Result.Verdict:= evFewer;
      var Strange: string;
      if not StrangeLine(Got, Want, Was, Strange) then Continue;
      Result.Verdict:= evWrong;
      Result.Detail := 'wrote [' + Shown(Strange) + '] ' + Result.Detail;
      Exit;
    end;
  finally
    Real.Free;
  end;
end;

end.
