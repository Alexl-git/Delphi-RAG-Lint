unit DRagLint.Report.RunOrder.Threads;

{ drag-lint 2.15 -- lane THREADEND315: the threads of a program that nobody waits for, for the marks of `run-order end`. The analysis
  is that of the lint rule thread-not-waited-for (DRagLint.V315.ThreadEnds), on the text the chosen build compiles. }

interface

uses
  DRagLint.Report.RunOrder.Units;

type
  /// <summary>One start of a thread that nobody waits for.</summary>
  TProgramThread = record
    /// <summary>The unit that starts it; nil = the program file.</summary>
    Unit_: TRunUnit;
    FileName: string;
    Line: Integer;
    /// <summary>What starts it, as written.</summary>
    Starter: string;
    /// <summary>The thread class; '' for a thread without one.</summary>
    ThreadClass: string;
    /// <summary>A task of the thread pool.</summary>
    IsTask: Boolean;
    /// <summary>Why nobody waits, in words.</summary>
    Gap: string;
  end;

/// <summary>The threads that the project's own units start and nobody waits for.</summary>
/// <param name="pUnits">The units of the program.</param>
/// <returns>In the order of the units, the program file last. Thread classes of every unit that is not Delphi's own are known.</returns>
function ProgramThreads(pUnits: TRunUnits): TArray<TProgramThread>;

implementation

uses
  System.SysUtils, TreeSitter, TreeSitterLib, DRagLint.Report.RunOrder.Code, DRagLint.V151.Api, DRagLint.V210.Ast, DRagLint.V315.ThreadEnds;

function tree_sitter_delphi13: PTSLanguage; cdecl; external 'tree-sitter-delphi13' delayed; // not from the parser unit: it uses the whole engine

type
  { Works on one unit after the other; a tree lives only as long as its unit is read. }
  TParsedUse = reference to procedure(const pParsed: TV210Unit);

{ Hands the syntax tree of a text to pUse; a text that cannot be parsed is passed over. }
procedure WithTree(const pText: string; const pUse: TParsedUse);
var
  Source: TBytes;
  Parser: TTSParser;
  Tree: TTSTree;
begin
  Source:= TEncoding.UTF8.GetBytes(pText);
  Tree:= nil;
  Parser:= TTSParser.Create;
  try
    Parser.Language:= tree_sitter_delphi13;
    try
      Tree:= Parser.Parse(
        function(pByte: UInt32; pPoint: TTSPoint; var pCount: UInt32): TBytes
        begin
          Result:= Copy(Source, pByte, Length(Source));
          pCount:= Length(Result);
        end, TTSInputEncoding.TSInputEncodingUTF8);
    except
      on ETreeTooDeep do Exit; { the marks are notes: a unit that no rule can read has none }
    end;
    if not Assigned(Tree) then Exit;
    var Parsed: TV210Unit:= TV210Unit.Create(Default(TV151FileCtx), Source, Tree.RootNode);
    try
      pUse(Parsed);
    finally
      Parsed.Free;
    end;
  finally
    Tree.Free;
    Parser.Free;
  end;
end;

type
  { Reads one program. }
  TProgramThreadReader = class
  strict private
    FClasses: TThreadClasses;
    FFound: TArray<TProgramThread>;
    FWords: TArray<string>; { a text without one of them starts no thread }
    procedure Learn(const pText: string);
    function MayStart(const pText: string): Boolean;
    procedure Look(pUnit: TRunUnit; const pFile, pText: string);
    procedure Take(pUnit: TRunUnit; const pFile: string; const pParsed: TV210Unit);
  public
    constructor Create;
    destructor Destroy; override;
    function Run(pUnits: TRunUnits): TArray<TProgramThread>;
  end;

const
  THREAD_WORD = 'thread';
  { a thread class of a library has an Execute; what descends from one without its own is not seen there }
  EXECUTE_WORD = 'procedure execute';
  START_WORDS: array [0..4] of string = ('beginthread', 'createthread', '_beginthreadex', 'createanonymousthread', 'ttask');

constructor TProgramThreadReader.Create;
begin
  inherited Create;
  FClasses:= TThreadClasses.Create;
end;

destructor TProgramThreadReader.Destroy;
begin
  FClasses.Free;
  inherited Destroy;
end;

procedure TProgramThreadReader.Learn(const pText: string);
begin
  if not pText.ToLower.Contains(THREAD_WORD) then Exit;
  WithTree(pText,
    procedure(const pParsed: TV210Unit)
    begin
      FClasses.Learn(pParsed);
    end);
end;

procedure TProgramThreadReader.Take(pUnit: TRunUnit; const pFile: string; const pParsed: TV210Unit);
var
  One: TProgramThread;
begin
  for var Thread: TLooseThread in LooseThreads(pParsed, FClasses) do
  begin
    One.Unit_:= pUnit;
    One.FileName:= pFile;
    One.Line:= Thread.Line;
    One.Starter:= Thread.Starter;
    One.ThreadClass:= Thread.ThreadClass;
    One.IsTask:= Thread.Gap = tgTask;
    One.Gap:= GapText(Thread);
    FFound:= FFound + [One];
  end;
end;

function TProgramThreadReader.MayStart(const pText: string): Boolean;
begin
  var Lower: string:= pText.ToLower;
  for var Start: string in FWords do
    if Lower.Contains(Start) then Exit(True);
  Result:= False;
end;

procedure TProgramThreadReader.Look(pUnit: TRunUnit; const pFile, pText: string);
begin
  if not MayStart(pText) then Exit;
  var FileName: string:= pFile;
  WithTree(pText,
    procedure(const pParsed: TV210Unit)
    begin
      Take(pUnit, FileName, pParsed);
    end);
end;

function TProgramThreadReader.Run(pUnits: TRunUnits): TArray<TProgramThread>;
begin
  { a unit comes behind the units it uses, so an ancestor is known before its descendants }
  for var Unit_: TRunUnit in pUnits.Order do
    if Assigned(Unit_.Code) and not IsDelphiSource(Unit_.FileName) and (Unit_.IsOwn or Unit_.Code.Text.ToLower.Contains(EXECUTE_WORD)) then
      Learn(Unit_.Code.Text);
  Learn(pUnits.ProgramCode.Text);
  for var Start: string in START_WORDS do FWords:= FWords + [Start];
  FWords:= FWords + FClasses.ThreadNames;
  for var Unit_: TRunUnit in pUnits.Order do
    if Unit_.IsOwn and Assigned(Unit_.Code) then Look(Unit_, Unit_.FileName, Unit_.Code.Text);
  Look(nil, pUnits.ProgramFile, pUnits.ProgramCode.Text);
  Result:= FFound;
end;

function ProgramThreads(pUnits: TRunUnits): TArray<TProgramThread>;
begin
  var Reader: TProgramThreadReader:= TProgramThreadReader.Create;
  try
    Result:= Reader.Run(pUnits);
  finally
    Reader.Free;
  end;
end;

end.