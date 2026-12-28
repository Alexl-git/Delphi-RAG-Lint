unit DRagLint.V300.OwnFaults;

{ Provider of six rules of 2.10 that come from faults of this program and its plugin: a record result with an unset field, a window in
  queued code, a dataset event that fires itself, a text that depends on the code page, a pattern compiled in every call,
  a comment in a form file. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Entry points that TV151Dispatch calls.</summary>
  /// <remarks>Stateless; class methods only.</remarks>
  TV300OwnFaultRules = class
  public
    /// <summary>Declares the rule ids.</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>non-ascii-literal-in-ansi-file of a source file, comment-in-form-file of a form file.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file as it is on disk.</param>
    /// <returns>Findings of the enabled rules; nil when none.</returns>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>The four rules that follow calls, once after the files.</summary>
    /// <param name="ACtx">The project; Store must be a SQLite index.</param>
    /// <returns>Findings of the wanted rules; nil when none.</returns>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Storage.SQLite
  , DRagLint.Query.Flow.Scope
  , DRagLint.V270.CallPaths
  , DRagLint.V300.CodePageText  // dl:unit DRagLint.V300.CodePageText accepted -- the names of these constants belong to that unit
  , DRagLint.V300.DatasetReenter  // dl:unit DRagLint.V300.DatasetReenter accepted -- the names of these constants belong to that unit
  , DRagLint.V300.FormComment  // dl:unit DRagLint.V300.FormComment accepted -- the names of these constants belong to that unit
  , DRagLint.V300.QueuedWindow  // dl:unit DRagLint.V300.QueuedWindow accepted -- the names of these constants belong to that unit
  , DRagLint.V300.RecordResult  // dl:unit DRagLint.V300.RecordResult accepted -- the names of these constants belong to that unit
  , DRagLint.V300.RegexPerCall  // dl:unit DRagLint.V300.RegexPerCall accepted -- the names of these constants belong to that unit
  ;

const
  CATEGORY_BUGS = 'bug-patterns';
  CATEGORY_FLOW = 'data-flow';
  CATEGORY_SPEED = 'refactoring';
  SEV_WARNING = 'warning';
  SEV_HINT = 'hint';
  SEV_ERROR = 'error';
  FORM_FILE = '.dfm';

class procedure TV300OwnFaultRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_RECORD_RESULT, CATEGORY_FLOW, SEV_WARNING, 'A function returns a record with a number, Boolean, enumeration, pointer or object field it did not set, ' +
    'and code of the project reads that field; lint-all only'));
  ADecls.Add(V151Rule(RULE_QUEUED_WINDOW, CATEGORY_BUGS, SEV_WARNING, 'Code given to TThread.Synchronize or TThread.Queue opens a window that waits for the user, directly or through calls: ' +
    'other waiting calls and their threads stand still; lint-all only'));
  ADecls.Add(V151Rule(RULE_DATASET_REENTER, CATEGORY_BUGS, SEV_WARNING, 'An event of a dataset makes the dataset fire the same event again (Post in BeforePost, a move in AfterScroll), or moves or edits it ' +
    'in OnCalcFields; lint-all only', False));
  ADecls.Add(V151Rule(RULE_CODE_PAGE_TEXT, CATEGORY_BUGS, SEV_WARNING, 'A string literal with a character outside ASCII in a file without a byte order mark: its value depends on the code page ' +
    'of the computer that compiles'));
  ADecls.Add(V151Rule(RULE_FORM_COMMENT, CATEGORY_BUGS, SEV_ERROR, 'A comment in a text form file: the format has none, and the build stops without naming the line'));
  ADecls.Add(V151Rule(RULE_REGEX_PER_CALL, CATEGORY_SPEED, SEV_HINT, 'A routine compiles a constant TRegEx pattern in every call, and a loop calls that routine; lint-all only', False));
end;

class function TV300OwnFaultRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
begin
  Result:= nil;
  var LIsForm: Boolean:= SameText(ExtractFileExt(AFilePath), FORM_FILE);
  var LRule: string:= if LIsForm then RULE_FORM_COMMENT else RULE_CODE_PAGE_TEXT;
  if not (SameText(ACtx.NarrowRule, LRule) or ACtx.Cfg.IsEnabled(LRule)) or not ACtx.Wants(LRule) then Exit;
  Result:= if LIsForm then FormComments(AFilePath, ABytes) else CodePageLiterals(AFilePath, ABytes);
end;

class function TV300OwnFaultRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var LRecords: Boolean:= ACtx.Wants(RULE_RECORD_RESULT);
  var LWindows: Boolean:= ACtx.Wants(RULE_QUEUED_WINDOW);
  var LDatasets: Boolean:= ACtx.Wants(RULE_DATASET_REENTER);
  var LPatterns: Boolean:= ACtx.Wants(RULE_REGEX_PER_CALL);
  if (ACtx.Store = nil) or (ACtx.Store is not TSQLiteSymbolStore) then Exit;
  if not (LRecords or LWindows or LDatasets or LPatterns) then Exit;
  var LPaths: TCallPaths:= TCallPaths.Create(ACtx);
  var LScope: TFlowScope:= TFlowScope.Create(LPaths);
  try
    if LRecords then Result:= RecordResultsNotSet(LPaths);
    if LWindows then Result:= Result + WindowsInQueuedCode(LScope);
    if LDatasets then Result:= Result + DatasetEventsThatReenter(LScope);
    if LPatterns then Result:= Result + RegexesCompiledPerCall(LPaths);
  finally
    LScope.Free;
    LPaths.Free;
  end;
end;

end.
