unit DRagLint.Core.LiveDocs;

{ Live, unsaved editor content for documents the client has open.

  WHY THIS EXISTS (2026-08-18). Every position-based LSP request -- hover,
  completion, definition, signature help -- located the identifier under the
  cursor by reading the file FROM DISK. The server deliberately did not
  implement textDocument/didChange (see the note on TLSPServer), on the
  reasoning that files are indexed ahead of time and a re-index is cheap.

  That reasoning holds for the INDEX. It does not hold for the CURSOR. An
  editor sends a position describing the BUFFER, and the buffer diverges from
  disk the moment the user types. The observed failure: the user typed
  `AExceptionInfo.Assign` and hovered `Assign`; disk still held
  `AExceptionInfo.;`, so the column landed past end-of-line, the identifier
  resolved to '', and hover returned null -- while the IDE's own Help Insight,
  which reads the live buffer, described the method correctly. The popup then
  showed only the line's lint finding, which read as "drag-lint has nothing to
  say about Assign".

  The failure mode is worth naming because it is silent and it inverts the
  usual staleness story: the answer is not merely OUT OF DATE, it is ABSENT,
  and absence is rendered as "no such symbol" rather than as an error. It also
  gets WORSE the more the user is actually editing, which is precisely when
  hover and completion are wanted.

  So the overlay is keyed by path and consulted BEFORE disk by every reader in
  the position pipeline. It holds only what the client has explicitly sent; an
  empty overlay means "no open buffer", never "an empty file", and every
  accessor falls through to disk in that case. It does NOT feed the indexer --
  the index remains a disk-derived artifact and nothing here writes to it. }

interface

uses
  System.SysUtils, System.Generics.Collections, System.IOUtils;

type
  /// <summary>Process-wide store of open documents' live text, keyed by absolute path.
  /// Consulted before disk by every position-based LSP reader.</summary>
  /// <remarks>
  /// Two hosts. The plain LSP server is a single-threaded stdio loop: every thread that binds nothing
  /// shares the one process-wide overlay, which has no lock. The merge proxy answers on two worker
  /// threads: each binds an overlay of its own (BindThread) and applies the edits to it itself, in the
  /// order in which they arrived between its jobs, so no text changes while a job reads it.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Diagnostics.BoundsNilChecks.FixIndexPossiblyOutOfRange (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas) (+25 more)</para>
  /// <para>Used in units: DRagLint.Diagnostics.BoundsNilChecks, DRagLint.Lint.MissingUses, DRagLint.LSP.Completion, DRagLint.LSP.Feature.CallView, DRagLint.LSP.Feature.DocumentSymbol, DRagLint.LSP.Feature.FoldingRange, DRagLint.LSP.Feature.InlayHint, DRagLint.LSP.Feature.SemanticTokens, DRagLint.LSP.Feature.TypeDefinition, DRagLint.LSP.HierarchyUtil, DRagLint.LSP.Proxy.Merge, DRagLint.LSP.Server, DRagLint.Query.HoverModel, DRagLint.Resolver.TypeAt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLiveDocuments = class
    strict private
      class var FTexts: TDictionary<string, string>;
      class threadvar FMine: TDictionary<string, string>; { the overlay the calling thread bound; not owned }
      class function Texts: TDictionary<string, string>; static;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed:
      /// LowerCase(StringReplace(Trim(APath), '/', '\', [rfReplaceAll])).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.LiveDocs.TLiveDocuments.HasText (DRagLint.Core.LiveDocs.pas), DRagLint.Core.LiveDocs.TLiveDocuments.ReadBytes (DRagLint.Core.LiveDocs.pas), DRagLint.Core.LiveDocs.TLiveDocuments.ReadLines (DRagLint.Core.LiveDocs.pas), DRagLint.Core.LiveDocs.TLiveDocuments.Remove (DRagLint.Core.LiveDocs.pas), DRagLint.Core.LiveDocs.TLiveDocuments.SetText (DRagLint.Core.LiveDocs.pas)</para>
      /// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.StringReplace, System.SysUtils.Trim</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="System.SysUtils.LowerCase"/>
      /// <seealso cref="System.SysUtils.StringReplace"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Key(const APath: string): string; static;
    public
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: System.Generics.Collections.TDictionary.Create/0</para>
      /// <para>constructor</para>
      /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Count"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class constructor Create;
      class destructor Destroy;

      /// <summary>Records the client's current text for a document.</summary>
      /// <param name="APath">Absolute file path (already decoded from the URI).</param>
      /// <param name="AText">Full buffer content. Stored verbatim.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.WorkerLoop (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleDidChange (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidOpenOrSave (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Key, DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Generics.Collections.TDictionary.AddOrSetValue, System.SysUtils.Trim</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Key"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
      /// <seealso cref="System.SysUtils.Trim"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure SetText(const APath, AText: string); static;
      /// <summary>Gives the calling thread an overlay of its own: from here on every member of this class that
      /// runs on this thread reads and writes AOwn.</summary>
      /// <param name="AOwn">The overlay (keys and values belong to this class); nil = the process-wide one again.
      /// Not owned; it must outlive the thread or the next BindThread.</param>
      class procedure BindThread(const AOwn: TDictionary<string, string>); static;

      /// <summary>Forgets a document, so later reads fall back to disk.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Proxy.Merge.TProxyMergeEngine.WorkerLoop (DRagLint.LSP.Proxy.Merge.pas), DRagLint.LSP.Server.TLSPServer.HandleDidChange (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidChangeWatchedFiles (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidClose (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.HandleDidOpenOrSave (DRagLint.LSP.Server.pas) (+1 more)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Key, DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Generics.Collections.TDictionary.Remove</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Key"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Remove"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure Remove(const APath: string); static;

      /// <summary>Forgets every document. Used on shutdown.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Generics.Collections.TDictionary.Clear</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Count"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class procedure Clear; static;

      /// <summary>True when the client has sent text for this path.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed:
      /// FTexts.ContainsKey(Key(APath)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Core.LiveDocs.TLiveDocuments.Readable (DRagLint.Core.LiveDocs.pas), DRagLint.LSP.Feature.CallView.HasUnsavedText (DRagLint.LSP.Feature.CallView.pas)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Key, DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Generics.Collections.TDictionary.ContainsKey</para>
      /// <para>Pure</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Key"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function HasText(const APath: string): Boolean; static;

      /// <summary>Number of documents currently overlaid. For diagnostics.</summary>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: FTexts.Count.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.Texts</para>
      /// <para>Effect-free (proven)</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Create"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Count: Integer; static;

      /// <summary>The document's content as lines -- overlay when open, else the file on
      /// disk read as ANSI (the repo's source encoding).</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns>Empty array when the path is neither open nor on disk.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.Diagnostics.BoundsNilChecks.FixIndexPossiblyOutOfRange (DRagLint.Diagnostics.BoundsNilChecks.pas), DRagLint.LSP.Completion.MarkerReviews (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildDiagnostics/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildFixActions (DRagLint.LSP.Completion.pas) (+14 more)</para>
      /// <para>Calls: DRagLint.Core.Encoding.ReadSourceFileLines, DRagLint.Core.LiveDocs.TLiveDocuments.Key, DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Classes.TStringList.Create/0, System.Classes.TStrings.SetTextStr, System.Classes.TStrings.ToStringArray, System.Generics.Collections.TDictionary.TryGetValue</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.ReadSourceFileLines"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Key"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Classes.TStringList.Create"/>
      /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ReadLines(const APath: string): TArray<string>; static;

      /// <summary>The document's raw bytes -- overlay encoded as UTF-8 when open, else
      /// the file on disk verbatim. Callers still normalise disk bytes through
      /// EnsureUtf8Bytes; overlay bytes are already UTF-8.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFromOverlay"><!-- drag-lint:auto type -->out Boolean</param>
      /// <returns><!-- drag-lint:auto type -->TBytes</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Feature.FoldingRange.TLspFoldingRangeFeature.Handle (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.TLspInlayHintFeature.Handle (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.TLspSemanticTokensFeature.Handle (DRagLint.LSP.Feature.SemanticTokens.pas), DRagLint.LSP.Server.TLSPServer.HandleCodeAction (DRagLint.LSP.Server.pas), DRagLint.LSP.Server.TLSPServer.IdentifierAtPosition (DRagLint.LSP.Server.pas)</para>
      /// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.Core.LiveDocs.TLiveDocuments.Key, DRagLint.Core.LiveDocs.TLiveDocuments.Texts, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8</para>
      /// <para>Mutates: AFromOverlay (out)</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Key"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Texts"/>
      /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
      /// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function ReadBytes(const APath: string; out AFromOverlay: Boolean): TBytes; static;

      /// <summary>True when the path can be read at all -- open in the client OR present
      /// on disk. Replaces bare TFile.Exists guards, which would reject a
      /// buffer that exists only in the editor.</summary>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: HasText(APath) or
      /// TFile.Exists(APath).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DRagLint.LSP.Completion.TLspCompletion.BuildCompletionItems/4 (DRagLint.LSP.Completion.pas), DRagLint.LSP.Completion.TLspCompletion.BuildSignatureHelp (DRagLint.LSP.Completion.pas), DRagLint.LSP.Feature.FoldingRange.TLspFoldingRangeFeature.Handle (DRagLint.LSP.Feature.FoldingRange.pas), DRagLint.LSP.Feature.InlayHint.TLspInlayHintFeature.Handle (DRagLint.LSP.Feature.InlayHint.pas), DRagLint.LSP.Feature.SemanticTokens.TLspSemanticTokensFeature.Handle (DRagLint.LSP.Feature.SemanticTokens.pas) (+7 more)</para>
      /// <para>Calls: DRagLint.Core.LiveDocs.TLiveDocuments.HasText</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.HasText"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.BindThread"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Clear"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Count"/>
      /// <seealso cref="DRagLint.Core.LiveDocs.TLiveDocuments.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function Readable(const APath: string): Boolean; static;
  end;

implementation

uses
  System.Classes,
  DRagLint.Core.Encoding;

class constructor TLiveDocuments.Create;
begin
  FTexts:= TDictionary<string, string>.Create;
end;

class destructor TLiveDocuments.Destroy;
begin
  FTexts.Free;
end;

class function TLiveDocuments.Texts: TDictionary<string, string>;
begin
  Result:= if FMine <> nil then FMine else FTexts;
end;

class procedure TLiveDocuments.BindThread(const AOwn: TDictionary<string, string>);
begin
  FMine:= AOwn;
end;

class function TLiveDocuments.Key(const APath: string): string;
begin
  { Windows paths are case-insensitive and the client's casing is not ours to
    trust: an editor may send the URI with the drive letter lowercased. Key on
    a normalised form so didChange and the following hover agree. }
  Result:= LowerCase(StringReplace(Trim(APath), '/', '\', [rfReplaceAll]));
end;

class procedure TLiveDocuments.SetText(const APath, AText: string);
begin
  if Trim(APath) = '' then Exit;
  Texts.AddOrSetValue(Key(APath), AText);
end;

class procedure TLiveDocuments.Remove(const APath: string);
begin
  Texts.Remove(Key(APath));
end;

class procedure TLiveDocuments.Clear;
begin
  Texts.Clear;
end;

class function TLiveDocuments.HasText(const APath: string): Boolean;
begin
  Result:= Texts.ContainsKey(Key(APath));
end;

class function TLiveDocuments.Count: Integer;
begin
  Result:= Texts.Count;
end;

class function TLiveDocuments.Readable(const APath: string): Boolean;
begin
  Result:= HasText(APath) or TFile.Exists(APath);
end;

class function TLiveDocuments.ReadLines(const APath: string): TArray<string>;
var
  Text: string;
  SL  : TStringList;
begin
  SetLength(Result, 0);
  if Texts.TryGetValue(Key(APath), Text) then
  begin
    { TStringList splits on CR, LF and CRLF alike, which matters because the
      client's buffer may not carry the file's line endings. }
    SL:= TStringList.Create;
    try
      SL.Text:= Text;
      Result:= SL.ToStringArray;
    finally
      SL.Free;
    end;
    Exit;
  end;
  if TFile.Exists(APath) then
    Result:= ReadSourceFileLines(APath);
end;

class function TLiveDocuments.ReadBytes(const APath: string; out AFromOverlay: Boolean): TBytes;
var
  Text: string;
begin
  SetLength(Result, 0);
  AFromOverlay:= False;
  if Texts.TryGetValue(Key(APath), Text) then
  begin
    AFromOverlay:= True;
    Result:= TEncoding.UTF8.GetBytes(Text);
    Exit;
  end;
  if TFile.Exists(APath) then
    Result:= TSourceFile.ReadAllBytes(APath);
end;

end.
