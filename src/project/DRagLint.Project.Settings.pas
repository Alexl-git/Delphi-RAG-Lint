unit DRagLint.Project.Settings;

/// <summary>The per-project settings store: a closed catalog of typed keys over
/// <anchor>\_D-RAG\drag-lint-project.json (shared, committed) and
/// <anchor>\_D-RAG\drag-lint-project.local.json (this machine only).</summary>
/// <remarks>Spec: docs\superpowers\specs\2026-11-20-settings-store-design.md.
/// Precedence, most specific first: CLI flag (the caller's business), local
/// file, project file, built-in default. Files are parsed, ONE key is changed,
/// and the whole object is serialised again with key order preserved, so
/// hand-edited keys (`_comment`, unknown keys, the existing readers' keys)
/// survive every write. A file that does not parse is never written.
///
/// Pure RTL plus DRagLint.Core.Model and DRagLint.Project.OwnRoots, so the CLI,
/// the LSP and the IDE BPL can all link it.
///
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

uses
  System.SysUtils
  , System.Classes
  , System.JSON
  ;

const
  /// <summary>The prefix of the warning for unreadable settings (then the ESettingsError text); the CLI prints it on
  /// stderr, the LSP sends it as a window/showMessage warning (2.4 IDESETTINGS24).</summary>
  SETTINGS_IGNORED_PREFIX = 'drag-lint: settings ignored: ';
  /// <summary>The key with the code page of a project's ANSI files.</summary>
  CODE_PAGE_KEY = 'source.codePage';
  /// <summary>The key with the files that have another page: mask -> number.</summary>
  CODE_PAGE_FILES_KEY = 'source.codePageFiles';
  /// <summary>The word for the ANSI page of this PC.</summary>
  CODE_PAGE_SYSTEM = 'system';

type
  /// <summary>Raised for every user-facing refusal: unknown key, bad value, key not
  /// settable or not local-allowed, malformed file.</summary>
  /// <remarks>
  /// The message is meant to be printed as is; the CLI maps it to exit 2.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Project.Settings.CheckPlainText (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.CheckEditable (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Get (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.HoldRoot (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.ParsePathList (DRagLint.Project.Settings.pas) (+9 more)</para>
  /// <para>Used in units: DRagLint.CLI.Settings, DRagLint.Lint.Config, DRagLint.Project.Settings</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ESettingsError = class(Exception);

  /// <summary>The value type of a catalog key.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Project.Settings.pas), DRagLint.CLI.Settings.KindName (DRagLint.CLI.Settings.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSettingKind = (skBool, skString, skPath, skPathList, skObject, skObjectList);

  /// <summary>Where an effective value came from.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.Settings.pas), declaration (DRagLint.Project.Settings.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSettingSource = (ssDefault, ssProject, ssLocal);

  /// <summary>One catalog entry.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Project.Settings.pas) ?, DRagLint.Project.Settings.TProjectSettings.Catalog (DRagLint.Project.Settings.pas) ?, DRagLint.Project.Settings.TProjectSettings.CollectUnknown (DRagLint.Project.Settings.pas) ?, DRagLint.Project.Settings.TProjectSettings.FindDef (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.ParseValue (DRagLint.Project.Settings.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.Project.Settings</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSettingDef = record
    /// <summary>Dotted key name; `lint.profile` addresses {"lint": {"profile": ...}}.</summary>
    Key: string;
    /// <summary>One ASCII line, at most 100 characters.</summary>
    Description: string;
    /// <summary>The CLI flag that overrides the key, or ''.</summary>
    Flag: string;
    /// <summary>Compact JSON of the built-in default.</summary>
    DefaultJson: string;
    /// <summary>Value type.</summary>
    Kind: TSettingKind;
    /// <summary>True when the local overlay may hold the key.</summary>
    LocalAllowed: Boolean;
    /// <summary>False for object-valued keys: list/get only, edit the file by hand.</summary>
    Settable: Boolean;
  end;

  /// <summary>An effective value with its provenance.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoDfmWrite.FileBdePolicy (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.RepoDfmWrite.SettingPolicy (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.Settings.DisplayText (DRagLint.CLI.Settings.pas), DRagLint.CLI.Settings.DoList (DRagLint.CLI.Settings.pas), DRagLint.CLI.Settings.ValueObject (DRagLint.CLI.Settings.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfmWrite, DRagLint.CLI.Settings, DRagLint.Project.Settings</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSettingValue = record
    /// <summary>The catalog entry.</summary>
    Def: TSettingDef;
    /// <summary>Compact JSON of the effective value (the default when unset).</summary>
    ValueJson: string;
    /// <summary>Which layer supplied ValueJson.</summary>
    Source: TSettingSource;
  end;

  /// <summary>Reads and edits the settings of ONE project folder.</summary>
  /// <remarks>
  /// Not thread-safe; one instance per call, the caller frees it. Both
  /// files are read once in the constructor and held for the instance lifetime.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]declaration (DRagLint.CLI.Settings.pas) ?, [drag-lint]declaration (DRagLint.FieldRepo.LookupTier.pas) ?, [drag-lint]DRagLint.CLI.ConfigAnchor.SettingsAnchorOr (DRagLint.CLI.ConfigAnchor.pas), [drag-lint]DRagLint.CLI.RepoDfmWrite.FileBdePolicy (DRagLint.CLI.RepoDfmWrite.pas), [drag-lint]DRagLint.CLI.RepoDfmWrite.PolicyAnchors (DRagLint.CLI.RepoDfmWrite.pas), [drag-lint]DRagLint.CLI.RepoLookup.ReadSettings (DRagLint.CLI.RepoLookup.pas), [drag-lint]DRagLint.CLI.Settings.DoGet (DRagLint.CLI.Settings.pas) ?, [drag-lint]DRagLint.CLI.Settings.DoList (DRagLint.CLI.Settings.pas) ?, [drag-lint]DRagLint.CLI.Settings.LoadSettingsOrWarn (DRagLint.CLI.Settings.pas), [drag-lint]DRagLint.CLI.Settings.ReportEdit (DRagLint.CLI.Settings.pas) ?, [drag-lint]DRagLint.CLI.Settings.RunSettingsVerb (DRagLint.CLI.Settings.pas), [drag-lint]DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas),
  /// [drag-lint]DRagLint.FieldRepo.LookupTier.ReadLookupSettings (DRagLint.FieldRepo.LookupTier.pas) ?, [drag-lint]DRagLint.Lint.Config.TLintConfig.LoadForIde (DRagLint.Lint.Config.pas), [drag-lint]DRagLint.Lint.LookupSourceFiltered.CollectLookupSourceFiltered (DRagLint.Lint.LookupSourceFiltered.pas), [drag-lint]DRagLint.LSP.Server.TLSPServer.SendFindings (DRagLint.LSP.Server.pas), [drag-lint]DRagLint.Project.Settings.TProjectSettings.LoadProblem (DRagLint.Project.Settings.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI.ConfigAnchor, [drag-lint]DRagLint.CLI.RepoDfmWrite, [drag-lint]DRagLint.CLI.RepoLookup, [drag-lint]DRagLint.CLI.Settings, [drag-lint]DRagLint.CLI.Support, [drag-lint]DRagLint.FieldRepo.LookupTier, [drag-lint]DRagLint.Lint.Config, [drag-lint]DRagLint.Lint.LookupSourceFiltered, [drag-lint]DRagLint.LSP.Server</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TProjectSettings = class
  strict private
    FAnchor          : string;
    FProjectFile     : string;
    FLocalFile       : string;
    FProjRoot        : TJSONObject;
    FLocalRoot       : TJSONObject;
    FLocalFileCreated: Boolean;
    /// <param name="pStart"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.ResolveAnchor (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Core.DirWalk.ParentDirOrEmpty, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.StringReplace</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.DirWalk.ParentDirOrEmpty"/>
    /// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="System.SysUtils.ExtractFileDir"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function WalkUp(const pStart: string): string; static;
    /// <param name="pObj"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <param name="pName"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TJSONPair -- Observed: nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.FindNode (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.PutNode (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.RemovePath (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: System.JSON.TJSONObject.GetCount, System.JSON.TJSONObject.GetPair, System.JSON.TJSONString.Value</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.JSON.TJSONObject.GetCount"/>
    /// <seealso cref="System.JSON.TJSONObject.GetPair"/>
    /// <seealso cref="System.JSON.TJSONString.Value"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FindPair(pObj: TJSONObject; const pName: string): TJSONPair; static;
    /// <param name="pRoot"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <param name="pKey"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TJSONValue -- Observed: nil; Cur.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.Get (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.FindPair, System.SysUtils.TStringHelper.Split/1, TJSONObject</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindPair"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FindNode(pRoot: TJSONObject; const pKey: string): TJSONValue; static;
    /// <param name="pV"><!-- drag-lint:auto type -->TJSONValue</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Sb.ToString.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.Get (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.WriteJson, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.WriteJson"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Create"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.ToString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ToCompact(pV: TJSONValue): string; static;
    /// <param name="pV"><!-- drag-lint:auto type -->TJSONValue</param>
    /// <param name="pIndent"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pSb"><!-- drag-lint:auto type -->TStringBuilder</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.ToCompact (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.WriteJson (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.WriteRoot (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Core.Model.JsonEscape, DRagLint.Project.Settings.IsScalar, DRagLint.Project.Settings.TProjectSettings.WriteJson, System.JSON.TJSONAncestor.ToString, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetValue, System.JSON.TJSONObject.GetCount, System.JSON.TJSONObject.GetPair, System.JSON.TJSONString.Value, System.StrUtils.IfThen (+7 more)</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 63 lines (full implementation)</para>
    /// <para>Recursive</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Model.JsonEscape"/>
    /// <seealso cref="DRagLint.Project.Settings.IsScalar"/>
    /// <seealso cref="System.JSON.TJSONAncestor.ToString"/>
    /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
    /// <seealso cref="System.JSON.TJSONArray.GetValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure WriteJson(pV: TJSONValue; pIndent: Integer; pSb: TStringBuilder); static;
    /// <param name="pObj"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <param name="pSegs"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="pIdx"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True;
    /// RemovePath(Child, pSegs, pIdx + 1).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.RemovePath (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Unset (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.FindPair, DRagLint.Project.Settings.TProjectSettings.RemovePath, System.JSON.TJSONObject.GetCount, System.JSON.TJSONObject.RemovePair, TJSONObject</para>
    /// <para>Recursive</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindPair"/>
    /// <seealso cref="System.JSON.TJSONObject.GetCount"/>
    /// <seealso cref="System.JSON.TJSONObject.RemovePair"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RemovePath(pObj: TJSONObject; const pSegs: TArray<string>; pIdx: Integer): Boolean; static;
    /// <param name="pRoot"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <param name="pKey"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pVal"><!-- drag-lint:auto type -->TJSONValue</param>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->%s: '%s' exists but is not an object</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.FindPair, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.JSON.TJSONPair.SetJsonValue, System.SysUtils.Exception.CreateFmt, System.SysUtils.TStringHelper.Split/1, TJSONObject</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindPair"/>
    /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
    /// <seealso cref="System.JSON.TJSONObject.Create"/>
    /// <seealso cref="System.JSON.TJSONPair.SetJsonValue"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure PutNode(pRoot: TJSONObject; const pKey: string; pVal: TJSONValue); static;
    /// <param name="pFile"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject(V).</returns>
    /// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->%s: not a JSON object</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.Create (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.HoldRoot (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.ReadSettled, System.JSON.TJSONObject.Create/0, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.CreateFmt, TJSONObject</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.JsonFile.ReadSettled"/>
    /// <seealso cref="System.JSON.TJSONObject.Create"/>
    /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ParseRoot(const pFile: string): TJSONObject; static;
    /// <param name="pKey"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed: TJSONArray.Create.</returns>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->%s: expected a JSON array of strings; via DRagLint.Project.Settings.CheckPlainText: %s: the value must be plain 7-bit ASCII text</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.ParseValue (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.CheckPlainText, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetCount, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.Exception.Create/1 (+6 more)</para>
    /// <para>Catches: Exception (re-raise)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.CheckPlainText"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Value"/>
    /// <seealso cref="System.JSON.TJSONArray.Add"/>
    /// <seealso cref="System.JSON.TJSONArray.Create"/>
    /// <seealso cref="System.JSON.TJSONArray.GetCount"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ParsePathList(const pKey, pText: string): TJSONArray; static;
    /// <param name="pDef"><!-- drag-lint:auto type -->const TSettingDef</param>
    /// <param name="pText"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TJSONValue -- Observed: TJSONString.Create(pText);
    /// ParsePathList(pDef.Key, pText).</returns>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->%s: expected true or false, got '%s'; %s: expected full, readonly or none, got '%s'; %s: not settable from the command line; via DRagLint.Project.Settings.CheckPlainText: %s: the value must be plain 7-bit ASCII text; via DRagLint.Project.Settings.TProjectSettings.ParsePathList; via DRagLint.Project.Settings.TProjectSettings.ParsePathList: %s: expected a JSON array of strings</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.CheckPlainText, DRagLint.Project.Settings.TProjectSettings.ParsePathList, System.JSON.TJSONBool.Create, System.JSON.TJSONString.Create/1, System.StrUtils.MatchText, System.SysUtils.Exception.CreateFmt, System.SysUtils.SameText/2</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.CheckPlainText"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.ParsePathList"/>
    /// <seealso cref="System.JSON.TJSONBool.Create"/>
    /// <seealso cref="System.JSON.TJSONString.Create"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ParseValue(const pDef: TSettingDef; const pText: string): TJSONValue; static;
    /// <param name="pLocal"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: if pLocal then
    /// FLocalRoot.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Unset (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.WriteRoot (DRagLint.Project.Settings.pas)</para>
    /// <para>Reads: FLocalRoot, FProjRoot</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function RootFor(pLocal: Boolean): TJSONObject;
    /// <param name="pLocal"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if pLocal then FLocalFile.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.HoldRoot (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.WriteRoot (DRagLint.Project.Settings.pas)</para>
    /// <para>Reads: FLocalFile, FProjectFile</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FileFor(pLocal: Boolean): string;
    /// <param name="pLocal"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Unset (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Core.JsonFile.WriteFileAtomic, DRagLint.Project.Settings.TProjectSettings.FileFor, DRagLint.Project.Settings.TProjectSettings.RootFor, DRagLint.Project.Settings.TProjectSettings.WriteJson, System.SysUtils.ExtractFileDir, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.ToString/0</para>
    /// <para>Writes: FLocalFileCreated</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
    /// <seealso cref="DRagLint.Core.JsonFile.WriteFileAtomic"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FileFor"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.RootFor"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.WriteJson"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WriteRoot(pLocal: Boolean);
    /// <summary>Locks the file against other savers and reads it again: a change then goes into what is on disk now.</summary>
    /// <param name="pLocal">True = the local file, False = the project file.</param>
    /// <returns>The lock; hold it until the file is written.</returns>
    /// <exception cref="ESettingsError">Another program holds the file, or it holds no JSON object.</exception>
    function HoldRoot(pLocal: Boolean): IInterface;
    /// <param name="pDef"><!-- drag-lint:auto type -->const TSettingDef</param>
    /// <param name="pLocal"><!-- drag-lint:auto type -->Boolean</param>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->%s is not settable from the command line: edit %s; %s cannot be set with --local in 1.53.0 (project file only)</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Unset (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: System.SysUtils.Exception.CreateFmt</para>
    /// <para>Reads: FProjectFile</para>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckEditable(const pDef: TSettingDef; pLocal: Boolean);
    /// <param name="pRoot"><!-- drag-lint:auto type -->TJSONObject</param>
    /// <param name="pTag"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pLocal"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="pOut"><!-- drag-lint:auto type -->var TArray&lt;string&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.UnknownKeys (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.FindDef, System.JSON.TJSONObject.GetCount, System.JSON.TJSONObject.GetPair, System.JSON.TJSONString.Value, System.SysUtils.TStringHelper.StartsWith/1, TJSONObject</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Mutates: pOut (var)</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindDef"/>
    /// <seealso cref="System.JSON.TJSONObject.GetCount"/>
    /// <seealso cref="System.JSON.TJSONObject.GetPair"/>
    /// <seealso cref="System.JSON.TJSONString.Value"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectUnknown(pRoot: TJSONObject; const pTag: string; pLocal: Boolean; var pOut: TArray<string>);
  public
    /// <summary>The closed catalog, in display order.</summary>
    /// <returns>All catalog entries (a fresh array).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Catalog: TArray<TSettingDef>; static;
    /// <summary>Looks one key up in the catalog (case-sensitive).</summary>
    /// <param name="pKey">Dotted key name.</param>
    /// <param name="pDef">The entry when found.</param>
    /// <returns>True when pKey is a catalog key.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Project.Settings.TProjectSettings.CollectUnknown (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Get (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.SetValue (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.Unset (DRagLint.Project.Settings.pas)</para>
    /// <para>Calls: Default</para>
    /// <para>Returns: False; True</para>
    /// <para>Mutates: pDef (out)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FindDef(const pKey: string; out pDef: TSettingDef): Boolean; static;
    /// <summary>Which project folder a call is about; first hit wins: the folder of
    /// pProject; the first folder at or above pInFile that holds `_D-RAG`; the
    /// folder above the `_D-RAG` that holds pDb; the same walk-up from pCwd.</summary>
    /// <param name="pProject">--project value (.dproj/.dpr/.dpk or a folder), or ''.</param>
    /// <param name="pInFile">--in / --file value, or ''.</param>
    /// <param name="pDb">--db value, or ''.</param>
    /// <param name="pCwd">Current directory for the last step, or '' to skip it.</param>
    /// <returns>The anchor folder, or '' when none resolves.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.ConfigAnchor.SettingsAnchorOr (DRagLint.CLI.ConfigAnchor.pas), DRagLint.CLI.RepoDfmWrite.PolicyAnchors (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.RepoLookup.ReadSettings (DRagLint.CLI.RepoLookup.pas), DRagLint.CLI.Settings.RunSettingsVerb (DRagLint.CLI.Settings.pas), DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas) (+3 more)</para>
    /// <para>Calls: DRagLint.Project.OwnRoots.AnchorDirForDb, DRagLint.Project.Settings.TProjectSettings.WalkUp, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.StringReplace</para>
    /// <para>Returns: ''; if TDirectory.Exists(Full) then ExcludeTrailingPathDelimiter(Full); WalkUp(pInFile); AnchorDirForDb(pDb); WalkUp(pCwd)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Project.OwnRoots.AnchorDirForDb"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.WalkUp"/>
    /// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="System.SysUtils.ExtractFileDir"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ResolveAnchor(const pProject, pInFile, pDb, pCwd: string): string; static;
    /// <summary>Why the settings of a source file's project cannot be read: the ESettingsError text Create raises
    /// for its anchor (the nearest folder holding _D-RAG), the text the CLI prints after "settings ignored: ".</summary>
    /// <param name="pInFile">A source file; its project anchor names the settings files.</param>
    /// <returns>'' when no anchor resolves or both files read cleanly (a missing file is clean).</returns>
    /// <remarks>2.4 IDESETTINGS24: the LSP path ignores unreadable settings as the CLI does and reports this text.</remarks>
    class function LoadProblem(const pInFile: string): string; static;
    /// <summary>Reads both files; a missing file is an empty object.</summary>
    /// <param name="pAnchor">The project folder (see ResolveAnchor).</param>
    /// <exception cref="ESettingsError">A file is not valid JSON or its root is not an object.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoDfmWrite.FileBdePolicy (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.RepoLookup.ReadSettings (DRagLint.CLI.RepoLookup.pas), DRagLint.CLI.Settings.LoadSettingsOrWarn (DRagLint.CLI.Settings.pas), DRagLint.CLI.Settings.RunSettingsVerb (DRagLint.CLI.Settings.pas), DRagLint.Lint.Config.TLintConfig.LoadForIde (DRagLint.Lint.Config.pas) (+2 more)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.ParseRoot, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName</para>
    /// <para>constructor</para>
    /// <para>Reads: FAnchor, FProjectFile, FLocalFile   Writes: FAnchor, FProjectFile, FLocalFile, FProjRoot, FLocalRoot</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.ParseRoot"/>
    /// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pAnchor: string);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FProjRoot, FLocalRoot</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>The effective value of one key.</summary>
    /// <param name="pKey">Catalog key.</param>
    /// <returns>Value, JSON text and source layer. A local value of a key that is not local-allowed is ignored.</returns>
    /// <exception cref="ESettingsError">pKey is not in the catalog.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RepoDfmWrite.FileBdePolicy (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.Settings.DoGet (DRagLint.CLI.Settings.pas), DRagLint.CLI.Settings.ReportEdit (DRagLint.CLI.Settings.pas), DRagLint.Project.Settings.TProjectSettings.AsBool (DRagLint.Project.Settings.pas), DRagLint.Project.Settings.TProjectSettings.AsString (DRagLint.Project.Settings.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.FindDef, DRagLint.Project.Settings.TProjectSettings.FindNode, DRagLint.Project.Settings.TProjectSettings.ToCompact, System.SysUtils.Exception.CreateFmt</para>
    /// <para>Reads: FLocalRoot, FProjRoot</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindDef"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindNode"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.ToCompact"/>
    /// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Get(const pKey: string): TSettingValue;
    /// <summary>Every catalog key's effective value.</summary>
    /// <returns>One entry per catalog key, catalog order.</returns>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->via DRagLint.Project.Settings.TProjectSettings.Get: unknown setting: %s (see: drag-lint settings list)</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Settings.DoList (DRagLint.CLI.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.Get</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Get"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function List: TArray<TSettingValue>;
    /// <summary>Keys found in a file that the catalog does not know (or a local key that is not local-allowed).</summary>
    /// <returns>Entries `project:<key>` / `local:<key>`.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Settings.DoList (DRagLint.CLI.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.CollectUnknown</para>
    /// <para>Returns: nil</para>
    /// <para>Reads: FProjRoot, FLocalRoot</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnknownKeys: TArray<string>;
    /// <summary>Stores one value in the project file or the local overlay.</summary>
    /// <param name="pKey">Catalog key; must be settable (and local-allowed for pLocal).</param>
    /// <param name="pText">Value text as typed on the command line.</param>
    /// <param name="pLocal">True = the local overlay file.</param>
    /// <returns>False when that file already holds the value (nothing written).</returns>
    /// <exception cref="ESettingsError">Unknown key, key refused for that file, or the value does not parse for the key type.</exception>
    /// <remarks>
    /// Write = temp file plus replace; 2-space indent, CRLF, 7-bit ASCII, key order kept.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Settings.RunSettingsVerb (DRagLint.CLI.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.CheckEditable, DRagLint.Project.Settings.TProjectSettings.FindDef, DRagLint.Project.Settings.TProjectSettings.FindNode, DRagLint.Project.Settings.TProjectSettings.HoldRoot, DRagLint.Project.Settings.TProjectSettings.ParseValue, DRagLint.Project.Settings.TProjectSettings.PutNode, DRagLint.Project.Settings.TProjectSettings.RootFor, DRagLint.Project.Settings.TProjectSettings.ToCompact, DRagLint.Project.Settings.TProjectSettings.WriteRoot, System.SysUtils.Exception.CreateFmt</para>
    /// <para>Returns: True</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindDef"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindNode"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.HoldRoot"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.ParseValue"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SetValue(const pKey, pText: string; pLocal: Boolean): Boolean;
    /// <summary>Removes one key from one file; an object left empty is removed too.</summary>
    /// <param name="pKey">Catalog key.</param>
    /// <param name="pLocal">True = the local overlay file.</param>
    /// <returns>False when the key is absent from that file.</returns>
    /// <exception cref="ESettingsError">Unknown key or key refused for that file.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Settings.RunSettingsVerb (DRagLint.CLI.Settings.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.CheckEditable, DRagLint.Project.Settings.TProjectSettings.FindDef, DRagLint.Project.Settings.TProjectSettings.HoldRoot, DRagLint.Project.Settings.TProjectSettings.RemovePath, DRagLint.Project.Settings.TProjectSettings.RootFor, DRagLint.Project.Settings.TProjectSettings.WriteRoot, System.SysUtils.Exception.CreateFmt, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: RemovePath(RootFor(pLocal), pKey.Split(['.']), 0)</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.FindDef"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.HoldRoot"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.RemovePath"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.RootFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Unset(const pKey: string; pLocal: Boolean): Boolean;
    /// <summary>The effective value of a bool key.</summary>
    /// <param name="pKey">Catalog key.</param>
    /// <returns>True only when the effective JSON is `true`.</returns>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->via DRagLint.Project.Settings.TProjectSettings.Get: unknown setting: %s (see: drag-lint settings list)</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.Get</para>
    /// <para>Returns: Get(pKey).ValueJson = 'true'</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Get"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsString"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CheckEditable"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.CollectUnknown"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AsBool(const pKey: string): Boolean;
    /// <summary>The effective value of a string or path key.</summary>
    /// <param name="pKey">Catalog key.</param>
    /// <returns>The unquoted string; '' when the effective value is not a JSON string.</returns>
    /// <exception cref="ESettingsError"><!-- drag-lint:auto exc -->via DRagLint.Project.Settings.TProjectSettings.Get: unknown setting: %s (see: drag-lint settings list)</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Support.LoadLintConfig (DRagLint.CLI.Support.pas), DRagLint.Lint.Config.TLintConfig.LoadForIde (DRagLint.Lint.Config.pas)</para>
    /// <para>Calls: DRagLint.Project.Settings.TProjectSettings.Get, System.JSON.TJSONString.Value, System.JSON.TJSONValue.ParseJSONValue/3, TJSONString</para>
    /// <para>Returns: ''; TJSONString(V).Value</para>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Get"/>
    /// <seealso cref="System.JSON.TJSONString.Value"/>
    /// <seealso cref="System.JSON.TJSONValue.ParseJSONValue"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.AsBool"/>
    /// <seealso cref="DRagLint.Project.Settings.TProjectSettings.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AsString(const pKey: string): string;
    /// <summary>The anchor folder this instance was created for.</summary>
    property Anchor: string read FAnchor;
    /// <summary>Full path of drag-lint-project.json (it need not exist).</summary>
    property ProjectFile: string read FProjectFile;
    /// <summary>Full path of drag-lint-project.local.json (it need not exist).</summary>
    property LocalFile: string read FLocalFile;
    /// <summary>True after a SetValue created the local file on this instance.</summary>
    property LocalFileCreated: Boolean read FLocalFileCreated;
  end;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.StrUtils
  , System.Math
  , System.IOUtils
  , DRagLint.Core.DirWalk
  , DRagLint.Core.JsonFile
  , DRagLint.Core.Model // dl:unit DRagLint.Core.Model accepted -- DRAG_HOME_DIR is the name of the project anchor folder (_D-RAG) that holds drag-lint-project.json; one definition keeps this path in step with the anchor lookup everywhere else
  , DRagLint.Project.OwnRoots
  ;

const
  PROJECT_FILE_NAME = 'drag-lint-project.json';
  LOCAL_FILE_NAME   = 'drag-lint-project.local.json';
  INDENT_WIDTH      = 2;
  CHAR_MIN_PRINT    = 32;
  CHAR_MAX_PRINT    = 126;
  CRLF              = #13#10;

  BDE_POLICY_KEY = 'fieldrepo.bde';
  BDE_POLICY_VALUES: array[0..2] of string = ('full', 'readonly', 'none');

  SETTING_CATALOG: array[0..13] of TSettingDef = (
    (Key: 'ownRoots'; Description: 'Folders whose files count as this project''s own code (project folder when unset)';
     Flag: ''; DefaultJson: '[]'; Kind: skPathList; LocalAllowed: False; Settable: True),
    (Key: 'excludeRoots'; Description: 'Folders inside the project that are vendored code, not linted as your own';
     Flag: ''; DefaultJson: '[]'; Kind: skPathList; LocalAllowed: False; Settable: True),
    (Key: 'reportsDir'; Description: 'Snapshot/report folder (anchor\drag-lint-reports when unset)';
     Flag: ''; DefaultJson: '""'; Kind: skPath; LocalAllowed: False; Settable: True),
    (Key: 'fieldRepository'; Description: 'Field repository database path for the repo verbs';
     Flag: '--repo'; DefaultJson: '""'; Kind: skPath; LocalAllowed: False; Settable: True),
    (Key: 'backupDir'; Description: 'Folder of the database backups (repo backup --connection); beside the database when unset';
     Flag: '--backup-dir'; DefaultJson: '""'; Kind: skPath; LocalAllowed: False; Settable: True),
    (Key: 'popupForms'; Description: 'Forms opened as popups: [{"form","note"}]; edit the file by hand';
     Flag: ''; DefaultJson: '[]'; Kind: skObjectList; LocalAllowed: False; Settable: False),
    (Key: 'checkInit'; Description: 'check-init callee answers (reads/sets); edit the file by hand';
     Flag: ''; DefaultJson: '{}'; Kind: skObject; LocalAllowed: False; Settable: False),
    (Key: 'lint.config'; Description: 'Lint config file for this project (relative to the project folder)';
     Flag: '--config'; DefaultJson: '""'; Kind: skPath; LocalAllowed: True; Settable: True),
    (Key: 'lint.profile'; Description: 'Named lint profile applied when --profile is not given';
     Flag: '--profile'; DefaultJson: '""'; Kind: skString; LocalAllowed: True; Settable: True),
    (Key: 'taint.envSource'; Description: 'false = GetEnvironmentVariable is not a taint source in this project';
     Flag: ''; DefaultJson: 'true'; Kind: skBool; LocalAllowed: True; Settable: True),
    (Key: BDE_POLICY_KEY; Description: 'repo write-dfm on BDE datasets: full, readonly or none (no BDE in this project)';
     Flag: ''; DefaultJson: '"full"'; Kind: skString; LocalAllowed: False; Settable: True),
    (Key: CODE_PAGE_KEY; Description: 'Code page of the ANSI source files: a number such as 1251, or system (the page of this PC)';
     Flag: '--codepage'; DefaultJson: '""'; Kind: skString; LocalAllowed: False; Settable: True),
    (Key: CODE_PAGE_FILES_KEY; Description: 'Files with a code page of their own: {"old\\*.pas": 866}; edit the file by hand';
     Flag: ''; DefaultJson: '{}'; Kind: skObject; LocalAllowed: False; Settable: False),
    { v162 LOOKUP-RES: read by DRagLint.FieldRepo.LookupTier (keys tier, local.component, local.module, layer.impl,
      layer.tables, layer.tables_exclude, safe_members, unsafe_members, load_commands, loaders) }
    (Key: 'fieldrepo.lookup'; Description: 'Lookup sources: {"tier": 1|2|3, "local", "layer", "loaders", ...}; edit the file by hand';
     Flag: ''; DefaultJson: '{}'; Kind: skObject; LocalAllowed: False; Settable: False)
  );

  EMPTY_OWNROOTS_MSG = 'ownRoots: an empty list would make the project own nothing and report a clean project; unset it instead';

function IsScalar(pV: TJSONValue): Boolean;
begin
  Result:= not ((pV is TJSONObject) or (pV is TJSONArray));
end;

procedure CheckPlainText(const pKey, pText: string);
var
  C: Char;
begin
  for C in pText do
    if (Ord(C) < CHAR_MIN_PRINT) or (Ord(C) > CHAR_MAX_PRINT) then
      raise ESettingsError.CreateFmt('%s: the value must be plain 7-bit ASCII text', [pKey]);
end;

{ TProjectSettings }

class function TProjectSettings.Catalog: TArray<TSettingDef>;
var
  I: Integer;
begin
  SetLength(Result, Length(SETTING_CATALOG));
  for I:= 0 to High(SETTING_CATALOG) do Result[I]:= SETTING_CATALOG[I];
end;

class function TProjectSettings.FindDef(const pKey: string; out pDef: TSettingDef): Boolean;
begin
  Result:= False;
  pDef:= Default(TSettingDef);
  for var Item in SETTING_CATALOG do
    if Item.Key = pKey then
    begin
      pDef:= Item;
      Exit(True);
    end;
end;

class function TProjectSettings.WalkUp(const pStart: string): string;
var
  Dir: string;
begin
  Result:= '';
  if pStart = '' then Exit;
  Dir:= ExpandFileName(StringReplace(pStart, '/', '\', [rfReplaceAll]));
  if not TDirectory.Exists(Dir) then Dir:= ExtractFileDir(Dir);
  while Dir <> '' do
  begin
    if TDirectory.Exists(TPath.Combine(Dir, DRAG_HOME_DIR)) then Exit(ExcludeTrailingPathDelimiter(Dir));
    { 2.4 LINTCFGCWD24: ExtractFileDir('C:') is 'C:', and 'C:' + '_D-RAG' is the CWD's folder -- stop at the root }
    Dir:= ParentDirOrEmpty(Dir);
  end;
end;

class function TProjectSettings.ResolveAnchor(const pProject, pInFile, pDb, pCwd: string): string;
var
  Full: string;
begin
  Result:= '';
  if pProject <> '' then
  begin
    Full:= ExpandFileName(StringReplace(pProject, '/', '\', [rfReplaceAll]));
    Result:= if TDirectory.Exists(Full) then ExcludeTrailingPathDelimiter(Full) else ExtractFileDir(Full);
    if TDirectory.Exists(Result) then Exit;
    Result:= '';
  end;
  Result:= WalkUp(pInFile);
  if Result <> '' then Exit;
  Result:= AnchorDirForDb(pDb);
  if Result <> '' then Exit;
  Result:= WalkUp(pCwd);
end;

class function TProjectSettings.LoadProblem(const pInFile: string): string;
begin
  Result:= '';
  var LAnchor: string:= ResolveAnchor('', pInFile, '', '');
  if LAnchor = '' then Exit;
  try
    TProjectSettings.Create(LAnchor).Free;
  except
    on E: ESettingsError do Result:= E.Message;
  end;
end;

class function TProjectSettings.FindPair(pObj: TJSONObject; const pName: string): TJSONPair;
var
  I: Integer;
begin
  Result:= nil;
  for I:= 0 to pObj.Count - 1 do
    if pObj.Pairs[I].JsonString.Value = pName then Exit(pObj.Pairs[I]);
end;

class function TProjectSettings.FindNode(pRoot: TJSONObject; const pKey: string): TJSONValue;
var
  Segs: TArray<string>;
  Cur : TJSONValue;
  P   : TJSONPair;
  S   : string;
begin
  Result:= nil;
  Segs:= pKey.Split(['.']);
  Cur:= pRoot;
  for S in Segs do
  begin
    if Cur is not TJSONObject then Exit;
    P:= FindPair(TJSONObject(Cur), S);
    if P = nil then Exit;
    Cur:= P.JsonValue;
  end;
  Result:= Cur;
end;

class procedure TProjectSettings.WriteJson(pV: TJSONValue; pIndent: Integer; pSb: TStringBuilder);
var
  Compact, OneLine: Boolean;
  I, ChildIndent: Integer;
  Arr: TJSONArray;
  Obj: TJSONObject;
begin
  Compact:= pIndent < 0;
  ChildIndent:= pIndent + 1;
  if Compact then ChildIndent:= -1;
  if pV is TJSONObject then
  begin
    Obj:= TJSONObject(pV);
    if Obj.Count = 0 then
    begin
      pSb.Append('{}');
      Exit;
    end;
    pSb.Append('{');
    if not Compact then pSb.Append(CRLF);
    for I:= 0 to Obj.Count - 1 do
    begin
      if not Compact then pSb.Append(' ', (pIndent + 1) * INDENT_WIDTH);
      pSb.Append('"').Append(DRagLint.Core.Model.JsonEscape(Obj.Pairs[I].JsonString.Value, {AAsciiOnly=}True)).Append('":');
      if not Compact then pSb.Append(' ');
      WriteJson(Obj.Pairs[I].JsonValue, ChildIndent, pSb);
      if I < Obj.Count - 1 then pSb.Append(',');
      if not Compact then pSb.Append(CRLF);
    end;
    if not Compact then pSb.Append(' ', pIndent * INDENT_WIDTH);
    pSb.Append('}');
  end
  else if pV is TJSONArray then
  begin
    Arr:= TJSONArray(pV);
    OneLine:= Compact;
    if not OneLine then
    begin
      OneLine:= True;
      for I:= 0 to Arr.Count - 1 do
        if not IsScalar(Arr[I]) then OneLine:= False;
    end;
    if Arr.Count = 0 then
    begin
      pSb.Append('[]');
      Exit;
    end;
    pSb.Append('[');
    if not OneLine then pSb.Append(CRLF);
    for I:= 0 to Arr.Count - 1 do
    begin
      if not OneLine then pSb.Append(' ', (pIndent + 1) * INDENT_WIDTH);
      WriteJson(Arr[I], ChildIndent, pSb);
      if I < Arr.Count - 1 then pSb.Append(IfThen(OneLine and not Compact, ', ', ','));
      if not OneLine then pSb.Append(CRLF);
    end;
    if not OneLine then pSb.Append(' ', pIndent * INDENT_WIDTH);
    pSb.Append(']');
  end
  else if pV is TJSONNumber then pSb.Append(TJSONNumber(pV).ToString)
  else if pV is TJSONString then pSb.Append('"').Append(DRagLint.Core.Model.JsonEscape(TJSONString(pV).Value, {AAsciiOnly=}True)).Append('"')
  else if pV is TJSONBool then pSb.Append(IfThen(TJSONBool(pV).AsBoolean, 'true', 'false'))
  else pSb.Append('null');
end;

class function TProjectSettings.ToCompact(pV: TJSONValue): string;
var
  Sb: TStringBuilder;
begin
  Sb:= TStringBuilder.Create;
  try
    WriteJson(pV, -1, Sb);
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

class function TProjectSettings.ParseRoot(const pFile: string): TJSONObject;
var
  V: TJSONValue;
  Text: string;
begin
  if not ReadSettled(pFile, TSourceFile.ReadSettings, Text) then Exit(TJSONObject.Create);
  V:= TJSONObject.ParseJSONValue(Text);
  if V is not TJSONObject then
  begin
    V.Free;
    raise ESettingsError.CreateFmt('%s: not a JSON object', [pFile]);
  end;
  Result:= TJSONObject(V);
end;

constructor TProjectSettings.Create(const pAnchor: string);
begin
  inherited Create;
  FAnchor:= ExcludeTrailingPathDelimiter(ExpandFileName(pAnchor));
  FProjectFile:= TPath.Combine(TPath.Combine(FAnchor, DRAG_HOME_DIR), PROJECT_FILE_NAME);
  FLocalFile:= TPath.Combine(TPath.Combine(FAnchor, DRAG_HOME_DIR), LOCAL_FILE_NAME);
  FProjRoot:= ParseRoot(FProjectFile);
  FLocalRoot:= ParseRoot(FLocalFile);
end;

destructor TProjectSettings.Destroy;
begin
  FProjRoot.Free;
  FLocalRoot.Free;
  inherited;
end;

function TProjectSettings.RootFor(pLocal: Boolean): TJSONObject;
begin
  Result:= if pLocal then FLocalRoot else FProjRoot;
end;

function TProjectSettings.FileFor(pLocal: Boolean): string;
begin
  Result:= if pLocal then FLocalFile else FProjectFile;
end;

function TProjectSettings.Get(const pKey: string): TSettingValue;
var
  Node: TJSONValue;
begin
  if not FindDef(pKey, Result.Def) then
    raise ESettingsError.CreateFmt('unknown setting: %s (see: drag-lint settings list)', [pKey]);
  Result.Source:= ssDefault;
  Result.ValueJson:= Result.Def.DefaultJson;
  Node:= nil;
  if Result.Def.LocalAllowed then Node:= FindNode(FLocalRoot, pKey);
  if Node <> nil then Result.Source:= ssLocal
  else
  begin
    Node:= FindNode(FProjRoot, pKey);
    if Node <> nil then Result.Source:= ssProject;
  end;
  if Node <> nil then Result.ValueJson:= ToCompact(Node);
end;

function TProjectSettings.List: TArray<TSettingValue>;
var
  I: Integer;
begin
  SetLength(Result, Length(SETTING_CATALOG));
  for I:= 0 to High(SETTING_CATALOG) do Result[I]:= Get(SETTING_CATALOG[I].Key);
end;

procedure TProjectSettings.CollectUnknown(pRoot: TJSONObject; const pTag: string; pLocal: Boolean; var pOut: TArray<string>);
var
  I, J: Integer;
  Name, Full: string;
  Def: TSettingDef;
  Prefix: Boolean;
  Sub: TJSONObject;
begin
  for I:= 0 to pRoot.Count - 1 do
  begin
    Name:= pRoot.Pairs[I].JsonString.Value;
    if Name = '_comment' then Continue;
    if FindDef(Name, Def) then
    begin
      if pLocal and not Def.LocalAllowed then pOut:= pOut + [pTag + ':' + Name];
      Continue;
    end;
    Prefix:= False;
    for J:= 0 to High(SETTING_CATALOG) do
      if SETTING_CATALOG[J].Key.StartsWith(Name + '.') then Prefix:= True;
    if not Prefix then
    begin
      pOut:= pOut + [pTag + ':' + Name];
      Continue;
    end;
    if pRoot.Pairs[I].JsonValue is not TJSONObject then
    begin
      pOut:= pOut + [pTag + ':' + Name];
      Continue;
    end;
    Sub:= TJSONObject(pRoot.Pairs[I].JsonValue);
    for J:= 0 to Sub.Count - 1 do
    begin
      Full:= Name + '.' + Sub.Pairs[J].JsonString.Value;
      if not FindDef(Full, Def) then pOut:= pOut + [pTag + ':' + Full]
      else if pLocal and not Def.LocalAllowed then pOut:= pOut + [pTag + ':' + Full];
    end;
  end;
end;

function TProjectSettings.UnknownKeys: TArray<string>;
begin
  Result:= nil;
  CollectUnknown(FProjRoot, 'project', False, Result);
  CollectUnknown(FLocalRoot, 'local', True, Result);
end;

class function TProjectSettings.ParsePathList(const pKey, pText: string): TJSONArray;
var
  Src   : TJSONArray;
  Parsed: TJSONValue;
  Parts : TArray<string>;
  S     : string;
begin
  Result:= TJSONArray.Create;
  try
    if pText.TrimLeft.StartsWith('[') then
    begin
      Parsed:= TJSONObject.ParseJSONValue(pText);
      try
        if Parsed is not TJSONArray then
          raise ESettingsError.CreateFmt('%s: expected a JSON array of strings', [pKey]);
        Src:= TJSONArray(Parsed);
        for var Item in Src do
        begin
          if (Item is not TJSONString) or (Item is TJSONNumber) then
            raise ESettingsError.CreateFmt('%s: expected a JSON array of strings', [pKey]);
          S:= Item.Value;
          CheckPlainText(pKey, S);
          Result.Add(S);
        end;
      finally
        Parsed.Free;
      end;
    end
    else
    begin
      Parts:= pText.Split([',']);
      for S in Parts do
        if Trim(S) <> '' then
        begin
          CheckPlainText(pKey, Trim(S));
          Result.Add(Trim(S));
        end;
    end;
    if (Result.Count = 0) and (pKey = 'ownRoots') then raise ESettingsError.Create(EMPTY_OWNROOTS_MSG);
  except
    Result.Free;
    raise;
  end;
end;
class function TProjectSettings.ParseValue(const pDef: TSettingDef; const pText: string): TJSONValue;
begin
  case pDef.Kind of
    skBool:
      begin
        if SameText(pText, 'true') then Exit(TJSONBool.Create(True));
        if SameText(pText, 'false') then Exit(TJSONBool.Create(False));
        raise ESettingsError.CreateFmt('%s: expected true or false, got ''%s''', [pDef.Key, pText]);
      end;
    skString, skPath:
      begin
        CheckPlainText(pDef.Key, pText);
        if (pDef.Key = BDE_POLICY_KEY) and not MatchText(pText, BDE_POLICY_VALUES) then
          raise ESettingsError.CreateFmt('%s: expected full, readonly or none, got ''%s''', [pDef.Key, pText]);
        if (pDef.Key = CODE_PAGE_KEY) and not SameText(pText, CODE_PAGE_SYSTEM) and not TSourcePage.IsAccepted(StrToIntDef(pText, 0)) then
          raise ESettingsError.CreateFmt('%s: expected the number of a code page such as 1251, or %s, got ''%s''', [pDef.Key, CODE_PAGE_SYSTEM, pText]);
        Exit(TJSONString.Create(pText));
      end;
    skPathList: Result:= ParsePathList(pDef.Key, pText);
  else
    raise ESettingsError.CreateFmt('%s: not settable from the command line', [pDef.Key]);
  end;
end;

class procedure TProjectSettings.PutNode(pRoot: TJSONObject; const pKey: string; pVal: TJSONValue);
var
  Segs: TArray<string>;
  Cur : TJSONObject;
  P   : TJSONPair;
  I   : Integer;
  Next: TJSONObject;
begin
  Segs:= pKey.Split(['.']);
  Cur:= pRoot;
  for I:= 0 to High(Segs) - 1 do
  begin
    P:= FindPair(Cur, Segs[I]);
    if P = nil then
    begin
      Next:= TJSONObject.Create;
      Cur.AddPair(Segs[I], Next);
      Cur:= Next;
    end
    else if P.JsonValue is TJSONObject then Cur:= TJSONObject(P.JsonValue)
    else raise ESettingsError.CreateFmt('%s: ''%s'' exists but is not an object', [pKey, Segs[I]]);
  end;
  P:= FindPair(Cur, Segs[High(Segs)]);
  if P = nil then Cur.AddPair(Segs[High(Segs)], pVal)
  else P.JsonValue:= pVal;
end;

class function TProjectSettings.RemovePath(pObj: TJSONObject; const pSegs: TArray<string>; pIdx: Integer): Boolean;
var
  P: TJSONPair;
  Child: TJSONObject;
begin
  Result:= False;
  if (pIdx < 0) or (pIdx > High(pSegs)) then Exit;
  P:= FindPair(pObj, pSegs[pIdx]);
  if P = nil then Exit;
  if pIdx = High(pSegs) then
  begin
    pObj.RemovePair(pSegs[pIdx]).Free;
    Exit(True);
  end;
  if P.JsonValue is not TJSONObject then Exit;
  Child:= TJSONObject(P.JsonValue);
  Result:= RemovePath(Child, pSegs, pIdx + 1);
  if Result and (Child.Count = 0) then pObj.RemovePair(pSegs[pIdx]).Free;
end;

procedure TProjectSettings.CheckEditable(const pDef: TSettingDef; pLocal: Boolean);
begin
  if not pDef.Settable then
    raise ESettingsError.CreateFmt('%s is not settable from the command line: edit %s', [pDef.Key, FProjectFile]);
  if pLocal and not pDef.LocalAllowed then
    raise ESettingsError.CreateFmt('%s cannot be set with --local in 1.53.0 (project file only)', [pDef.Key]);
end;

function TProjectSettings.HoldRoot(pLocal: Boolean): IInterface;
begin
  try
    Result:= LockForUpdate(FileFor(pLocal));
  except
    on E: EFileBusy do Exception.RaiseOuterException(ESettingsError.Create(E.Message));
  end;
  var Fresh: TJSONObject:= ParseRoot(FileFor(pLocal));
  if pLocal then
  begin
    FLocalRoot.Free;
    FLocalRoot:= Fresh;
  end
  else
  begin
    FProjRoot.Free;
    FProjRoot:= Fresh;
  end;
end;

procedure TProjectSettings.WriteRoot(pLocal: Boolean);
var
  Sb: TStringBuilder;
  Target: string;
  Existed: Boolean;
begin
  Target:= FileFor(pLocal);
  Existed:= TFile.Exists(Target);
  Sb:= TStringBuilder.Create;
  try
    WriteJson(RootFor(pLocal), 0, Sb);
    Sb.Append(CRLF);
    CreateFolderIfMissing(ExtractFileDir(Target));
    WriteFileAtomic(Target, TEncoding.ASCII.GetBytes(Sb.ToString));
  finally
    Sb.Free;
  end;
  if pLocal and not Existed then FLocalFileCreated:= True;
end;

function TProjectSettings.SetValue(const pKey, pText: string; pLocal: Boolean): Boolean;
var
  Def: TSettingDef;
  NewVal: TJSONValue;
  Cur: TJSONValue;
begin
  if not FindDef(pKey, Def) then
    raise ESettingsError.CreateFmt('unknown setting: %s (see: drag-lint settings list)', [pKey]);
  CheckEditable(Def, pLocal);
  NewVal:= ParseValue(Def, pText);
  var Held: IInterface:= nil;  // dl:ok write-only-local@7f8f -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  try
    Held:= HoldRoot(pLocal);
    Cur:= FindNode(RootFor(pLocal), pKey);
    if (Cur <> nil) and (ToCompact(Cur) = ToCompact(NewVal)) then Exit(False);
    PutNode(RootFor(pLocal), pKey, NewVal);
    NewVal:= nil;
  finally
    NewVal.Free;
  end;
  WriteRoot(pLocal);
  Result:= True;
end;

function TProjectSettings.Unset(const pKey: string; pLocal: Boolean): Boolean;
var
  Def: TSettingDef;
begin
  if not FindDef(pKey, Def) then
    raise ESettingsError.CreateFmt('unknown setting: %s (see: drag-lint settings list)', [pKey]);
  CheckEditable(Def, pLocal);
  var Held: IInterface:= HoldRoot(pLocal);  // dl:ok write-only-local@ed6c -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  Result:= RemovePath(RootFor(pLocal), pKey.Split(['.']), 0);
  if Result then WriteRoot(pLocal);
end;

function TProjectSettings.AsBool(const pKey: string): Boolean;
begin
  Result:= Get(pKey).ValueJson = 'true';
end;

function TProjectSettings.AsString(const pKey: string): string;
var
  V: TJSONValue;
begin
  Result:= '';
  V:= TJSONObject.ParseJSONValue(Get(pKey).ValueJson);
  try
    if (V is TJSONString) and (V is not TJSONNumber) then Result:= TJSONString(V).Value;
  finally
    V.Free;
  end;
end;

end.
