unit DRagLint.V311.SystemCalls;

{ Shared part of the 2.11 rules about calls of Windows and the RTL: which call names the system routine and not one of the project,
  what a variable got last, and the provider with the catalog rows. The checks stand in units of their own. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV311SystemCallRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas.</summary>
    /// <param name="ACtx">The file being linted; the stores may be nil.</param>
    /// <returns>Findings of the enabled rules; nil when none or when the unit does not parse.</returns>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  , DRagLint.V311.FileAndRegistry  // dl:unit DRagLint.V311.FileAndRegistry accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V311.ProcessHandles  // dl:unit DRagLint.V311.ProcessHandles accepted -- rule ids are declared beside their checks; this unit registers those rules
  , DRagLint.V311.ResultTests  // dl:unit DRagLint.V311.ResultTests accepted -- rule ids are declared beside their checks; this unit registers those rules
  ;

class procedure TV311SystemCallRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_READ_LOCKS_FILE, V210_BUG, V210_WARNING, 'A file is opened with fmOpenRead and no share mode: no other program can open it ' +
    'meanwhile, and the line fails when another program has it open'));
  ADecls.Add(V151Rule(RULE_PROCESS_HANDLES, 'resource-lifetime', V210_WARNING, 'CreateProcess returns a process and a thread handle, and the routine does not ' +
    'close both', False));
  ADecls.Add(V151Rule(RULE_REGISTRY_READ, V210_BUG, V210_WARNING, 'A key of HKEY_LOCAL_MACHINE or HKEY_CLASSES_ROOT is opened for writing and only read: ' +
    'without administrator rights OpenKey fails'));
  ADecls.Add(V151Rule(RULE_HANDLE_TEST, V210_BUG, V210_WARNING, 'The result of a handle function is tested against the wrong value: CreateFile fails with ' +
    'INVALID_HANDLE_VALUE and not with 0, CreateMutex with 0 and not with INVALID_HANDLE_VALUE', False));
  ADecls.Add(V151Rule(RULE_COUNT_TEST, V210_BUG, V210_WARNING, 'Count or Length compared so that the answer is always the same: it is never below 0', False));
  ADecls.Add(V151Rule(RULE_INDEX_TEST, V210_BUG, V210_WARNING, 'IndexOf of a list compared with > 0: the first entry has the index 0 and counts as not found', False));
  ADecls.Add(V151Rule(RULE_KEY_STATE, V210_BUG, V210_WARNING, 'GetKeyState or GetAsyncKeyState compared with 0 or 1: only the sign says that the key is down, ' +
    'the lowest bit is something else', False));
end;

class function TV311SystemCallRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= V210Run(ACtx, RULE_READ_LOCKS_FILE, ['fmopenread'], ScanReadLocksFile) +
    V210Run(ACtx, RULE_PROCESS_HANDLES, ['createprocess'], ScanProcessHandles) +
    V210Run(ACtx, RULE_REGISTRY_READ, ['tregistry'], ScanRegistryRead) +
    V210Run(ACtx, RULE_HANDLE_TEST, HandleWords, ScanHandleTests) +
    V210Run(ACtx, RULE_COUNT_TEST, ['count', 'length'], ScanCountTests) +
    V210Run(ACtx, RULE_INDEX_TEST, ['indexof'], ScanIndexTests) +
    V210Run(ACtx, RULE_KEY_STATE, ['keystate'], ScanKeyStates);
end;

end.
