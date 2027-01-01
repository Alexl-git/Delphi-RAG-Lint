unit DRagLint.Refactor.Rename;

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System  .Generics.Collections
  , System  .Generics.Defaults
  , DRagLint.Core    .Model
  , DRagLint.Core    .Interfaces
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.MCP.Server.pas), [drag-lint]declaration (DRagLint.Refactor.Rename.pas), [drag-lint]declaration (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.CLI.OtherVerbs.CountDistinctFiles (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.Fix.V151.Legacy.FixLocalShadowsField (DRagLint.Fix.V151.Legacy.pas), [drag-lint]DRagLint.LSP.Feature.Rename.BuildWorkspaceEdit (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.LSP.Feature.Rename.CompileGateReason (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.FormatRenameEditsAsJson (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners (DRagLint.Refactor.MultiProjectRename.pas),
  /// [drag-lint]DRagLint.Refactor.MultiProjectRename.RenameAcrossOwners.AddEdits (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits.EmitRenameEdits (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.Rename.CompareEdits (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.SnapEditsToToken (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Apply (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocal (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.AddDocEdits (DRagLint.Refactor.Rename.pas),
  /// [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.AddTextHit (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.EditOf (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.EditOfPlace (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan.WalkIncludes (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.RenderDryRun (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.Rename.TRenameRefactoring.StaleEditReason (DRagLint.Refactor.Rename.pas), [drag-lint]DRagLint.Refactor.RenameProof.ApplyRenameGated (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.ProofOf (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.ProveLocalRename (DRagLint.Refactor.RenameProof.pas),
  /// [drag-lint]DRagLint.Refactor.RenameProof.RenameGateFiles (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.RenameUngatedSeam (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.AddEdit (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.Create (DRagLint.Refactor.RenameProof.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.Fix.V151.Legacy, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.Rename, [drag-lint]DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameEdit = record
    FilePath: string ;
    Line    : Integer; // 1-based
    Col     : Integer; // 1-based CHARACTER column of the decoded file (TTextFileFormat), not the index byte column
    OldName : string ;
    NewName : string ;
  end;

  /// <summary>How the column a routine-local rename starts from is counted.</summary>
  /// <remarks>rcCharacter: a lint finding's or an editor's 1-based character column, read as nothing else. rcEither: a
  /// column typed by the user, which may also be the 1-based UTF-8 byte column.</remarks>
  TRenameColumn = (rcEither, rcCharacter);

  /// <summary>Tells whether two type texts of one file name the same type; see TTypeNames.Same.</summary>
  /// <param name="AType">A type as it is written.</param>
  /// <param name="AOther">The other one.</param>
  /// <returns>The answer.</returns>
  TSameTypeCheck = reference to function(const AType, AOther: string): Boolean;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), [drag-lint]DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), [drag-lint]DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), [drag-lint]DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas), [drag-lint]DRagLint.Refactor.MultiProjectRename.CandidateWhy (DRagLint.Refactor.MultiProjectRename.pas), [drag-lint]DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.FreeCandidates (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.NamingFix.LocalFieldPrefixReason (DRagLint.Refactor.NamingFix.pas), [drag-lint]DRagLint.Refactor.RenameProof.ProveLocalRename (DRagLint.Refactor.RenameProof.pas),
  /// [drag-lint]DRagLint.Refactor.RenameProof.TProver.CheckDfmNames (DRagLint.Refactor.RenameProof.pas), [drag-lint]DRagLint.Refactor.RenameProof.TProver.CheckNewNameDeclarations (DRagLint.Refactor.RenameProof.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.OtherVerbs, [drag-lint]DRagLint.LSP.Feature.Rename, [drag-lint]DRagLint.MCP.Server, [drag-lint]DRagLint.Refactor.ExtractMethod, [drag-lint]DRagLint.Refactor.MultiProjectRename, [drag-lint]DRagLint.Refactor.NamingFix, [drag-lint]DRagLint.Refactor.RenameProof</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TRenameRefactoring = class
    public
      /// <summary>Edits that rename the symbol AQName to ANewName: its
      /// declaration, its implementation header, and every reference that is
      /// THIS symbol's. References are looked up by name, then filtered: a ref
      /// the resolver bound to another symbol is skipped; a ref it could not
      /// bind is skipped too when another indexed symbol carries the name
      /// (E5 -- UnresolvedCandidateNotes lists those); and a .dfm event
      /// binding (`OnClick = Name`) is kept only when the form's root class is
      /// the method's owner class, or descends from it with no class on the
      /// way down declaring a member of the same name (rename spec 2.2, X-25).
      /// A same-named handler of another form, its call sites and its .dfm
      /// binding are never edited. Every edit's Col is a 1-based CHARACTER
      /// (UTF-16 code unit) column of the file as TTextFileFormat decodes it;
      /// the index's UTF-8 byte columns are converted (W5-D), so a line with
      /// non-ASCII text before the name gets the right column in every
      /// encoding (ANSI, UTF-8 with or without a BOM).</summary>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ANewName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TRenameEdit&gt; -- Observed: nil;
      /// List.ToArray.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Model.IsBareInheritedSite, DRagLint.Core.Model.IsForInImplicitSite/4, DRagLint.Refactor.Rename.CompareEdits, DRagLint.Refactor.Rename.DecodedLines, DRagLint.Refactor.Rename.DfmBindingBelongsTo, DRagLint.Refactor.Rename.FindIdentFrom (+22 more)</para>
      /// <para>Complexity: 26 (cyclomatic, outer body), 177 lines (full implementation)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
      /// <seealso cref="DRagLint.Core.Model.IsBareInheritedSite"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Build(const AStore: ISymbolStore; const AQName, ANewName: string): TArray<TRenameEdit>;
      /// <summary>Writes AEdits to disk through TTextEditApplier, the shared
      /// in-place writer (W5-D): one rewrite per file, keeping the encoding,
      /// BOM and line-break style it was stored with (TTextFileFormat) -- a
      /// UTF-8 file with or without a BOM stays so, an LF file stays LF, any
      /// other BOM-less file is ANSI. Each edit replaces OldName at (Line, Col),
      /// a character column; when the token is not there, the first occurrence
      /// of OldName to the right on that line. A file none of whose edits
      /// applies is not rewritten, gets no .bak and is not counted.
      /// All-or-nothing (1.40): the original bytes of every file are held before
      /// the first write; if any write raises, every file already written is
      /// restored byte-for-byte and the exception is re-raised.</summary>
      /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TRenameEdit&gt;</param>
      /// <param name="AWriteBackups"><!-- drag-lint:auto type -->Boolean</param>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed:
      /// TTextEditApplier.Apply(TEs.ToArray, AWriteBackups).</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: Copy, Default, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Refactor.Rename.DecodedLines, DRagLint.Refactor.TextEdit.TTextEditApplier.Apply/2, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/1 (+11 more)</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 83 lines (full implementation)</para>
      /// <para>Catches: Exception (empty); Exception (re-raise)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Refactor.Rename.DecodedLines"/>
      /// <seealso cref="DRagLint.Refactor.TextEdit.TTextEditApplier.Apply"/>
      /// <seealso cref="System.Classes.TStrings.Get"/>
      /// <seealso cref="System.Classes.TStrings.GetCount"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Apply(const AEdits: TArray<TRenameEdit>; AWriteBackups: Boolean) : Integer            ; // returns files touched
      /// <param name="AEdits"><!-- drag-lint:auto type -->const TArray&lt;TRenameEdit&gt;</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: SB.ToString.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: System.SysUtils.Format/2, System.SysUtils.TStringBuilder.AppendLine/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
      /// <para>Pure</para>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.AppendLine"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
      /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.Apply"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function RenderDryRun(const AEdits: TArray<TRenameEdit>)                  : string             ;
      /// <summary>True when AName is a Delphi reserved word (case-insensitive) and
      /// therefore cannot be used as an identifier.</summary>
      /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.Refactor.ExtractMethod.TExtractMethodRefactoring.Build (DRagLint.Refactor.ExtractMethod.pas), DRagLint.Refactor.NamingFix.LocalFieldPrefixReason (DRagLint.Refactor.NamingFix.pas), DRagLint.Refactor.Rename.TRenameRefactoring.ConflictReason (DRagLint.Refactor.Rename.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.IsReservedDelphiWord</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.IsReservedDelphiWord"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.Apply"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.BinaryDfmReason"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.Build"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocal"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function IsReservedWord(const AName: string): Boolean;
      /// <summary>Non-empty human reason when renaming AQName to ANewName would be
      /// unsafe: ANewName is a reserved word, or a sibling symbol named ANewName
      /// already exists under the same parent. '' when the rename is safe.</summary>
      /// <param name="AStore"><!-- drag-lint:auto type -->const ISymbolStore</param>
      /// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ANewName"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Format('"%s" is a
      /// reserved word', [ANewName]); Format('a symbol named "%s" already exists in the
      /// same scope', [ANewName]).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.MultiProjectRename.CandidateWhy (DRagLint.Refactor.MultiProjectRename.pas), DRagLint.Refactor.NamingFix.FreeCandidates (DRagLint.Refactor.NamingFix.pas)</para>
      /// <para>Calls: DRagLint.Core.DelphiName.DelphiNameFault, DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Refactor.Rename.TRenameRefactoring.IsReservedWord, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Contains/1</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Core.DelphiName.DelphiNameFault"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.IsReservedWord"/>
      /// <seealso cref="System.SysUtils.Format"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ConflictReason(const AStore: ISymbolStore; const AQName, ANewName: string): string;
      /// <summary>Non-empty human reason when the short name of AQName occurs as an
      /// identifier token in an .inc file the index holds; '' otherwise. A rename
      /// must then be refused: the index records no references inside {$I}
      /// included text (indexer limit, not yet lifted), so Build would rewrite the
      /// declaration and leave every use inside the include stale.</summary>
      /// <param name="AStore">Open index; its `files` rows are the project closure
      /// that is scanned. Must not be nil.</param>
      /// <param name="AQName">Qualified name of the symbol to rename; only its last
      /// dot segment is matched (case-insensitive, whole identifier).</param>
      /// <returns>'' when no indexed .inc file uses the name; else a message that
      /// names every such .inc file.</returns>
      /// <remarks>
      /// A text scan, deliberately conservative: comments ({ }, (* *), //)
      /// and string literals are skipped, but any other same-named identifier in an
      /// include refuses the rename even if it binds to a different symbol. An .inc
      /// that is listed but missing on disk is ignored. N-06: an include that holds
      /// a uses entry naming the short name (a unit_uses row with origin_path) is
      /// named too, even when the index keeps no files row for that .inc.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.RenameProof.TProver.CheckNewNameDeclarations (DRagLint.Refactor.RenameProof.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Core.Encoding.TryReadSourceBytes, DRagLint.Core.Interfaces.ISymbolStore.FindUsersOfUnit, DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps, DRagLint.Core.Model.TUnitUse.FromInclude, DRagLint.Refactor.Rename.IdentOccursIn, DRagLint.Refactor.Rename.IsDeclaredInRoutine, DRagLint.Refactor.Rename.LastDotSegment, System.Classes.TStringList.Add, System.Classes.TStringList.Create/0 (+12 more)</para>
      /// <para>Returns: ''; Format('the include file %s cannot be read, so a use of "%s" in it cannot be ruled out.', [Stamp.Path, ShortName])</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 38 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
      /// <seealso cref="DRagLint.Core.Encoding.TryReadSourceBytes"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindUsersOfUnit"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetAllFileStamps"/>
      /// <seealso cref="DRagLint.Core.Model.TUnitUse.FromInclude"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function IncludeUseReason(const AStore: ISymbolStore; const AQName: string): string;
      /// <summary>Non-empty human reason when the unit declaring AQName has a
      /// BINARY form file (sibling .dfm) that contains the symbol's short name as
      /// an identifier; '' otherwise. A rename must then be refused: Build rewrites
      /// event bindings (`OnClick = Button1Click`) only in TEXT .dfm files, which
      /// the index parses; a binary .dfm is opaque to it, so the form would keep
      /// the old handler name and fail to load.</summary>
      /// <param name="AStore">Open index; resolves AQName to its declaring file.
      /// Must not be nil.</param>
      /// <param name="AQName">Qualified name of the symbol to rename; only its last
      /// dot segment is matched (case-insensitive, whole identifier).</param>
      /// <returns>'' when the symbol is unknown, its unit has no .dfm, the .dfm is
      /// text, or the binary .dfm does not contain the name; else a message naming
      /// the .dfm and saying it is binary.</returns>
      /// <remarks>
      /// A byte scan, deliberately conservative: any same-named
      /// identifier in the binary stream refuses (a component or property of that
      /// name, too). Binary = the file starts with the resource header byte $FF or
      /// with the 'TPF0' signature.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.LSP.Feature.Rename.HandleRename (DRagLint.LSP.Feature.Rename.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Refactor.Rename.BinaryDfmText, DRagLint.Refactor.Rename.FindIdentFrom, DRagLint.Refactor.Rename.IsBinaryDfm, DRagLint.Refactor.Rename.IsDeclaredInRoutine, DRagLint.Refactor.Rename.LastDotSegment, System.SysUtils.ChangeFileExt, System.SysUtils.FileExists, System.SysUtils.TEncoding.GetANSI, System.SysUtils.TEncoding.GetString/1</para>
      /// <para>Returns: ''; BinaryDfmText(DfmPath, ShortName)</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Refactor.Rename.BinaryDfmText"/>
      /// <seealso cref="DRagLint.Refactor.Rename.FindIdentFrom"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BinaryDfmReason(const AStore: ISymbolStore; const AQName: string): string;
      /// <summary>The form files rename leaves alone although they may bind the
      /// method AQName -- one note per file, for the caller to REPORT (W5-D): it
      /// never refuses. Scanned: the sibling .dfm of the method's owner class
      /// and of every indexed class descending from it. Noted: a BINARY .dfm
      /// that contains the method's short name (the index cannot see inside
      /// it), and a TEXT .dfm that is not in the index and contains the name
      /// as an identifier (its bindings have no refs rows to rewrite).</summary>
      /// <param name="AStore">The project index (read-only use).</param>
      /// <param name="AQName">Qualified name of the symbol being renamed.</param>
      /// <returns>Empty when the symbol is unknown, is not a member of a class,
      /// or no such file exists; else one human-readable note per file, naming
      /// the file and why it was not rewritten.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// The owner's OWN binary .dfm is BinaryDfmReason's refusal;
      /// callers ask that first, so in practice it is never noted here. A
      /// text .dfm that IS indexed is rewritten by Build and never noted.
      /// Reads the files; does not write.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas), DRagLint.Refactor.RenameProof.TProver.CheckDfmNames (DRagLint.Refactor.RenameProof.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames, DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Refactor.Rename.ClassDescendsFrom, DRagLint.Refactor.Rename.FindIdentFrom, DRagLint.Refactor.Rename.IdentOccursIn (+15 more)</para>
      /// <para>Returns: nil; Notes.ToArray</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 53 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindFileIdByPath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function SkippedDfmNotes(const AStore: ISymbolStore; const AQName: string): TArray<string>;
      /// <summary>One note per reference Build leaves UNRENAMED because the
      /// resolver could not bind it and another indexed symbol carries the same
      /// name (E5): `path:line:col: unresolved reference to "Name" not renamed
      /// -- the index cannot tell it from Other.Q.Name; check it by hand`.
      /// An unbound ref is renamed only when no other indexed symbol has its
      /// name; this lists the rest, so a rename is never silently partial and
      /// never silently rewrites another symbol's call.</summary>
      /// <param name="AStore">The project index (read-only use).</param>
      /// <param name="AQName">Qualified name of the symbol being renamed.</param>
      /// <returns>Empty when the symbol is unknown or every by-name ref is bound,
      /// a .dfm event binding, or unambiguous; else one note per source position
      /// (line and col as the index records them).</returns>
      /// <remarks>
      /// Reads the store only. Guard:
      /// DLTester DLT.T4cs5.RenameUnresolvedByName.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById, DRagLint.Core.Model.CanBeCallTarget, DRagLint.Refactor.Rename.LastDotSegment, DRagLint.Refactor.Rename.UnresolvedCandidates, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.SysUtils.Format/2</para>
      /// <para>Returns: nil</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindCallersByName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetSymbolById"/>
      /// <seealso cref="DRagLint.Core.Model.CanBeCallTarget"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function UnresolvedCandidateNotes(const AStore: ISymbolStore; const AQName: string): TArray<string>;
      /// <summary>Explains a rename that matched nothing: the name must be
      /// qualified, and up to 5 indexed symbols whose last segment equals the
      /// requested name are listed as candidate qualified names.</summary>
      /// <param name="AStore">The project index (read-only use).</param>
      /// <param name="AQName">The name the caller asked to rename (bare or qualified).</param>
      /// <param name="AFromFile">File the name was asked from ('' = unknown). Candidates are ranked: declared in that file first, then in its directory, then the rest (library units); each tier alphabetical.</param>
      /// <returns>'' when no indexed symbol carries the short name; else
      /// `Qualify the name (Unit.Type.Member). Candidates: A.B.R; C.D.R` with at
      /// most 5 candidates, then ` (+N more)` when there are others.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
      /// <remarks>
      /// Reads the store only. Guard:
      /// DLTester DLT.T3s4.RenameQnameLocalHints.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas)</para>
      /// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.Refactor.Rename.LastDotSegment, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetItem, System.Generics.Collections.TList.Sort/1, System.SysUtils.CompareStr/2, System.SysUtils.ExtractFilePath, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
      /// <para>Complexity: 16 (cyclomatic, outer body), 47 lines (full implementation)</para>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByExactName"/>
      /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
      /// <seealso cref="DRagLint.Refactor.Rename.LastDotSegment"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function NotFoundHint(const AStore: ISymbolStore; const AQName: string; const AFromFile: string = ''): string;
      /// <summary>Non-empty human reason when any edit's recorded position no
      /// longer holds its old name on disk; '' when every edit is still in place.
      /// A rename must then be refused: the file changed after it was indexed, and
      /// rewriting whatever now sits there would corrupt it.</summary>
      /// <param name="AEdits">Edits as Build / BuildLocal return them (Col already
      /// snapped from a declaration keyword onto the name).</param>
      /// <returns>'' when, for every edit, the file exists and OldName sits at
      /// (Line, Col) as a whole identifier (case-insensitive); else a message
      /// "index out of date for File:Line ..." naming the first stale edit.</returns>
      /// <exception cref="EInvalidCast"><!-- drag-lint:auto exc -->via System.Generics.Collections.TObjectDictionary.Create</exception>
      /// <remarks>
      /// Never scans for the name elsewhere: a reference that moved on
      /// disk (other line, or other column on its line) is stale, not retargeted.
      /// Reads each file once.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.CLI.OtherVerbs.DoRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.CLI.OtherVerbs.FinishRename (DRagLint.CLI.OtherVerbs.pas), DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Refactor.Rename.BinaryDfmText, DRagLint.Refactor.Rename.DecodedLines, DRagLint.Refactor.Rename.IsBinaryDfm, DRagLint.Refactor.Rename.IsIdentAt, System.Classes.TStrings.Get, System.Classes.TStrings.GetCount, System.Generics.Collections.TObjectDictionary.Create/2, System.SysUtils.ExtractFileExt, System.SysUtils.Format/2, System.SysUtils.SameText/2</para>
      /// <para>Returns: ''</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Refactor.Rename.BinaryDfmText"/>
      /// <seealso cref="DRagLint.Refactor.Rename.DecodedLines"/>
      /// <seealso cref="DRagLint.Refactor.Rename.IsBinaryDfm"/>
      /// <seealso cref="DRagLint.Refactor.Rename.IsIdentAt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function StaleEditReason(const AEdits: TArray<TRenameEdit>): string;
      /// <summary>Routine-local rename of the parameter or local variable whose
      /// declaration identifier sits at (ALine, ACol) (1-based) in AFile. Emits a
      /// TRenameEdit for the declaration, every in-scope use within the owning
      /// routine body, and the matching parameter in the header this routine implements:
      /// its class member's or forward/interface declProc, the same class path, the same
      /// routine name and the same parameter list (or any, when the implementation header
      /// repeats none). Shadowing nested routines, qualified members (X.Name) on
      /// both exprDot and genericDot rhs sides, and with-statement members are
      /// conservatively skipped. Empty array if no param/local decl is found at that
      /// position, or when ACol names two locals (BuildLocalScan's AColumnNote). Pure AST -- no symbol store.
      /// Known limitation (deliberate conservative choice): occurrences inside a
      /// with block are skipped entirely. A nested routine's forward header is not
      /// followed; the compile gate reports it.</summary>
      /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ANewName"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AColumn">How ACol is counted.</param>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TRenameEdit&gt; -- Observed:
      /// BuildLocalScan(AFile, ALine, ACol, ANewName, WithSites, NewSites, ColumnNote).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Refactor.NamingFix.BuildTargetEdits (DRagLint.Refactor.NamingFix.pas)</para>
      /// <para>Calls: DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan</para>
      /// <para>Pure</para>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocalScan"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.Apply"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.BinaryDfmReason"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.Build"/>
      /// <seealso cref="DRagLint.Refactor.Rename.TRenameRefactoring.ConflictReason"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildLocal(const AFile: string; ALine, ACol: Integer; const ANewName: string; AColumn: TRenameColumn): TArray<TRenameEdit>;
      /// <summary>BuildLocal, and what BuildLocal cannot decide: the same walk, which does not stop at a
      /// `with` but reports the bare occurrences it finds under one, and every bare occurrence of the new
      /// name in the routine.</summary>
      /// <param name="AFile">The source file.</param>
      /// <param name="ALine">1-based line of the declaration identifier.</param>
      /// <param name="ACol">1-based column of the declaration identifier.</param>
      /// <param name="ANewName">The new name.</param>
      /// <param name="AColumn">How ACol is counted.</param>
      /// <param name="ASameType">Asked when only the types tell which heading belongs to an implementation; nil: two texts are two types.</param>
      /// <param name="AWithSites">Out: bare occurrences of the name under a `with`, not in the result: a `with`
      /// target may declare the name, which pure AST cannot tell (RenameProof asks the index).</param>
      /// <param name="ANewNameSites">Out: bare occurrences of ANewName in the routine. Each would bind to the
      /// renamed local afterwards, and dcc accepts that when the types agree. An entry with another FilePath than AFile is an include file read
      /// inside the routine that names one of the two, or that is not found: its text is not rewritten.</param>
      /// <param name="AColumnNote">Out: '' unless ACol is ambiguous (see remarks), or the target is a parameter whose heading and implementation cannot be
      /// told for certain: both are renamed or neither. Then why, and the result is empty.</param>
      /// <returns>What BuildLocal returns.</returns>
      /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
      /// <remarks>
      /// Pure AST. With rcCharacter ACol is the identifier's character column (a lint finding's). With rcEither it is
      /// that or the UTF-8 byte column: when a non-ASCII character sits before it on the line, the two readings can name two identifiers:
      /// the one that is a parameter or local of its routine is taken (byte when neither is); when BOTH are, the
      /// result is empty and AColumnNote says so -- a guess would rename the wrong local (1.52 RENRES).
      /// Every returned Col is a character column, as StaleEditReason and Apply expect.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Refactor.Rename.TRenameRefactoring.BuildLocal (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.ProveLocalRename (DRagLint.Refactor.RenameProof.pas)</para>
      /// <para>Calls: AddTextHit, ArgNames, ArgsSig, BestOf, BlankedCode, CharInSet, Copy, Default, DocParamPlaces, DRagLint.Diagnostics.ParseCache.TAstParseCache.Get (+71 more)</para>
      /// <para>Returns: Default(TTSNode); Best[0]; nil; BestOf(Found, Ranks); Final.ToArray</para>
      /// <para>Complexity: 36 (cyclomatic, outer body), 725 lines (full implementation)</para>
      /// <para>Mutates: AWithSites (out), ANewNameSites (out), AColumnNote (out)</para>
      /// <seealso cref="DRagLint.Diagnostics.ParseCache.TAstParseCache.Get"/>
      /// <seealso cref="DRagLint.Refactor.LocalScope.IsOther"/>
      /// <seealso cref="DRagLint.Refactor.LocalScope.TLocalNameMap.Create"/>
      /// <seealso cref="DRagLint.Refactor.LocalScope.TLocalNameMap.ScopeAt"/>
      /// <seealso cref="DRagLint.Refactor.LocalScope.TLocalNameMap.SpanOf"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function BuildLocalScan(const AFile: string; ALine, ACol: Integer; const ANewName: string; AColumn: TRenameColumn;
        const ASameType: TSameTypeCheck; out AWithSites, ANewNameSites: TArray<TRenameEdit>; out AColumnNote: string): TArray<TRenameEdit>;
  end;

/// <summary>True when AName sits at 1-based ACol of ALine as a whole identifier, case-insensitive.</summary>
/// <param name="ALine">The decoded line.</param>
/// <param name="AName">The identifier.</param>
/// <param name="ACol">1-based character column.</param>
/// <returns>True on a whole-identifier match.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.Rename.NameAfterDeclKeywords (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.Rename.PlaceOnDeclName (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.Rename.TRenameRefactoring.StaleEditReason (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.TProver.AddDeclTokens (DRagLint.Refactor.RenameProof.pas), DRagLint.Refactor.RenameProof.TProver.ScanDfmComponent (DRagLint.Refactor.RenameProof.pas) (+1 more)</para>
/// <para>Calls: Copy, DRagLint.Refactor.Rename.IsIdentChar, System.SysUtils.SameText/2</para>
/// <para>Returns: OpenEdge and CloseEdge and SameText(Copy(ALine, ACol, Length(AName)), AName)</para>
/// <seealso cref="DRagLint.Refactor.Rename.IsIdentChar"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsIdentAt(const ALine, AName: string; ACol: Integer): Boolean;
/// <summary>Moves the place of a declaration onto the name it declares.</summary>
/// <param name="ALines">The decoded lines of the file.</param>
/// <param name="AName">The identifier.</param>
/// <param name="ALine">1-based line; in: where the index says the declaration starts, out: the line of the name.</param>
/// <param name="ACol">1-based character column, likewise.</param>
/// <returns>False when the name is not there; the place is unchanged then.</returns>
/// <remarks>A declaration can start before its name: at its attributes, which may stand on lines of their own, and at its
/// keywords (`class function`, `property`). Nothing else is passed over, so a place that is out of date stays refused.</remarks>
function PlaceOnDeclName(ALines: TStringList; const AName: string; var ALine, ACol: Integer): Boolean;
/// <summary>Index just past the comment, string literal or numeric run that starts at APos.</summary>
/// <param name="AText">The source text.</param>
/// <param name="APos">1-based position.</param>
/// <returns>APos itself when none starts there.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.Rename.IdentOccursIn (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.Rename.SkipAttributes (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.TProver.CheckNameInStrings (DRagLint.Refactor.RenameProof.pas), DRagLint.Refactor.RenameProof.TProver.ScanFile (DRagLint.Refactor.RenameProof.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.Encoding.IsNameChar, Pos, System.SysUtils.CharInSet/2</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.Core.Encoding.IsNameChar"/>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SkipNonIdent(const AText: string; APos: Integer): Integer;
/// <summary>The class a text form file streams: the root object's type, as the sibling .pas declares it.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ADfmPath">The form file.</param>
/// <returns>The class; Id = 0 when the file is binary or missing, or the sibling .pas holds no such class.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.Rename.DfmBindingBelongsTo (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.TProver.ScanDfmComponent (DRagLint.Refactor.RenameProof.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile, DRagLint.Refactor.Rename.DfmRootClassName, System.SysUtils.ChangeFileExt, System.SysUtils.SameText/2</para>
/// <para>Returns: Default(TSymbol)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByFile"/>
/// <seealso cref="DRagLint.Refactor.Rename.DfmRootClassName"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmRootSymbol(const AStore: ISymbolStore; const ADfmPath: string): TSymbol;

/// <summary>True when an event binding in ADfmPath binds the method AName of class AOwner (X-25).</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ADfmPath">The form file.</param>
/// <param name="AOwner">The method's class.</param>
/// <param name="AName">The method's name.</param>
/// <returns>False when the form's root class cannot be found: a binding is only rewritten when it provably belongs.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Refactor.Rename.TRenameRefactoring.Build (DRagLint.Refactor.Rename.pas), DRagLint.Refactor.RenameProof.TProver.ProcessDfmRefs (DRagLint.Refactor.RenameProof.pas), DRagLint.Refactor.RenameProof.TProver.ScanDfmComponent (DRagLint.Refactor.RenameProof.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName, DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors, DRagLint.Refactor.Rename.ClassDescendsFrom, DRagLint.Refactor.Rename.DfmRootClassName, DRagLint.Refactor.Rename.DfmRootSymbol</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 20 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindChildSymbolByName"/>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetTransitiveAncestors"/>
/// <seealso cref="DRagLint.Refactor.Rename.ClassDescendsFrom"/>
/// <seealso cref="DRagLint.Refactor.Rename.DfmRootClassName"/>
/// <seealso cref="DRagLint.Refactor.Rename.DfmRootSymbol"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmBindingBelongsTo(const AStore: ISymbolStore; const ADfmPath: string;
  const AOwner: TSymbol; const AName: string): Boolean;

implementation

uses
  DRagLint.Core.DelphiName,
  DRagLint.Core.BackupFile { RequireWritable },
  DRagLint.Core.Encoding, System.StrUtils
  , DRagLint.Refactor.TextEdit
  , DRagLint.Refactor.DocParamName
  , DRagLint.Refactor.LocalScope
  , DRagLint.Preprocess
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  , System.Math
  , System.Types
  , System.RegularExpressions
  ;

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function LastDotSegment(const S: string): string;
var
  DotPos: Integer;
begin
  DotPos:= LastDelimiter('.', S);
  Result:= if DotPos > 0 then Copy(S, DotPos + 1, MaxInt) else S;
end;

// Compare two TRenameEdit values: FilePath ASC, Line DESC, Col DESC.
// Used to sort edits so we apply them back-to-front within each file,
// preventing earlier column-position shifts from invalidating later edits.
function CompareEdits(const A, B: TRenameEdit): Integer;
begin
  Result:= CompareText(A.FilePath, B.FilePath);
  if Result <> 0 then Exit;
  // Same file: sort Line DESC
  Result:= B.Line - A.Line;
  if Result <> 0 then Exit;
  // Same line: sort Col DESC
  Result:= B.Col - A.Col;
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result:= IsNameChar(C);
end;

// 1-based column of the first whole-identifier, case-insensitive occurrence of
// AName in ALine at or after AFrom; 0 when there is none.
function FindIdentFrom(const ALine, AName: string; AFrom: Integer): Integer;
var
  P: Integer;
begin
  Result:= 0;
  if AFrom < 1 then AFrom:= 1;
  for P:= AFrom to Length(ALine) - Length(AName) + 1 do
    if SameText(Copy(ALine, P, Length(AName)), AName)
       and ((P = 1) or not IsIdentChar(ALine[P - 1]))
       and ((P + Length(AName) > Length(ALine)) or not IsIdentChar(ALine[P + Length(AName)])) then
      Exit(P);
end;

// Moves each edit's Col onto the identifier it replaces. Index rows can carry a
// column that is NOT the name token: a routine/property declaration's symbol
// starts at its attributes or its `procedure`/`function`/`property` keyword. Apply used to
// recover from that by scanning forward, but the edit set itself (rename --json,
// MCP rename_symbol, LSP) reported the keyword column. Only that shape moves:
// the stored column must start a declaration keyword run (`class procedure`,
// `function`, `property`, ...) that is followed, on the SAME line, by the name,
// or the attributes above one (2.12).
// Anything else keeps its column -- a reference that moved on disk must stay
// where the index says so StaleEditReason / the LSP refuse it, never be
// silently retargeted to a later same-named token (11477a8c regression).
function IsIdentAt(const ALine, AName: string; ACol: Integer): Boolean;
var
  InRange, OpenEdge, CloseEdge: Boolean;
begin
  InRange  := (ACol >= 1) and (ACol + Length(AName) - 1 <= Length(ALine));
  if not InRange then Exit(False);
  OpenEdge := (ACol = 1) or not IsIdentChar(ALine[ACol - 1]);
  CloseEdge:= (ACol + Length(AName) > Length(ALine)) or not IsIdentChar(ALine[ACol + Length(AName)]);
  Result   := OpenEdge and CloseEdge and SameText(Copy(ALine, ACol, Length(AName)), AName);
end;

// Column of AName after the declaration keyword run that starts at ACol; 0 when
// ACol does not start such a run or the run is not followed by AName.
function NameAfterDeclKeywords(const ALine, AName: string; ACol: Integer): Integer;
const
  DeclKeywords: array[0..6] of string = ('class', 'procedure', 'function',
    'constructor', 'destructor', 'property', 'operator');
var
  P, Q    : Integer;
  Tok     : string;
  Keywords: Integer;
begin
  Result  := 0;
  Keywords:= 0;
  P       := ACol;
  while InRange(P, 1, Length(ALine)) do
  begin
    Q:= P;
    while (Q <= Length(ALine)) and IsIdentChar(ALine[Q]) do Inc(Q);
    Tok:= Copy(ALine, P, Q - P);
    if (Keywords > 0) and IsIdentAt(ALine, AName, P) then Exit(P);
    if not MatchText(Tok, DeclKeywords) then Exit;
    Inc(Keywords);
    P:= Q;
    while (P <= Length(ALine)) and CharInSet(ALine[P], [' ', #9]) do Inc(P);
  end;
end;

// The lines of APath as the shared reader decodes it (TTextFileFormat: BOM,
// BOM-less UTF-8, else ANSI), cached per path in ACache (which owns them), so
// every column rename computes or checks counts the characters Apply writes.
function DecodedLines(ACache: TObjectDictionary<string, TStringList>; const APath: string): TStringList;
var
  Text: string;
begin
  if ACache.TryGetValue(UpperCase(APath), Result) then Exit;
  Result:= TStringList.Create;
  ACache.Add(UpperCase(APath), Result);
  TTextFileFormat.ReadFile(APath, Text);
  Result.Text:= Text;
end;

// True when ABytes is a BINARY form file: a resource header (first byte $FF)
// or a bare 'TPF0' stream. Empty is not binary.
function IsBinaryDfm(const ABytes: TBytes): Boolean;
const
  ResHeaderByte = $FF;
begin
  Result:= (Length(ABytes) > 0)
    and ((ABytes[0] = ResHeaderByte) or TSourcePage.ByteText(ABytes).StartsWith('TPF0'));
end;

{ Moves a place on the '[' of an attribute to the token behind the last attribute; any other place stays. }
procedure SkipAttributes(ALines: TStringList; var ALine, ACol: Integer);
const
  MAX_LINES = 60; { of attributes and comments above one name }
begin
  if not InRange(ACol, 1, Length(ALines[ALine - 1])) or (ALines[ALine - 1][ACol] <> '[') then Exit;
  var Text: string:= string.Join(#10, Copy(ALines.ToStringArray, ALine - 1, MAX_LINES));
  var Depth: Integer:= 0;
  var At: Integer:= ACol;
  while At <= Length(Text) do
  begin
    var Next: Integer:= SkipNonIdent(Text, At);
    if Next > At then
    begin
      At:= Next;
      Continue;
    end;
    if Text[At] = '[' then Inc(Depth)
    else if Text[At] = ']' then Dec(Depth)
    else if (Depth = 0) and not CharInSet(Text[At], [' ', #9, #10]) then
    begin
      var Before: TArray<string>:= Copy(Text, 1, At - 1).Split([#10]);
      ALine:= ALine + High(Before);
      ACol := Length(Before[High(Before)]) + 1;
      Exit;
    end;
    Inc(At);
  end;
end;

function PlaceOnDeclName(ALines: TStringList; const AName: string; var ALine, ACol: Integer): Boolean;
begin
  if not InRange(ALine, 1, ALines.Count) then Exit(False);
  if IsIdentAt(ALines[ALine - 1], AName, ACol) then Exit(True);
  var Line: Integer:= ALine;
  var Col: Integer:= ACol;
  SkipAttributes(ALines, Line, Col);
  if not IsIdentAt(ALines[Line - 1], AName, Col) then Col:= NameAfterDeclKeywords(ALines[Line - 1], AName, Col);
  Result:= Col > 0;
  if not Result then Exit;
  ALine:= Line;
  ACol := Col;
end;

procedure SnapEditsToToken(AList: TList<TRenameEdit>; ACache: TObjectDictionary<string, TStringList>);
var
  Edit: TRenameEdit;
  I   : Integer;
begin
  for I:= 0 to AList.Count - 1 do
  begin
    Edit:= AList[I];
    if PlaceOnDeclName(DecodedLines(ACache, Edit.FilePath), Edit.OldName, Edit.Line, Edit.Col) then AList[I]:= Edit;
  end;
end;

// Root class name of a text .dfm: the identifier after ':' on its first
// `object` / `inherited` / `inline` line. '' when the file is missing, binary,
// or does not start with such a line.
function DfmRootClassName(const ADfmPath: string): string;
var
  Lines: TStringList;
  S    : string;
  P : Integer;
begin
  Result:= '';
  if not TFile.Exists(ADfmPath) then Exit;
  Lines:= TStringList.Create;
  try
    var Text: string;
    TTextFileFormat.ReadFile(ADfmPath, Text);
    Lines.Text:= Text;
    for var LItem in Lines do
    begin
      S:= Trim(LItem);
      if S = '' then Continue;
      P:= Pos(' ', S);
      if (P = 0) or not MatchText(Copy(S, 1, P - 1), ['object', 'inherited', 'inline']) then Exit;
      P:= Pos(':', S);
      if P = 0 then Exit;
      S:= Trim(Copy(S, P + 1, MaxInt));
      P:= 1;
      while (P <= Length(S)) and IsIdentChar(S[P]) do Inc(P);
      Exit(Copy(S, 1, P - 1));
    end;
  finally
    Lines.Free;
  end;
end;

// True when AClassId's ancestor closure contains AOwnerId.
function ClassDescendsFrom(const AStore: ISymbolStore; AClassId, AOwnerId: Int64): Boolean;
var
  Anc: TTypeAncestor;
begin
  Result:= False;
  for Anc in AStore.GetTransitiveAncestors(AClassId) do
    if Anc.SymbolId = AOwnerId then Exit(True);
end;

function DfmRootSymbol(const AStore: ISymbolStore; const ADfmPath: string): TSymbol;
begin
  Result:= Default(TSymbol);
  var RootName:= DfmRootClassName(ADfmPath);
  if RootName = '' then Exit;
  for var Cand in AStore.FindSymbolsByFile(ChangeFileExt(ADfmPath, '.pas')) do
    if (Cand.Kind in [skClass, skForm]) and SameText(Cand.Name, RootName) then Exit(Cand);
end;

// True when an event binding in ADfmPath binds the method AName of class
// AOwner (X-25): the form's root class (declared in the sibling .pas) IS
// AOwner, or descends from it with no class from the root down to AOwner
// (exclusive) declaring a member AName -- such a class's own method is what
// the binding names. False when the root class cannot be found in the index:
// a binding is only rewritten when it provably belongs to the renamed method.
function DfmBindingBelongsTo(const AStore: ISymbolStore; const ADfmPath: string;
  const AOwner: TSymbol; const AName: string): Boolean;
var
  RootName: string;
  Root    : TSymbol;
  Anc     : TTypeAncestor;
begin
  Result:= False;
  RootName:= '';
  if AOwner.Kind in [skClass, skForm] then RootName:= DfmRootClassName(ADfmPath);
  if RootName = '' then Exit;
  Root:= DfmRootSymbol(AStore, ADfmPath);
  if Root.Id = AOwner.Id then Exit(True);
  if (Root.Id = 0) or (AStore.FindChildSymbolByName(Root.Id, AName).Id <> 0)
     or not ClassDescendsFrom(AStore, Root.Id, AOwner.Id) then Exit;
  Result:= True;
  for Anc in AStore.GetTransitiveAncestors(Root.Id) do
    if (Anc.SymbolId <> 0) and (Anc.SymbolId <> AOwner.Id)
       and (AStore.FindChildSymbolByName(Anc.SymbolId, AName).Id <> 0)
       and ClassDescendsFrom(AStore, Anc.SymbolId, AOwner.Id) then Exit(False);
end;

// E5 (2026-10-26): the refs of ARefs (a by-NAME lookup of AShortName) that the
// resolver did NOT bind and that could be another symbol's -- rename CANDIDATES,
// never edited. An unbound ref was renamed unconditionally, so renaming
// Unit1.TA.Process also rewrote `ExtThing.Process` whose receiver the index
// cannot type, though Unit2.TB.Process (or a library method) carries the name.
// A ref is a candidate when ALL hold: its symbol_id is 0; it is not a .dfm
// event binding (DfmBindingBelongsTo decides those); no ref BOUND to a target
// sits at the same (file, line, col) -- a bare call indexes a bound `call` and
// an unbound `member-access` on one span; and some indexed symbol of that name
// is not a target. With no other bearer the name-only match is the best the
// index has, and the ref is renamed as before. AOtherBearers: up to three
// qualified names of the other bearers, for the note. Reads the store only.
function UnresolvedCandidates(const AStore: ISymbolStore; const ATargetIds: TDictionary<Int64, Boolean>;
  const AShortName: string; const ARefs: TArray<TReference>; out AOtherBearers: string): TArray<TReference>;
const
  MAX_NAMED_BEARERS = 3;
var
  Bearer: TSymbol;
  Others: Integer;
  Ref   : TReference;
  Bound : TDictionary<string, Boolean>;
  Key   : string;
begin
  Result:= nil;
  AOtherBearers:= '';
  Others:= 0;
  for Bearer in AStore.FindSymbolsByExactName(AShortName) do
  begin
    if ATargetIds.ContainsKey(Bearer.Id) then Continue;
    Inc(Others);
    if Others <= MAX_NAMED_BEARERS then
      AOtherBearers:= AOtherBearers + (if AOtherBearers = '' then '' else ', ') + Bearer.QualifiedName;
  end;
  if Others = 0 then Exit;
  if Others > MAX_NAMED_BEARERS then
    AOtherBearers:= AOtherBearers + Format(' (+%d more)', [Others - MAX_NAMED_BEARERS]);
  Bound:= TDictionary<string, Boolean>.Create;
  try
    for Ref in ARefs do
      if (Ref.SymbolId <> 0) and ATargetIds.ContainsKey(Ref.SymbolId) then
        Bound.AddOrSetValue(Format('%d:%d:%d', [Ref.FileId, Ref.StartLine, Ref.StartCol]), True);
    for Ref in ARefs do
    begin
      if (Ref.SymbolId <> 0) or SameText(Ref.Kind, 'event-binding') then Continue;
      Key:= Format('%d:%d:%d', [Ref.FileId, Ref.StartLine, Ref.StartCol]);
      if Bound.ContainsKey(Key) then Continue;
      Bound.Add(Key, True); { one candidate per position }
      Result:= Result + [Ref];
    end;
  finally
    Bound.Free;
  end;
end;

// ---------------------------------------------------------------------------
// TRenameRefactoring
// ---------------------------------------------------------------------------

class function TRenameRefactoring.Build(const AStore: ISymbolStore; const AQName, ANewName: string): TArray<TRenameEdit>;
var
  Syms     : TArray<TSymbol>       ;
  Refs     : TArray<TReference>    ;
  ShortName: string                ;
  Sym      : TSymbol               ;
  Ref      : TReference            ;
  Edit     : TRenameEdit           ;
  List     : TList<TRenameEdit>    ;
  Comparer : IComparer<TRenameEdit>;
  TargetSym: TSymbol               ;
  Owner    : TSymbol               ;
  TargetIds: TDictionary<Int64, Boolean> ;
  DfmOwned : TDictionary<string, Boolean>;
  DfmPath  : string                ;
  Owned    : Boolean               ;
  Cache    : TObjectDictionary<string, TStringList>;
  Skipped  : TDictionary<string, Boolean>; { E5 candidate positions 'file:line:col' }
  Others   : string                ;
begin
  Result:= nil;
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;
  Sym:= Syms[0];

  ShortName:= LastDotSegment(AQName);

  TargetIds:= nil;
  DfmOwned := nil;
  Cache    := nil;
  Skipped  := nil;
  List:= TList<TRenameEdit>.Create;
  try
    TargetIds:= TDictionary<Int64, Boolean>.Create;
    DfmOwned:= TDictionary<string, Boolean>.Create;
    Skipped:= TDictionary<string, Boolean>.Create;
    Cache:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
    // Declaration site
    Edit.FilePath:= AStore.GetFilePath(Sym.FileId);
    Edit.Line:= Sym.StartLine;
    Edit.Col := Sym.StartCol;
    Edit.OldName:= ShortName;
    Edit.NewName:= ANewName;
    List.Add(Edit);

    // All reference sites -- found by NAME, so filtered to the ones that are
    // this symbol's (X-25): a ref the resolver bound to another symbol is
    // skipped, and a .dfm event binding only counts when its form is the owner
    // class or inherits the method from it (DfmBindingBelongsTo).
    for TargetSym in Syms do TargetIds.AddOrSetValue(TargetSym.Id, True);
    Owner:= AStore.GetSymbolById(Sym.ParentId);
    Refs:= AStore.FindCallersByName(ShortName);
    { E5: an unbound ref another indexed symbol could own is a candidate, not an
      edit (UnresolvedCandidates; reported by UnresolvedCandidateNotes). }
    for Ref in UnresolvedCandidates(AStore, TargetIds, ShortName, Refs, Others) do
      Skipped.AddOrSetValue(Format('%d:%d:%d', [Ref.FileId, Ref.StartLine, Ref.StartCol]), True);
    for Ref in Refs do
    begin
      if (Ref.SymbolId <> 0) and not TargetIds.ContainsKey(Ref.SymbolId) then Continue;
      if (Ref.SymbolId = 0)
         and Skipped.ContainsKey(Format('%d:%d:%d', [Ref.FileId, Ref.StartLine, Ref.StartCol])) then Continue;
      if SameText(Ref.Kind, 'event-binding') then
      begin
        DfmPath:= AStore.GetFilePath(Ref.FileId);
        if not DfmOwned.TryGetValue(UpperCase(DfmPath), Owned) then
        begin
          Owned:= DfmBindingBelongsTo(AStore, DfmPath, Owner, ShortName);
          DfmOwned.Add(UpperCase(DfmPath), Owned);
        end;
        if not Owned then Continue;
      end;
      Edit.FilePath:= AStore.GetFilePath(Ref.FileId);
      { 1.61 EXT item 11: an implied for-in member is spanned on the iterable -- no token of the
        name to edit there (RenameProof refuses one bound to the target: CRefuseForInSite). }
      if TFile.Exists(Edit.FilePath) then
      begin
        var FLines: TStringList:= DecodedLines(Cache, Edit.FilePath); { owned by Cache }
        if InRange(Ref.StartLine, 1, FLines.Count)
           and IsForInImplicitSite(ShortName, Ref.ReceiverText, FLines[Ref.StartLine - 1], Ref.StartCol) then Continue;
        { 1.69: a bare `inherited;` names its target implicitly -- nothing to edit, never stale. }
        if InRange(Ref.StartLine, 1, FLines.Count)
           and IsBareInheritedSite(ShortName, Ref.ReceiverText, FLines[Ref.StartLine - 1], Ref.StartCol) then Continue;
      end;
      Edit.Line:= Ref.StartLine;
      Edit.Col := Ref.StartCol;
      Edit.OldName:= ShortName;
      Edit.NewName:= ANewName;
      List.Add(Edit);
    end;
    // Every index column is a CHARACTER column of the decoded file (.pas since 1.52 EXTGAPS2, .dfm since
    // 1.52 BK-COLS2), so each edit already leaves Build with one (W5-D).

    // Implementation-section header (procedure TFoo.Bar;) -- NOT a decl symbol nor
    // a refs row, so neither branch above catches it. Emit it explicitly when the
    // symbol has a separate impl body (ImplStartLine > 0 and <> the decl line).
    if (Sym.ImplStartLine > 0) and (Sym.ImplStartLine <> Sym.StartLine) then
    begin
      { 1.69 INC-QNAME: the impl header may sit in an implementation include (impl_file_id) }
      var ImplPath: string := AStore.GetFilePath(if Sym.ImplFileId > 0 then Sym.ImplFileId else Sym.FileId);
      if TFile.Exists(ImplPath) then
      begin
        var ILines: TStringList:= DecodedLines(Cache, ImplPath); { owned by Cache }
        if Sym.ImplStartLine <= ILines.Count then
        begin
          var LnText := ILines[Sym.ImplStartLine - 1];
          // The name as a whole identifier: preceded by '.' for the dotted
          // Type.Name member shape, else (a global routine's own impl header,
          // `function Compute(...)`) the first occurrence on the line.
          var HitCol  := 0;
          var ScanAt  := FindIdentFrom(LnText, ShortName, 1);
          while ScanAt > 0 do
          begin
            if HitCol = 0 then HitCol:= ScanAt;
            if (ScanAt >= 2) and (LnText[ScanAt - 1] = '.') then
            begin
              HitCol:= ScanAt;
              Break;
            end;
            ScanAt:= FindIdentFrom(LnText, ShortName, ScanAt + 1);
          end;
          if HitCol > 0 then
          begin
            Edit.FilePath := ImplPath;
            Edit.Line     := Sym.ImplStartLine;
            Edit.Col      := HitCol;
            Edit.OldName  := ShortName;
            Edit.NewName  := ANewName;
            List.Add(Edit);
          end;
        end;
      end;
    end;

    // Every edit's Col onto its name token BEFORE the dedup below, so a keyword-
    // column decl row and a name-column row for the same token collapse.
    SnapEditsToToken(List, Cache);

    // Dedup by exact (FilePath, Line, Col). Multiple sources above can legitimately
    // point at the SAME source position: e.g. a bare paren-less method call like
    // `t.DoIt;` is walked by both the statement-level bare-call handler ('call'
    // kind ref) and the generic exprDot usage-ref handler ('member-access' kind
    // ref, ref-gap G), so FindCallersByName returns TWO ref rows at the identical
    // (file, line, col) for that one call site. Apply() replaces OldName with
    // NewName in place; since OldName is a PREFIX of NewName in the common case
    // (DoIt -> DoItNow), a second replace at the same position re-matches the
    // just-written text's OldName prefix and appends NewName's suffix a second
    // time (DoIt -> DoItNow -> DoItNowNow). A rename at a given position must
    // fire exactly once no matter how many rows independently reference it, so
    // collapse same-position edits here, keeping the first (decl site, then refs,
    // then the explicit impl-header edit -- order is immaterial since duplicates
    // share the same OldName/NewName).
    var SeenPos:= TDictionary<string, Boolean>.Create;
    try
      var Idx:= 0;
      while Idx < List.Count do
      begin
        var PosKey:= UpperCase(List[Idx].FilePath) + '|' + IntToStr(List[Idx].Line) + '|' + IntToStr(List[Idx].Col);
        if SeenPos.ContainsKey(PosKey) then List.Delete(Idx)
        else begin SeenPos.Add(PosKey, True);
        Inc(Idx); end;
      end;
    finally
      SeenPos.Free;
    end;

    // Sort: FilePath ASC, Line DESC, Col DESC
    Comparer:= TComparer<TRenameEdit>.Construct( function(const A, B: TRenameEdit): Integer begin Result:= CompareEdits(A, B); end);
    List.Sort(Comparer);

    Result:= List.ToArray;
  finally
    Cache.Free;
    Skipped.Free;
    DfmOwned.Free;
    TargetIds.Free;
    List.Free;
  end; // try
end; // function

class function TRenameRefactoring.Apply(const AEdits: TArray<TRenameEdit>; AWriteBackups: Boolean): Integer;
var
  Cache  : TObjectDictionary<string, TStringList>;
  Lines  : TStringList;
  Edit   : TRenameEdit;
  LineStr: string;
  ColIdx : Integer; // 0-based index into the line
  OldLen : Integer;
  TE     : TTextEdit;
  TEs    : TList<TTextEdit>;
  Orig   : TDictionary<string, TBytes>;
  Path   : string;
  Pair   : TPair<string, TBytes>;
begin
  { W5-D: no I/O of its own. Each edit is resolved to a character span of the
    file as the shared reader decodes it, then written by TTextEditApplier --
    the encoding / BOM / line-break preserving writer (TTextFileFormat) every
    in-place editor shares. }
  Cache:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  TEs  := TList<TTextEdit>.Create;
  Orig := TDictionary<string, TBytes>.Create(TIStringComparer.Ordinal);
  try
    for Edit in AEdits do
    begin
      if not TFile.Exists(Edit.FilePath) then Continue;
      Lines:= DecodedLines(Cache, Edit.FilePath);
      if (Edit.Line < 1) or (Edit.Line > Lines.Count) then Continue;
      LineStr:= Lines[Edit.Line - 1];
      ColIdx := if Edit.Col < 1 then 0 else Edit.Col - 1;
      OldLen := Length(Edit.OldName);
      // The token should sit at Col (case-insensitive). If not, the parser may
      // have stored the keyword position (e.g. "function" before "Compute"):
      // scan forward on the same line for the first occurrence of OldName.
      if (ColIdx + OldLen > Length(LineStr)) or not SameText(Copy(LineStr, ColIdx + 1, OldLen), Edit.OldName) then
      begin
        var ScanPos: Integer:= ColIdx;
        ColIdx:= -1;
        while ScanPos + OldLen <= Length(LineStr) do
        begin
          if SameText(Copy(LineStr, ScanPos + 1, OldLen), Edit.OldName) then
          begin
            ColIdx:= ScanPos;
            Break;
          end;
          Inc(ScanPos);
        end;
        if ColIdx < 0 then Continue;
      end;
      TE:= Default(TTextEdit);
      TE.FilePath  := Edit.FilePath;
      TE.Kind      := tekReplaceInLine;
      TE.Line      := Edit.Line;
      TE.Col       := ColIdx + 1;
      TE.EndCol    := ColIdx + 1 + OldLen;
      TE.Text      := Edit.NewName;
      TE.ExpectText:= Copy(LineStr, ColIdx + 1, OldLen);
      TEs.Add(TE);
    end;
    { Atomic: hold every file's original bytes, restore all of them if a write fails. }
    for TE in TEs do
      if not Orig.ContainsKey(TE.FilePath) then Orig.Add(TE.FilePath, TSourceFile.ReadAllBytes(TE.FilePath));
    RequireWritable(Orig.Keys.ToArray); { before the try: a refusal has nothing to restore }
    try
      Result:= TTextEditApplier.Apply(TEs.ToArray, AWriteBackups);
    except
      on Exception do
      begin
        for Pair in Orig do
        begin
          Path:= Pair.Key;
          try
            TFile.WriteAllBytes(Path, Pair.Value);
          except  // dl:ok try-except-swallowed@767f -- 1.40: best-effort restore of the other files; the original exception is re-raised below
            on Exception do ; // dl:ok empty-on-handler@17b2 -- 1.40: same restore; one failed file must not stop the others
          end;
        end;
        raise;
      end;
    end;
  finally
    Orig.Free;
    TEs.Free;
    Cache.Free;
  end;
end;

class function TRenameRefactoring.RenderDryRun( const AEdits: TArray<TRenameEdit>): string;
var
  SB      : TStringBuilder;
  Edit    : TRenameEdit   ;
  LastFile: string        ;
begin
  SB:= TStringBuilder.Create;
  try
    LastFile:= '';
    for Edit in AEdits do
    begin
      if Edit.FilePath <> LastFile then
      begin
        SB.AppendLine('File: ' + Edit.FilePath);
        LastFile:= Edit.FilePath;
      end;
      SB.AppendLine(Format('  L%d:C%d  %s -> %s', [Edit.Line, Edit.Col, Edit.OldName, Edit.NewName]));
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end; // function

class function TRenameRefactoring.BuildLocal(const AFile: string; ALine, ACol: Integer;
  const ANewName: string; AColumn: TRenameColumn): TArray<TRenameEdit>;
var
  WithSites, NewSites: TArray<TRenameEdit>;
  ColumnNote: string;
begin
  Result:= BuildLocalScan(AFile, ALine, ACol, ANewName, AColumn, nil, WithSites, NewSites, ColumnNote);
end;

function IdentOccursIn(const AText, AName: string): Boolean; forward;

const
  INCLUDE_PATTERN = '(?:\{|\(\*)\$I(?:NCLUDE)?\s+(?:''([^'']+)''|([^\s}*'']+))';
  IMPLEMENTATION_PATTERN = '^\s*implementation\b';
  { how well a heading and an implementation answer each other, see RankOf of BuildLocalScan }
  RANK_NAMES    = 1;
  RANK_SAME     = 2;
  RANK_ALIKE    = 3;
  RANK_RESULT   = 2;
  RANK_OPERATOR = 4;
  RANK_LISTS    = 8;

type
  { One parameter of a list. }
  TArgItem = record
    Modifier: string;
    Name    : string;
    TypeText: string;
  end;

  { The headings and the implementations of one routine name: all overloads. }
  TFamily = record
    Path  : string;  // the class, '' for a plain routine
    Name  : string;
    Heads : TArray<TTSNode>;
    Bodies: TArray<TTSNode>;
  end;

{ The file an include directive names. }
function IncludeName(const AHit: TMatch): string;
begin
  Result:= if AHit.Groups[1].Length > 0 then AHit.Groups[1].Value else AHit.Groups[2].Value;
  if TPath.GetExtension(Result) = '' then Result:= Result + '.pas';
end;

class function TRenameRefactoring.BuildLocalScan(const AFile: string; ALine, ACol: Integer; const ANewName: string; AColumn: TRenameColumn; // dl:ok too-many-parameters@326a, routine-nesting-depth@31eb -- one walk: five inputs and the three separately reported outcomes; two callers v200 SELFLINT: routine-nesting-depth (13 nested routines): the helpers share the one walk state of the local scan; moving them out would turn that state into fields or long parameter lists
  const ASameType: TSameTypeCheck; out AWithSites, ANewNameSites: TArray<TRenameEdit>; out AColumnNote: string): TArray<TRenameEdit>;
var
  PF       : TParsedFile        ;
  Src      : TBytes             ;
  Edits    : TList<TRenameEdit> ;
  Target   : string             ;
  OwnerProc: TTSNode            ;
  WithList : TList<TRenameEdit> ;
  NewList  : TList<TRenameEdit> ;

  function NStr(const N: TTSNode): string;
  var S, E, L: Integer;
  begin
    Result:= '';
    if N.IsNull then Exit;
    S:= Integer(N.StartByte);
    E:= Integer(N.EndByte);
    L:= E - S;
    if (L <= 0) or (S < 0) or (E > Length(Src)) then Exit;
    Result:= TEncoding.UTF8.GetString(Src, S, L);
  end;

  function NLine(const N: TTSNode): Integer;
  begin Result:= Integer(N.StartPoint.Row) + 1; end;

  function NColOf(const N: TTSNode): Integer;
  begin Result:= Integer(N.StartPoint.Column) + 1; end;

  { The parse counts UTF-8 bytes; StaleEditReason and Apply count characters. }
  function NCharCol(const N: TTSNode): Integer;
  var ByteCol: Integer;
  begin
    ByteCol:= Integer(N.StartPoint.Column);
    Result:= TEncoding.UTF8.GetCharCount(Src, Integer(N.StartByte) - ByteCol, ByteCol) + 1;
  end;

  function EditOf(const N: TTSNode): TRenameEdit;
  begin
    Result.FilePath:= AFile;
    Result.Line    := NLine(N);
    Result.Col     := NCharCol(N);
    Result.OldName := Target;
    Result.NewName := ANewName;
  end;

  procedure AddEdit(const N: TTSNode);
  begin
    Edits.Add(EditOf(N));
  end;

  { Find the identifier node at (ALine,ACol), by byte or by character column. Returns null node if none. }
  function FindIdentAt(const N: TTSNode; AByChar: Boolean): TTSNode;
  var I: Integer; Ch, R: TTSNode;
  begin
    Result:= Default(TTSNode);
    if N.IsNull then Exit;
    var ColOf:= if AByChar then NCharCol(N) else NColOf(N);
    if (N.NodeType = 'identifier') and (NLine(N) = ALine) and (ColOf = ACol) then
      Exit(N);
    for I:= 0 to N.NamedChildCount - 1 do
    begin
      Ch:= N.NamedChild(I);
      R:= FindIdentAt(Ch, AByChar);
      if not R.IsNull then Exit(R);
    end;
  end;

  { `&Name` and `Name` are one name. }
  function SameName(const AFirst, ASecond: string): Boolean;
  begin
    Result:= SameText(Trim(AFirst).TrimLeft(['&']), ASecond.TrimLeft(['&']));
  end;

  { The edit of an occurrence as it is written there: with the `&` only when the name that was asked for has one. }
  function EditOfPlace(const N: TTSNode): TRenameEdit;
  begin
    Result:= EditOf(N);
    var Written: string:= Trim(NStr(N));
    if Written.StartsWith('&') = Target.StartsWith('&') then Exit;
    Result.OldName:= Target.TrimLeft(['&']);
    if Written.StartsWith('&') then Inc(Result.Col);
  end;

  { The smallest routine, anonymous method or block of the tree that has a scope in it: what a new name could collide with. }
  function RoutineAround(const N: TTSNode; const ASpan: TByteSpan; const ABest: TTSNode): TTSNode;
  begin
    Result:= ABest;
    if N.IsNull or (Integer(N.StartByte) > ASpan.AFrom) or (Integer(N.EndByte) < ASpan.ATo) then Exit;
    if (N.NodeType = 'defProc') or (N.NodeType = 'lambda') then Result:= N;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do Result:= RoutineAround(N.NamedChild(I), ASpan, Result);
  end;

  { Every identifier of the tree: a place the scopes have decided. }
  procedure NoteSeen(const N: TTSNode; ASeen: TDictionary<string, Boolean>);
  begin
    if N.IsNull then Exit;
    if N.NodeType = 'identifier' then ASeen.AddOrSetValue(Format('%d:%d', [NLine(N), NCharCol(N)]), True);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do NoteSeen(N.NamedChild(I), ASeen);
  end;

  { The byte at which each line of the source begins. }
  function LineStarts: TArray<Integer>;
  const
    CLineFeed = 10;
  begin
    var Starts: TList<Integer>:= TList<Integer>.Create;
    try
      Starts.Add(0);
      for var B: Integer:= 0 to High(Src) do
        if Src[B] = CLineFeed then Starts.Add(B + 1);
      Result:= Starts.ToArray;
    finally
      Starts.Free;
    end;
  end;

  { One name found in the text: the target is renamed, or looked at again when it stands under a `with`; the new name is in the way. }
  procedure AddTextHit(ALineNo, ACharCol: Integer; AIsTarget, AUnderWith, AInAsm: Boolean);
  begin
    var Edit: TRenameEdit;
    Edit.FilePath:= AFile;
    Edit.Line    := ALineNo;
    Edit.Col     := ACharCol;
    Edit.OldName := Target.TrimLeft(['&']);
    Edit.NewName := ANewName;
    if not AIsTarget then NewList.Add(Edit)
    else if AUnderWith then WithList.Add(Edit)
    else Edits.Add(Edit);
    if AIsTarget and AInAsm and IsAsmWord(ANewName) then NewList.Add(Edit); { the assembler would read the register }
  end;

  { The file as it is on disk. With the defines of a project (every lint run) Src has blanks for directives, include lines and the branches that
    are not compiled; the offsets are the same. }
  function WholeText: string;
  begin
    Result:= TEncoding.UTF8.GetString(if Length(PF.RawSrc) = Length(Src) then PF.RawSrc else Src);
  end;

  { 2.11 REFACT311: the tree holds one branch of a conditional; the compiler may take another one. A name there that the tree does not
    have is found in the text, comments and strings left out. 2.12 REFACT312: the text of an `asm` block is read in the same way. }
  procedure WalkConditionalText(AMap: TLocalNameMap; AScope: Integer);
  const
    CDirective = '(?:\{|\(\*)\$(IF|IFDEF|IFNDEF|IFOPT|ENDIF|IFEND)\b';
  begin
    var Text: TArray<string>:= WholeText.Replace(#13#10, #10).Split([#10]);
    var Code: TArray<string>:= BlankedCode(string.Join(#10, Text)).Split([#10]);
    var LineFrom: TArray<Integer>:= LineStarts;
    var Seen: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      NoteSeen(OwnerProc, Seen);
      var Range: TByteSpan:= TByteSpan.Of_(RoutineAround(OwnerProc, AMap.SpanOf(AScope), OwnerProc));
      var Depth: Integer:= 0;
      var RoutineScope: Boolean:= AMap.SpanOf(AScope).AFrom = Integer(OwnerProc.StartByte);
      var LastLine: Integer:= Min(Integer(OwnerProc.EndPoint.Row) + 1, Length(Text));
      var WithSeen: Boolean:= False; { a `with` in the text of the conditional; the tree may not have it }
      var AsmSeen: Boolean:= False;
      for var L: Integer:= NLine(OwnerProc) to Length(Text) do
      begin
        { a conditional opened inside the routine and still open at its end holds a second body: `begin .. end; $ELSE asm .. end; $ENDIF` }
        var Behind: Boolean:= L > LastLine;
        if Behind and (Depth <= 0) then Break;
        if Depth <= 0 then WithSeen:= False;
        if Depth > 0 then WithSeen:= WithSeen or TNameRegEx.IsMatch(Code[L - 1], '\bwith\b', [roIgnoreCase]);
        AsmSeen:= Behind and (AsmSeen or TNameRegEx.IsMatch(Code[L - 1], '\basm\b', [roIgnoreCase]));
        var InConditional: Boolean:= Depth > 0;
        for var Mark: TMatch in TNameRegEx.Matches(Text[L - 1], CDirective, [roIgnoreCase]) do
        begin
          InConditional:= True;
          if MatchText(Mark.Groups[1].Value, ['ENDIF', 'IFEND']) then Dec(Depth) else Inc(Depth);
        end;
        if not InConditional and not AMap.HasAsm or Behind and not RoutineScope then Continue;
        for var Hit: TMatch in TNameRegEx.Matches(Code[L - 1], '(?<![\w.&])&?(\w+)', []) do
        begin
          var Col: Integer:= Hit.Groups[1].Index;
          var IsTarget: Boolean:= SameName(Hit.Groups[1].Value, Target);
          if not (IsTarget or SameName(Hit.Groups[1].Value, ANewName)) or Seen.ContainsKey(Format('%d:%d', [L, Col])) then Continue;
          if Seen.ContainsKey(Format('%d:%d', [L, Hit.Index])) then Continue; { the tree counts the `&` in }
          var At: Integer:= LineFrom[L - 1] + TEncoding.UTF8.GetByteCount(Copy(Text[L - 1], 1, Col - 1));
          var InAsm: Boolean:= AMap.InAsm(At) or AsmSeen;
          if InAsm and Copy(Code[L - 1], 1, Hit.Index - 1).EndsWith('@') then Continue; { a label there, an address elsewhere }
          if not (InConditional or InAsm) or not (Behind or Range.Holds(At)) then Continue;
          if IsTarget and (not Behind and (AMap.ScopeAround(At) <> AScope) or InAsm and IsAsmWord(Hit.Groups[1].Value)) then Continue;
          AddTextHit(L, Col, IsTarget, AMap.InWith(At) or WithSeen, InAsm);
        end;
      end;
    finally
      Seen.Free;
    end;
  end;

  { The include files read inside the scope: the tree does not hold their text. One that names the target would keep the old name, and one that names
    the new one would get another symbol; both can compile. Such a file goes to NewList with its own path, and so does one that is not found. }
  procedure WalkIncludes(const AText, AFolder: string; AFrom, ATo, ADepth: Integer);
  const
    CMaxDepth = 8;
  begin
    for var Hit: TMatch in TNameRegEx.Matches(AText, INCLUDE_PATTERN, [roIgnoreCase]) do
    begin
      if (Hit.Index < AFrom) or (Hit.Index > ATo) then Continue;
      var Name: string:= IncludeName(Hit);
      var Path: string:= PPResolveInclude(Name, AFolder, True, nil);
      var Text: string:= if Path = '' then '' else ReadSourceFileText(Path);
      if (Path = '') or IdentOccursIn(Text, Target.TrimLeft(['&'])) or IdentOccursIn(Text, ANewName.TrimLeft(['&'])) then
      begin
        var Edit: TRenameEdit;
        Edit.FilePath:= if Path = '' then Name else Path;
        Edit.Line    := 1;
        Edit.Col     := 1;
        Edit.OldName := Target.TrimLeft(['&']);
        Edit.NewName := ANewName;
        NewList.Add(Edit);
      end
      else if ADepth < CMaxDepth then WalkIncludes(Text, ExtractFilePath(Path), 1, Length(Text), ADepth + 1);
    end;
  end;

  { The uses of the target, and the places where the new name stands already in its routine or anonymous method. }
  procedure WalkScopes(AMap: TLocalNameMap; AScope: Integer);
  begin
    for var Place: TLocalOccurrence in AMap.Occurrences do
      if Place.Scope = AScope then
        if Place.InWith then WithList.Add(EditOfPlace(Place.Node)) else Edits.Add(EditOfPlace(Place.Node));
    var Range: TByteSpan:= TByteSpan.Of_(RoutineAround(OwnerProc, AMap.SpanOf(AScope), OwnerProc));
    var Taken: TLocalNameMap:= TLocalNameMap.Create(Src, OwnerProc, ANewName, False);
    try
      for var Place: TLocalOccurrence in Taken.Occurrences do
        if Range.Holds(Integer(Place.Node.StartByte)) and not SameName(ANewName, Target) then NewList.Add(EditOf(Place.Node));
    finally
      Taken.Free;
    end;
  end;
  { A name as the two headings of one routine are compared: small letters, no blanks, and of a generic part only the number
    of its parameters, because the implementation does not repeat their constraints. }
  function Squeezed(const AText: string): string;
  var
    Depth, Params: Integer;
    InConstraint: Boolean;  { the comma of `<T: class, constructor>` starts no type parameter }
  begin
    Result:= LowerCase(AText.Replace(' ', '').Replace(#9, '').Replace(#13, '').Replace(#10, ''));
    if not Result.Contains('<') then Exit;
    var Text:= Result;
    Result:= '';
    Depth:= 0;
    Params:= 0;
    InConstraint:= False;
    for var C: Char in Text do
    begin
      if (Depth = 1) and CharInSet(C, [':', ';', '>']) then InConstraint:= C = ':';
      if C = '<' then
      begin
        Inc(Depth);
        if Depth = 1 then Params:= 1;
      end
      else if C = '>' then
      begin
        Dec(Depth);
        if Depth = 0 then Result:= Result + Format('<%d>', [Params]);  // dl:ok concat-in-loop@3d70 -- the heading of one type, some characters long
      end
      else if Depth = 0 then Result:= Result + C  // dl:ok concat-in-loop@3d5c -- the heading of one type, some characters long
      else if (Depth = 1) and not InConstraint and CharInSet(C, [',', ';']) then Inc(Params);
    end;
  end;

  { The names of a declArg: its identifiers ahead of the type (or of the default value of an untyped one). }
  function ArgNames(const AArg: TTSNode): TArray<TTSNode>;
  begin
    Result:= nil;
    if AArg.NodeType <> 'declArg' then Exit;
    var TypeNode: TTSNode:= AArg.ChildByField('type');
    var Stop: Integer:= if TypeNode.IsNull then MaxInt else Integer(TypeNode.StartByte);
    for var J: Integer:= 0 to AArg.NamedChildCount - 1 do
    begin
      var Id: TTSNode:= AArg.NamedChild(J);
      if (Id.NodeType = 'identifier') and (Integer(Id.StartByte) < Stop) then Result:= Result + [Id];
    end;
  end;

  { `const A, B: T = 0` as two items with the same modifier and type: grouping and default values may differ between the two headings. }
  function ItemsOf(const AHeader: TTSNode): TArray<TArgItem>;
  begin
    Result:= nil;
    if AHeader.IsNull then Exit;
    var Args: TTSNode:= AHeader.ChildByField('args');
    if Args.IsNull then Exit;
    for var K: Integer:= 0 to Args.NamedChildCount - 1 do
    begin
      var Arg: TTSNode:= Args.NamedChild(K);
      var Names: TArray<TTSNode>:= ArgNames(Arg);
      if Names = nil then Continue;
      var Item: TArgItem;
      Item.TypeText:= Trim(NStr(Arg.ChildByField('type')));
      Item.Modifier:= '';
      var First: TTSNode:= Arg.NamedChild(0);
      if IsOther(First, Names[0]) then Item.Modifier:= Squeezed(NStr(First));
      for var Id: TTSNode in Names do
      begin
        Item.Name:= LowerCase(Trim(NStr(Id)).TrimLeft(['&']));
        Result:= Result + [Item];
      end;
    end;
  end;
  { The name of the parameter in the `///` block above a heading that has it. }
  procedure AddDocEdits(const AArgsNode: TTSNode; AHeadingLine: Integer);
  begin
    if AArgsNode.IsNull then Exit;
    var IsParam: Boolean:= False;
    for var K: Integer:= 0 to AArgsNode.NamedChildCount - 1 do
      for var Id: TTSNode in ArgNames(AArgsNode.NamedChild(K)) do IsParam:= IsParam or SameText(Trim(NStr(Id)), Target);
    if not IsParam then Exit;
    var Plain: string:= Target.TrimLeft(['&']);
    for var Place: TPoint in DocParamPlaces(TEncoding.UTF8.GetString(Src).Replace(#13#10, #10).Split([#10]), AHeadingLine, Plain) do
    begin
      var Edit: TRenameEdit;
      Edit.FilePath:= AFile;
      Edit.Line    := Place.Y;
      Edit.Col     := Place.X;
      Edit.OldName := Plain;
      Edit.NewName := ANewName.TrimLeft(['&']);
      Edits.Add(Edit);
    end;
  end;
  { The parameter in the heading of a declProc, whose 'args' is a direct child field (no 'header' wrapper). }
  procedure ScanDeclArgs(const AProc: TTSNode);
  begin
    var AN: TTSNode:= AProc.ChildByField('args');
    if AN.IsNull then Exit;
    AddDocEdits(AN, NLine(AProc));
    for var K: Integer:= 0 to AN.NamedChildCount - 1 do
      for var Id: TTSNode in ArgNames(AN.NamedChild(K)) do
        if SameText(Trim(NStr(Id)), Target) then AddEdit(Id)
        else if SameText(Trim(NStr(Id)), ANewName) then NewList.Add(EditOf(Id));
  end;

  { The heading around AId when AId is the name of a parameter there: the declProc, with the path of the types around it.
    AIsParam alone is True for a parameter of a procedural type or an index of a property: nothing else can name it. }
  procedure FindHeading(const N: TTSNode; const AId: TTSNode; const APath: string; var AHeading: TTSNode; var AHeadPath: string; var AIsParam: Boolean);
  begin
    if N.IsNull or (N.StartByte > AId.StartByte) or (N.EndByte < AId.EndByte) then Exit;
    var Path:= APath;
    if N.NodeType = 'declProc' then  // dl:ok string-if-chain@49bf -- three kinds of tree nodes, each with work of its own
    begin
      AHeading:= N;
      AHeadPath:= APath;
    end
    else if N.NodeType = 'declType' then
    begin
      var TypeName:= Squeezed(NStr(N.ChildByField('name')));
      Path:= if APath = '' then TypeName else APath + '.' + TypeName;
    end
    else if N.NodeType = 'declArg' then
    begin
      AIsParam:= False;
      for var Id: TTSNode in ArgNames(N) do
        if Id.StartByte = AId.StartByte then AIsParam:= True;
    end
    else if N.NodeType = 'declProcRef' then AHeading:= Default(TTSNode); { a procedural type inside the heading has parameters of its own }
    for var I: Integer:= 0 to N.NamedChildCount - 1 do FindHeading(N.NamedChild(I), AId, Path, AHeading, AHeadPath, AIsParam);
  end;

  { Whether two types of this file are one type: 2 = written alike, 1 = two names of one type, 0 = not known to be. }
  function TypeRank(const AFirst, ASecond: string): Integer;
  begin
    if SameText(AFirst.Replace(' ', ''), ASecond.Replace(' ', '')) then Exit(2);
    Result:= if Assigned(ASameType) and (AFirst <> '') and (ASecond <> '') and ASameType(AFirst, ASecond) then 1 else 0;
  end;

  { How well an implementation answers a heading of the same name; 0 = it does not. The compiler asks for the same names and modifiers in both, so
    these come first: 3 = the types are written alike, 2 = they are the same types, 1 = the names alone, or the implementation repeats none.
    Behind that the word `operator`, then the type of the result: only operators can differ by nothing else. }
  function RankOf(const AHeading, AHeader: TTSNode): Integer;

    function IsOperator(const AOf: TTSNode): Boolean;
    begin
      var NameNode: TTSNode:= AOf.ChildByField('name');
      Result:= not NameNode.IsNull and TNameRegEx.IsMatch(TEncoding.UTF8.GetString(Src, AOf.StartByte, NameNode.StartByte - AOf.StartByte), '\boperator\b', [roIgnoreCase]);
    end;

  begin
    var Declared: TArray<TArgItem>:= ItemsOf(AHeading);
    var Own: TArray<TArgItem>:= ItemsOf(AHeader);
    var Lists: Integer:= RANK_ALIKE;
    if (Own = nil) and (Declared <> nil) then Lists:= RANK_NAMES
    else if Length(Own) <> Length(Declared) then Exit(0);
    for var I: Integer:= 0 to High(Own) do
    begin
      if (Own[I].Name <> Declared[I].Name) or (Own[I].Modifier <> Declared[I].Modifier) then Exit(0);
      Lists:= Min(Lists, RANK_NAMES + TypeRank(Declared[I].TypeText, Own[I].TypeText));
    end;
    Result:= Lists * RANK_LISTS;
    if IsOperator(AHeading) = IsOperator(AHeader) then Inc(Result, RANK_OPERATOR);
    Inc(Result, if IsOperator(AHeading) then TypeRank(NStr(AHeading.ChildByField('type')), NStr(AHeader.ChildByField('type'))) else RANK_RESULT);
  end;

  { True for `procedure P(X: Integer); external LIB_NAME;`: heading and implementation in one. }
  function IsExternal(const AHeading: TTSNode): Boolean;
  begin
    Result:= TNameRegEx.IsMatch(BlankedCode(NStr(AHeading)), '[;)\s]external\b[^;]*;?\s*\z', [roIgnoreCase]);
  end;

  { True for a rank that no other pair of a compiling unit can have. }
  function IsCertain(ARank: Integer): Boolean;
  begin
    Result:= (ARank >= RANK_SAME * RANK_LISTS) and (ARank mod RANK_LISTS > RANK_OPERATOR);
  end;

  { The headings of a name inside AWithin (the unit, or the routine around a nested one with its `forward` heading); APath is the class. }
  function HeadsNamed(const AWithin: TTSNode; const APath, AName: string): TArray<TTSNode>;
  var
    Found: TArray<TTSNode>;

    procedure Visit(const N: TTSNode; const AClassPath: string);
    begin
      if N.IsNull or (N.NodeType = 'defProc') and IsOther(N, AWithin) then Exit;
      if N.NodeType = 'declProc' then
      begin
        var FullName: string:= Squeezed(NStr(N.ChildByField('name')));
        if (AClassPath = APath) and (FullName = AName) or (AClassPath = '') and (FullName = APath + '.' + AName) then Found:= Found + [N];
        Exit;
      end;
      var Path: string:= AClassPath;
      if N.NodeType = 'declType' then
      begin
        var TypeName:= Squeezed(NStr(N.ChildByField('name')));
        Path:= if Path = '' then TypeName else Path + '.' + TypeName;
      end;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I), Path);
    end;

  begin
    Found:= nil;
    Visit(AWithin, '');
    Result:= Found;
  end;

  { The implementations of a name directly inside AWithin. }
  function BodiesNamed(const AWithin: TTSNode; const APath, AName: string): TArray<TTSNode>;
  var
    Wanted: string;
    Found: TArray<TTSNode>;

    procedure Visit(const N: TTSNode);
    begin
      if N.IsNull then Exit;
      if (N.NodeType = 'defProc') and IsOther(N, AWithin) then
      begin
        var Header: TTSNode:= N.ChildByField('header');
        if not Header.IsNull and (Squeezed(NStr(Header.ChildByField('name'))) = Wanted) then Found:= Found + [N];
        Exit;
      end;
      for var I: Integer:= 0 to N.NamedChildCount - 1 do Visit(N.NamedChild(I));
    end;

  begin
    Wanted:= if APath = '' then AName else APath + '.' + AName;
    Found:= nil;
    Visit(AWithin);
    Result:= Found;
  end;

  { Every heading and implementation of the name of a routine. }
  function FamilyOf(const AWithin: TTSNode; const APath, AName: string): TFamily;
  begin
    Result.Path  := APath;
    Result.Name  := AName;
    Result.Heads := HeadsNamed(AWithin, APath, AName);
    Result.Bodies:= BodiesNamed(AWithin, APath, AName);
  end;

  { The same for a header outside of a type: its name holds the class. }
  function FamilyOfHeader(const AWithin, AHeader: TTSNode): TFamily;
  begin
    var FullName: string:= if AHeader.IsNull then '' else Squeezed(NStr(AHeader.ChildByField('name')));
    var Dot: Integer:= LastDelimiter('.', FullName);
    Result:= FamilyOf(AWithin, Copy(FullName, 1, Dot - 1), Copy(FullName, Dot + 1, MaxInt));
  end;

  function FamilyOfBody(const AWithin, ARoutine: TTSNode): TFamily;
  begin
    Result:= FamilyOfHeader(AWithin, ARoutine.ChildByField('header'));
  end;

  { The headings of an implementation; more than one only when they are the same heading in the branches of a conditional. AUnsure: those it could
    have when it cannot be told; the answer is empty then. A heading that another implementation answers for certain is left out. }
  function HeadingsOf(const AFamily: TFamily; const ABody: TTSNode; out AUnsure: TArray<TTSNode>): TArray<TTSNode>;
  begin
    Result:= nil;
    AUnsure:= nil;
    var Best: Integer:= 1;
    var Own: TTSNode:= ABody.ChildByField('header');
    for var Head: TTSNode in AFamily.Heads do Best:= Max(Best, RankOf(Head, Own));
    for var Head: TTSNode in AFamily.Heads do
      if RankOf(Head, Own) = Best then Result:= Result + [Head];
    if IsCertain(Best) then Exit;
    var Free: TArray<TTSNode>:= nil;
    for var Head: TTSNode in Result do
    begin
      var Taken: Boolean:= False;
      for var Other: TTSNode in AFamily.Bodies do Taken:= Taken or IsOther(Other, ABody) and IsCertain(RankOf(Head, Other.ChildByField('header')));
      for var Other: TTSNode in AFamily.Heads do Taken:= Taken or IsCertain(RankOf(Head, Other)) and IsExternal(Other);
      if not Taken then Free:= Free + [Head];
    end;
    Result:= Free;
    if Length(Result) < 2 then Exit;
    AUnsure:= Result;
    Result:= nil;
  end;

  function Holds(const ANodes: TArray<TTSNode>; const ANode: TTSNode): Boolean;
  begin
    Result:= False;
    for var N: TTSNode in ANodes do Result:= Result or not IsOther(N, ANode);
  end;

  { The implementation of a heading; null when there is none. AWhy is filled when it cannot be told. }
  function BodyOf(const AFamily: TFamily; const AHeading: TTSNode; out AWhy: string): TTSNode;
  begin
    Result:= Default(TTSNode);
    AWhy:= '';
    var Count: Integer:= 0;
    for var Body: TTSNode in AFamily.Bodies do
    begin
      var Unsure: TArray<TTSNode>;
      if Holds(HeadingsOf(AFamily, Body, Unsure), AHeading) then Result:= Body
      else if not Holds(Unsure, AHeading) then Continue;
      Inc(Count, 1 + Length(Unsure)); { one that is not sure is no answer }
    end;
    if Count < 2 then Exit;
    AWhy:= Format('which implementation of "%s" belongs to the heading of line %d cannot be told; both sides keep the old name', [AFamily.Name, NLine(AHeading)]);
    Result:= Default(TTSNode);
  end;

  { How well two headings are the declaration and the `external` implementation of one routine; 0 = they are not. }
  function ExternalRank(const AFirst, ASecond: TTSNode): Integer;
  begin
    if IsExternal(AFirst) = IsExternal(ASecond) then Exit(0);
    Result:= if IsExternal(AFirst) then RankOf(ASecond, AFirst) else RankOf(AFirst, ASecond);
  end;

  { The other heading of a routine that is implemented by `external`; none when it has only one. AWhy is filled when it cannot be told. }
  function ExternalPair(const AFamily: TFamily; const AHeading: TTSNode; out AWhy: string): TArray<TTSNode>;
  begin
    Result:= nil;
    AWhy:= '';
    var Best: Integer:= 1;
    for var Head: TTSNode in AFamily.Heads do Best:= Max(Best, ExternalRank(AHeading, Head));
    for var Head: TTSNode in AFamily.Heads do
    begin
      var Taken: Boolean:= ExternalRank(AHeading, Head) < Best;
      if not IsCertain(Best) then
      begin
        for var Other: TTSNode in AFamily.Heads do Taken:= Taken or IsOther(Other, AHeading) and IsCertain(ExternalRank(Head, Other));
        for var Body: TTSNode in AFamily.Bodies do Taken:= Taken or IsCertain(RankOf(Head, Body.ChildByField('header')));
      end;
      if not Taken then Result:= Result + [Head];
    end;
    if IsCertain(Best) or (Length(Result) < 2) then Exit;
    AWhy:= Format('which external implementation of "%s" belongs to the heading of line %d cannot be told; both sides keep the old name', [AFamily.Name, NLine(AHeading)]);
    Result:= nil;
  end;

  function HasParam(const AHeader: TTSNode; const AName: string): Boolean;
  begin
    Result:= False;
    for var Item: TArgItem in ItemsOf(AHeader) do Result:= Result or SameName(Item.Name, AName);
  end;

  { The path of the types around a line. }
  function PathAt(const N: TTSNode; ALineNo: Integer; const APath: string): string;
  begin
    Result:= APath;
    if N.IsNull or (NLine(N) > ALineNo) or (Integer(N.EndPoint.Row) + 1 < ALineNo) then Exit;
    if N.NodeType = 'declType' then
    begin
      var TypeName: string:= Squeezed(NStr(N.ChildByField('name')));
      Result:= if APath = '' then TypeName else APath + '.' + TypeName;
    end;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      var Inner: string:= PathAt(N.NamedChild(I), ALineNo, Result);
      if Length(Inner) > Length(Result) then Exit(Inner);
    end;
  end;

  { True when the name at a place is the one of a heading or an implementation that the tree holds. }
  function IsOfFamily(const AFamily: TFamily; ALineNo, AColNo: Integer): Boolean;

    function At(const AHeader: TTSNode): Boolean;
    begin
      var NameNode: TTSNode:= AHeader.ChildByField('name');
      Result:= not NameNode.IsNull and (NLine(NameNode) = ALineNo) and (NCharCol(NameNode) = AColNo);
    end;

  begin
    Result:= False;
    for var Head: TTSNode in AFamily.Heads do Result:= Result or At(Head);
    for var Body: TTSNode in AFamily.Bodies do Result:= Result or At(Body.ChildByField('header'));
  end;

  { The line of a heading or an implementation of the routine in a text, with the target as a parameter, or an implementation that repeats none;
    0 when there is none. AHere: the text is this file; a place that the tree holds is no news then, and the class around a heading is asked. }
  function TextTwin(const AFamily: TFamily; const AText: string; AHere, AHeadsToo, ABodiesToo: Boolean): Integer;
  begin
    Result:= 0;
    var Short: string:= AFamily.Name;
    if Short.Contains('<') then Short:= Short.Substring(0, Short.IndexOf('<'));
    if not IdentOccursIn(AText, Short) then Exit;
    var Code: string:= BlankedCode(AText);
    var Impl: TMatch:= TNameRegEx.Match(Code, IMPLEMENTATION_PATTERN, [roIgnoreCase, roMultiLine]);
    var Seen: TDictionary<string, Boolean>:= nil;
    try
      for var Hit: TMatch in TNameRegEx.Matches(Code, '\b(?:procedure|function|constructor|destructor|operator)\s+((?:[\w&.<>,: ]*\.)?&?' + TNameRegEx.Escape(Short) +
        '(?:\s*<[^;()]*>)?)(?![\w.])\s*(\([^)]*\))?', [roIgnoreCase]) do
      begin
        var FullName: string:= Squeezed(Hit.Groups[1].Value);
        var Dot: Integer:= LastDelimiter('.', FullName);
        var Path: string:= Copy(FullName, 1, Dot - 1);
        var Before: string:= Copy(Code, 1, Hit.Groups[1].Index - 1);
        var AtLine: Integer:= Before.CountChar(#10) + 1;
        var AtCol: Integer:= Length(Before) - Before.LastIndexOf(#10);
        if AHere and IsOfFamily(AFamily, AtLine, AtCol) then Continue;
        if (Dot = 0) and AHere then Path:= PathAt(PF.Tree.RootNode, AtLine, '');
        if (Path <> AFamily.Path) and (AHere or (Dot > 0)) then Continue;
        var IsBody: Boolean:= (Dot > 0) or Impl.Success and (Hit.Index > Impl.Index) and (Path = '');
        if not (if IsBody then ABodiesToo else AHeadsToo) then Continue;
        if Hit.Groups.Count > 2 then
        begin
          if not IdentOccursIn(Hit.Groups[2].Value, Target.TrimLeft(['&'])) then Continue;
        end
        else if not IsBody then Continue;
        if not AHere then Exit(AtLine);
        if Seen = nil then
        begin
          Seen:= TDictionary<string, Boolean>.Create;
          NoteSeen(PF.Tree.RootNode, Seen);
        end;
        if not Seen.ContainsKey(Format('%d:%d', [AtLine, AtCol])) then Exit(AtLine);
      end;
    finally
      Seen.Free;
    end;
  end;

  { The include file that holds the other side, '' when none does. One behind `implementation` that is not found counts when ALost is True. }
  function IncludeTwin(const AFamily: TFamily; const AText, AFolder: string; ALost: Boolean; ADepth: Integer): string;
  const
    CMaxDepth = 8;
  begin
    Result:= '';
    var Impl: TMatch:= TNameRegEx.Match(AText, IMPLEMENTATION_PATTERN, [roIgnoreCase, roMultiLine]);
    for var Hit: TMatch in TNameRegEx.Matches(AText, INCLUDE_PATTERN, [roIgnoreCase]) do
    begin
      var Name: string:= IncludeName(Hit);
      var Path: string:= PPResolveInclude(Name, AFolder, True, nil);
      if Path = '' then
      begin
        if ALost and Impl.Success and (Hit.Index > Impl.Index) then Exit(Name);
        Continue;
      end;
      var Text: string:= ReadSourceFileText(Path);
      if TextTwin(AFamily, Text, False, True, True) > 0 then Exit(Path);
      if ADepth < CMaxDepth then Result:= IncludeTwin(AFamily, Text, ExtractFilePath(Path), False, ADepth + 1);
      if Result <> '' then Exit;
    end;
  end;

  { The headings of an implementation, or why the tree does not tell which they are. }
  function WhyUndecided(const AFamily: TFamily; const ARoutine: TTSNode; out AHeads: TArray<TTSNode>): string;
  begin
    Result:= '';
    AHeads:= nil;
    if ARoutine.IsNull then Exit;
    var Unsure: TArray<TTSNode>;
    AHeads:= HeadingsOf(AFamily, ARoutine, Unsure);
    if Unsure <> nil then
      Result:= Format('%d headings of "%s" could belong to this implementation, and the types do not tell which; both sides keep the old name', [Length(Unsure), AFamily.Name]);
    for var Head: TTSNode in AHeads do
      if Result = '' then BodyOf(AFamily, Head, Result);
  end;

  { Where the other side of a routine of the unit is when the tree does not hold it: in the other branch of a conditional, in an include file, or
    nowhere that is read here. '' when there is no other side. }
  function WhyElsewhere(const AFamily: TFamily; const ARoutine: TTSNode; AHasHeads: Boolean): string;
  begin
    Result:= '';
    var Text: string:= WholeText;
    var Twin: Integer:= TextTwin(AFamily, Text, True, not ARoutine.IsNull, ARoutine.IsNull or AHasHeads);
    if Twin > 0 then
      Exit(Format('line %d holds another heading or a second implementation of this routine in the other branch of a conditional; it would keep the old name', [Twin]));
    if AHasHeads then Exit;
    var Other: string:= IncludeTwin(AFamily, Text, ExtractFilePath(AFile), ARoutine.IsNull, 0);
    if Other <> '' then Result:= Format('the other side of this routine is in the include file %s, or that file was not found; it would keep the old name', [Other])
    else if ARoutine.IsNull then Result:= ''
    else if AFamily.Path <> '' then
      Result:= Format('no heading of "%s.%s" with these parameters is in this file; it would keep the old name', [AFamily.Path, AFamily.Name])
    else if not TNameRegEx.IsMatch(BlankedCode(Text), '\A\s*(?:unit|program|library|package)\b', [roIgnoreCase]) then
      Result:= 'this file is a part of a unit, and the heading of the routine may be there; it would keep the old name';
  end;

  { Why the parameter of a routine must keep its name: its heading and its implementation are renamed together or not at all. '' when both are
    known, or when there is only one; AHeads are the headings then. ARoutine is null for a heading without an implementation. }
  function WhyNotPaired(const AFamily: TFamily; const ARoutine: TTSNode; AInUnit: Boolean; out AHeads: TArray<TTSNode>): string;
  begin
    Result:= WhyUndecided(AFamily, ARoutine, AHeads);
    if (Result = '') and AInUnit then Result:= WhyElsewhere(AFamily, ARoutine, AHeads <> nil);
  end;

  { The outermost routine around a node; in the main block of a program or the initialization of a unit, that block. }
  function RootOf(const N, AId: TTSNode): TTSNode;
  begin
    Result:= Default(TTSNode);
    if N.IsNull or (N.StartByte > AId.StartByte) or (N.EndByte < AId.EndByte) then Exit;
    if MatchStr(N.NodeType, ['defProc', 'block', 'initialization', 'finalization']) then Exit(N);
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      Result:= RootOf(N.NamedChild(I), AId);
      if not Result.IsNull then Exit;
    end;
  end;

  { The routine directly around a nested one. }
  function ParentRoutine(const N, ANested: TTSNode): TTSNode;
  begin
    Result:= N;
    for var I: Integer:= 0 to N.NamedChildCount - 1 do
    begin
      var Child: TTSNode:= N.NamedChild(I);
      if (Child.NodeType = 'defProc') and (Child.StartByte <= ANested.StartByte) and (Child.EndByte >= ANested.EndByte) and IsOther(Child, ANested) then
        Exit(ParentRoutine(Child, ANested));
    end;
  end;

  { True when the implementation repeats no parameters and the heading of its type has one with that name. }
  function HeadingDeclares(const ARoutine: TTSNode; const AName: string): Boolean;
  begin
    Result:= False;
    var Header: TTSNode:= ARoutine.ChildByField('header');
    if Header.IsNull or not Header.ChildByField('args').IsNull then Exit;
    var Unsure: TArray<TTSNode>;
    var Heads: TArray<TTSNode>:= HeadingsOf(FamilyOfBody(PF.Tree.RootNode, ARoutine), ARoutine, Unsure);
    for var Heading: TTSNode in Heads + Unsure do Result:= Result or HasParam(Heading, AName);
  end;
  { The map of the name of AId in the routine around it, and the scope AId belongs to. Nil when it is no local there. }
  function MapOf(const AId: TTSNode; out AScope: Integer): TLocalNameMap;
  begin
    AScope:= -1;
    var Outer: TTSNode:= RootOf(PF.Tree.RootNode, AId);
    if Outer.IsNull then Exit(nil);
    var Name: string:= Trim(NStr(AId));
    Result:= TLocalNameMap.Create(Src, Outer, Name, HeadingDeclares(Outer, Name));
    for var Place: TLocalOccurrence in Result.Occurrences do
      if Place.Node.StartByte = AId.StartByte then AScope:= Place.Scope;
    if AScope < 0 then FreeAndNil(Result);
  end;

  { True when AId names a parameter or a local of the routine around it: a reading of ACol that a rename could mean. }
  function DeclaresHere(const AId: TTSNode): Boolean;
  begin
    var Scope: Integer;
    var Map: TLocalNameMap:= MapOf(AId, Scope);
    Result:= Map <> nil;
    Map.Free;
  end;
var
  IdNode  : TTSNode;
  Routine : TTSNode;  // the routine the target is a parameter of; null for any other local
  Heads   : TArray<TTSNode>;  // its headings
  Dedup   : TDictionary<string, Boolean>;
  Ed      : TRenameEdit;
  Key     : string;
  Comparer: IComparer<TRenameEdit>;
  Final   : TList<TRenameEdit>;
begin
  Result:= nil;
  AWithSites:= nil;
  ANewNameSites:= nil;
  AColumnNote:= '';
  Routine:= Default(TTSNode);
  Heads:= nil;
  PF:= TAstParseCache.Get(AFile);
  if PF.Tree = nil then Exit;
  Src:= PF.Src;

  var CharNode:= FindIdentAt(PF.Tree.RootNode, True);
  IdNode:= if AColumn = rcCharacter then CharNode else FindIdentAt(PF.Tree.RootNode, False);
  if IdNode.IsNull then IdNode:= CharNode
  else if not CharNode.IsNull and (CharNode.StartByte <> IdNode.StartByte) then
  begin
    { Before a non-ASCII character the byte and the character reading of ACol name two identifiers. }
    var ByByte:= DeclaresHere(IdNode);
    var ByChar:= DeclaresHere(CharNode);
    if ByByte and ByChar then
    begin
      AColumnNote:= Format('column %d names "%s" as a UTF-8 byte column and "%s" as a character column; ' +
        'both are locals of the routine, so nothing tells which is meant: give the column of an occurrence on a line ' +
        'with no non-ASCII text before it', [ACol, Trim(NStr(IdNode)), Trim(NStr(CharNode))]);
      Exit;
    end;
    if ByChar and not ByByte then IdNode:= CharNode;
  end;
  if IdNode.IsNull then Exit;
  Target:= Trim(NStr(IdNode));
  if Target = '' then Exit;

  OwnerProc:= RootOf(PF.Tree.RootNode, IdNode);
  var Heading: TTSNode:= Default(TTSNode);
  var Scope: Integer:= -1;
  var Map: TLocalNameMap:= nil;
  var InRoutine: Boolean:= not OwnerProc.IsNull;
  if InRoutine then
  begin
    Map:= MapOf(IdNode, Scope);
    if Map = nil then
    begin
      { a parameter in a `forward` heading or in a procedural type inside the routine; anything else is no local of it }
      var HeadPath:= '';
      var IsParam:= False;
      FindHeading(OwnerProc, IdNode, '', Heading, HeadPath, IsParam);
      if not IsParam then Exit;
      if not Heading.IsNull then
      begin
        var Nested: TTSNode:= BodyOf(FamilyOf(ParentRoutine(OwnerProc, Heading), '', Squeezed(NStr(Heading.ChildByField('name')))), Heading, AColumnNote);
        if AColumnNote <> '' then Exit;
        if not Nested.IsNull then
        begin
          Map:= TLocalNameMap.Create(Src, OwnerProc, Target, HeadingDeclares(OwnerProc, Target));
          Scope:= Map.ScopeAt(Integer(Nested.ChildByField('header').EndByte));
          if (Scope < 0) or (Map.SpanOf(Scope).AFrom <> Integer(Nested.StartByte)) then FreeAndNil(Map);
        end;
      end;
    end;
  end
  else
  begin
    { a parameter in a heading: of a class, a record, an interface, or of the interface section }
    var HeadPath:= '';
    var IsParam:= False;
    FindHeading(PF.Tree.RootNode, IdNode, '', Heading, HeadPath, IsParam);
    if not IsParam then Exit;
    if not Heading.IsNull then
    begin
      var Family: TFamily:= if HeadPath = '' then FamilyOfHeader(PF.Tree.RootNode, Heading) else FamilyOf(PF.Tree.RootNode, HeadPath, Squeezed(NStr(Heading.ChildByField('name'))));
      OwnerProc:= BodyOf(Family, Heading, AColumnNote);
      if (AColumnNote = '') and OwnerProc.IsNull then AColumnNote:= WhyNotPaired(Family, OwnerProc, True, Heads);
      if (AColumnNote = '') and OwnerProc.IsNull then Heads:= ExternalPair(Family, Heading, AColumnNote);
      if AColumnNote <> '' then Exit;
    end;
    if not OwnerProc.IsNull then
    begin
      Map:= TLocalNameMap.Create(Src, OwnerProc, Target, HeadingDeclares(OwnerProc, Target));
      var Header: TTSNode:= OwnerProc.ChildByField('header');
      if not Header.IsNull then Scope:= Map.ScopeAt(Integer(Header.EndByte));
      if Scope < 0 then FreeAndNil(Map); { the implementation has another name for it }
    end;
  end;
  if Map <> nil then
  begin
    { a parameter has a name in the headings of its routine too; a local, a loop variable or a parameter of an anonymous method has not }
    var Span: TByteSpan:= Map.SpanOf(Scope);
    Routine:= RoutineAround(OwnerProc, Span, OwnerProc);
    if (Routine.NodeType <> 'defProc') or (Integer(Routine.StartByte) <> Span.AFrom) or (Integer(Routine.EndByte) <> Span.ATo) or
      not (HasParam(Routine.ChildByField('header'), Target) or HeadingDeclares(Routine, Target)) then Routine:= Default(TTSNode);
    if not Routine.IsNull then
    begin
      var InUnit: Boolean:= not IsOther(Routine, OwnerProc);
      var Within: TTSNode:= if InUnit then PF.Tree.RootNode else ParentRoutine(OwnerProc, Routine);
      AColumnNote:= WhyNotPaired(FamilyOfBody(Within, Routine), Routine, InUnit, Heads);
      if AColumnNote <> '' then
      begin
        Map.Free;
        Exit;
      end;
    end;
  end;

  Edits:= TList<TRenameEdit>.Create;
  WithList:= TList<TRenameEdit>.Create;
  NewList:= TList<TRenameEdit>.Create;
  try
    if Map <> nil then
    begin
      WalkScopes(Map, Scope);
      WalkConditionalText(Map, Scope);
      var Around: TByteSpan:= Map.SpanOf(Scope);
      WalkIncludes(WholeText, ExtractFilePath(AFile), TEncoding.UTF8.GetCharCount(Src, 0, Around.AFrom) + 1,
        TEncoding.UTF8.GetCharCount(Src, 0, Around.ATo) + 1, 0);
      for var Head: TTSNode in Heads do ScanDeclArgs(Head);
      if not Routine.IsNull then AddDocEdits(Routine.ChildByField('header').ChildByField('args'), NLine(Routine));
    end
    else if not Heading.IsNull then { an interface, an abstract or an external routine }
      for var Head: TTSNode in [Heading] + Heads do ScanDeclArgs(Head)
    else AddEdit(IdNode);
    AWithSites:= WithList.ToArray;
    ANewNameSites:= NewList.ToArray;

    { De-dup by (line,col); sort back-to-front for Apply. }
    Dedup:= TDictionary<string, Boolean>.Create;
    Final:= TList<TRenameEdit>.Create;
    try
      for Ed in Edits do
      begin
        Key:= IntToStr(Ed.Line) + ':' + IntToStr(Ed.Col);
        if not Dedup.ContainsKey(Key) then begin Dedup.Add(Key, True);
        Final.Add(Ed); end;
      end;
      Comparer:= TComparer<TRenameEdit>.Construct(
        function(const A, B: TRenameEdit): Integer
        begin
          Result:= B.Line - A.Line;
          if Result = 0 then Result:= B.Col - A.Col;
        end);
      Final.Sort(Comparer);
      Result:= Final.ToArray;
    finally
      Final.Free;
      Dedup.Free;
    end;
  finally
    NewList.Free;
    WithList.Free;
    Edits.Free;
    Map.Free;
  end;
end;


// ---------------------------------------------------------------------------
// Conflict detection helpers
// ---------------------------------------------------------------------------

class function TRenameRefactoring.IsReservedWord(const AName: string): Boolean;
begin
  Result:= IsReservedDelphiWord(AName);
end;

class function TRenameRefactoring.ConflictReason(const AStore: ISymbolStore;
  const AQName, ANewName: string): string;
var
  Syms: TArray<TSymbol>;
  Sib : TSymbol;
begin
  Result:= '';
  if IsReservedWord(ANewName) then
    Exit(Format('"%s" is a reserved word', [ANewName]));
  Result:= DelphiNameFault(ANewName, ANewName.Contains('.'));
  if Result <> '' then Exit;
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;
  if Syms[0].Kind = skUnit then  { it was refused as an index out of date: the row of a unit has no place of its name }
    Exit(Format('"%s" is a unit: its name is also the name of its file; rename --kind unit --name <Unit> --to <New> --project <X.dproj> renames both', [AQName]));
  { sibling-name collision under the same parent }
  Sib:= AStore.FindChildSymbolByName(Syms[0].ParentId, ANewName);
  { the lookup is NOCASE: the renamed symbol itself is not a collision (case-only rename) }
  if (Sib.Id <> 0) and (Sib.Id <> Syms[0].Id) then
    Exit(Format('a symbol named "%s" already exists in the same scope', [ANewName]));
end;

{ Index just past the comment, string literal or numeric run that starts at
  APos in AText; APos itself when none starts there. A number, hex ($FF) or
  char code (#13) is skipped whole so its digit run never reads as a name. }
function SkipNonIdent(const AText: string; APos: Integer): Integer;
var
  Len: Integer;
begin
  Len:= Length(AText);
  Result:= APos;
  if AText[APos] = '{' then
    Result:= Pos('}', AText, APos + 1)
  else if Copy(AText, APos, 2) = '(*' then
    Result:= Pos('*)', AText, APos + 2) + 1
  else if Copy(AText, APos, 2) = '//' then
    Result:= Pos(#10, AText, APos + 2)
  else if AText[APos] = '''' then
    Result:= Pos('''', AText, APos + 1)
  else if CharInSet(AText[APos], ['0'..'9', '$', '#']) then
  begin
    Result:= APos + 1;
    while (Result <= Len) and IsNameChar(AText[Result]) do Inc(Result);
    Exit;
  end
  else
    Exit;
  { an unterminated comment or string runs to the end of the text }
  if Result <= APos then Result:= Len;
  Inc(Result);
end;

{ True when AName occurs in AText as a whole Pascal identifier token outside
  comments and string literals (case-insensitive). }
function IdentOccursIn(const AText, AName: string): Boolean;
var
  I, Len, Start, Next: Integer;
begin
  Result:= False;
  Len:= Length(AText);
  I:= 1;
  while I <= Len do
  begin
    Next:= SkipNonIdent(AText, I);
    if Next > I then
      I:= Next
    else if IsNameStart(AText[I]) then
    begin
      Start:= I;
      while (I <= Len) and IsNameChar(AText[I]) do Inc(I);
      if IsSameName(Copy(AText, Start, I - Start), AName) then Exit(True);
    end
    else
      Inc(I);
  end;
end;

{ True when the name's symbols are declared inside routines: nothing outside the owner can name them. }
function IsDeclaredInRoutine(const AStore: ISymbolStore; const AQName: string): Boolean;
var
  Syms: TArray<TSymbol>;
begin
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  Result:= Length(Syms) > 0;
  for var S in Syms do
    if (S.ParentId <= 0) or not CanBeCallTarget(AStore.GetSymbolById(S.ParentId).Kind) then Exit(False);
end;

class function TRenameRefactoring.IncludeUseReason(const AStore: ISymbolStore;
  const AQName: string): string;
var
  ShortName: string;
  Hits     : TStringList;
  Stamp    : TFileStamp;
begin
  Result:= '';
  ShortName:= LastDotSegment(AQName);
  if ShortName = '' then Exit;
  // RenameProof refuses an include inside the owning routine; one elsewhere cannot hold this name
  if IsDeclaredInRoutine(AStore, AQName) then Exit;
  Hits:= TStringList.Create;
  try
    for Stamp in AStore.GetAllFileStamps do
      if SameText(ExtractFileExt(Stamp.Path), '.inc') and FileExists(Stamp.Path) then
      begin
        var IncBytes: TBytes;
        if not TryReadSourceBytes(Stamp.Path, IncBytes) then { 2.7 LOCK27: unread is not unused }
          Exit(Format('the include file %s cannot be read, so a use of "%s" in it cannot be ruled out.', [Stamp.Path, ShortName]));
        var Lines: TArray<string>:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(IncBytes, Stamp.Path)).Split([#10]);
        for var L: Integer:= 0 to High(Lines) do
          if IdentOccursIn(Lines[L], ShortName) then
          begin
            Hits.Add(Format('%s:%d', [Stamp.Path, L + 1]));
            Break;
          end;
      end;
    // N-06: a uses entry inside an include is a unit_uses row of its HOST with
    // origin_path set -- authoritative even for an .inc the index keeps no files
    // row for (one found by the near-search the closure resolver does not do).
    // Renaming the unit would leave that entry stale.
    for var U in AStore.FindUsersOfUnit(LowerCase(ShortName)) do
      if U.FromInclude and not string.Join('|', Hits.ToStringArray).ToLower.Contains(LowerCase(U.OriginPath)) then
        Hits.Add(U.OriginPath);
    if Hits.Count = 0 then Exit;
    Hits.Sort;
    Result:= Format('"%s" is used in include file(s) %s -- the index does not ' +
      'bind every name in {$I} included text, so those uses ' +
      'would be left stale. Rename them by hand together with the declaration.',
      [ShortName, string.Join(', ', Hits.ToStringArray)]);
  finally
    Hits.Free;
  end;
end;

{ Why a binary form that names AName stops a rename. }
function BinaryDfmText(const APath, AName: string): string;
begin
  Result:= Format('%s is a binary .dfm that contains "%s" -- rename only rewrites ' +
    'event bindings in text .dfm files, so the form would keep the old name. ' +
    'Convert it to text (IDE: right-click the form > Text DFM, or convert.exe -t) and ' +
    're-index first.', [APath, AName]);
end;

class function TRenameRefactoring.BinaryDfmReason(const AStore: ISymbolStore;
  const AQName: string): string;
var
  Syms     : TArray<TSymbol>;
  ShortName: string;
  DfmPath  : string;
  Bytes    : TBytes;
begin
  Result:= '';
  ShortName:= LastDotSegment(AQName);
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if (ShortName = '') or (Length(Syms) = 0) then Exit;
  if IsDeclaredInRoutine(AStore, AQName) then Exit; { no form can name a routine's local }
  DfmPath:= ChangeFileExt(AStore.GetFilePath(Syms[0].FileId), '.dfm');
  if not FileExists(DfmPath) then Exit;
  Bytes:= TSourceFile.ReadAllBytes(DfmPath);
  if not IsBinaryDfm(Bytes) then Exit;
  if FindIdentFrom(TSourcePage.ByteText(Bytes), ShortName, 1) = 0 then Exit;
  Result:= BinaryDfmText(DfmPath, ShortName);
end;

class function TRenameRefactoring.StaleEditReason(const AEdits: TArray<TRenameEdit>): string;
var
  Cache: TObjectDictionary<string, TStringList>;
  Lines: TStringList;
  Edit : TRenameEdit;
begin
  Result:= '';
  Cache:= TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  try
    for Edit in AEdits do
    begin
      Lines:= DecodedLines(Cache, Edit.FilePath);
      if (Edit.Line < 1) or (Edit.Line > Lines.Count) or not IsIdentAt(Lines[Edit.Line - 1], Edit.OldName, Edit.Col) then
        { 2.7: a binary form has index rows, in the lines of its text }
        if SameText(ExtractFileExt(Edit.FilePath), '.dfm') and IsBinaryDfm(TSourceFile.ReadAllBytes(Edit.FilePath)) then Exit(BinaryDfmText(Edit.FilePath, Edit.OldName))
        else Exit(Format('index out of date for %s:%d (no "%s" at column %d) -- save and reindex, then retry',
          [Edit.FilePath, Edit.Line, Edit.OldName, Edit.Col]));
    end;
  finally
    Cache.Free;
  end;
end;

class function TRenameRefactoring.UnresolvedCandidateNotes(const AStore: ISymbolStore;
  const AQName: string): TArray<string>;
var
  Syms     : TArray<TSymbol>;
  Target   : TSymbol;
  Ref      : TReference;
  ShortName: string;
  Others   : string;
  TargetIds: TDictionary<Int64, Boolean>;
begin
  Result:= nil;
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;
  { a routine-local symbol (local var / param) cannot be referenced from another
    unit, so a same-named unresolved ref elsewhere is never a candidate }
  if (Syms[0].Kind in [skLocalVar, skParam])
     or ((Syms[0].ParentId > 0) and CanBeCallTarget(AStore.GetSymbolById(Syms[0].ParentId).Kind)) then Exit;
  ShortName:= LastDotSegment(AQName);
  TargetIds:= TDictionary<Int64, Boolean>.Create;
  try
    for Target in Syms do TargetIds.AddOrSetValue(Target.Id, True);
    for Ref in UnresolvedCandidates(AStore, TargetIds, ShortName, AStore.FindCallersByName(ShortName), Others) do
      Result:= Result + [Format('%s:%d:%d: unresolved reference to "%s" not renamed -- the index cannot tell ' +
        'it from %s; check it by hand', [AStore.GetFilePath(Ref.FileId), Ref.StartLine, Ref.StartCol, ShortName, Others])];
  finally
    TargetIds.Free;
  end;
end;

class function TRenameRefactoring.NotFoundHint(const AStore: ISymbolStore;
  const AQName: string; const AFromFile: string): string;
const
  MaxCandidates = 5;
var
  Syms   : TArray<TSymbol>;
  Sym    : TSymbol;
  Tiers  : TDictionary<string, Integer>;
  Qs     : TList<string>;
  Idx    : Integer;
  Tier   : Integer;
  Path   : string;
  FromDir: string;
begin
  Result:= '';
  Syms:= AStore.FindSymbolsByExactName(LastDotSegment(AQName));
  FromDir:= if AFromFile = '' then '' else ExtractFilePath(AFromFile);
  Tiers:= TDictionary<string, Integer>.Create;
  Qs:= TList<string>.Create;
  try
    for Sym in Syms do
    begin
      if Sym.QualifiedName = '' then Continue;
      Path:= AStore.GetFilePath(Sym.FileId);
      Tier:= if (AFromFile <> '') and SameText(Path, AFromFile) then 0
        else if (FromDir <> '') and SameText(ExtractFilePath(Path), FromDir) then 1
        else 2;
      if not Tiers.ContainsKey(Sym.QualifiedName) then Qs.Add(Sym.QualifiedName);
      if not Tiers.ContainsKey(Sym.QualifiedName) or (Tier < Tiers[Sym.QualifiedName]) then
        Tiers.AddOrSetValue(Sym.QualifiedName, Tier);
    end;
    if Qs.Count = 0 then Exit;
    Qs.Sort(TComparer<string>.Construct(
      function(const L, R: string): Integer
      begin
        Result:= Tiers[L] - Tiers[R];
        if Result = 0 then Result:= CompareStr(L, R);
      end));
    Result:= 'Qualify the name (Unit.Type.Member). Candidates: ';
    for Idx:= 0 to (if Qs.Count < MaxCandidates then Qs.Count else MaxCandidates) - 1 do
      Result:= Result + (if Idx > 0 then '; ' else '') + Qs[Idx];
    if Qs.Count > MaxCandidates then
      Result:= Result + Format(' (+%d more)', [Qs.Count - MaxCandidates]);
  finally
    Qs.Free;
    Tiers.Free;
  end;
end;

class function TRenameRefactoring.SkippedDfmNotes(const AStore: ISymbolStore;
  const AQName: string): TArray<string>;
var
  Syms     : TArray<TSymbol>;
  Owner    : TSymbol;
  Cand     : TSymbol;
  ShortName: string;
  DfmPath  : string;
  Text     : string;
  Bytes    : TBytes;
  Seen     : TDictionary<string, Boolean>;
  Notes    : TList<string>;
begin
  Result:= nil;
  Syms:= AStore.FindSymbolsByQualifiedName(AQName);
  if Length(Syms) = 0 then Exit;
  Owner:= AStore.GetSymbolById(Syms[0].ParentId);
  if (Owner.Kind not in [skClass, skForm]) then Exit;
  ShortName:= LastDotSegment(AQName);
  Seen:= TDictionary<string, Boolean>.Create;
  try
  Notes:= TList<string>.Create;
  try
    for var ClsName: string in [Owner.Name] + AStore.FindDescendantNames(Owner.Name) do
      for Cand in AStore.FindSymbolsByExactName(ClsName) do
      begin
        if (Cand.Kind not in [skClass, skForm]) then Continue;
        if (Cand.Id <> Owner.Id) and not ClassDescendsFrom(AStore, Cand.Id, Owner.Id) then Continue;
        DfmPath:= ChangeFileExt(AStore.GetFilePath(Cand.FileId), '.dfm');
        if Seen.ContainsKey(UpperCase(DfmPath)) or not FileExists(DfmPath) then Continue;
        Seen.Add(UpperCase(DfmPath), True);
        Bytes:= TSourceFile.ReadAllBytes(DfmPath);
        if IsBinaryDfm(Bytes) then
        begin
          if FindIdentFrom(TSourcePage.ByteText(Bytes), ShortName, 1) > 0 then
            Notes.Add(Format('%s is a binary .dfm that contains "%s" -- not rewritten (rename edits ' +
              'text .dfm files only); convert it to text and re-index, or fix it by hand', [DfmPath, ShortName]));
        end
        else if AStore.FindFileIdByPath(DfmPath) <= 0 then { -1 = not in the index }
        begin
          TTextFileFormat.Decode(Bytes, Text, DfmPath);
          if IdentOccursIn(Text, ShortName) then
            Notes.Add(Format('%s is not in the index and contains "%s" -- its event bindings were ' +
              'not rewritten; re-index and run the rename again', [DfmPath, ShortName]));
        end;
      end;
    Result:= Notes.ToArray;
  finally
    Notes.Free;
  end;
  finally
    Seen.Free;
  end;
end;

end.
