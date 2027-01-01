unit DRagLint.V151.DS.Support;

{ Wave v151 lane DS -- the syntax-tree analysis behind DRagLint.V151.DS (private to the lane).
  One walk over one parsed .pas collects, per routine, the calls, assignments and call
  arguments it contains; the three rules then read those lists:
    dataset-edit-without-post  -- Edit / Append / Insert, a field write, no Post / Cancel
    loop-condition-invariant   -- (host expansion) dataset loop that never advances
    transaction-without-rollback -- StartTransaction + Commit with no Rollback
  Receivers are compared as lower-cased text without blanks ("q", "dm.tblkunde"); a call
  with no receiver inside "with X do" gets the receiver X. Nothing here needs the index. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  ;

type
  /// <summary>One call seen in a routine: Recv.Meth(...), or a bare Meth inside a with.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.DS.Support.pas) ?, DRagLint.V151.DS.Support.TDsAnalysis.CallOf (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas) ?, DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance (DRagLint.V151.DS.Support.pas) ?, DRagLint.V151.DS.Support.TDsFacts.Create (DRagLint.V151.DS.Support.pas) ? (+6 more)</para>
  /// <para>Used in units: DRagLint.V151.DS.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsCall = record
    Recv   : string;    // normalised receiver text; '' when there is none
    Meth   : string;    // lower-cased method / property name
    HasArgs: Boolean;   // at least one argument was written
    IsStmt : Boolean;   // the call is a statement of its own
    Pos    : Integer;   // start byte, for "before / after" tests
    Node   : TTSNode;
  end;

  /// <summary>One assignment seen in a routine.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.HasAdvance (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.IsFieldWrite (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsFacts.Create (DRagLint.V151.DS.Support.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.V151.DS.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsAssign = record
    Lhs     : string;   // normalised left-hand side
    WithTop : string;   // innermost with-target at that point, '' when none
    Pos     : Integer;
  end;

  /// <summary>A try ... except statement: where it starts and ends (byte offsets).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckTransactions (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsFacts.Create (DRagLint.V151.DS.Support.pas)</para>
  /// <para>Used in units: DRagLint.V151.DS.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsTry = record
    First: Integer;
    Last : Integer;
  end;

  /// <summary>Everything one subtree contains that the dataset rules look at.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.DS.Support.pas) ?, DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts (DRagLint.V151.DS.Support.pas) (+5 more)</para>
  /// <para>Used in units: DRagLint.V151.DS.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsFacts = class
  strict private
    FCalls  : TList<TDsCall>;
    FAssigns: TList<TDsAssign>;
    FArgs   : TDictionary<string, Boolean>;
    FTries  : TList<TDsTry>;
  public
    /// <summary><!-- drag-lint:auto sum -->TDsFacts</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FCalls, FAssigns, FArgs, FTries</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsFacts.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FTries, FArgs, FAssigns, FCalls</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Every call, in source order.</summary>
    property Calls: TList<TDsCall> read FCalls;
    /// <summary>Every assignment, in source order.</summary>
    property Assigns: TList<TDsAssign> read FAssigns;
    /// <summary>Normalised text of the plain (identifier / member) arguments passed to any call.</summary>
    property Args: TDictionary<string, Boolean> read FArgs;
    /// <summary>The try ... except statements (a finally-only try is not listed).</summary>
    property Tries: TList<TDsTry> read FTries;
  end;

  /// <summary>The v151 DS analysis of one parsed file.</summary>
  /// <remarks>
  /// Create it per file and call Run once. Stateless between files.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.DS.Support.DsCheckFile (DRagLint.V151.DS.Support.pas)</para>
  /// <para>Used in units: DRagLint.V151.DS.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDsAnalysis = class
  strict private
    FSrc     : TBytes;
    FFile    : string;
    FWanted  : TFunc<string, Boolean>;
    FAbove   : TFunc<Integer, Boolean>; { a line: every caller of its routine rolls back }
    FFindings: TList<TLintFinding>;
    FWith    : TList<string>;
    FPosted  : TDictionary<string, Integer>;  { receiver -> routines that Post / Cancel it as a field / global (root not their own parameter or local) }
    FPostedAny: TDictionary<string, Integer>; { receiver -> routines that Post / Cancel it under any root (1.71 ON5FOLLOW) }
    FDecl    : TDictionary<string, Boolean>;  { parameters and locals of the routine being checked }
    /// <summary><!-- drag-lint:auto sum -->Counts, per receiver, the routines of the file
    /// that call Post / Cancel / ... on it (T04): FPosted only where the receiver's root names a
    /// field or global of that routine, FPostedAny for every routine.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Run (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.InSet, DRagLint.V151.DS.Support.RecvRoot, DRagLint.V151.DS.Support.TDsAnalysis.Collect, DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls, DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts, DRagLint.V151.DS.Support.TDsFacts.Create, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.TryGetValue (+11 more)</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 34 lines (full implementation)</para>
    /// <para>Reads: FDecl, FPostedAny, FPosted</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.InSet"/>
    /// <seealso cref="DRagLint.V151.DS.Support.RecvRoot"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Collect"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PreScanPosts(const N: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->Gathers the lower-cased names of the
    /// parameters and locals declared in one routine (not in nested routines).</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls, DRagLint.V151.DS.Support.TDsAnalysis.Norm, System.Generics.Collections.TDictionary.AddOrSetValue, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 25 lines (full implementation)</para>
    /// <para>Reads: FDecl</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectDecls(const N: TTSNode);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: '';
    /// TEncoding.UTF8.GetString(FSrc, S, E - S).</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Emit (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.EndsLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Norm (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: Integer, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartByte"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Txt(const N: TTSNode): string;
    /// <summary><!-- drag-lint:auto sum -->Lower-cased text without blanks, so `Q .
    /// FieldByName ('A')` and `q.fieldbyname('a')` compare equal.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AddArgs (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CallOf (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.EofReceiver (DRagLint.V151.DS.Support.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.Txt, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Txt"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Norm(const N: TTSNode): string;
    /// <returns><!-- drag-lint:auto -->string -- Observed: if FWith.Count &gt; 0 then
    /// FWith.Last.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.CallOf (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.EofReceiver (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Last</para>
    /// <para>Reads: FWith</para>
    /// <seealso cref="System.Generics.Collections.TList.Last"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function WithTop: string;
    /// <param name="ANode"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMessage"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckEdits (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckTransactions (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, DRagLint.V151.DS.Support.TDsAnalysis.Txt, Integer, System.Generics.Collections.TList.Add, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FFile, FFindings</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Txt"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartPoint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Emit(const ANode: TTSNode; const ARuleId, AMessage: string);
    /// <summary><!-- drag-lint:auto sum -->Fills AFacts with the calls, assignments and
    /// plain arguments under N. A nested routine is a scope of its own and is not
    /// entered; an anonymous method is part of the routine around it.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AFacts"><!-- drag-lint:auto type -->TDsFacts</param>
    /// <param name="ARoot"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.AddArgs, DRagLint.V151.DS.Support.TDsAnalysis.CallOf, DRagLint.V151.DS.Support.TDsAnalysis.Collect, DRagLint.V151.DS.Support.TDsAnalysis.Norm, DRagLint.V151.DS.Support.TDsAnalysis.WithTop, Integer, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Delete, TreeSitter.TTSNodeHelper.Child, TreeSitter.TTSNodeHelper.ChildByField/1 (+7 more)</para>
    /// <para>Complexity: 21 (cyclomatic, outer body), 60 lines (full implementation)</para>
    /// <para>Reads: FWith</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.WithTop"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Collect(const N: TTSNode; AFacts: TDsFacts; ARoot: Boolean);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ACall"><!-- drag-lint:auto type -->out TDsCall</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->Reads a call out of an exprCall, an exprDot used as a call, or
    /// (inside a with) a bare identifier.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.IsAdvanceStmt (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.DS.Support.TDsAnalysis.Norm, DRagLint.V151.DS.Support.TDsAnalysis.WithTop, Integer, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Mutates: ACall (out)</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.WithTop"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function CallOf(const N: TTSNode; out ACall: TDsCall): Boolean;
    /// <param name="AArgs"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AFacts"><!-- drag-lint:auto type -->TDsFacts</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.Collect (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.Norm, System.Generics.Collections.TDictionary.AddOrSetValue, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddArgs(const AArgs: TTSNode; AFacts: TDsFacts);
    /// <param name="ACall"><!-- drag-lint:auto type -->const TDsCall</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (ACall.Recv = ARecv) and
    /// InSet(ACall.Meth, ADVANCE_METHODS).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.HasAdvance (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.IsAdvanceStmt (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.InSet</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DS.Support.InSet"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsAdvance(const ACall: TDsCall; const ARecv: string): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->A statement that is exactly one advancing call
    /// on ARecv (Q.Next;).</summary>
    /// <param name="S"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (S.NodeType = 'statement')
    /// and (S.NamedChildCount = 1) and CallOf(S.NamedChild(0), Call) and IsAdvance(Call,
    /// ARecv).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.CallOf, DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsAdvanceStmt(const S: TTSNode; const ARecv: string): Boolean;
    /// <param name="AFacts"><!-- drag-lint:auto type -->const TDsFacts</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TList.TEnumerator.MoveNext"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasAdvance(const AFacts: TDsFacts; const ARecv: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->True when N itself ends the enclosing loop for
    /// good: raise, goto, asm, Exit, Halt, Abort, RunError, or a Break that belongs to
    /// this loop (AInner = 0).</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInner"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (T = 'raise') or (T = 'goto')
    /// or (T = 'asm'); StartsWithAny(W, ['exit', 'halt', 'abort', 'runerror']) or ((W =
    /// 'break') and (AInner = 0)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.HasLoopExit (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.StartsWithAny, DRagLint.V151.DS.Support.TDsAnalysis.Txt, System.SysUtils.LowerCase/1, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <seealso cref="DRagLint.V151.DS.Support.StartsWithAny"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Txt"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EndsLoop(const N: TTSNode; AInner: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->True when the code under N can leave the loop
    /// for good (see EndsLoop); nested routines and anonymous methods are not entered, a
    /// Break inside an inner loop only leaves that loop.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInner"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; EndsLoop(N, AInner);
    /// HasLoopExit(N.NamedChild(I), Inner).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.HasLoopExit (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.IsLoopNode, DRagLint.V151.DS.Support.TDsAnalysis.EndsLoop, DRagLint.V151.DS.Support.TDsAnalysis.HasLoopExit, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.IsLoopNode"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.EndsLoop"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasLoopExit(const N: TTSNode; AInner: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Recognises "not X.Eof" / "not X.Bof" (while)
    /// and "X.Eof" / "X.Bof" (until); ARecv is the dataset.</summary>
    /// <param name="ACond"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARepeat"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.Norm, DRagLint.V151.DS.Support.TDsAnalysis.WithTop, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 32 lines (full implementation)</para>
    /// <para>Mutates: ARecv (out)</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.WithTop"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EofReceiver(const ACond: TTSNode; ARepeat: Boolean; out ARecv: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Reports each Continue of this loop that runs
    /// before the loop's own advance statement and is not covered by a try/finally whose
    /// finally part advances.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAdvancePos"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACovered"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.IsLoopNode, DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues, DRagLint.V151.DS.Support.TDsAnalysis.Collect, DRagLint.V151.DS.Support.TDsAnalysis.Emit, DRagLint.V151.DS.Support.TDsAnalysis.HasAdvance, DRagLint.V151.DS.Support.TDsAnalysis.IsAdvanceStmt, DRagLint.V151.DS.Support.TDsAnalysis.Txt, DRagLint.V151.DS.Support.TDsFacts.Create, Integer, System.SysUtils.SameText/2 (+8 more)</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.IsLoopNode"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Collect"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Emit"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.HasAdvance"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.IsAdvanceStmt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckContinues(const N: TTSNode; const ARecv: string; AAdvancePos: Integer; ACovered: Boolean);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.Visit (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.CallOf, DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues, DRagLint.V151.DS.Support.TDsAnalysis.Collect, DRagLint.V151.DS.Support.TDsAnalysis.Emit, DRagLint.V151.DS.Support.TDsAnalysis.EofReceiver, DRagLint.V151.DS.Support.TDsAnalysis.HasAdvance, DRagLint.V151.DS.Support.TDsAnalysis.HasLoopExit, DRagLint.V151.DS.Support.TDsAnalysis.IsAdvance, DRagLint.V151.DS.Support.TDsFacts.Create, FWanted (+14 more)</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FWanted</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Collect"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Emit"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.EofReceiver"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AnalyzeLoop(const N: TTSNode);
    /// <param name="A"><!-- drag-lint:auto type -->const TDsAssign</param>
    /// <param name="ARecv"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: A.Lhs.StartsWith(ARecv + '.')
    /// or A.Lhs.StartsWith(ARecv + '['); A.Lhs.StartsWith('fieldbyname(') or
    /// A.Lhs.StartsWith('fields'). Since 1.71 also a persistent field of ARecv written
    /// through As&lt;Type&gt; / Value (frm.memftrsshift.asfloat for frm.memftrs).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.CheckEdits (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.IsPersistentFieldLhs, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.DS.Support.IsPersistentFieldLhs"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsFieldWrite(const A: TDsAssign; const ARecv: string): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->dataset-edit-without-post for one routine's
    /// facts.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->TDsFacts</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.InSet, DRagLint.V151.DS.Support.RecvRoot, DRagLint.V151.DS.Support.TDsAnalysis.Emit, DRagLint.V151.DS.Support.TDsAnalysis.IsFieldWrite, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TDictionary.TKeyCollection.GetEnumerator, System.Generics.Collections.TDictionary.TKeyEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TKeyEnumerator.MoveNext, System.Generics.Collections.TDictionary.TryGetValue (+6 more)</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 39 lines (full implementation)</para>
    /// <para>Reads: FDecl, FPosted, FPostedAny</para>
    /// <seealso cref="DRagLint.V151.DS.Support.InSet"/>
    /// <seealso cref="DRagLint.V151.DS.Support.RecvRoot"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Emit"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.IsFieldWrite"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckEdits(AFacts: TDsFacts);
    /// <summary><!-- drag-lint:auto sum -->transaction-without-rollback for one routine's
    /// facts: a start that is committed later, a try ... except at or after the start
    /// (the error is caught), and no Rollback on that connection anywhere.</summary>
    /// <param name="AFacts"><!-- drag-lint:auto type -->TDsFacts</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.InSet, DRagLint.V151.DS.Support.RelatedRecv, DRagLint.V151.DS.Support.TDsAnalysis.Emit, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Format/2</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.DS.Support.InSet"/>
    /// <seealso cref="DRagLint.V151.DS.Support.RelatedRecv"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Emit"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TList.GetEnumerator"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckTransactions(AFacts: TDsFacts);
    function JoinsOpenTransaction(const AStart: TTSNode): Boolean;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.Visit (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.CheckEdits, DRagLint.V151.DS.Support.TDsAnalysis.CheckTransactions, DRagLint.V151.DS.Support.TDsAnalysis.Collect, DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls, DRagLint.V151.DS.Support.TDsFacts.Create, FWanted, System.Generics.Collections.TDictionary.Clear, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Reads: FDecl, FWanted</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CheckEdits"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CheckTransactions"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Collect"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CollectDecls"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsFacts.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AnalyzeRoutine(const N: TTSNode);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.TDsAnalysis.Run (DRagLint.V151.DS.Support.pas), DRagLint.V151.DS.Support.TDsAnalysis.Visit (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop, DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine, DRagLint.V151.DS.Support.TDsAnalysis.Norm, DRagLint.V151.DS.Support.TDsAnalysis.Visit, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.Delete, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 36 lines (full implementation)</para>
    /// <para>Reads: FWith   Writes: FWith</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Norm"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Visit(const N: TTSNode);
  public
    /// <summary>Builds an analysis of one file.</summary>
    /// <param name="AFile">Path reported in the findings.</param>
    /// <param name="ASrc">The parsed source bytes (UTF-8) the tree was built from.</param>
    /// <param name="AWanted">Tells whether the run reports a rule id; a rule that is not wanted is not computed.</param>
    /// <param name="ARolledBackAbove">True for a line when every caller of its routine rolls back; nil = not known.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.DS.Support.DsCheckFile (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FFile, FSrc, FWanted, FFindings, FWith, FPosted, FPostedAny, FDecl</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AFile: string; const ASrc: TBytes; const AWanted: TFunc<string, Boolean>; const ARolledBackAbove: TFunc<Integer, Boolean>);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FPostedAny, FPosted, FDecl, FWith, FFindings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeRoutine"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CallOf"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.CheckContinues"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Walks the tree once and returns the findings of the three DS rules.</summary>
    /// <param name="ARoot">Root node of the file's tree.</param>
    /// <returns>The findings; empty when the file is clean.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V151.DS.Support.DsCheckFile (DRagLint.V151.DS.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts, DRagLint.V151.DS.Support.TDsAnalysis.Visit, FWanted, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: FFindings.ToArray</para>
    /// <para>Reads: FWanted, FFindings</para>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.PreScanPosts"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Visit"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AddArgs"/>
    /// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.AnalyzeLoop"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

/// <summary>Runs the DS rules on one file through the shared parse cache.</summary>
/// <param name="AFile">Absolute path of the .pas.</param>
/// <param name="AWanted">Which rule ids to compute.</param>
/// <param name="ARolledBackAbove">True for a line when every caller of its routine rolls back; nil = not known.</param>
/// <returns>The findings; nil when the file cannot be parsed.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V151.DS.TV151DSRules.CheckFile (DRagLint.V151.DS.pas)</para>
/// <para>Calls: DRagLint.Diagnostics.ParseCache.TAstParseCache.Get, DRagLint.V151.DS.Support.TDsAnalysis.Create, DRagLint.V151.DS.Support.TDsAnalysis.Run, TreeSitter.TTSTree.RootNode</para>
/// <para>Returns: nil; Run.Run(PF.Tree.RootNode)</para>
/// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
/// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Create"/>
/// <seealso cref="DRagLint.V151.DS.Support.TDsAnalysis.Run"/>
/// <seealso cref="TreeSitter.TTSTree.RootNode"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DsCheckFile(const AFile: string; const AWanted: TFunc<string, Boolean>; const ARolledBackAbove: TFunc<Integer, Boolean>): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Diagnostics.ParseCache
  ;

const
  RULE_EDIT  = 'dataset-edit-without-post';
  RULE_LOOP  = 'loop-condition-invariant';
  RULE_TRANS = 'transaction-without-rollback';
  SELF_PREFIX = 'self.';

  /// Methods that leave the edit state or save it: Post, Cancel, and the moves that post on their own.
  FINISH_METHODS: array[0..8] of string = (
    'post', 'cancel', 'checkbrowsemode', 'next', 'prior', 'first', 'last', 'locate', 'applyupdates');
  /// Methods that move the cursor of a dataset, so a loop over it ends.
  ADVANCE_METHODS: array[0..23] of string = (
    { 2.8: the reads of a stream reader, a recordset and an enumerator with an Eof }
    'movenext', 'skip', 'read', 'readline', 'readln',
    { 2.10: the next record or line of a client library, the next token taken out of a list }
    'getnextrecord', 'getnextline', 'getnext', 'extract',
    'next', 'prior', 'first', 'last', 'delete', 'moveby', 'findnext', 'findprior', 'findfirst',
    'findlast', 'locate', 'close', 'gotobookmark', 'setrecno', 'refresh');
  START_METHODS: array[0..1] of string = ('starttransaction', 'begintrans');
  COMMIT_METHODS: array[0..2] of string = ('commit', 'committrans', 'commitretaining');
  ROLLBACK_METHODS: array[0..2] of string = ('rollback', 'rollbacktrans', 'rollbackretaining');

function InSet(const AValue: string; const ASet: array of string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in ASet do
    if AValue = S then Exit(True);
end;

{ True when AValue starts with one of the words. }
function StartsWithAny(const AValue: string; const AWords: array of string): Boolean;
var
  S: string;
begin
  Result:= False;
  for S in AWords do
    if AValue.StartsWith(S) then Exit(True);
end;

{ A loop statement node type. }
function IsLoopNode(const AType: string): Boolean;
begin
  Result:= (AType = 'while') or (AType = 'repeat') or (AType = 'for') or (AType = 'foreach');
end;

{ Two receivers name the same connection when they are equal or one is a part of the other
  (Conn and Conn.Transaction). A leading Self. does not matter. }
function RelatedRecv(const A, B: string): Boolean;
var
  X, Y: string;
begin
  X:= A;
  Y:= B;
  if X.StartsWith(SELF_PREFIX) then X:= Copy(X, Length(SELF_PREFIX) + 1, MaxInt);
  if Y.StartsWith(SELF_PREFIX) then Y:= Copy(Y, Length(SELF_PREFIX) + 1, MaxInt);
  Result:= (X = Y) or X.StartsWith(Y + '.') or Y.StartsWith(X + '.');
end;

{ True when every character of AText is a lower-cased identifier character (and there is one). }
function IsIdentText(const AText: string): Boolean;
var
  C: Char;
begin
  Result:= AText <> '';
  for C in AText do
    if not IsNameChar(C) then Exit(False);
end;

{ 1.71 ON5EDIT: ALhs writes a persistent field of the dataset ARecv. The designer names such a
  field <dataset><Field> (MemFtrs -> MemFtrsShift), so `frm.memftrsshift.asfloat` is a field of
  `frm.memftrs`. Only a write through As<Type> or Value counts; `qcount.caption` does not. }
function IsPersistentFieldLhs(const ALhs, ARecv: string): Boolean;
var
  Rest : string;
  Dot  : Integer;
  Prop : string;
begin
  Result:= False;
  if (ARecv = '') or (not ALhs.StartsWith(ARecv)) then Exit;
  Rest:= Copy(ALhs, Length(ARecv) + 1, MaxInt);
  Dot := Pos('.', Rest);
  if (Dot <= 1) or (not IsIdentText(Copy(Rest, 1, Dot - 1))) then Exit;
  Prop:= Copy(Rest, Dot + 1, MaxInt);
  Result:= IsIdentText(Prop) and ((Prop = 'value') or (Prop.StartsWith('as') and (Length(Prop) > Length('as'))));
end;

{ 1.71 ON5FOLLOW: the first name of a normalised receiver, without a leading Self.
  (`pfrm.memout` -> `pfrm`, `self.q` -> `q`, `dm.tbl[0]` -> `dm`). }
function RecvRoot(const ARecv: string): string;
var
  I: Integer;
begin
  Result:= ARecv;
  if Result.StartsWith(SELF_PREFIX) then Result:= Copy(Result, Length(SELF_PREFIX) + 1, MaxInt);
  for I:= 1 to Length(Result) do
    if CharInSet(Result[I], ['.', '[', '(', '^']) then Exit(Copy(Result, 1, I - 1));
end;

{ TDsFacts }

constructor TDsFacts.Create;
begin
  inherited Create;
  FCalls  := TList<TDsCall>.Create;
  FAssigns:= TList<TDsAssign>.Create;
  FArgs   := TDictionary<string, Boolean>.Create;
  FTries  := TList<TDsTry>.Create;
end;

destructor TDsFacts.Destroy;
begin
  FTries.Free;
  FArgs.Free;
  FAssigns.Free;
  FCalls.Free;
  inherited Destroy;
end;

{ TDsAnalysis }

constructor TDsAnalysis.Create(const AFile: string; const ASrc: TBytes; const AWanted: TFunc<string, Boolean>; const ARolledBackAbove: TFunc<Integer, Boolean>);
begin
  inherited Create;
  FFile    := AFile;
  FSrc     := ASrc;
  FWanted  := AWanted;
  FAbove   := ARolledBackAbove;
  FFindings:= TList<TLintFinding>.Create;
  FWith    := TList<string>.Create;
  FPosted  := TDictionary<string, Integer>.Create;
  FPostedAny:= TDictionary<string, Integer>.Create;
  FDecl    := TDictionary<string, Boolean>.Create;
end;

destructor TDsAnalysis.Destroy;
begin
  FPostedAny.Free;
  FPosted.Free;
  FDecl.Free;
  FWith.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TDsAnalysis.Txt(const N: TTSNode): string;
var
  S, E: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  E:= Integer(N.EndByte);
  if (E <= S) or (S < 0) or (E > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, S, E - S);
end;

{ Lower-cased text without blanks, so `Q . FieldByName ('A')` and `q.fieldbyname('a')` compare equal. }
function TDsAnalysis.Norm(const N: TTSNode): string;
var
  C : Char;
  SB: TStringBuilder;
begin
  SB:= TStringBuilder.Create;
  try
    for C in LowerCase(Txt(N)) do
      if not CharInSet(C, [' ', #9, #10, #13]) then SB.Append(C);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function TDsAnalysis.WithTop: string;
begin
  Result:= if FWith.Count > 0 then FWith.Last else '';
end;

procedure TDsAnalysis.Emit(const ANode: TTSNode; const ARuleId, AMessage: string);
var
  P: TTSPoint;
  F: TLintFinding;
begin
  P:= ANode.StartPoint;
  F:= Default(TLintFinding);
  F.RuleId   := ARuleId;
  F.Severity := 'warning';
  F.Message  := AMessage;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine  := F.StartLine;
  F.EndCol   := F.StartCol + Length(Trim(Txt(ANode)));
  FFindings.Add(F);
end;

{ Reads a call out of an exprCall, an exprDot used as a call, or (inside a with) a bare identifier. }
function TDsAnalysis.CallOf(const N: TTSNode; out ACall: TDsCall): Boolean;
var
  Ent, Args, Par: TTSNode;
begin
  Result:= False;
  ACall:= Default(TDsCall);
  ACall.Node:= N;
  ACall.Pos := Integer(N.StartByte);
  if N.NodeType = 'exprCall' then
  begin
    Ent := N.ChildByField('entity');
    Args:= N.ChildByField('args');
    ACall.HasArgs:= (not Args.IsNull) and (Args.NamedChildCount > 0);
  end
  else
    Ent:= N;
  if Ent.IsNull then Exit;
  if Ent.NodeType = 'exprDot' then
  begin
    if Ent.ChildByField('rhs').NodeType <> 'identifier' then Exit;
    ACall.Recv:= Norm(Ent.ChildByField('lhs'));
    ACall.Meth:= Norm(Ent.ChildByField('rhs'));
  end
  else if (Ent.NodeType = 'identifier') and (WithTop <> '') then
  begin
    ACall.Recv:= WithTop;
    ACall.Meth:= Norm(Ent);
  end
  else
    Exit;
  Par:= N.Parent;
  ACall.IsStmt:= (not Par.IsNull) and (Par.NodeType = 'statement');
  Result:= True;
end;

procedure TDsAnalysis.AddArgs(const AArgs: TTSNode; AFacts: TDsFacts);
var
  I: Integer;
  A: TTSNode;
begin
  if AArgs.IsNull then Exit;
  for I:= 0 to AArgs.NamedChildCount - 1 do
  begin
    A:= AArgs.NamedChild(I);
    if (A.NodeType = 'identifier') or (A.NodeType = 'exprDot') then AFacts.Args.AddOrSetValue(Norm(A), True);
  end;
end;

{ Fills AFacts with the calls, assignments and plain arguments under N. A nested routine is a
  scope of its own and is not entered; an anonymous method is part of the routine around it. }
procedure TDsAnalysis.Collect(const N: TTSNode; AFacts: TDsFacts; ARoot: Boolean);
var
  I    : Integer;
  T    : string;
  Call : TDsCall;
  Asg  : TDsAssign;
  Ent  : TTSNode;
  Pushed: Boolean;
  Tr   : TDsTry;
begin
  if N.IsNull then Exit;
  T:= N.NodeType;
  if (T = 'defProc') and (not ARoot) then Exit;
  if T = 'assignment' then
  begin
    Asg.Lhs    := Norm(N.ChildByField('lhs'));
    Asg.WithTop:= WithTop;
    Asg.Pos    := Integer(N.StartByte);
    AFacts.Assigns.Add(Asg);
  end
  else if (T = 'exprCall') or (T = 'exprDot') or ((T = 'identifier') and (WithTop <> '')) then
  begin
    if CallOf(N, Call) then AFacts.Calls.Add(Call);
    if T = 'exprCall' then
    begin
      AddArgs(N.ChildByField('args'), AFacts);
      Ent:= N.ChildByField('entity');
      if (not Ent.IsNull) and (Ent.NodeType = 'exprDot') then
        Collect(Ent.ChildByField('lhs'), AFacts, False);
      Collect(N.ChildByField('args'), AFacts, False);
      Exit;
    end;
    if T = 'exprDot' then
    begin
      Collect(N.ChildByField('lhs'), AFacts, False);
      Exit;
    end;
    Exit;
  end;
  Pushed:= False;
  if T = 'with' then
  begin
    Ent:= N.ChildByField('entity');
    FWith.Add(if Ent.IsNull then '' else Norm(Ent));
    Pushed:= True;
  end
  else if T = 'try' then
    for I:= 0 to N.ChildCount - 1 do
      if N.Child(I).NodeType = 'kExcept' then
      begin
        Tr.First:= Integer(N.StartByte);
        Tr.Last := Integer(N.EndByte);
        AFacts.Tries.Add(Tr);
        Break;
      end;
  try
    for I:= 0 to N.NamedChildCount - 1 do Collect(N.NamedChild(I), AFacts, False);
  finally
    if Pushed then FWith.Delete(FWith.Count - 1);
  end;
end;

class function TDsAnalysis.IsAdvance(const ACall: TDsCall; const ARecv: string): Boolean;
begin
  Result:= (ACall.Recv = ARecv) and InSet(ACall.Meth, ADVANCE_METHODS);
end;

{ A statement that is exactly one advancing call on ARecv (Q.Next;). }
function TDsAnalysis.IsAdvanceStmt(const S: TTSNode; const ARecv: string): Boolean;
var
  Call: TDsCall;
begin
  Result:= (S.NodeType = 'statement') and (S.NamedChildCount = 1) and CallOf(S.NamedChild(0), Call) and IsAdvance(Call, ARecv);
end;

function TDsAnalysis.HasAdvance(const AFacts: TDsFacts; const ARecv: string): Boolean;
var
  C: TDsCall;
  A: TDsAssign;
begin
  Result:= False;
  for C in AFacts.Calls do
    if IsAdvance(C, ARecv) then Exit(True);
  for A in AFacts.Assigns do
    if A.Lhs.StartsWith(ARecv + '.') then Exit(True);
end;

{ True when N itself ends the enclosing loop for good: raise, goto, asm, Exit, Halt, Abort,
  RunError, or a Break that belongs to this loop (AInner = 0). }
function TDsAnalysis.EndsLoop(const N: TTSNode; AInner: Integer): Boolean;
var
  T, W: string;
begin
  T:= N.NodeType;
  Result:= (T = 'raise') or (T = 'goto') or (T = 'asm');
  if (not Result) and (T = 'statement') and (N.NamedChildCount = 1) then
  begin
    W:= LowerCase(Trim(Txt(N.NamedChild(0))));
    Result:= StartsWithAny(W, ['exit', 'halt', 'abort', 'runerror']) or ((W = 'break') and (AInner = 0));
  end;
end;

{ True when the code under N can leave the loop for good (see EndsLoop); nested routines and
  anonymous methods are not entered, a Break inside an inner loop only leaves that loop. }
function TDsAnalysis.HasLoopExit(const N: TTSNode; AInner: Integer): Boolean;
var
  I    : Integer;
  T    : string;
  Inner: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  T:= N.NodeType;
  if (T = 'defProc') or (T = 'lambda') then Exit;
  Result:= EndsLoop(N, AInner);
  Inner:= AInner;
  if IsLoopNode(T) then Inc(Inner);
  I:= 0;
  while (not Result) and (I < N.NamedChildCount) do
  begin
    Result:= HasLoopExit(N.NamedChild(I), Inner);
    Inc(I);
  end;
end;

{ Recognises "not X.Eof" / "not X.Bof" (while) and "X.Eof" / "X.Bof" (until); ARecv is the dataset. }
function TDsAnalysis.EofReceiver(const ACond: TTSNode; ARepeat: Boolean; out ARecv: string): Boolean;
var
  C, D: TTSNode;
  M   : string;
begin
  Result:= False;
  ARecv:= '';
  C:= ACond;
  while (not C.IsNull) and (C.NodeType = 'exprParens') and (C.NamedChildCount = 1) do C:= C.NamedChild(0);
  if C.IsNull then Exit;
  if not ARepeat then
  begin
    if (C.NodeType <> 'exprUnary') or (C.ChildByField('operator').NodeType <> 'kNot') then Exit;
    C:= C.ChildByField('operand');
    while (not C.IsNull) and (C.NodeType = 'exprParens') and (C.NamedChildCount = 1) do C:= C.NamedChild(0);
    if C.IsNull then Exit;
  end;
  D:= C;
  if D.NodeType = 'exprDot' then
  begin
    M:= Norm(D.ChildByField('rhs'));
    if (M <> 'eof') and (M <> 'bof') then Exit;
    ARecv:= Norm(D.ChildByField('lhs'));
    Result:= True;
  end
  else if (D.NodeType = 'identifier') and (WithTop <> '') then
  begin
    M:= Norm(D);
    if (M <> 'eof') and (M <> 'bof') then Exit;
    ARecv:= WithTop;
    Result:= True;
  end;
end;

{ Reports each Continue of this loop that runs before the loop's own advance statement and is not
  covered by a try/finally whose finally part advances. }
procedure TDsAnalysis.CheckContinues(const N: TTSNode; const ARecv: string; AAdvancePos: Integer; ACovered: Boolean);
var
  I      : Integer;
  T      : string;
  Covered: Boolean;
  Fin    : TDsFacts;
  K, F   : TTSNode;
  InFin  : Boolean;
begin
  if N.IsNull then Exit;
  T:= N.NodeType;
  if (T = 'defProc') or (T = 'lambda') or IsLoopNode(T) then Exit;
  if (T = 'statement') and (N.NamedChildCount = 1) and (SameText(Trim(Txt(N.NamedChild(0))), 'continue')) then
  begin
    if (not ACovered) and (Integer(N.StartByte) < AAdvancePos) then
      Emit(N, RULE_LOOP, 'Continue skips the Next at the end of this dataset loop -- the same record is read again and the loop never ends');
    Exit;
  end;
  Covered:= ACovered;
  if T = 'try' then
  begin
    InFin:= False;
    for I:= 0 to N.ChildCount - 1 do
    begin
      K:= N.Child(I);
      if K.NodeType = 'kFinally' then InFin:= True
      else if InFin and (K.NodeType = 'statements') then
      begin
        F:= K;
        Fin:= TDsFacts.Create;
        try
          Collect(F, Fin, False);
          if HasAdvance(Fin, ARecv) then Covered:= True;
        finally
          Fin.Free;
        end;
      end;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    CheckContinues(N.NamedChild(I), ARecv, AAdvancePos, Covered);
    if (not Covered) and IsAdvanceStmt(N.NamedChild(I), ARecv) then Covered:= True;
  end;
end;

procedure TDsAnalysis.AnalyzeLoop(const N: TTSNode);
var
  Recv    : string;
  Body    : TTSNode;
  Facts   : TDsFacts;
  I       : Integer;
  S       : TTSNode;
  Call    : TDsCall;
  AdvPos  : Integer;
  Items   : TList<TTSNode>;
begin
  if not FWanted(RULE_LOOP) then Exit;
  Body:= N.ChildByField('body');
  if Body.IsNull then Exit;
  if not EofReceiver(N.ChildByField('condition'), N.NodeType = 'repeat', Recv) then Exit;
  Facts:= TDsFacts.Create;
  Items:= TList<TTSNode>.Create;
  try
    Collect(Body, Facts, False);
    if Facts.Args.ContainsKey(Recv) or (Recv = '') then Exit;
    if not HasAdvance(Facts, Recv) then
    begin
      if not HasLoopExit(Body, 0) then
        Emit(N, RULE_LOOP, Format('Dataset loop never moves "%s" on (no Next, Delete or other cursor move in the body) -- it reads the same record forever', [Recv]));
      Exit;
    end;
    { the first statement of the loop body that advances }
    if Body.NodeType = 'block' then
      for I:= 0 to Body.NamedChildCount - 1 do Items.Add(Body.NamedChild(I))
    else
      Items.Add(Body);
    AdvPos:= -1;
    for S in Items do
      if (S.NodeType = 'statement') and (S.NamedChildCount = 1) and CallOf(S.NamedChild(0), Call)
         and IsAdvance(Call, Recv) then
      begin
        AdvPos:= Integer(S.StartByte);
        Break;
      end;
    if AdvPos >= 0 then CheckContinues(Body, Recv, AdvPos, False);
  finally
    Items.Free;
    Facts.Free;
  end;
end;

{ True when assignment A writes a field of the dataset ARecv: Q.FieldByName(..).AsX := .., Q.Fields[..] := ..,
  Q['F'] := .., or the same without the receiver inside "with Q do". }
class function TDsAnalysis.IsFieldWrite(const A: TDsAssign; const ARecv: string): Boolean;
begin
  Result:= A.Lhs.StartsWith(ARecv + '.') or A.Lhs.StartsWith(ARecv + '[') or IsPersistentFieldLhs(A.Lhs, ARecv);
  if (not Result) and (A.WithTop = ARecv) then
    Result:= A.Lhs.StartsWith('fieldbyname(') or A.Lhs.StartsWith('fields');
end;

{ dataset-edit-without-post for one routine's facts. }
procedure TDsAnalysis.CheckEdits(AFacts: TDsFacts);
var
  C, F : TDsCall;
  A    : TDsAssign;
  Done : Boolean;
  Wrote: Boolean;
  Own  : Boolean;
  Cnt  : Integer;
  Local: Boolean;
  Arg  : string;
begin
  for C in AFacts.Calls do
  begin
    if (not C.IsStmt) or C.HasArgs or (C.Recv = '') then Continue;
    if not ((C.Meth = 'edit') or (C.Meth = 'append') or (C.Meth = 'insert')) then Continue;
    if C.Recv.EndsWith('datalink') then Continue; { 2.12: a data-aware control opens the record, the user posts it }
    Wrote:= False;
    for A in AFacts.Assigns do
      if (A.Pos > C.Pos) and IsFieldWrite(A, C.Recv) then Wrote:= True;
    if not Wrote then Continue;
    Done:= AFacts.Args.ContainsKey(C.Recv);
    Own:= False;
    for F in AFacts.Calls do
    begin
      if (F.Pos > C.Pos) and (F.Recv = C.Recv) and InSet(F.Meth, FINISH_METHODS) then Done:= True;
      if (F.Recv = C.Recv) and InSet(F.Meth, FINISH_METHODS) then Own:= True;
    end;
    { T04: a change handler may leave the edit open for a Post / Cancel in another routine of the unit --\r\n      only for a name that denotes the same object there (field / global), never this routine's own parameter or local }
    { 1.71 ON5FOLLOW: judged by the receiver's ROOT -- `pfrm.memout` under a parameter pFrm is not
      the `pfrm.memout` of another routine's parameter; such a Post counts only when this routine
      hands the dataset's owner (pFrm) on to a routine }
    Local:= FDecl.ContainsKey(RecvRoot(C.Recv));
    if (not Done) and (not Local) and FPosted.TryGetValue(C.Recv, Cnt) and (Cnt - Ord(Own) > 0) then Done:= True;
    if (not Done) and Local and FPostedAny.TryGetValue(C.Recv, Cnt) and (Cnt - Ord(Own) > 0) then
      for Arg in AFacts.Args.Keys do
        if C.Recv.StartsWith(Arg + '.') then Done:= True;
    if not Done then
      Emit(C.Node, RULE_EDIT, Format('%s.%s starts a record change that is never posted: the routine writes fields but calls neither Post nor Cancel on "%s"', [C.Recv, C.Meth, C.Recv]));
  end;
end;

{ 2.18: `if not Conn.InTransaction then Conn.StartTransaction`: the routine works in the transaction of its caller when there is one. }
function TDsAnalysis.JoinsOpenTransaction(const AStart: TTSNode): Boolean;
begin
  Result:= False;
  var Asks: TRegEx:= TRegEx.Create('^\(?\s*not\b[^;]*\bintransaction\b', [roIgnoreCase]);
  var Up: TTSNode:= AStart.Parent;
  while not Up.IsNull and (Up.NodeType <> 'defProc') do
  begin
    if (Up.NodeType = 'if') and Asks.IsMatch(Txt(Up.ChildByField('condition'))) then Exit(True);
    Up:= Up.Parent;
  end;
end;

{ transaction-without-rollback for one routine's facts: a start that is committed later, a try ... except
  at or after the start (the error is caught), and no Rollback on that connection anywhere. }
procedure TDsAnalysis.CheckTransactions(AFacts: TDsFacts);
var
  C, Co, R: TDsCall;
  Tr      : TDsTry;
  Done    : Boolean;
  Wrote   : Boolean;
  Handled : Boolean;
begin
  for C in AFacts.Calls do
  begin
    if (not C.IsStmt) or (not InSet(C.Meth, START_METHODS)) then Continue;
    Done   := AFacts.Args.ContainsKey(C.Recv);
    Wrote  := False;
    Handled:= False;
    for Co in AFacts.Calls do
      if (Co.Pos > C.Pos) and InSet(Co.Meth, COMMIT_METHODS) and RelatedRecv(Co.Recv, C.Recv) then Wrote:= True;
    for Tr in AFacts.Tries do
      if Tr.Last > C.Pos then Handled:= True;
    if (not Wrote) or (not Handled) then Continue;
    for R in AFacts.Calls do
      if InSet(R.Meth, ROLLBACK_METHODS) and RelatedRecv(R.Recv, C.Recv) then Done:= True;
    if not Done and Assigned(FAbove) and JoinsOpenTransaction(C.Node) then Done:= FAbove(Integer(C.Node.StartPoint.Row) + 1);
    if not Done then
      Emit(C.Node, RULE_TRANS, Format('Transaction started with %s.%s is committed but never rolled back -- an exception leaves it open; call Rollback in an except or finally part', [C.Recv, C.Meth]));
  end;
end;

{ Gathers the lower-cased names of the parameters and locals declared in one routine (not in nested routines). }
procedure TDsAnalysis.CollectDecls(const N: TTSNode);
var
  I, J: Integer;
  Ch  : TTSNode;
  Lim : Cardinal;
  Typ : TTSNode;
begin
  if N.IsNull then Exit;
  if (N.NodeType = 'declVar') or (N.NodeType = 'declArg') then
  begin
    Typ:= N.ChildByField('type');
    Lim:= if Typ.IsNull then High(Cardinal) else Typ.StartByte;
    for J:= 0 to N.NamedChildCount - 1 do
    begin
      Ch:= N.NamedChild(J);
      if (Ch.NodeType = 'identifier') and (Ch.StartByte < Lim) then FDecl.AddOrSetValue(Norm(Ch), True);
    end;
    Exit;
  end;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    Ch:= N.NamedChild(I);
    if (Ch.NodeType = 'block') or (Ch.NodeType = 'defProc') then Continue;
    CollectDecls(Ch);
  end;
end;

procedure TDsAnalysis.AnalyzeRoutine(const N: TTSNode);
var
  Facts: TDsFacts;
begin
  Facts:= TDsFacts.Create;
  FDecl.Clear;
  CollectDecls(N);
  try
    Collect(N.ChildByField('body'), Facts, False);
    if FWanted(RULE_EDIT) then CheckEdits(Facts);
    if FWanted(RULE_TRANS) then CheckTransactions(Facts);
  finally
    Facts.Free;
  end;
end;

procedure TDsAnalysis.Visit(const N: TTSNode);
var
  I      : Integer;
  T      : string;
  Saved  : TList<string>;
  Pushed : Boolean;
  Ent    : TTSNode;
begin
  if N.IsNull then Exit;
  T:= N.NodeType;
  Saved := nil;
  Pushed:= False;
  if T = 'defProc' then
  begin
    Saved := FWith;
    FWith := TList<string>.Create;
    AnalyzeRoutine(N);
  end
  else if (T = 'while') or (T = 'repeat') then
    AnalyzeLoop(N)
  else if T = 'with' then
  begin
    Ent:= N.ChildByField('entity');
    FWith.Add(if Ent.IsNull then '' else Norm(Ent));
    Pushed:= True;
  end;
  try
    for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
  finally
    if Pushed then FWith.Delete(FWith.Count - 1);
    if Saved <> nil then
    begin
      FWith.Free;
      FWith:= Saved;
    end;
  end;
end;

{ Counts, per receiver, the routines of the file that call Post / Cancel / ... on it (T04): FPosted only where the receiver's root names a field or global of that routine, FPostedAny for every routine. }
procedure TDsAnalysis.PreScanPosts(const N: TTSNode);
var
  I    : Integer;
  Facts: TDsFacts;
  C    : TDsCall;
  Seen : TList<string>;
  Cnt  : Integer;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then
  begin
    Facts:= TDsFacts.Create;
    Seen := TList<string>.Create;
    try
      FDecl.Clear;
      CollectDecls(N);
      Collect(N.ChildByField('body'), Facts, False);
      for C in Facts.Calls do
        if (C.Recv <> '') and InSet(C.Meth, FINISH_METHODS) and (not Seen.Contains(C.Recv)) then
        begin
          Seen.Add(C.Recv);
          if not FPostedAny.TryGetValue(C.Recv, Cnt) then Cnt:= 0;
          FPostedAny.AddOrSetValue(C.Recv, Cnt + 1);
          { 1.71 ON5FOLLOW: a Post on this routine's own parameter / local is another object }
          if FDecl.ContainsKey(RecvRoot(C.Recv)) then Continue;
          if not FPosted.TryGetValue(C.Recv, Cnt) then Cnt:= 0;
          FPosted.AddOrSetValue(C.Recv, Cnt + 1);
        end;
    finally
      Seen.Free;
      Facts.Free;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do PreScanPosts(N.NamedChild(I));
end;

function TDsAnalysis.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  if FWanted(RULE_EDIT) then PreScanPosts(ARoot);
  Visit(ARoot);
  Result:= FFindings.ToArray;
end;

function DsCheckFile(const AFile: string; const AWanted: TFunc<string, Boolean>; const ARolledBackAbove: TFunc<Integer, Boolean>): TArray<TLintFinding>;
var
  PF : TParsedFile;
  Run: TDsAnalysis;
begin
  Result:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Run:= TDsAnalysis.Create(AFile, PF.Src, AWanted, ARolledBackAbove);
  try
    Result:= Run.Run(PF.Tree.RootNode);
  finally
    Run.Free;
  end;
end;

end.
