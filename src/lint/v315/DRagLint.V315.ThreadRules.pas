unit DRagLint.V315.ThreadRules;

{ drag-lint 2.15 -- lane THREADEND315: the rule thread-not-waited-for. The analysis is DRagLint.V315.ThreadEnds. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a thread that nobody waits for before the program ends.</summary>
  RULE_THREAD_ENDS = 'thread-not-waited-for';

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV315ThreadRules = class
  public
    /// <summary>Declares the rule id.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted. With an index, a thread class of another unit of the project is known too.</param>
    /// <returns>One finding per start of a thread; nil when the rule is off or the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.SysUtils
  , DRagLint.Diagnostics.ParseCache
  , DRagLint.Lint.InReach
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V315.ThreadEnds
  ;

const
  CATEGORY = 'concurrency';
  MSG_THREAD = '%s: %s. When the program ends first, this thread uses what the finalizations have freed, or takes its first step after the RTL has given ' +
    'its memory back: an access violation at the end of the program. %s';
  { TThreadPool.Destroy waits for its workers, in the class destructor of System.Threading }
  MSG_TASK = '%s: %s. When the program ends first, the thread pool waits for the task only in the finalization of System.Threading, after this unit was ' +
    'finalized: the program hangs that long, and the task uses what is freed. %s';
  MSG_OUTSIDE = '%s: %s. This program does not end before the other one has ended. %s';

{ The message for the kind of gap. }
function MessageFor(pGap: TThreadGap): string;
begin
  case pGap of
    tgTask: Result:= MSG_TASK;
    tgOutside: Result:= MSG_OUTSIDE;
  else
    Result:= MSG_THREAD;
  end;
end;

{ Teaches pClasses a class of another unit of the project. pFiles: the unit itself, then each unit read so far. A base class need be in
  reach only of the unit of its descendant. }
procedure LearnFromIndex(const pUnit: TV210Unit; const pClass: string; const pClasses: TThreadClasses; const pFiles: TList<Int64>);
begin
  if pUnit.Ctx.Store = nil then Exit;
  var Named: TArray<TSymbol>:= pUnit.Ctx.Store.FindSymbolsByNameOfKinds(pClass, [skClass]);
  var Declared: TArray<TSymbol>:= nil;
  var Reader: Int64:= 0;
  for var FileId: Int64 in pFiles do
    if Declared = nil then
    begin
      Reader:= FileId;
      Declared:= InReach(pUnit.Ctx.Store, FileId, Named);
    end;
  if (Length(Declared) <> 1) or not pUnit.Ctx.Store.IsDescendantOf(pClass, 'TThread', Reader) then Exit; { two classes of one name: which one is meant is not known }
  var Parsed: TParsedFile:= TAstParseCache.Get(pUnit.Ctx.Store.GetFilePath(Declared[0].FileId));
  if Parsed.Tree = nil then Exit;
  pFiles.Add(Declared[0].FileId);
  var Other: TV210Unit:= TV210Unit.Create(Default(TV151FileCtx), Parsed.Src, Parsed.Tree.RootNode);
  try
    pClasses.Learn(Other);
  finally
    Other.Free;
  end;
end;

procedure ScanThreadEnds(const pUnit: TV210Unit; const pOut: TList<TLintFinding>);
begin
  var Files: TList<Int64>:= TList<Int64>.Create;
  var Classes: TThreadClasses:= TThreadClasses.Create(
    procedure(const pClass: string; const pClasses: TThreadClasses)
    begin
      LearnFromIndex(pUnit, pClass, pClasses, Files);
    end);
  try
    Files.Add(pUnit.Ctx.FileId);
    Classes.Learn(pUnit);
    for var Thread: TLooseThread in LooseThreads(pUnit, Classes) do
      pOut.Add(pUnit.Finding(RULE_THREAD_ENDS, V210_WARNING, Format(MessageFor(Thread.Gap),
        [Thread.Starter, GapText(Thread), RepairText(Thread)]), Thread.Place));
  finally
    Classes.Free;
    Files.Free;
  end;
end;

class procedure TV315ThreadRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_THREAD_ENDS, CATEGORY, V210_WARNING, 'A thread is started and nobody waits for it before the program ends: it can use what is ' +
    'freed already, or begin after the memory manager is gone', False));
end;

class function TV315ThreadRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  { a class of another unit need not have "thread" in its name: every unit that creates an object is read }
  Result:= V210Run(ACtx, RULE_THREAD_ENDS, ['thread', 'ttask', '.' + 'create'], ScanThreadEnds);
end;

end.
