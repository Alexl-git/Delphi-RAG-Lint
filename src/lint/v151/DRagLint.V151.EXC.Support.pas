unit DRagLint.V151.EXC.Support;

{ Wave v151 lane EXC -- the AST walker behind DRagLint.V151.EXC (private to the lane).
  Rules emitted: except-handler-order, exception-freed, inherited-order,
  inherited-wrong-method, message-handler-without-inherited, inherited-without-ancestor,
  override-only-inherited, destroy-called-directly, missing-inherited-call.
  Pure AST over the shared parse cache; the symbol stores are consulted only for
  ancestors that are not declared in the file, and every question the stores cannot
  answer completely is answered "unknown" (no finding): absence over wrong. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Directive and position facts of one method declared in a class body of the file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcClassInfo.Create (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcRun.AncestorMember (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ProcInfo (DRagLint.V151.EXC.Support.pas) (+8 more)</para>
  /// <para>Used in units: DRagLint.V151.EXC.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExcMethodInfo = record
    Name       : string;          // lower case, no generics
    IsOverride : Boolean;
    IsReintro  : Boolean;
    IsMessage  : Boolean;
    IsVirtual  : Boolean;         // virtual, dynamic or abstract
    IsOverload : Boolean;
    IsCtorDtor : Boolean;
    IsConstructor: Boolean;       // an instance constructor with a body
    IsDestructor : Boolean;       // an instance destructor with a body
    IsClassProc: Boolean;
    Ambiguous  : Boolean;         // two declarations of the name in one class
    MessageId  : string;          // lower case identifier after `message`
    Vis        : string;          // 'private' | 'protected' | 'public' | 'published'
    ArgNames   : TArray<string>;  // lower case parameter names in order
  end;

  /// <summary>Per-class facts of the file: heritage list and declared methods.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.Create (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcRun.ExcIsA (DRagLint.V151.EXC.Support.pas) ?, DRagLint.V151.EXC.Support.TExcRun.ProcInfo (DRagLint.V151.EXC.Support.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.V151.EXC.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExcClassInfo = class
  public
    Parents: TArray<string>;      // lower case, last segment, no generics  // dl:ok public-field@2d0d -- REVIEWED 2026-11-14 v151 INT: plain data holder owned by one scan
    Methods: TDictionary<string, TExcMethodInfo>;  // dl:ok public-field@955a -- REVIEWED 2026-11-14 v151 INT: plain data holder owned by one scan
    /// <summary><!-- drag-lint:auto sum -->TExcClassInfo</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: Methods</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcClassInfo.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: Methods</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcClassInfo.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
  end;

  /// <summary>One run of the lane over one parsed file.</summary>
  /// <remarks>
  /// Create, Run once, Free. Not thread-safe; the owner is the checker in DRagLint.V151.EXC.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas)</para>
  /// <para>Used in units: DRagLint.V151.EXC, DRagLint.V156.TAINTEXC</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TExcRun = class  // dl:ok high-response@f6cf -- REVIEWED 2026-11-14 v151 INT: one scanner class holding the per-rule checks of one lane; a split is beyond 1.51
  strict private
    FFile    : string;
    FSrc     : TBytes;
    FStore   : ISymbolStore;
    FLib     : ISymbolStore;
    FFileId  : Int64;
    FTexts   : TDictionary<string, string>; { path -> text, see UnitText }
    FFindings: TList<TLintFinding>;
    FClasses : TObjectDictionary<string, TExcClassInfo>;
    FWants   : TFunc<string, Boolean>;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: '';
    /// TEncoding.UTF8.GetString(FSrc, S, L).</returns>
    /// <exception cref="EEncodingError"><!-- drag-lint:auto exc -->via System.SysUtils.TEncoding.GetString</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckMissingInherited (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckTry (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckWrongMethod (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember (DRagLint.V151.EXC.Support.pas) (+5 more)</para>
    /// <para>Calls: Integer, System.SysUtils.TEncoding.GetString/3, System.SysUtils.TEncoding.GetUTF8, TreeSitter.TTSNodeHelper.EndByte, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="System.SysUtils.TEncoding.GetString"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndByte"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartByte"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NodeStr(const N: TTSNode): string;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// LowerCase(StringReplace(Trim(NodeStr(N)), ' ', '', [rfReplaceAll])).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CollectClasses (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsResultAssign (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.InheritedResult (DRagLint.V151.EXC.Support.pas) (+6 more)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.NodeStr, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace, System.SysUtils.Trim</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LowerText(const N: TTSNode): string;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ARule"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMsg"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASev"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckMissingInherited (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckNoAncestor (DRagLint.V151.EXC.Support.pas) (+4 more)</para>
    /// <para>Calls: Default, DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol, FWants, Integer, System.Generics.Collections.TList.Add, TreeSitter.TTSNodeHelper.EndPoint, TreeSitter.TTSNodeHelper.StartPoint</para>
    /// <para>Reads: FWants, FFile, FFindings</para>
    /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.CharCol"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.EndPoint"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.StartPoint"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckTry (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CollectClasses (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.DtorOfThread (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ProcOwner (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function StripGeneric(const S: string): string; static;
    /// <param name="S"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if P &gt; 0 then Copy(S, P +
    /// 1, MaxInt).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CollectClasses (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.DtorOfThread (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ProcOwner (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, System.SysUtils.LastDelimiter</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LastSegment(const S: string): string; static;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AKinds"><!-- drag-lint:auto type -->const array of string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.IsDtorProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: System.StrUtils.MatchStr, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean; static;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AList"><!-- drag-lint:auto type -->TList&lt;TPair&lt;TTSNode, string&gt;&gt;</param>
    /// <param name="AVis"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.GatherMembers (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.GatherMembers, System.Generics.Collections.TList.Add, System.Generics.Collections.TPair.Create, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TPair.Create"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure GatherMembers(const N: TTSNode; AList: TList<TPair<TTSNode, string>>; const AVis: string);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClasses (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.Run (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.EXC.Support.TExcRun.CollectClass, DRagLint.V151.EXC.Support.TExcRun.CollectClasses, DRagLint.V151.EXC.Support.TExcRun.LastSegment, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.StripGeneric, System.Generics.Collections.TDictionary.ContainsKey, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 24 lines (full implementation)</para>
    /// <para>Reads: FClasses</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CollectClass"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LastSegment"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StripGeneric"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectClasses(const N: TTSNode);
    /// <param name="ACls"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClasses (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.EXC.Support.TExcClassInfo.Create, DRagLint.V151.EXC.Support.TExcRun.GatherMembers, DRagLint.V151.EXC.Support.TExcRun.HasKeyword, DRagLint.V151.EXC.Support.TExcRun.LastSegment, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.MethodArgs, DRagLint.V151.EXC.Support.TExcRun.StripGeneric, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.AddOrSetValue (+10 more)</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 56 lines (full implementation)</para>
    /// <para>Reads: FClasses</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcClassInfo.Create"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.GatherMembers"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.HasKeyword"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LastSegment"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectClass(const ACls: TTSNode; const AName: string);
    /// <param name="AHdr"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CollectClass (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.LowerText, Integer, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MethodArgs(const AHdr: TTSNode): TArray<string>;
    /// <summary><!-- drag-lint:auto sum -->Class and method of an implementation header
    /// `TFoo.Bar`; False for a plain routine.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AClass"><!-- drag-lint:auto type -->out string</param>
    /// <param name="AMethod"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (AClass &lt;&gt; '') and
    /// (AMethod &lt;&gt; '').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife.NoteOwners (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.DtorOfThread (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ProcInfo (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.EXC.Support.TExcRun.LastSegment, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.StripGeneric, System.SysUtils.LastDelimiter, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <para>Mutates: AClass (out), AMethod (out)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LastSegment"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StripGeneric"/>
    /// <seealso cref="System.SysUtils.LastDelimiter"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProcOwner(const ADef: TTSNode; out AClass, AMethod: string): Boolean;
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->out TExcMethodInfo</param>
    /// <param name="AClass"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; not AInfo.Ambiguous.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.EXC.Support.TExcRun.ProcOwner, System.Generics.Collections.TDictionary.TryGetValue</para>
    /// <para>Reads: FClasses</para>
    /// <para>Mutates: AInfo (out)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ProcOwner"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ProcInfo(const ADef: TTSNode; out AInfo: TExcMethodInfo; out AClass: string): Boolean;
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (not Hdr.IsNull) and
    /// HasKeyword(Hdr, ['kDestructor']).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.HasKeyword, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.HasKeyword"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsDtorProc(const ADef: TTSNode): Boolean;
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AType"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckMissingInherited (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsNode (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.ContainsNode, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ContainsNode(const N: TTSNode; const AType: string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->True when an identifier (case-insensitive, not
    /// a member after a dot) named one of ANames occurs.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="ANames"><!-- drag-lint:auto type -->const array of string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsIdent (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.ContainsIdent, DRagLint.V151.EXC.Support.TExcRun.NodeStr, System.StrUtils.MatchText, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ContainsIdent(const N: TTSNode; const ANames: array of string): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A member (F... field or Self.X) freed in the
    /// subtree: .Free / .Destroy / .DisposeOf / FreeAndNil.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember, DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember.IsMemberText, DRagLint.V151.EXC.Support.TExcRun.NodeStr, StartsText, System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 30 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember.IsMemberText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ContainsFreeOfMember(const N: TTSNode): Boolean;
    /// <summary><!-- drag-lint:auto sum -->An assignment to `&lt;x&gt;.Result` in the
    /// subtree: a message handler that answers the message itself.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ContainsResultAssign (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.ContainsResultAssign, DRagLint.V151.EXC.Support.TExcRun.LowerText, System.StrUtils.EndsText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="System.StrUtils.EndsText"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ContainsResultAssign(const N: TTSNode): Boolean;
    /// <param name="AStmt"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (AStmt.NodeType =
    /// 'statement') and (AStmt.NamedChildCount = 1).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.FindBareInherited (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Directives: static</para>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsBareInherited(const AStmt: TTSNode): Boolean; static;
    /// <summary>Finds the first bare `inherited;` below a node, at any depth, outside nested routines.</summary>
    /// <param name="N">Where to look; the node itself counts.</param>
    /// <param name="AFound">The statement; only meaningful when the answer is True.</param>
    /// <returns>True when there is one.</returns>
    class function FindBareInherited(const N: TTSNode; out AFound: TTSNode): Boolean; static;
    /// <summary><!-- drag-lint:auto sum -->Lower-case method name an `inherited`
    /// statement names ('' for the bare form); AArgs = call args or null.</summary>
    /// <param name="AStmt"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AArgs"><!-- drag-lint:auto type -->out TTSNode</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: '';
    /// LowerText(Inh.NamedChild(1)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V151.EXC.Support.TExcRun.LowerText, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Mutates: AArgs (out)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.IsNull"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InheritedTarget(const AStmt: TTSNode; out AArgs: TTSNode): string;
    /// <summary>The lower-case target of a statement Result:= inherited Name(Args).</summary>
    /// <param name="AStmt">The statement node.</param>
    /// <param name="AArgs">The argument node of the inherited call; a null node when it has none.</param>
    /// <returns>The name; '?' for every other statement.</returns>
    function InheritedResult(const AStmt: TTSNode; out AArgs: TTSNode): string;
    /// <param name="ABody"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TList&lt;TTSNode&gt; -- Observed:
    /// TList&lt;TTSNode&gt;.Create.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChild"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NamedChildCount"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.NodeType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BodyStatements(const ABody: TTSNode): TList<TTSNode>; static;
    /// <summary><!-- drag-lint:auto sum -->True when exception class AClass is, or
    /// descends from, AAncestor (lower-case names plus the original-case spellings the
    /// store needs). False also means "not proven".</summary>
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAncestor"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AClassOrig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAncOrig"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckTry (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.EXC.Support.TExcRun.StoreDescends, Pos, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Reads: FClasses</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StoreDescends"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExcIsA(const AClass, AAncestor: string; const AClassOrig, AAncOrig: string): Boolean;
    /// <param name="AClassOrig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AAncOrig"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.DtorOfThread (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ExcIsA (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf, DRagLint.Core.Interfaces.ISymbolStore.UnresolvedAncestorNames, System.SysUtils.SameText/2</para>
    /// <para>Reads: FStore, FFileId, FLib</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.IsDescendantOf"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.UnresolvedAncestorNames"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StoreDescends(const AClassOrig, AAncOrig: string): Boolean;
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMethod"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AVis"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: 1; 0;
    /// StoreMember(UpperCase(Copy(Par, 1, 1)) + Copy(Par, 2, MaxInt), AMethod, AVis);
    /// StoreMember(Par, AMethod, AVis); -1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckNoAncestor (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.EXC.Support.TExcRun.StoreMember, System.Generics.Collections.TDictionary.TryGetValue, System.StrUtils.MatchText, System.SysUtils.UpperCase/1</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 42 lines (full implementation)</para>
    /// <para>Reads: FClasses</para>
    /// <para>Mutates: AVis (out)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StoreMember"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.UpperCase"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AncestorMember(const AClass, AMethod: string; out AVis: string): Integer;
    /// <summary><!-- drag-lint:auto sum -->1 = a (transitive) store ancestor declares
    /// AMethod (AVis = its visibility text), 0 = the chain is complete and none does, -1
    /// = unknown (an ancestor is missing from both stores).</summary>
    /// <param name="AClassOrig"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AMethod"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AVis"><!-- drag-lint:auto type -->out string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; 0; 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.AncestorMember (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Lint.InReach.InReach, DRagLint.V151.EXC.Support.TExcRun.StoreMember.Scan, LowerCase, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.Generics.Collections.TPair.Create, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 88 lines (full implementation)</para>
    /// <para>Reads: FStore, FFileId, FLib</para>
    /// <para>Mutates: AVis (out)</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
    /// <seealso cref="DRagLint.Lint.InReach.InReach"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StoreMember.Scan"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function StoreMember(const AClassOrig, AMethod: string; out AVis: string): Integer;
    /// <summary><!-- drag-lint:auto sum -->except-handler-order: a later `on E: C` whose
    /// class an earlier handler already catches.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.ExcIsA, DRagLint.V151.EXC.Support.TExcRun.NodeStr, DRagLint.V151.EXC.Support.TExcRun.StripGeneric, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.SysUtils.Format/2, System.SysUtils.LastDelimiter (+6 more)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ExcIsA"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StripGeneric"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckTry(const N: TTSNode);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AVar"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.ScanHandlerFree (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.NodeStr, DRagLint.V151.EXC.Support.TExcRun.ScanHandlerFree, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ScanHandlerFree(const N: TTSNode; const AVar: string);
    /// <summary><!-- drag-lint:auto sum -->destroy-called-directly: `X.Destroy;` as a
    /// statement on anything but Self / inherited.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.NodeStr, System.StrUtils.MatchText, System.SysUtils.Format/2, System.SysUtils.SameText/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckDestroyDirect(const N: TTSNode);
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder, DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler, DRagLint.V151.EXC.Support.TExcRun.CheckMissingInherited, DRagLint.V151.EXC.Support.TExcRun.CheckNoAncestor, DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited, DRagLint.V151.EXC.Support.TExcRun.CheckWrongMethod, DRagLint.V151.EXC.Support.TExcRun.IsDtorProc, DRagLint.V151.EXC.Support.TExcRun.ProcInfo, FWants</para>
    /// <para>Reads: FWants</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckMissingInherited"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckNoAncestor"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckOnlyInherited"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckProc(const ADef: TTSNode);
    /// <summary><!-- drag-lint:auto sum -->inherited-order: a destructor whose bare
    /// inherited precedes a statement that frees a member.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.BodyStatements, DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember, DRagLint.V151.EXC.Support.TExcRun.DtorOfThread, DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.InheritedTarget, DRagLint.V151.EXC.Support.TExcRun.IsBareInherited, System.Generics.Collections.TList.GetItem, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 35 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsFreeOfMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.DtorOfThread"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.InheritedTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckDtorOrder(const ADef: TTSNode);
    /// <summary>inherited-order (FP-F3 1.67): True when the destructor ADef belongs to TThread or a descendant --
    /// TThread.Destroy terminates the thread and waits for Execute, so inherited comes FIRST on purpose there.</summary>
    /// <param name="ADef">The destructor's defProc node.</param>
    /// <returns>True when the chain of the unit's own class declarations reaches TThread, or when the index
    /// (store, then platform library) proves the class descends from it; False also means "not proven".</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V151.EXC.Support.TExcRun.LastSegment, DRagLint.V151.EXC.Support.TExcRun.NodeStr, DRagLint.V151.EXC.Support.TExcRun.ProcOwner, DRagLint.V151.EXC.Support.TExcRun.StoreDescends, DRagLint.V151.EXC.Support.TExcRun.StripGeneric, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LastDelimiter, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <para>Returns: False; StoreDescends(ClsOrig, 'TThread')</para>
    /// <para>Reads: FClasses</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LastSegment"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ProcOwner"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StoreDescends"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.StripGeneric"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DtorOfThread(const ADef: TTSNode): Boolean;
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.V151.EXC.Support.TExcRun.NodeStr, DRagLint.V151.EXC.Support.TExcRun.ScanWrongMethod, TreeSitter.TTSNodeHelper.ChildByField/1</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ScanWrongMethod"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckWrongMethod(const ADef: TTSNode; const AInfo: TExcMethodInfo);
    /// <summary><!-- drag-lint:auto sum -->inherited-wrong-method: an override whose
    /// `inherited` names another method.</summary>
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckWrongMethod (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.ScanWrongMethod (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.NodeStr, DRagLint.V151.EXC.Support.TExcRun.ScanWrongMethod, System.SysUtils.Format/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.Parent</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 16 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ScanWrongMethod(const N: TTSNode; const AInfo: TExcMethodInfo);
    /// <summary><!-- drag-lint:auto sum -->message-handler-without-inherited.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Escape, DRagLint.Core.DelphiName.TNameRegEx.IsMatch/3, DRagLint.V151.EXC.Support.TExcRun.BodyStatements, DRagLint.V151.EXC.Support.TExcRun.ContainsIdent, DRagLint.V151.EXC.Support.TExcRun.ContainsNode, DRagLint.V151.EXC.Support.TExcRun.ContainsResultAssign, DRagLint.V151.EXC.Support.TExcRun.EmitAt, System.StrUtils.StartsText, System.SysUtils.Format/2, System.SysUtils.TEncoding.GetString/1, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.UpperCase/1, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 18 (cyclomatic, outer body), 32 lines (full implementation)</para>
    /// <para>Reads: FSrc</para>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Escape"/>
    /// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.IsMatch"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsIdent"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsNode"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckMessageHandler(const ADef: TTSNode; const AInfo: TExcMethodInfo);
    /// <summary><!-- drag-lint:auto sum -->inherited-without-ancestor: bare inherited in
    /// a plain new method no ancestor declares.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.AncestorMember, DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.FindBareInherited, System.SysUtils.Format/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 14 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.FindBareInherited"/>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="TreeSitter.TTSNodeHelper.ChildByField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckNoAncestor(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);
    /// <summary><!-- drag-lint:auto sum -->override-only-inherited: an override whose
    /// whole body forwards to the ancestor.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.AncestorMember, DRagLint.V151.EXC.Support.TExcRun.BodyStatements, DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.InheritedResult, DRagLint.V151.EXC.Support.TExcRun.InheritedTarget, DRagLint.V151.EXC.Support.TExcRun.LowerText, System.Generics.Collections.TList.GetItem, System.StrUtils.ContainsText, System.SysUtils.Format/2, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.InheritedResult"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.InheritedTarget"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckOnlyInherited(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);
    /// <summary><!-- drag-lint:auto sum -->missing-inherited-call: an override of a
    /// component method that must chain to the ancestor.</summary>
    /// <param name="ADef"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <param name="AInfo"><!-- drag-lint:auto type -->const TExcMethodInfo</param>
    /// <param name="AClass"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.CheckProc (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.ContainsNode, DRagLint.V151.EXC.Support.TExcRun.EmitAt, DRagLint.V151.EXC.Support.TExcRun.LifeAbove, DRagLint.V151.EXC.Support.TExcRun.NodeStr, System.StrUtils.MatchText, System.StrUtils.StartsText, System.SysUtils.Format/2, System.SysUtils.Trim, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NodeType</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 18 lines (full implementation)</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsNode"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.EmitAt"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LifeAbove"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.NodeStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckMissingInherited(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);
    /// <summary>Does the class AId of one index, or a class above it, declare a constructor (or destructor) of its own?</summary>
    /// <param name="AStore">The index AId belongs to.</param>
    /// <param name="AId">Symbol id of a class.</param>
    /// <param name="AKind">skConstructor or skDestructor.</param>
    /// <param name="AHook">AfterConstruction or BeforeDestruction to ask for that method instead; '' otherwise.</param>
    /// <returns>1 yes, 0 no (the chain ends in TObject), -1 an ancestor is not indexed.</returns>
    function StoreLifeAbove(const AStore: ISymbolStore; AId: Int64; AKind: TSymbolKind; const AHook: string): Integer;
    { the text of a file of AStore, read once for the run; '' when it cannot be read }
    function UnitText(const AStore: ISymbolStore; AFileId: Int64): string;
    /// <summary>Does class AName (project index first, then the library) or a class above it declare one?</summary>
    /// <param name="AName">Class name, any case, without generic arguments.</param>
    /// <param name="AKind">skConstructor or skDestructor.</param>
    /// <param name="AHook">See StoreLifeAbove.</param>
    /// <param name="AInFile">The name is a parent written in this file, so an unknown name in the project index is still asked for.</param>
    /// <returns>1 yes, 0 no, -1 unknown. Classes that share the name are all asked; one yes or unknown wins over no.</returns>
    function StoreLifeFrom(const AName: string; AKind: TSymbolKind; const AHook: string; AInFile: Boolean): Integer;
    /// <summary>Does an ancestor of class AClass declare a constructor (or destructor)? The ones of TObject are empty and do not count.</summary>
    /// <param name="AClass">Lower-case name of a class of this file.</param>
    /// <param name="AKind">skConstructor or skDestructor.</param>
    /// <param name="AHook">See StoreLifeAbove.</param>
    /// <returns>1 yes, 0 no: a routine without inherited skips nothing, -1 unknown.</returns>
    function LifeAbove(const AClass: string; AKind: TSymbolKind; const AHook: string): Integer;
    /// <summary>missing-inherited-ctor / -dtor: reports the candidates of the parser pass unless no ancestor has a constructor (destructor).</summary>
    /// <param name="ARoot">Root of the unit's tree.</param>
    procedure CheckMissingLife(const ARoot: TTSNode);
    /// <param name="N"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.Support.TExcRun.Run (DRagLint.V151.EXC.Support.pas), DRagLint.V151.EXC.Support.TExcRun.Visit (DRagLint.V151.EXC.Support.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect, DRagLint.V151.EXC.Support.TExcRun.CheckProc, DRagLint.V151.EXC.Support.TExcRun.CheckTry, DRagLint.V151.EXC.Support.TExcRun.ContainsIdent, DRagLint.V151.EXC.Support.TExcRun.LowerText, DRagLint.V151.EXC.Support.TExcRun.ScanHandlerFree, DRagLint.V151.EXC.Support.TExcRun.Visit, FWants, TreeSitter.TTSNodeHelper.ChildByField/1, TreeSitter.TTSNodeHelper.IsNull, TreeSitter.TTSNodeHelper.NamedChild, TreeSitter.TTSNodeHelper.NamedChildCount, TreeSitter.TTSNodeHelper.NodeType, TreeSitter.TTSNodeHelper.StartByte</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 35 lines (full implementation)</para>
    /// <para>Reads: FWants</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckProc"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckTry"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.ContainsIdent"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.LowerText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Visit(const N: TTSNode);
  public
    /// <summary><!-- drag-lint:auto sum -->TExcRun: plumbing</summary>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASrc"><!-- drag-lint:auto type -->const TBytes</param>
    /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="ALib"><!-- drag-lint:auto type -->const ISymbolStore</param>
    /// <param name="AFileId"><!-- drag-lint:auto type -->Int64</param>
    /// <param name="AWants"><!-- drag-lint:auto type -->const TFunc&lt;string, Boolean&gt;</param>
    /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TObjectDictionary.Create/2</para>
    /// <para>constructor</para>
    /// <para>Writes: FFile, FSrc, FStore, FLib, FFileId, FWants, FFindings, FClasses (+1 more)</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TObjectDictionary.Create"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const AFile: string; const ASrc: TBytes; const AStore, ALib: ISymbolStore;
      AFileId: Int64; const AWants: TFunc<string, Boolean>);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FTexts, FClasses, FFindings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.BodyStatements"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDestroyDirect"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckDtorOrder"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckMessageHandler"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <param name="ARoot"><!-- drag-lint:auto type -->const TTSNode</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TLintFinding&gt; -- Observed:
    /// FFindings.ToArray.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V151.EXC.TV151EXCRules.CheckFile (DRagLint.V151.EXC.pas)</para>
    /// <para>Calls: DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife, DRagLint.V151.EXC.Support.TExcRun.CollectClasses, DRagLint.V151.EXC.Support.TExcRun.Visit, FWants, System.Generics.Collections.TList.ToArray</para>
    /// <para>Reads: FWants, FFindings</para>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CheckMissingLife"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.CollectClasses"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.Visit"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.V151.EXC.Support.TExcRun.AncestorMember"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Run(const ARoot: TTSNode): TArray<TLintFinding>;
  end;

implementation

uses
  DRagLint.Diagnostics.ParseCache { 1.52 BK-COLS2: TAstParseCache.CharCol }
  , DRagLint.Diagnostics.AstChecks { TAstChecker.CheckMissingInherited }
  , DRagLint.Lint.InReach
  , System.IOUtils
  , DRagLint.Core.Encoding
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.StrUtils
  ;

const
  MAX_CHAIN = 24;
  ROOT_CLASS = 'TObject';
  MISSING_CTOR = 'missing-inherited-ctor';
  MISSING_DTOR = 'missing-inherited-dtor';
  { the hooks TObject declares with an empty body; the message of CheckMissingInherited starts with the name }
  LIFE_HOOKS: array[0..1] of string = ('AfterConstruction', 'BeforeDestruction');
  { Methods of TObject: an ancestor chain that ends at the implicit TObject declares these. }
  OBJECT_METHODS: array[0..21] of string = (
    'create', 'destroy', 'free', 'classtype', 'classname', 'classnameis', 'classparent',
    'instancesize', 'inheritsfrom', 'methodaddress', 'methodname', 'fieldaddress',
    'getinterface', 'unitname', 'afterconstruction', 'beforedestruction', 'dispatch',
    'defaulthandler', 'newinstance', 'freeinstance', 'safecallexception', 'tostring');
  { Child -> parent edges of the exception classes of the RTL, enough to order handlers. }
  RTL_EXC: array[0..47] of string = (
    'eabort=exception', 'eaccessviolation=eexternal', 'eexternal=exception',
    'eintererror=eexternal', 'eintoverflow=eintererror', 'edivbyzero=eintererror',
    'erangeerror=eintererror', 'emutherror=eexternal', 'emath=eexternal',
    'emathererror=eexternal', 'ezerodivide=emathererror', 'eoverflow=emathererror',
    'eunderflow=emathererror', 'einvalidop=emathererror', 'econverterror=exception',
    'eoutofmemory=exception', 'einoutError=exception', 'einouterror=exception',
    'eosError=exception', 'eoserror=exception', 'estreamerror=exception',
    'efopenerror=estreamerror', 'efcreateerror=estreamerror', 'efilestreamerror=estreamerror',
    'elisterror=exception', 'estringlisterror=exception', 'einvalidpointer=exception',
    'einvalidcast=exception', 'epropertyerror=exception', 'ecomponenterror=exception',
    'eassertionfailed=exception', 'eintfcasterror=exception', 'eabstracterror=exception',
    'evarianterror=exception', 'evarianttypecasterror=evarianterror',
    'eargumentexception=exception', 'eargumentoutofrangeexception=eargumentexception',
    'eargumentnilexception=eargumentexception', 'enotimplemented=exception',
    'enotsupportedexception=exception', 'eformaterror=exception',
    'eparseerror=exception', 'ethreaderror=exception', 'eprivilege=eexternal',
    'estackoverflow=eexternal', 'econtrolc=eexternal', 'einvalidoperation=exception',
    'ejsonexception=exception');

{ TExcClassInfo }

constructor TExcClassInfo.Create;
begin
  inherited Create;
  Methods:= TDictionary<string, TExcMethodInfo>.Create;
end;

destructor TExcClassInfo.Destroy;
begin
  Methods.Free;
  inherited Destroy;
end;

{ TExcRun: plumbing }

constructor TExcRun.Create(const AFile: string; const ASrc: TBytes; const AStore, ALib: ISymbolStore;
  AFileId: Int64; const AWants: TFunc<string, Boolean>);
begin
  inherited Create;
  FFile    := AFile;
  FSrc     := ASrc;
  FStore   := AStore;
  FLib     := ALib;
  FFileId  := AFileId;
  FWants   := AWants;
  FFindings:= TList<TLintFinding>.Create;
  FClasses := TObjectDictionary<string, TExcClassInfo>.Create([doOwnsValues]);
  FTexts   := TDictionary<string, string>.Create;
end;

destructor TExcRun.Destroy;
begin
  FTexts.Free;
  FClasses.Free;
  FFindings.Free;
  inherited Destroy;
end;

function TExcRun.NodeStr(const N: TTSNode): string;
var
  S, L: Integer;
begin
  Result:= '';
  if N.IsNull then Exit;
  S:= Integer(N.StartByte);
  L:= Integer(N.EndByte) - S;
  if (L <= 0) or (S < 0) or (S + L > Length(FSrc)) then Exit;
  Result:= TEncoding.UTF8.GetString(FSrc, S, L);
end;

function TExcRun.LowerText(const N: TTSNode): string;
begin
  Result:= LowerCase(StringReplace(Trim(NodeStr(N)), ' ', '', [rfReplaceAll]));
end;

procedure TExcRun.EmitAt(const N: TTSNode; const ARule, AMsg, ASev: string);
var
  P, Q: TTSPoint;
  F   : TLintFinding;
begin
  if not FWants(ARule) then Exit;
  P:= N.StartPoint;
  Q:= N.EndPoint;
  F:= Default(TLintFinding);
  F.RuleId   := ARule;
  F.Severity := ASev;
  F.Message  := AMsg;
  F.FilePath := FFile;
  F.StartLine:= Integer(P.Row) + 1;
  F.StartCol := TAstParseCache.CharCol(F.FilePath, P); { 1.52 BK-COLS2: character column }
  F.EndLine  := Integer(Q.Row) + 1;
  F.EndCol   := TAstParseCache.CharCol(F.FilePath, Q); { 1.52 BK-COLS2: character column }
  FFindings.Add(F);
end;

class function TExcRun.StripGeneric(const S: string): string;
var
  I, Depth: Integer;
begin
  Result:= '';
  Depth:= 0;
  for I:= 1 to Length(S) do
    if S[I] = '<' then Inc(Depth)
    else if S[I] = '>' then begin if Depth > 0 then Dec(Depth); end
    else if Depth = 0 then Result:= Result + S[I];  // dl:ok concat-in-loop@76bc -- REVIEWED 2026-11-14 v151 INT: a few short pieces per call, not an accumulating large string
end;

class function TExcRun.LastSegment(const S: string): string;
var
  P: Integer;
begin
  P:= LastDelimiter('.', S);
  Result:= if P > 0 then Copy(S, P + 1, MaxInt) else S;
end;

class function TExcRun.HasKeyword(const N: TTSNode; const AKinds: array of string): Boolean;
var
  I, J: Integer;
  C   : TTSNode;
begin
  Result:= False;
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if MatchStr(C.NodeType, AKinds) then Exit(True);
    if C.NodeType = 'procAttribute' then
      for J:= 0 to C.NamedChildCount - 1 do
        if MatchStr(C.NamedChild(J).NodeType, AKinds) then Exit(True);
  end;
end;

function TExcRun.ContainsNode(const N: TTSNode; const AType: string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if N.NodeType = AType then Exit(True);
  if N.NodeType = 'defProc' then Exit(False);
  for I:= 0 to N.NamedChildCount - 1 do
    if ContainsNode(N.NamedChild(I), AType) then Exit(True);
end;

{ True when an identifier (case-insensitive, not a member after a dot) named one of ANames occurs. }
function TExcRun.ContainsIdent(const N: TTSNode; const ANames: array of string): Boolean;
var
  I: Integer;
begin
  Result:= False;
  if N.IsNull then Exit;
  if (N.NodeType = 'identifier') and MatchText(Trim(NodeStr(N)), ANames) then Exit(True);
  if N.NodeType = 'asm' then Exit(True);
  for I:= 0 to N.NamedChildCount - 1 do
    if ContainsIdent(N.NamedChild(I), ANames) then Exit(True);
end;

{ ------------------------------------------------------------ class facts }

procedure TExcRun.GatherMembers(const N: TTSNode; AList: TList<TPair<TTSNode, string>>; const AVis: string);
var
  I, J: Integer;
  C   : TTSNode;
  Vis : string;
begin
  for I:= 0 to N.NamedChildCount - 1 do
  begin
    C:= N.NamedChild(I);
    if C.NodeType = 'declProc' then AList.Add(TPair<TTSNode, string>.Create(C, AVis))
    else if C.NodeType = 'declSection' then
    begin
      Vis:= AVis;
      for J:= 0 to C.NamedChildCount - 1 do
        if C.NamedChild(J).NodeType = 'kPrivate' then Vis:= 'private'
        else if C.NamedChild(J).NodeType = 'kProtected' then Vis:= 'protected'
        else if C.NamedChild(J).NodeType = 'kPublic' then Vis:= 'public'
        else if C.NamedChild(J).NodeType = 'kPublished' then Vis:= 'published';
      GatherMembers(C, AList, Vis);
    end;
  end;
end;

function TExcRun.MethodArgs(const AHdr: TTSNode): TArray<string>;
var
  Args, Arg, C: TTSNode;
  I, K, TyStart: Integer;
  Ty: TTSNode;
begin
  Result:= nil;
  Args:= AHdr.ChildByField('args');
  if Args.IsNull then Exit;
  for I:= 0 to Args.NamedChildCount - 1 do
  begin
    Arg:= Args.NamedChild(I);
    if Arg.NodeType <> 'declArg' then Continue;
    Ty:= Arg.ChildByField('type');
    TyStart:= if Ty.IsNull then MaxInt else Integer(Ty.StartByte);
    for K:= 0 to Arg.NamedChildCount - 1 do
    begin
      C:= Arg.NamedChild(K);
      if (C.NodeType = 'identifier') and (Integer(C.StartByte) < TyStart) then
        Result:= Result + [LowerText(C)];
    end;
  end;
end;

procedure TExcRun.CollectClass(const ACls: TTSNode; const AName: string);
var
  Info   : TExcClassInfo;
  Members: TList<TPair<TTSNode, string>>;
  I      : Integer;
  C, M, Nm, Attr: TTSNode;
  P      : TPair<TTSNode, string>;
  MI     : TExcMethodInfo;
  Old    : TExcMethodInfo;
begin
  Info:= TExcClassInfo.Create;
  FClasses.AddOrSetValue(AName, Info);
  for I:= 0 to ACls.NamedChildCount - 1 do
  begin
    C:= ACls.NamedChild(I);
    if C.NodeType = 'typeref' then Info.Parents:= Info.Parents + [LastSegment(StripGeneric(LowerText(C)))];
  end;
  Members:= TList<TPair<TTSNode, string>>.Create;
  try
    GatherMembers(ACls, Members, 'public');
    for P in Members do
    begin
      M:= P.Key;
      Nm:= M.ChildByField('name');
      if Nm.IsNull then Continue;
      MI:= Default(TExcMethodInfo);
      MI.Name       := LastSegment(StripGeneric(LowerText(Nm)));
      MI.IsOverride := HasKeyword(M, ['kOverride']);
      MI.IsReintro  := HasKeyword(M, ['kReintroduce']);
      MI.IsMessage  := HasKeyword(M, ['kMessage']);
      MI.IsVirtual  := HasKeyword(M, ['kVirtual', 'kDynamic', 'kAbstract']);
      MI.IsOverload := HasKeyword(M, ['kOverload']);
      MI.IsCtorDtor := HasKeyword(M, ['kConstructor', 'kDestructor']);
      MI.IsClassProc:= HasKeyword(M, ['kClass']);
      MI.IsConstructor:= HasKeyword(M, ['kConstructor']) and not MI.IsClassProc and not HasKeyword(M, ['kAbstract']);
      MI.IsDestructor := HasKeyword(M, ['kDestructor']) and not MI.IsClassProc and not HasKeyword(M, ['kAbstract']);
      MI.Vis        := P.Value;
      MI.ArgNames   := MethodArgs(M);
      if MI.IsMessage then
        for I:= 0 to M.NamedChildCount - 1 do
        begin
          Attr:= M.NamedChild(I);
          if (Attr.NodeType = 'procAttribute') and HasKeyword(Attr, ['kMessage']) then  // dl:ok collapsible-if@98a1 -- REVIEWED 2026-11-14 v151 INT: outer test guards a distinct shape; kept separate for the comment and later branches
            if Attr.NamedChildCount > 1 then MI.MessageId:= LowerText(Attr.NamedChild(Attr.NamedChildCount - 1));
        end;
      if Info.Methods.TryGetValue(MI.Name, Old) then
      begin
        Old.Ambiguous:= True;
        Info.Methods.AddOrSetValue(MI.Name, Old);
      end
      else
        Info.Methods.Add(MI.Name, MI);
    end;
  finally
    Members.Free;
  end;
end;

procedure TExcRun.CollectClasses(const N: TTSNode);
var
  I, J: Integer;
  C, Cls: TTSNode;
  Name: string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'declType' then
  begin
    Cls:= Default(TTSNode);
    for J:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(J);
      if C.NodeType = 'declClass' then Cls:= C;
      if (C.NodeType = 'type') and (C.NamedChildCount > 0) and (C.NamedChild(0).NodeType = 'declClass') then
        Cls:= C.NamedChild(0);
    end;
    if not Cls.IsNull then
    begin
      Name:= LastSegment(StripGeneric(LowerText(N.ChildByField('name'))));
      if (Name <> '') and (not FClasses.ContainsKey(Name)) then CollectClass(Cls, Name);
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do CollectClasses(N.NamedChild(I));
end;

{ Class and method of an implementation header `TFoo.Bar`; False for a plain routine. }
function TExcRun.ProcOwner(const ADef: TTSNode; out AClass, AMethod: string): Boolean;
var
  Hdr  : TTSNode;
  Full : string;
  P    : Integer;
begin
  AClass:= '';
  AMethod:= '';
  Hdr:= ADef.ChildByField('header');
  if Hdr.IsNull then Exit(False);
  Full:= StripGeneric(LowerText(Hdr.ChildByField('name')));
  P:= LastDelimiter('.', Full);
  if P = 0 then Exit(False);
  AMethod:= Copy(Full, P + 1, MaxInt);
  AClass:= LastSegment(Copy(Full, 1, P - 1));
  Result:= (AClass <> '') and (AMethod <> '');
end;

function TExcRun.ProcInfo(const ADef: TTSNode; out AInfo: TExcMethodInfo; out AClass: string): Boolean;
var
  Meth: string;
  Cls : TExcClassInfo;
begin
  AInfo:= Default(TExcMethodInfo);
  Result:= False;
  if not ProcOwner(ADef, AClass, Meth) then Exit;
  if not FClasses.TryGetValue(AClass, Cls) then Exit;
  if not Cls.Methods.TryGetValue(Meth, AInfo) then Exit;
  Result:= not AInfo.Ambiguous;
end;

function TExcRun.IsDtorProc(const ADef: TTSNode): Boolean;
var
  Hdr: TTSNode;
begin
  Hdr:= ADef.ChildByField('header');
  Result:= (not Hdr.IsNull) and HasKeyword(Hdr, ['kDestructor']);
end;

{ A member (F... field or Self.X) freed in the subtree: .Free / .Destroy / .DisposeOf / FreeAndNil. }
function TExcRun.ContainsFreeOfMember(const N: TTSNode): Boolean;
var
  I        : Integer;
  Lhs, Rhs, Ent, Args: TTSNode;

  function IsMemberText(const S: string): Boolean;
  begin
    Result:= StartsText('self.', S) or ((Length(S) > 2) and (S[1] = 'f') and (S[2] >= 'a') and (S[2] <= 'z'))  // dl:ok boolean-expression-complexity@657c -- REVIEWED 2026-11-14 v151 INT: one flat predicate over fixed values; splitting it does not make it clearer
      or ((Length(S) > 2) and (S[1] = 'F') and (S[2] >= 'A') and (S[2] <= 'Z'));
  end;

begin
  Result:= False;
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
  if N.NodeType = 'exprDot' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (not Rhs.IsNull) and MatchText(Trim(NodeStr(Rhs)), ['Free', 'Destroy', 'DisposeOf'])
       and IsMemberText(Trim(NodeStr(Lhs))) then Exit(True);
  end
  else if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Args:= N.ChildByField('args');
    if (not Ent.IsNull) and (not Args.IsNull) and (Args.NamedChildCount = 1)
       and SameText(Trim(NodeStr(Ent)), 'FreeAndNil') and IsMemberText(Trim(NodeStr(Args.NamedChild(0)))) then Exit(True);
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    if ContainsFreeOfMember(N.NamedChild(I)) then Exit(True);
end;

{ An assignment to `<x>.Result` in the subtree: a message handler that answers the message itself. }
function TExcRun.ContainsResultAssign(const N: TTSNode): Boolean;
var
  I  : Integer;
  Lhs: TTSNode;
begin
  Result:= False;
  if N.IsNull then Exit;
  if N.NodeType = 'assignment' then
  begin
    Lhs:= N.ChildByField('lhs');
    if (not Lhs.IsNull) and EndsText('.result', LowerText(Lhs)) then Exit(True);
  end;
  for I:= 0 to N.NamedChildCount - 1 do
    if ContainsResultAssign(N.NamedChild(I)) then Exit(True);
end;

{ ------------------------------------------------------- statement helpers }

class function TExcRun.BodyStatements(const ABody: TTSNode): TList<TTSNode>;
var
  I: Integer;
  C: TTSNode;
begin
  Result:= TList<TTSNode>.Create;
  for I:= 0 to ABody.NamedChildCount - 1 do
  begin
    C:= ABody.NamedChild(I);
    if (C.NodeType = 'kBegin') or (C.NodeType = 'kEnd') then Continue;
    Result.Add(C);
  end;
end;

class function TExcRun.IsBareInherited(const AStmt: TTSNode): Boolean;
begin
  Result:= (AStmt.NodeType = 'statement') and (AStmt.NamedChildCount = 1)
    and (AStmt.NamedChild(0).NodeType = 'inherited') and (AStmt.NamedChild(0).NamedChildCount = 1);
end;

{ Lower-case method name an `inherited` statement names ('' for the bare form); AArgs = call args or null. }
function TExcRun.InheritedTarget(const AStmt: TTSNode; out AArgs: TTSNode): string;
var
  Inh, Ent: TTSNode;
begin
  Result:= '';
  AArgs:= Default(TTSNode);
  Inh:= Default(TTSNode);
  if (AStmt.NodeType = 'statement') and (AStmt.NamedChildCount = 1) then
  begin
    Ent:= AStmt.NamedChild(0);
    if Ent.NodeType = 'inherited' then Inh:= Ent
    else if Ent.NodeType = 'exprCall' then
    begin
      Inh:= Ent.ChildByField('entity');
      AArgs:= Ent.ChildByField('args');
      if Inh.IsNull or (Inh.NodeType <> 'inherited') then Exit('?');
    end;
  end;
  if Inh.IsNull then Exit('?');
  if Inh.NamedChildCount > 1 then Result:= LowerText(Inh.NamedChild(1));
end;

{ 2.7: the target of `Result:= inherited Name(Args)`, the function form of an override that only forwards;
  '?' for every other statement. }
function TExcRun.InheritedResult(const AStmt: TTSNode; out AArgs: TTSNode): string;
begin
  Result:= '?';
  AArgs:= Default(TTSNode);
  var Assign: TTSNode:= AStmt;
  if (Assign.NodeType = 'statement') and (Assign.NamedChildCount = 1) then Assign:= Assign.NamedChild(0);
  if (Assign.NodeType <> 'assignment') or (LowerText(Assign.ChildByField('lhs')) <> 'result') then Exit;
  var Inh: TTSNode:= Assign.ChildByField('rhs');
  if Inh.NodeType = 'exprCall' then
  begin
    AArgs:= Inh.ChildByField('args');
    Inh:= Inh.ChildByField('entity');
  end;
  if (Inh.NodeType = 'inherited') and (Inh.NamedChildCount > 1) then Result:= LowerText(Inh.NamedChild(1));
end;

{ ------------------------------------------------------ ancestry questions }

function TExcRun.StoreDescends(const AClassOrig, AAncOrig: string): Boolean;
var
  Anc: string;
begin
  Result:= False;
  if FStore <> nil then
  begin
    if FStore.IsDescendantOf(AClassOrig, AAncOrig, FFileId) then Exit(True);
    if FLib <> nil then
      for Anc in FStore.UnresolvedAncestorNames(AClassOrig, FFileId) do
        if SameText(Anc, AAncOrig) or FLib.IsDescendantOf(Anc, AAncOrig, 0) then Exit(True);
  end;
  if (FLib <> nil) and FLib.IsDescendantOf(AClassOrig, AAncOrig, 0) then Exit(True);
end;

{ True when exception class AClass is, or descends from, AAncestor (lower-case names plus
  the original-case spellings the store needs). False also means "not proven". }
function TExcRun.ExcIsA(const AClass, AAncestor: string; const AClassOrig, AAncOrig: string): Boolean;
var
  Cur, Par, E: string;
  Depth, Eq: Integer;
  Cls: TExcClassInfo;
  Found: Boolean;
begin
  Cur:= AClass;
  Depth:= 0;
  while (Cur <> '') and (Depth < MAX_CHAIN) do
  begin
    if Cur = AAncestor then Exit(True);
    Par:= '';
    if FClasses.TryGetValue(Cur, Cls) then
    begin
      if Length(Cls.Parents) > 0 then Par:= Cls.Parents[0];
    end
    else
    begin
      Found:= False;
      for E in RTL_EXC do
      begin
        Eq:= Pos('=', E);
        if SameText(Copy(E, 1, Eq - 1), Cur) then
        begin
          Par:= LowerCase(Copy(E, Eq + 1, MaxInt));
          Found:= True;
          Break;
        end;
      end;
      if not Found then Exit(StoreDescends(AClassOrig, AAncOrig));
    end;
    Cur:= Par;
    Inc(Depth);
  end;
  Result:= False;
end;

{ 1 = a (transitive) store ancestor declares AMethod (AVis = its visibility text), 0 = the
  chain is complete and none does, -1 = unknown (an ancestor is missing from both stores). }
function TExcRun.StoreMember(const AClassOrig, AMethod: string; out AVis: string): Integer;  // dl:ok too-many-exit-points@c277 -- REVIEWED 2026-11-14 v151 INT: guard clauses per syntax shape; each early exit is a classification
var
  Sy    : TSymbol;
  Cls   : TSymbol;
  Anc   : TTypeAncestor;
  St    : ISymbolStore;
  Todo  : TList<TPair<ISymbolStore, Int64>>;
  Lib   : TArray<TSymbol>;
  Fresh : TSymbol;
  Seen  : Boolean;

  function Scan(const AS_: ISymbolStore; AId: Int64): Boolean;
  begin
    Result:= False;
    for var Mem in AS_.FindAllChildSymbols(AId) do
      if SameText(Mem.Name, AMethod) and (Mem.Kind in [skMethod, skProcedure, skFunction, skConstructor, skDestructor]) then
      begin
        AVis:= LowerCase(Mem.Modifiers);
        Exit(True);
      end;
  end;

begin
  AVis:= '';
  Result:= -1;
  if FStore = nil then Exit;
  Seen:= False;
  for Sy in InReach(FStore, FFileId, FStore.FindSymbolsByExactName(AClassOrig)) do
    if Sy.Kind = skClass then begin
      Cls:= Sy;
      Seen:= True;
      Break;
    end;
  if not Seen then Exit;
  Todo:= TList<TPair<ISymbolStore, Int64>>.Create;
  try
    Result:= 0;
    { AClassOrig is an ancestor already: its own members count (2.9) }
    Todo.Add(TPair<ISymbolStore, Int64>.Create(FStore, Cls.Id));
    for Anc in FStore.GetTransitiveAncestors(Cls.Id) do
    begin
      if Anc.Resolved and (Anc.SymbolId > 0) then
      begin
        if SameText(Anc.Kind, 'class') then Todo.Add(TPair<ISymbolStore, Int64>.Create(FStore, Anc.SymbolId));
      end
      else if SameText(Anc.Name, 'TObject') then
      begin
        if MatchText(AMethod, OBJECT_METHODS) then begin
          AVis:= 'public';
          Exit(1);
        end;
      end
      else
      begin
        { name-only leaf: climb it in the library index }
        if FLib = nil then Exit(-1);
        Seen:= False;
        Lib:= FLib.FindSymbolsByExactName(Anc.Name);
        for Fresh in Lib do
          if Fresh.Kind = skClass then begin
            Todo.Add(TPair<ISymbolStore, Int64>.Create(FLib, Fresh.Id));
            Seen:= True;
            Break;
          end;
        if not Seen then Exit(-1);
        for var LA in FLib.GetTransitiveAncestors(Fresh.Id) do  // dl:ok maybe-used-before-assignment@ca2d -- REVIEWED 2026-11-14 v151 INT: assigned on the path where the Seen flag is set; the Exit on not Seen guards the use
          if LA.Resolved and (LA.SymbolId > 0) then
          begin
            if SameText(LA.Kind, 'class') then Todo.Add(TPair<ISymbolStore, Int64>.Create(FLib, LA.SymbolId));
          end
          else if SameText(LA.Name, 'TObject') then
          begin
            if MatchText(AMethod, OBJECT_METHODS) then begin
              AVis:= 'public';
              Exit(1);
            end;
          end
          else Exit(-1);
      end;
    end;
    for var Item in Todo do
    begin
      St:= Item.Key;
      if Scan(St, Item.Value) then Exit(1);
    end;
  finally
    Todo.Free;
  end;
end;

{ Does a (transitive) ancestor of lower-case class AClass declare AMethod?
  1 yes (AVis set when known), 0 no (chain complete), -1 unknown. Same-file classes first;
  the first ancestor outside the file hands the rest of the chain to the stores. }
function TExcRun.AncestorMember(const AClass, AMethod: string; out AVis: string): Integer;  // dl:ok too-many-exit-points@09cb -- REVIEWED 2026-11-14 v151 INT: guard clauses per syntax shape; each early exit is a classification
var
  Cls  : TExcClassInfo;
  MI   : TExcMethodInfo;
  Par  : string;
  Depth: Integer;
begin
  AVis:= '';
  if not FClasses.TryGetValue(AClass, Cls) then Exit(-1);
  Depth:= 0;
  while Depth < MAX_CHAIN do
  begin
    if Length(Cls.Parents) = 0 then
    begin
      if MatchText(AMethod, OBJECT_METHODS) then begin
        AVis:= 'public';
        Exit(1);
      end;
      Exit(0);
    end;
    Par:= Cls.Parents[0];
    if Par = 'tobject' then
    begin
      if MatchText(AMethod, OBJECT_METHODS) then begin
        AVis:= 'public';
        Exit(1);
      end;
      Exit(0);
    end;
    if not FClasses.TryGetValue(Par, Cls) then
    begin
      Result:= StoreMember(UpperCase(Copy(Par, 1, 1)) + Copy(Par, 2, MaxInt), AMethod, AVis);
      if Result < 0 then Result:= StoreMember(Par, AMethod, AVis);
      Exit;
    end;
    if Cls.Methods.TryGetValue(AMethod, MI) then begin
      AVis:= MI.Vis;
      Exit(1);
    end;
    Inc(Depth);
  end;
  Result:= -1;
end;

{ ------------------------------------------------------------------ rules }

{ except-handler-order: a later `on E: C` whose class an earlier handler already catches. }
procedure TExcRun.CheckTry(const N: TTSNode);
var
  I, J    : Integer;
  C       : TTSNode;
  Handlers: TList<TTSNode>;
  H, E    : TTSNode;
  HOrig, EOrig, HL, EL: string;
begin
  Handlers:= TList<TTSNode>.Create;
  try
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      C:= N.NamedChild(I);
      if C.NodeType = 'exceptionHandler' then Handlers.Add(C);
    end;
    for I:= 1 to Handlers.Count - 1 do
    begin
      H:= Handlers[I];
      HOrig:= StripGeneric(Trim(NodeStr(H.ChildByField('exception'))));
      HOrig:= Copy(HOrig, LastDelimiter('.', HOrig) + 1, MaxInt);
      HL:= LowerCase(HOrig);
      if HL = '' then Continue;
      for J:= 0 to I - 1 do
      begin
        E:= Handlers[J];
        EOrig:= StripGeneric(Trim(NodeStr(E.ChildByField('exception'))));
        EOrig:= Copy(EOrig, LastDelimiter('.', EOrig) + 1, MaxInt);
        EL:= LowerCase(EOrig);
        if (EL = '') or (EL = HL) then Continue; { equal classes: duplicate-exception-handler }
        if ExcIsA(HL, EL, HOrig, EOrig) then
        begin
          EmitAt(H, 'except-handler-order',
            Format('Handler for %s can never run: the earlier handler for %s already catches it; put the specific handler first',
              [HOrig, EOrig]), 'warning');
          Break;
        end;
      end;
    end;
  finally
    Handlers.Free;
  end;
end;

{ exception-freed: the handler variable freed by hand (E.Free, E.Destroy, E.DisposeOf, FreeAndNil(E)). }
procedure TExcRun.ScanHandlerFree(const N: TTSNode; const AVar: string);
var
  I       : Integer;
  Lhs, Rhs, Ent, Args, A0: TTSNode;
  Callee  : string;
begin
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
  if N.NodeType = 'exprDot' then
  begin
    Lhs:= N.ChildByField('lhs');
    Rhs:= N.ChildByField('rhs');
    if (not Lhs.IsNull) and (not Rhs.IsNull) and (LowerText(Lhs) = AVar)
       and MatchText(Trim(NodeStr(Rhs)), ['Free', 'Destroy', 'DisposeOf']) then
    begin
      EmitAt(N, 'exception-freed',
        Format('Exception object "%s" is freed by hand: the RTL frees it after the handler, so this is a double free', [Trim(NodeStr(Lhs))]),
        'warning');
      Exit;
    end;
  end
  else if N.NodeType = 'exprCall' then
  begin
    Ent:= N.ChildByField('entity');
    Args:= N.ChildByField('args');
    if (not Ent.IsNull) and (not Args.IsNull) and (Args.NamedChildCount = 1) then
    begin
      Callee:= Trim(NodeStr(Ent));
      A0:= Args.NamedChild(0);
      if MatchText(Callee, ['FreeAndNil', 'System.SysUtils.FreeAndNil']) and (LowerText(A0) = AVar) then
      begin
        EmitAt(N, 'exception-freed',
          Format('Exception object "%s" is released with FreeAndNil: the RTL frees it after the handler, so this is a double free', [Trim(NodeStr(A0))]),
          'warning');
        Exit;
      end;
    end;
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanHandlerFree(N.NamedChild(I), AVar);
end;

{ destroy-called-directly: `X.Destroy;` as a statement on anything but Self / inherited. }
procedure TExcRun.CheckDestroyDirect(const N: TTSNode);  // dl:ok too-many-exit-points@3250 -- REVIEWED 2026-11-14 v151 INT: guard clauses per syntax shape; each early exit is a classification
var
  Ent, Lhs, Rhs: TTSNode;
begin
  if N.NamedChildCount <> 1 then Exit;
  Ent:= N.NamedChild(0);
  if Ent.NodeType = 'exprCall' then
  begin
    if (Ent.ChildByField('args').IsNull) or (Ent.ChildByField('args').NamedChildCount > 0) then Exit;
    Ent:= Ent.ChildByField('entity');
  end;
  if Ent.IsNull or (Ent.NodeType <> 'exprDot') then Exit;
  Lhs:= Ent.ChildByField('lhs');
  Rhs:= Ent.ChildByField('rhs');
  if Lhs.IsNull or Rhs.IsNull then Exit;
  if not SameText(Trim(NodeStr(Rhs)), 'Destroy') then Exit;
  if MatchText(Trim(NodeStr(Lhs)), ['Self', 'inherited']) or (Lhs.NodeType = 'inherited') then Exit;
  EmitAt(Ent, 'destroy-called-directly',
    Format('"%s.Destroy" is called directly: it crashes when the reference is nil; use Free (or FreeAndNil)',
      [Trim(NodeStr(Lhs))]), 'warning');
end;

{ inherited-order: a destructor whose bare inherited precedes a statement that frees a member. }
procedure TExcRun.CheckDtorOrder(const ADef: TTSNode);
var
  Body  : TTSNode;
  Stmts : TList<TTSNode>;
  I, J  : Integer;
  Free  : Boolean;
begin
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  if DtorOfThread(ADef) then Exit;
  Stmts:= BodyStatements(Body);
  try
    for I:= 0 to Stmts.Count - 2 do
    begin
      if not IsBareInherited(Stmts[I]) then
      begin
        { `inherited Destroy;` names the method: also an inherited call }
        var Ign: TTSNode;
        if InheritedTarget(Stmts[I], Ign) <> 'destroy' then Continue;
      end;
      Free:= False;
      for J:= I + 1 to Stmts.Count - 1 do
        if ContainsFreeOfMember(Stmts[J]) then begin
          Free:= True;
          Break;
        end;
      if Free then
        EmitAt(Stmts[I], 'inherited-order',
          'In a destructor inherited runs before the members are freed: call inherited last, after the cleanup',
          'warning');
      Break;
    end;
  finally
    Stmts.Free;
  end;
end;

function TExcRun.DtorOfThread(const ADef: TTSNode): Boolean;
const
  THREAD_CLASS = 'tthread';
var
  Cls, Meth, Full, ClsOrig: string;
  Info : TExcClassInfo;
  Depth: Integer;
begin
  Result:= False;
  if not ProcOwner(ADef, Cls, Meth) then Exit;
  Full:= StripGeneric(NodeStr(ADef.ChildByField('header').ChildByField('name')));
  ClsOrig:= LastSegment(Copy(Full, 1, LastDelimiter('.', Full) - 1));
  Depth:= 0;
  while (Cls <> '') and (Depth < MAX_CHAIN) do
  begin
    if Cls = THREAD_CLASS then Exit(True);
    if not FClasses.TryGetValue(Cls, Info) or (Length(Info.Parents) = 0) then Break;
    Cls:= Info.Parents[0];
    Inc(Depth);
  end;
  Result:= StoreDescends(ClsOrig, 'TThread');
end;

{ inherited-wrong-method: an override whose `inherited` names another method. }
procedure TExcRun.ScanWrongMethod(const N: TTSNode; const AInfo: TExcMethodInfo);
var
  I   : Integer;
  Name: string;
begin
  if N.IsNull or (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Exit;
  if (N.NodeType = 'inherited') and (N.NamedChildCount > 1) then
  begin
    Name:= LowerText(N.NamedChild(1));
    { 2.8: `inherited Text := ..` and `X := inherited Text` read or write a property of the ancestor }
    if (Name <> '') and (Name <> AInfo.Name) and (N.Parent.NodeType <> 'assignment') then
      EmitAt(N, 'inherited-wrong-method',
        Format('Override of "%s" calls "inherited %s": the ancestor method of the same name is not called',
          [AInfo.Name, Trim(NodeStr(N.NamedChild(1)))]), 'warning');
  end;
  for I:= 0 to N.NamedChildCount - 1 do ScanWrongMethod(N.NamedChild(I), AInfo);
end;

procedure TExcRun.CheckWrongMethod(const ADef: TTSNode; const AInfo: TExcMethodInfo);
begin
  if (not AInfo.IsOverride) or AInfo.IsCtorDtor then Exit;
  { 2.8: inherited Changed; inherited Click: the ancestor's method of the same name is called too }
  if TRegEx.IsMatch(NodeStr(ADef.ChildByField('body')), '\binherited\s*(?:[^\w\s]|(?:end|else|' + TRegEx.Escape(AInfo.Name) + ')\b)', [roIgnoreCase]) then Exit;
  ScanWrongMethod(ADef.ChildByField('body'), AInfo);
end;

{ message-handler-without-inherited. }
procedure TExcRun.CheckMessageHandler(const ADef: TTSNode; const AInfo: TExcMethodInfo);  // dl:ok too-many-exit-points@1557 -- REVIEWED 2026-12-27 INT29: now too-many-exit-points 11, more branches of the same kind, the reason stands; REVIEWED 2026-11-14 v151 INT: guard clauses per syntax shape; each early exit is a classification
var
  Body, Hdr: TTSNode;
  Stmts    : TList<TTSNode>;
  Empty    : Boolean;
begin
  if (not AInfo.IsMessage) or (AInfo.MessageId = '') then Exit;
  if not (StartsText('wm_', AInfo.MessageId) or StartsText('cm_', AInfo.MessageId)
          or StartsText('cn_', AInfo.MessageId)) then Exit;
  { 2.8 PREC28-B: a private message, WM_USER + n or a constant of the unit made of it, has no default processing }
  if TRegEx.IsMatch(AInfo.MessageId, '^wm_(user|app)\b', [roIgnoreCase]) then Exit;
  if TRegEx.IsMatch(TEncoding.UTF8.GetString(FSrc), '\b' + TRegEx.Escape(AInfo.MessageId) + '\s*=\s*\(?\s*wm_(user|app)\b', [roIgnoreCase]) then Exit;
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  Stmts:= BodyStatements(Body);
  try
    Empty:= Stmts.Count = 0;
  finally
    Stmts.Free;
  end;
  if Empty then Exit; { an empty handler swallows the message on purpose }
  if ContainsNode(Body, 'inherited') then Exit;
  if ContainsIdent(Body, ['DefaultHandler', 'DefWindowProc', 'CallWindowProc', 'Default', 'DefFrameProc',
       'DefMDIChildProc', 'WndProc', 'Dispatch']) then Exit;
  { TWinControl answers CM_EXIT / CM_ENTER with DoExit / DoEnter: a handler that calls it has done the default work }
  if (AInfo.MessageId = 'cm_exit') and ContainsIdent(Body, ['DoExit']) then Exit;
  if (AInfo.MessageId = 'cm_enter') and ContainsIdent(Body, ['DoEnter']) then Exit;
  if ContainsResultAssign(Body) then Exit; { the handler answers the message itself }
  Hdr:= ADef.ChildByField('header');
  EmitAt(Hdr.ChildByField('name'), 'message-handler-without-inherited',
    Format('Message handler "%s" neither calls inherited nor a default handler: the default processing of %s is lost',
      [AInfo.Name, UpperCase(AInfo.MessageId)]), 'warning');
end;

{ inherited-without-ancestor: bare inherited in a plain new method no ancestor declares. }
{ The first bare `inherited;` below N at any depth (2.9: also inside an if or a try), not in a nested routine or an
  anonymous method. }
class function TExcRun.FindBareInherited(const N: TTSNode; out AFound: TTSNode): Boolean;
var
  I: Integer;
begin
  AFound:= N;
  Result:= IsBareInherited(N);
  I:= 0;
  while (not Result) and (I < N.NamedChildCount) do
  begin
    Result:= (N.NamedChild(I).NodeType <> 'defProc') and (N.NamedChild(I).NodeType <> 'lambda') and FindBareInherited(N.NamedChild(I), AFound);
    Inc(I);
  end;
end;

procedure TExcRun.CheckNoAncestor(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);
var
  Body    : TTSNode;
  Vis      : string;
  Bare     : TTSNode;
begin
  if AInfo.IsOverride or AInfo.IsReintro or AInfo.IsMessage or AInfo.IsVirtual or AInfo.IsCtorDtor
     or AInfo.IsClassProc then Exit;
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') or not FindBareInherited(Body, Bare) then Exit;
  if AncestorMember(AClass, AInfo.Name, Vis) <> 0 then Exit;
  EmitAt(Bare, 'inherited-without-ancestor',
    Format('"inherited" in "%s" does nothing: no ancestor of %s declares a method of that name (forgotten override?)',
      [AInfo.Name, AClass]), 'warning');
end;

{ override-only-inherited: an override whose whole body forwards to the ancestor. }
procedure TExcRun.CheckOnlyInherited(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);  // dl:ok too-many-exit-points@d48b -- REVIEWED 2026-11-14 v151 INT: guard clauses per syntax shape; each early exit is a classification
var
  Body, Args: TTSNode;
  Stmts     : TList<TTSNode>;
  Tgt, Vis  : string;
  I         : Integer;
  Forward   : Boolean;
  Hdr       : TTSNode;
begin
  if not AInfo.IsOverride then Exit;
  if AInfo.IsOverload then Exit;
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  Stmts:= BodyStatements(Body);
  try
    if Stmts.Count <> 1 then Exit;
    Tgt:= InheritedTarget(Stmts[0], Args);
    if Tgt = '?' then Tgt:= InheritedResult(Stmts[0], Args);
    if Tgt = '?' then Exit;
    if (Tgt <> '') and (Tgt <> AInfo.Name) then Exit;
    Forward:= True;
    if (not Args.IsNull) and (Args.NamedChildCount > 0) then
    begin
      if Args.NamedChildCount <> Length(AInfo.ArgNames) then Forward:= False
      else
        for I:= 0 to Args.NamedChildCount - 1 do
          if LowerText(Args.NamedChild(I)) <> AInfo.ArgNames[I] then Forward:= False;
    end
    else if (Tgt <> '') and (Length(AInfo.ArgNames) > 0) and Args.IsNull then
      Forward:= True; { `inherited Name;` passes the current arguments }
    if not Forward then Exit;
  finally
    Stmts.Free;
  end;
  { an override in a more visible section may widen the visibility: only flag when the ancestor
    method is known to be at least as visible }
  if (AInfo.Vis = 'public') or (AInfo.Vis = 'published') then
  begin
    if AncestorMember(AClass, AInfo.Name, Vis) <> 1 then Exit;
    if not (ContainsText(Vis, 'public') or ContainsText(Vis, 'published')) then Exit;
  end;
  Hdr:= ADef.ChildByField('header');
  EmitAt(Hdr.ChildByField('name'), 'override-only-inherited',
    Format('Override "%s" only calls inherited: delete it, it changes nothing', [AInfo.Name]), 'hint');
end;

{ missing-inherited-call: an override of a component method that must chain to the ancestor. }
procedure TExcRun.CheckMissingInherited(const ADef: TTSNode; const AInfo: TExcMethodInfo; const AClass: string);
var
  Body, Hdr: TTSNode;
begin
  if (not AInfo.IsOverride) or AInfo.IsCtorDtor then Exit;
  { 2.9: no Paint here: a control that draws itself replaces the picture of its ancestor, that is the use of the hook }
  if not MatchText(AInfo.Name, ['loaded', 'createparams', 'createwnd', 'notification', 'setparent']) then Exit;
  Body:= ADef.ChildByField('body');
  if Body.IsNull or (Body.NodeType <> 'block') then Exit;
  if ContainsNode(Body, 'inherited') or ContainsNode(Body, 'asm') then Exit;
  { 2.8 PREC28-B: every ancestor's body is empty (TStyleHook.Paint) }
  if LifeAbove(AClass, skMethod, AInfo.Name) = 0 then Exit;
  Hdr:= ADef.ChildByField('header');
  { 2.9: the hooks are procedures; a function CreateParams makes an object of the descendant's own class }
  if StartsText('function', Trim(NodeStr(Hdr))) then Exit;
  EmitAt(Hdr.ChildByField('name'), 'missing-inherited-call',
    Format('Override "%s" does not call inherited: the ancestor''s own work for this hook is skipped', [AInfo.Name]),
    'warning');
end;

{ 2.8 PREC28-B: every body AText holds for AClass.AName does nothing (`begin end`, or only `inherited`): a descendant that does
  not call it skips nothing. }
function HasEmptyBody(const AText, AClass, AName: string): Boolean;
const
  BLANK = '(?:\s|//[^\n]*|\{[^}]*\})*';
begin
  var Head: string:= '^[ \t]*(?:constructor|destructor|procedure|function)\s+' + TRegEx.Escape(AClass) + '(?:<[^>]*>)?\.' + TRegEx.Escape(AName) + '\b';
  var Bodies: Integer:= TRegEx.Matches(AText, Head, [roIgnoreCase, roMultiLine]).Count;
  Result:= (Bodies > 0) and (Bodies = TRegEx.Matches(AText, Head + '\s*(?:\([^)]*\))?\s*;' + BLANK + 'begin' + BLANK
    + '(?:inherited\b[^;]*;' + BLANK + ')?end\s*;', [roIgnoreCase, roMultiLine]).Count);
end;

{ 2.9 W52: a constructor of this name leaves a descendant free to make the object without it: Create.. is asked for itself, and
  Attach, Open and the like put an object around something that exists. }
function LeavesChoice(const AConstructor: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AConstructor, '^(Create|Attach|Open|Wrap|From|Load|Copy|Clone)', [roIgnoreCase]);
end;

function TExcRun.UnitText(const AStore: ISymbolStore; AFileId: Int64): string;
begin
  var Path: string:= AStore.GetFilePath(AFileId);
  if FTexts.TryGetValue(Path, Result) then Exit;
  Result:= if TFile.Exists(Path) then TSourceFile.ReadAllText(Path, TEncoding.ANSI) else '';
  FTexts.Add(Path, Result);
end;

function TExcRun.StoreLifeAbove(const AStore: ISymbolStore; AId: Int64; AKind: TSymbolKind; const AHook: string): Integer;

  { 2.9 W52: the only constructors of the class have other names: whoever makes the object must run one of them }
  function NoneIsCreate(const AIn: ISymbolStore; AClassId: Int64): Boolean;
  begin
    for var Mem: TSymbol in AIn.FindAllChildSymbols(AClassId) do
      if (Mem.Kind = skConstructor) and LeavesChoice(Mem.Name) then Exit(False);
    Result:= True;
  end;

  function Declares(const AIn: ISymbolStore; AClassId: Int64): Boolean;
  begin
    Result:= False;
    for var Mem: TSymbol in AIn.FindAllChildSymbols(AClassId) do
    begin
      { a constructor under another name (Attach, Open) is another way to make the object, nobody calls it from Create }
      var OtherWay: Boolean:= (AKind = skConstructor) and (Mem.Kind = AKind) and not StartsText('Create', Mem.Name) and not NoneIsCreate(AIn, AClassId);
      if (if AHook = '' then (Mem.Kind = AKind) and not OtherWay else SameText(Mem.Name, AHook)) and not ContainsText(Mem.Modifiers + ' ' + Mem.Directives, 'abstract')
         and not HasEmptyBody(UnitText(AIn, Mem.FileId), AIn.GetSymbolById(AClassId).Name, Mem.Name) then Exit(True);
    end;
  end;

begin
  if Declares(AStore, AId) then Exit(1);
  Result:= 0;
  for var Anc: TTypeAncestor in AStore.GetTransitiveAncestors(AId) do
  begin
    if SameText(Anc.Name, ROOT_CLASS) then Continue;
    if Anc.Resolved and (Anc.SymbolId > 0) then
    begin
      if SameText(Anc.Kind, 'class') and Declares(AStore, Anc.SymbolId) then Exit(1);
      Continue;
    end;
    { behind the first name of the list stand interfaces, which hold no code (TSpecification<T> = class(TInterfacedObject, Predicate<T>)) }
    if Anc.Ordinal > 0 then Continue;
    { a name the project index only knows by name: its class is in the library }
    var Above: Integer:= if (FLib = nil) or (AStore = FLib) then -1 else StoreLifeFrom(Anc.Name, AKind, AHook, {AInFile=}False);
    if Above > 0 then Exit(1);
    if Above < 0 then Result:= -1;
  end;
end;

{ The class AName names a parent in this file (AInFile), or one that the project index could not bind. The file means a class of
  the project only when it sees it; an unbound parent is a class of the library, whatever other units declare. }
function TExcRun.StoreLifeFrom(const AName: string; AKind: TSymbolKind; const AHook: string; AInFile: Boolean): Integer;
begin
  Result:= -1;
  for var St: ISymbolStore in [FStore, FLib] do
  begin
    if (St = nil) or ((St = FStore) and not AInFile) then Continue;
    var Known: Boolean:= False;
    var Named: TArray<TSymbol>:= St.FindSymbolsByExactName(AName);
    if St = FStore then Named:= InReach(FStore, FFileId, Named);
    for var Sy: TSymbol in Named do
    begin
      if Sy.Kind not in [skClass, skInterface] then Continue;
      var Above: Integer:= if Sy.Kind = skInterface then 0 else StoreLifeAbove(St, Sy.Id, AKind, AHook);
      if Above > 0 then Exit(1);
      if not Known or (Above < 0) then Result:= Above;
      Known:= True;
    end;
    if Known then Exit;
  end;
end;

function TExcRun.LifeAbove(const AClass: string; AKind: TSymbolKind; const AHook: string): Integer;  // dl:ok too-many-exit-points@4424 -- REVIEWED 2026-12-25 INT28: guards of a tree walk: each Exit answers one case
var
  Cls: TExcClassInfo;
begin
  if not FClasses.TryGetValue(AClass, Cls) then Exit(-1);
  for var Depth: Integer:= 1 to MAX_CHAIN do
  begin
    if (Length(Cls.Parents) = 0) or SameText(Cls.Parents[0], ROOT_CLASS) then Exit(0);
    if (AHook = '') and SameText(Cls.Parents[0], 'TInterfacedObject') then Exit(0); { it declares no constructor, its Destroy is TObject's }
    var Par: string:= Cls.Parents[0];
    if not FClasses.TryGetValue(Par, Cls) then Exit(StoreLifeFrom(Par, AKind, AHook, {AInFile=}True));
    if (AHook <> '') and Cls.Methods.ContainsKey(LowerCase(AHook)) and not HasEmptyBody(TEncoding.UTF8.GetString(FSrc), Par, AHook) then Exit(1);
    { 2.9 W52: no constructor of the class is called Create.., so the one it has is the only way to make the object }
    var AnyName: Boolean:= True;
    for var MI: TExcMethodInfo in Cls.Methods.Values do
      if MI.IsConstructor and LeavesChoice(MI.Name) then AnyName:= False;
    for var MI: TExcMethodInfo in Cls.Methods.Values do
      if (AHook = '') and (if AKind = skConstructor then MI.IsConstructor and (AnyName or MI.Name.StartsWith('create')) else MI.IsDestructor)
         and not HasEmptyBody(TEncoding.UTF8.GetString(FSrc), Par, MI.Name) then Exit(1);
  end;
  Result:= -1;
end;

procedure TExcRun.CheckMissingLife(const ARoot: TTSNode);
var
  OwnerAt: TDictionary<Integer, string>;

  { line of each routine header -> its class }
  procedure NoteOwners(const N: TTSNode);
  var
    Cls, Meth: string;
  begin
    if N.IsNull then Exit;
    if (N.NodeType = 'defProc') and ProcOwner(N, Cls, Meth) then
      OwnerAt.AddOrSetValue(Integer(N.ChildByField('header').StartPoint.Row) + 1, Cls);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do NoteOwners(N.NamedChild(I));
  end;

begin
  var Found: TArray<TLintFinding>:= TAstChecker.CheckMissingInherited(FFile);
  if Length(Found) = 0 then Exit;
  OwnerAt:= TDictionary<Integer, string>.Create;
  try
    NoteOwners(ARoot);
    for var F: TLintFinding in Found do
    begin
      var Cls: string;
      var Kind: TSymbolKind:= if F.RuleId = MISSING_CTOR then skConstructor else skDestructor;
      var Hook: string:= '';
      for var H: string in LIFE_HOOKS do
        if F.Message.StartsWith(H) then Hook:= H;
      if FWants(F.RuleId) and (not OwnerAt.TryGetValue(F.StartLine, Cls) or (LifeAbove(Cls, Kind, Hook) <> 0)) then FFindings.Add(F);
    end;
  finally
    OwnerAt.Free;
  end;
end;

procedure TExcRun.CheckProc(const ADef: TTSNode);
var
  Info : TExcMethodInfo;
  Cls  : string;
begin
  if IsDtorProc(ADef) and FWants('inherited-order') then CheckDtorOrder(ADef);
  if not ProcInfo(ADef, Info, Cls) then Exit;
  if FWants('inherited-wrong-method') then CheckWrongMethod(ADef, Info);
  if FWants('message-handler-without-inherited') then CheckMessageHandler(ADef, Info);
  if FWants('inherited-without-ancestor') then CheckNoAncestor(ADef, Info, Cls);
  if FWants('override-only-inherited') then CheckOnlyInherited(ADef, Info, Cls);
  if FWants('missing-inherited-call') then CheckMissingInherited(ADef, Info, Cls);
end;

procedure TExcRun.Visit(const N: TTSNode);
var
  I, J: Integer;
  C   : TTSNode;
  Vr  : string;
begin
  if N.IsNull then Exit;
  if N.NodeType = 'defProc' then CheckProc(N)
  else if N.NodeType = 'try' then
  begin
    if FWants('except-handler-order') then CheckTry(N);
  end
  else if N.NodeType = 'exceptionHandler' then
  begin
    if FWants('exception-freed') then
    begin
      Vr:= '';
      for J:= 0 to N.NamedChildCount - 1 do
        if N.NamedChild(J).NodeType = 'identifier' then
        begin
          if N.NamedChild(J).StartByte < N.ChildByField('exception').StartByte then
            Vr:= LowerText(N.NamedChild(J));
          Break;
        end;
      if (Vr <> '') and (not ContainsIdent(N, ['AcquireExceptionObject', 'RaiseOuterException'])) then
        for J:= 0 to N.NamedChildCount - 1 do
        begin
          C:= N.NamedChild(J);
          if C.StartByte > N.ChildByField('exception').StartByte then ScanHandlerFree(C, Vr);
        end;
    end;
  end
  else if N.NodeType = 'statement' then  // dl:ok collapsible-if@0cce -- REVIEWED 2026-11-14 v151 INT: outer test guards a distinct shape; kept separate for the comment and later branches
    if FWants('destroy-called-directly') then CheckDestroyDirect(N);
  for I:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
end;

function TExcRun.Run(const ARoot: TTSNode): TArray<TLintFinding>;
begin
  CollectClasses(ARoot);
  Visit(ARoot);
  if FWants(MISSING_CTOR) or FWants(MISSING_DTOR) then CheckMissingLife(ARoot);
  Result:= FFindings.ToArray;
end;

end.
