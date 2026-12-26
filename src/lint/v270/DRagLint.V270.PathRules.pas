unit DRagLint.V270.PathRules;

{ 2.7 -- the rules that follow a path of calls through the project, behind one provider, so the calls are read once:
  user-input-inside-transaction (DRagLint.V270.TxDialog), ui-handler-reaches-blocking-wait (DRagLint.V270.UiWait), and since
  2.8 main-thread-deadlock and waitfor-synchronize-deadlock (DRagLint.V270.MainDeadlock).
  Called only by DRagLint.V151.Dispatch (the ONE provider mechanism). Project-wide: they run in lint-all. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Provider of the call-path rules.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV270PathRules = class
  public
    /// <summary>Declares the four rules.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Project-wide check, once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Storage.SQLite
  , DRagLint.V270.CallPaths
  , DRagLint.V270.MainDeadlock  // dl:unit DRagLint.V270.MainDeadlock accepted -- the rule ids belong to the unit that reports them
  , DRagLint.V270.TxDialog  // dl:unit DRagLint.V270.TxDialog accepted -- registers that unit's rule by its id
  , DRagLint.V270.UiWait  // dl:unit DRagLint.V270.UiWait accepted -- registers that unit's rule by its id
  ;

const
  WARNING = 'warning';

class procedure TV270PathRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_TX_DIALOG, 'bug-patterns', WARNING,
    'Application.ProcessMessages or a dialog lets the user click while a database transaction is open, directly or through calls',
    False));
  ADecls.Add(V151Rule(RULE_UI_WAIT, 'bug-patterns', WARNING,
    'An event of a form reaches Sleep, WaitFor or a similar wait through other routines -- the window stands still',
    False));
  ADecls.Add(V151Rule(RULE_MAIN_DEADLOCK, 'bug-patterns', WARNING,
    'The main thread waits for a lock or a thread, and the worker that keeps it calls Synchronize or SendMessage first -- both wait for ever',
    False));
  ADecls.Add(V151Rule(RULE_WAITFOR_SYNCHRONIZE, 'bug-patterns', WARNING,
    'A wait for a thread that calls Synchronize where nothing serves it: WaitForSingleObject on the main thread, or WaitFor in a worker ' +
    'that holds a lock the main thread waits for; lint-all only',
    False));
end;

class function TV270PathRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LDialogs: Boolean:= ACtx.Wants(RULE_TX_DIALOG);
  var LWaits: Boolean:= ACtx.Wants(RULE_UI_WAIT);
  var LDeadlocks: Boolean:= ACtx.Wants(RULE_MAIN_DEADLOCK);
  var LThreads: Boolean:= ACtx.Wants(RULE_WAITFOR_SYNCHRONIZE);
  var LIsWanted: Boolean:= LDialogs or LWaits or LDeadlocks or LThreads;
  if not LIsWanted or (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  var LPaths: TCallPaths:= TCallPaths.Create(ACtx);
  try
    if LDialogs then Result:= DialogsInsideTransactions(LPaths);
    if LWaits then Result:= Result + UiHandlersThatWait(LPaths);
    if LDeadlocks or LThreads then Result:= Result + MainThreadDeadlocks(LPaths, LDeadlocks, LThreads);
  finally
    LPaths.Free;
  end;
end;

end.
