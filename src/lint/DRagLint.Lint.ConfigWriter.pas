unit DRagLint.Lint.ConfigWriter;

interface

uses
  System.SysUtils, System.Generics.Collections, System.JSON,
  System.IOUtils,
  DRagLint.Lint.Config;

type
  /// <summary>The two lists of rule ids of a lint settings file.</summary>
  TRuleLists = record
    /// <summary>Ids of the list "disabled".</summary>
    Disabled: TArray<string>;
    /// <summary>Ids of the list "enabled".</summary>
    Enabled: TArray<string>;
  end;

  /// <summary>Pure serializer and toggle helpers for TLintConfig. All methods
  /// are class methods (no instance state). Produces / consumes exactly the
  /// JSON shape that TLintConfig.Load reads.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadProfileList (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
  /// <para>Used in units: DragLint.Plugin.LintOptionsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintConfigWriter = record
  private
    /// <param name="AArr"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->TJSONArray -- Observed: TJSONArray.Create.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.RemoveId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ArrayToJsonArr(const AArr: TArray<string>): TJSONArray; static;
    /// <param name="AArr"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: SameText, Trim</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RemoveId(const AArr: TArray<string>; const AId: string): TArray<string>; static;
    /// <param name="AArr"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: SameText, Trim</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.RemoveId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ContainsId(const AArr: TArray<string>; const AId: string): Boolean; static;
    // builds the owned TJSONObject from ACfg (caller frees)
    /// <summary><!-- drag-lint:auto sum -->builds the owned TJSONObject from ACfg (caller
    /// frees)</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->const TLintConfig</param>
    /// <returns><!-- drag-lint:auto -->TJSONObject -- Observed: TJSONObject.Create.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToProfile (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.ToJson (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.AutoFixOffIds, DRagLint.Lint.Config.TLintConfig.DisabledIds, DRagLint.Lint.Config.TLintConfig.EnabledIds, DRagLint.Lint.Config.TLintConfig.SeverityPairs, DRagLint.Lint.Config.TLintConfig.ThresholdPairs, DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr</para>
    /// <para>Owns returned: new (caller owns)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.AutoFixOffIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.DisabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.EnabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SeverityPairs"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdPairs"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function BuildOwnedObject(const ACfg: TLintConfig): TJSONObject; static;
    // normalise CRLF, escape every non-ASCII char as \uXXXX, write ASCII bytes
    /// <summary><!-- drag-lint:auto sum -->normalise CRLF, escape every non-ASCII char as
    /// \uXXXX, write ASCII bytes</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AJson"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.RevertRuleOverride (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToFile (DRagLint.Lint.ConfigWriter.pas), DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToProfile (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: IntToHex, StringReplace</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure WriteAnsiCrlf(const APath, AJson: string); static;
  public
    /// <summary>Serialises ACfg to a pretty-printed JSON string matching the
    /// shape TLintConfig.Load reads. short_identifier_check is emitted as a
    /// JSON string "true"/"false".</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->const TLintConfig</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Root.Format(2).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToFile (DRagLint.Lint.ConfigWriter.pas)</para>
    /// <para>Calls: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ToJson(const ACfg: TLintConfig): string; static;

    /// <summary>Adds or removes AId from the disabled list. When ADisabled=True
    /// the id is added to disabled and removed from enabled. When False, the id
    /// is removed from disabled only.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->var TLintConfig</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ADisabled"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.DisabledIds, DRagLint.Lint.Config.TLintConfig.EnabledIds, DRagLint.Lint.Config.TLintConfig.SetDisabled, DRagLint.Lint.Config.TLintConfig.SetEnabled, DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId, DRagLint.Lint.ConfigWriter.TLintConfigWriter.RemoveId</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.DisabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.EnabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetEnabled"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetRuleDisabled(var ACfg: TLintConfig;
      const AId: string; ADisabled: Boolean); static;

    /// <summary>Adds or removes AId from the enabled list. When AEnabled=True
    /// the id is added to enabled and removed from disabled. When False, the id
    /// is removed from enabled only.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->var TLintConfig</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AEnabled"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.DisabledIds, DRagLint.Lint.Config.TLintConfig.EnabledIds, DRagLint.Lint.Config.TLintConfig.SetDisabled, DRagLint.Lint.Config.TLintConfig.SetEnabled, DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId, DRagLint.Lint.ConfigWriter.TLintConfigWriter.RemoveId</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.DisabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.EnabledIds"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetDisabled"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetEnabled"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetRuleEnabled(var ACfg: TLintConfig;
      const AId: string; AEnabled: Boolean); static;

    /// <summary>Sets the threshold value for AName, overwriting any prior value.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->var TLintConfig</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AValue"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.SetThresholdPair</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetThresholdPair"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetThreshold(var ACfg: TLintConfig;
      const AName: string; AValue: Integer); static;

    /// <summary>Sets the severity override for AId, overwriting any prior value.</summary>
    /// <param name="ACfg"><!-- drag-lint:auto type -->var TLintConfig</param>
    /// <param name="AId"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ASeverity"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.SetSeverityPair</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetSeverityPair"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure SetSeverity(var ACfg: TLintConfig;
      const AId, ASeverity: string); static;

    /// <summary>Returns TLintConfig.Load(APath, ''); yields defaults when the
    /// file is absent or APath is empty.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->TLintConfig -- Observed: TLintConfig.Load(APath,
    /// '').</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Load</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LoadOrDefault(const APath: string): TLintConfig; static;

    /// <summary>The text an editor shows for a rule parameter held outside the thresholds: a list is joined
    /// with ', '.</summary>
    /// <param name="ACfg">The loaded configuration.</param>
    /// <param name="AName">The catalogue parameter name, e.g. platform_divergent_allow; case-insensitive.</param>
    /// <param name="AText">The value as text when the result is True; '' otherwise.</param>
    /// <returns>False when this unit does not route the parameter: SetParamText would not store it either.</returns>
    class function TryParamText(const ACfg: TLintConfig; const AName: string; out AText: string): Boolean; static;

    /// <summary>Stores an editor's text into the configuration field its parameter lives in; the inverse of
    /// TryParamText.</summary>
    /// <param name="ACfg">The configuration to change; SaveToFile / SaveToProfile write it.</param>
    /// <param name="AName">The catalogue parameter name; case-insensitive.</param>
    /// <param name="AText">The new value; a list is split on commas, parts trimmed, empty parts dropped.</param>
    /// <returns>False when the parameter is not routed here or its text is refused (ParamTextError); ACfg is then unchanged.</returns>
    /// <remarks>param_prefix also puts a missing prefix first in the accepted list; an empty one empties it (rule off).
    /// exception_class: the catalogue default text is not stored while none is configured.</remarks>
    class function SetParamText(var ACfg: TLintConfig; const AName, AText: string): Boolean; static;

    /// <summary>Why SetParamText would refuse a text for a routed parameter.</summary>
    /// <param name="AName">The catalogue parameter name; case-insensitive.</param>
    /// <param name="AText">The text typed into the editor.</param>
    /// <returns>'' when the text is acceptable (or the parameter is not validated); otherwise a one-line message
    /// naming the parameter, for the options page to show before it writes anything.</returns>
    class function ParamTextError(const AName, AText: string): string; static;

    /// <summary>Writes ToJson to APath as strict 7-bit ASCII bytes, CRLF, no BOM.
    /// A non-ASCII character in any value is written as a JSON \uXXXX escape
    /// (one per UTF-16 unit), so it round-trips exactly instead of being
    /// truncated.</summary>
    /// <param name="APath">The drag-lint-lint.json to write; created when absent.</param>
    /// <param name="ACfg">The configuration whose writer-owned keys are written.</param>
    /// <remarks>
    /// Writer-owned top-level keys -- disabled, enabled, autofix (dropped: retired), autofix_off, severity,
    /// thresholds, naming, ifdef_allow, platform_divergent_allow -- come from ACfg and
    /// REPLACE what the file held; every other key (profiles, exclude_paths, ...) is
    /// preserved verbatim, and so is every member of "naming" that this writer does not know (saved presets), a severity
    /// that is no text and a threshold that is no whole number (2.8). The two allow lists are written only when non-empty, so an
    /// empty list removes the key. params.index-possibly-out-of-range.exception_class is merged into the file's own params object (other params kept). Pinned by DLTester area v169rulestail.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.ConfigWriter.TLintConfigWriter.ToJson, DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf, SameText, TJSONPair</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ToJson"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read; it is left as it is.</exception>
    class procedure SaveToFile(const APath: string; const ACfg: TLintConfig); overload; static;

    /// <summary>The rule ids of the lists "disabled" and "enabled" as they stand in the file.</summary>
    /// <param name="APath">The settings file.</param>
    /// <returns>Two empty lists when the file is not there.</returns>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read.</exception>
    /// <exception cref="EFileNotJson">The file holds no JSON object.</exception>
    class function ReadRuleLists(const APath: string): TRuleLists; static;

    /// <summary>SaveToFile for a caller that read the lists some time ago: what another program switched on or off since then stays.</summary>
    /// <param name="APath">The settings file.</param>
    /// <param name="ACfg">The configuration to write.</param>
    /// <param name="ASeen">The lists of the file when the caller began (ReadRuleLists).</param>
    /// <remarks>Only the ids that ACfg adds to or takes out of ASeen are changed in the lists of the file; a rule that both
    /// changed gets the value of ACfg. All other values are written as SaveToFile does.</remarks>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read; it is left as it is.</exception>
    class procedure SaveToFile(const APath: string; const ACfg: TLintConfig; const ASeen: TRuleLists); overload; static;

    /// <summary>Removes one rule's entry from the file's "rule_overrides" block.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ARuleId"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf, SameText</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function RevertRuleOverride(const APath, ARuleId: string): Boolean; static;

    /// <summary>Returns the names of all profiles defined under the "profiles"
    /// key in APath. Returns nil when the file is absent, unparseable, or has
    /// no "profiles" object.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadProfileList (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.LoadOrDefault"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.RemoveId"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ListProfileNames(const APath: string): TArray<string>; static;

    /// <summary>Writes ACfg as a named profile under the "profiles" key in
    /// APath, preserving the base config and all other profiles. Creates the
    /// file (or the "profiles" object) if absent. In an existing profile
    /// with the same name it replaces what SaveToFile replaces in the base settings and keeps the rest (2.8).</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ACfg"><!-- drag-lint:auto type -->const TLintConfig</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject, DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.BuildOwnedObject"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.WriteAnsiCrlf"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ArrayToJsonArr"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ContainsId"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read; it is left as it is.</exception>
    class procedure SaveToProfile(const APath, AName: string;
      const ACfg: TLintConfig); static;
    /// <summary>Makes AName the profile every lint run of the project uses (the top-level "profile" key).</summary>
    /// <param name="APath">The drag-lint-lint.json; it is made when absent.</param>
    /// <param name="AName">A profile of this file or a built-in one; '' removes the key.</param>
    /// <remarks>Every other key stays. --profile and the project setting lint.profile still win over the key.</remarks>
    /// <exception cref="ESettingsUnreadable">The file exists and cannot be read; it is left as it is.</exception>
    class procedure SetActiveProfile(const APath, AName: string); static;
  end;

implementation

uses
  DRagLint.Core.DelphiName,
  System.StrUtils,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile;

const
  { The rule parameters SetParamText routes. Both allow lists are top-level keys, the other two sit in "naming". }
  PARAM_IFDEF_ALLOW = 'ifdef_allow';
  PARAM_PLATFORM_DIVERGENT_ALLOW = 'platform_divergent_allow';
  PARAM_EXEMPT_NAMES = 'param_exempt';
  PARAM_HUNGARIAN = 'param_hungarian';
  PARAM_PREFIX = 'param_prefix';
  PARAM_PREFIXES = 'param_prefixes';
  PARAM_EXCEPTION_CLASS = 'exception_class';
  KEY_PARAMS = 'params';
  KEY_DISABLED = 'disabled';
  KEY_ENABLED = 'enabled';
  KEY_INDEX_RULE = 'index-possibly-out-of-range';
  { The class the index-possibly-out-of-range fix raises when none is configured (the catalogue default). }
  DEFAULT_EXCEPTION_CLASS = 'EArgumentOutOfRangeException';
  LIST_JOINER = ', ';

/// <summary>A comma-separated text as a list: parts trimmed, empty parts dropped.</summary>
function SplitList(const AText: string): TArray<string>;
begin
  Result:= nil;
  for var Part: string in AText.Split([',']) do
    if Trim(Part) <> '' then Result:= Result + [Trim(Part)];
end;

/// <summary>A "params" object whose index-possibly-out-of-range.exception_class is AClass; every other key of AExisting
/// is kept. An empty AClass removes the key (and the objects it leaves empty).</summary>
/// <param name="AExisting">The params object read from the file, or nil; not changed, not owned.</param>
/// <param name="AClass">The class name to store, or '' to remove it.</param>
/// <returns>A new object the caller owns (an existing params that is not an object is returned as a clone).</returns>
function ParamsWithExceptionClass(const AExisting: TJSONValue; const AClass: string): TJSONValue;
var
  Params, Index: TJSONObject;
begin
  if AExisting is TJSONObject then Params:= AExisting.Clone as TJSONObject
  else if AExisting <> nil then Exit(AExisting.Clone as TJSONValue)
  else Params:= TJSONObject.Create;
  Result:= Params;
  Index:= if Params.GetValue(KEY_INDEX_RULE) is TJSONObject then Params.GetValue(KEY_INDEX_RULE) as TJSONObject else nil;
  if Index = nil then
  begin
    if AClass = '' then Exit;
    Params.RemovePair(KEY_INDEX_RULE).Free;
    Index:= TJSONObject.Create;
    Params.AddPair(KEY_INDEX_RULE, Index);
  end;
  Index.RemovePair(PARAM_EXCEPTION_CLASS).Free;
  if AClass <> '' then Index.AddPair(PARAM_EXCEPTION_CLASS, AClass)
  else if Index.Count = 0 then Params.RemovePair(KEY_INDEX_RULE).Free;
end;

{ The object pParams.<rule>, made when it is not there. }
function RuleObject(const pParams: TJSONObject; const pRuleId: string): TJSONObject;
begin
  if pParams.GetValue(pRuleId) is TJSONObject then Exit(TJSONObject(pParams.GetValue(pRuleId)));
  pParams.RemovePair(pRuleId).Free;
  Result:= TJSONObject.Create;
  pParams.AddPair(pRuleId, Result);
end;

{ The "params" object of a config: pExisting with the exception class and the VALUE_PARAMS that pConfig sets; every other key stays.
  The caller owns it. }
function ParamsOfConfig(const pExisting: TJSONValue; const pConfig: TLintConfig): TJSONValue;
begin
  Result:= ParamsWithExceptionClass(pExisting, pConfig.IndexGuardExceptionClass);
  if Result is not TJSONObject then Exit;
  for var Known: TValueParam in VALUE_PARAMS do
  begin
    var Value: string:= pConfig.RuleParam(Known.RuleId, Known.Name, '');
    if Value = '' then Continue;
    var Rule: TJSONObject:= RuleObject(TJSONObject(Result), Known.RuleId);
    var Held: TJSONValue:= Rule.GetValue(Known.Name);
    if (Held <> nil) and SameText(Held.Value, Value) then Continue;
    Rule.RemovePair(Known.Name).Free;
    if MatchText(Value, ['true', 'false']) then Rule.AddPair(Known.Name, TJSONBool.Create(SameText(Value, 'true')))
    else Rule.AddPair(Known.Name, Value);
  end;
end;

{ The parameter with fixed values of this name; False for any other name. }
function FindValueParam(const pName: string; out pParam: TValueParam): Boolean;
begin
  Result:= False;
  for var Known: TValueParam in VALUE_PARAMS do
    if SameText(Known.Name, pName) then
    begin
      pParam:= Known;
      Exit(True);
    end;
end;

/// <summary>param_prefix: the preferred prefix, which must also be accepted. Unchanged text changes nothing; an empty
/// one disables param-name-prefix (empty accepted list); otherwise a prefix missing from the list goes first.</summary>
procedure SetPreferredPrefix(var ACfg: TLintConfig; const APrefix: string);
begin
  if APrefix = ACfg.Naming.ParamPrefix then Exit;
  ACfg.Naming.ParamPrefix:= APrefix;
  if APrefix = '' then ACfg.Naming.ParamPrefixes:= nil
  else if not TArray.Contains<string>(ACfg.Naming.ParamPrefixes, APrefix) then
    ACfg.Naming.ParamPrefixes:= [APrefix] + ACfg.Naming.ParamPrefixes;
end;

class function TLintConfigWriter.ArrayToJsonArr(
  const AArr: TArray<string>): TJSONArray;
var
  S: string;
begin
  Result:= TJSONArray.Create;
  for S in AArr do
    Result.Add(S);
end;

class function TLintConfigWriter.RemoveId(const AArr: TArray<string>;
  const AId: string): TArray<string>;
var
  S: string;
begin
  Result:= nil;
  for S in AArr do
    if not SameText(Trim(S), AId) then
      Result:= Result + [S];
end;

class function TLintConfigWriter.ContainsId(const AArr: TArray<string>;
  const AId: string): Boolean;
var
  S: string;
begin
  for S in AArr do
    if SameText(Trim(S), AId) then Exit(True);
  Result:= False;
end;

class function TLintConfigWriter.BuildOwnedObject(
  const ACfg: TLintConfig): TJSONObject;
var
  SevObj, ThrObj, NamObj, TypePfxObj: TJSONObject;
  P  : TPair<string,string>;
  PI : TPair<string,Integer>;
  N  : TNamingConfig;
  S  : string;
begin
  Result:= TJSONObject.Create;
  // disabled / enabled arrays
  Result.AddPair(KEY_DISABLED, ArrayToJsonArr(ACfg.DisabledIds));
  Result.AddPair(KEY_ENABLED,  ArrayToJsonArr(ACfg.EnabledIds));
  // "autofix" is retired (1.37.0, read and ignored): only the brake is written.
  Result.AddPair('autofix_off', ArrayToJsonArr(ACfg.AutoFixOffIds));

  // severity object
  SevObj:= TJSONObject.Create;
  for P in ACfg.SeverityPairs do
    SevObj.AddPair(P.Key, P.Value);
  Result.AddPair('severity', SevObj);

  // thresholds object
  ThrObj:= TJSONObject.Create;
  for PI in ACfg.ThresholdPairs do
    ThrObj.AddPair(PI.Key, TJSONNumber.Create(PI.Value));
  Result.AddPair('thresholds', ThrObj);

  // naming block
  N:= ACfg.Naming;
  NamObj:= TJSONObject.Create;

  TypePfxObj:= TJSONObject.Create;
  TypePfxObj.AddPair('class',     N.ClassPrefix);
  TypePfxObj.AddPair('exception', N.ExceptionPrefix);
  TypePfxObj.AddPair('interface', N.InterfacePrefix);
  TypePfxObj.AddPair('pointer',   N.PointerPrefix);
  NamObj.AddPair('type_prefix', TypePfxObj);

  NamObj.AddPair('field_prefix', N.FieldPrefix);
  NamObj.AddPair('param_prefix', N.ParamPrefix);
  NamObj.AddPair('method_case',  N.MethodCase);
  NamObj.AddPair('local_case',   N.LocalCase);
  NamObj.AddPair('const_case',   ArrayToJsonArr(N.ConstCase));
  NamObj.AddPair('keyword_case', N.KeywordCase);
  NamObj.AddPair('min_identifier_len', TJSONNumber.Create(N.MinIdentifierLen));

  // short_identifier_check is a JSON string "true"/"false", not a bool
  S:= if N.ShortIdentifierCheck then 'true' else 'false';
  NamObj.AddPair('short_identifier_check', TJSONString.Create(S));

  NamObj.AddPair('hungarian_prefixes', ArrayToJsonArr(N.HungarianPrefixes));
  NamObj.AddPair('param_prefixes', ArrayToJsonArr(N.ParamPrefixes));
  NamObj.AddPair('param_exempt', ArrayToJsonArr(N.ParamExempt));
  NamObj.AddPair('param_hungarian', N.ParamHungarian);

  Result.AddPair('naming', NamObj);

  { ifdef_allow (ifdef-undefined-symbol's list param). Written only when
    non-empty, and OWNED (see SaveToFile): an empty list therefore REMOVES the
    key, so clearing the field in the options frame actually clears it instead
    of the preserved on-disk value resurrecting. }
  if Length(ACfg.IfdefAllow) > 0 then
    Result.AddPair('ifdef_allow', ArrayToJsonArr(ACfg.IfdefAllow));
  { platform_divergent_allow (platform-divergent-define): the same contract }
  if Length(ACfg.PlatformDivergentAllow) > 0 then
    Result.AddPair(PARAM_PLATFORM_DIVERGENT_ALLOW, ArrayToJsonArr(ACfg.PlatformDivergentAllow));
  { params: the exception class and the parameters with fixed values; SaveToFile merges them into an existing params object }
  var Params: TJSONValue:= ParamsOfConfig(nil, ACfg);
  if (Params as TJSONObject).Count > 0 then Result.AddPair(KEY_PARAMS, Params)
  else Params.Free;
end;

class procedure TLintConfigWriter.WriteAnsiCrlf(const APath, AJson: string);
{ ESCAPE, never truncate (L5). This used to store Ord(Ch) into a BYTE, so a
  character above #255 lost its high byte and #128..#255 went out as raw
  non-ASCII bytes -- silently, both a data change and a breach of the repo's
  7-bit ASCII rule. AJson is JSON, where a non-ASCII character can only occur
  inside a string literal, and there a \uXXXX escape per UTF-16 unit (a
  surrogate pair becomes two escapes, which is valid JSON) is exactly the same
  value. So escaping keeps the file ASCII AND loses nothing; refusing the save
  would lose the user's edit instead. }
const
  ASCII_LAST      = #127;
  UNIT_HEX_DIGITS = 4; // one UTF-16 unit = four hex digits in a \uXXXX escape
var
  Normalized: string;
  Escaped   : TStringBuilder;
  Ch        : Char;
begin
  // normalise to CRLF
  Normalized:= StringReplace(AJson, #13#10, #10, [rfReplaceAll]);
  Normalized:= StringReplace(Normalized, #10, #13#10, [rfReplaceAll]);
  Escaped:= TStringBuilder.Create(Length(Normalized));
  try
    for Ch in Normalized do
      if Ch > ASCII_LAST then Escaped.Append('\u').Append(IntToHex(Ord(Ch), UNIT_HEX_DIGITS))
      else Escaped.Append(Ch);
    WriteFileAtomic(APath, TEncoding.ASCII.GetBytes(Escaped.ToString));
  finally
    Escaped.Free;
  end;
end;

class function TLintConfigWriter.ToJson(const ACfg: TLintConfig): string;
var
  Root: TJSONObject;
begin
  Root:= BuildOwnedObject(ACfg);
  try
    Result:= Root.Format(2);
  finally
    Root.Free;
  end;
end;

class procedure TLintConfigWriter.SetRuleDisabled(var ACfg: TLintConfig;
  const AId: string; ADisabled: Boolean);
var
  DisArr, EnArr: TArray<string>;
begin
  DisArr:= ACfg.DisabledIds;
  EnArr := ACfg.EnabledIds;
  if ADisabled then
  begin
    // add to disabled (if not already there)
    if not ContainsId(DisArr, AId) then
      DisArr:= DisArr + [AId];
    // remove from enabled to avoid contradiction
    EnArr:= RemoveId(EnArr, AId);
    ACfg.SetDisabled(DisArr);
    ACfg.SetEnabled(EnArr);
  end
  else
  begin
    // remove from disabled only
    DisArr:= RemoveId(DisArr, AId);
    ACfg.SetDisabled(DisArr);
  end;
end;

class procedure TLintConfigWriter.SetRuleEnabled(var ACfg: TLintConfig;
  const AId: string; AEnabled: Boolean);
var
  DisArr, EnArr: TArray<string>;
begin
  DisArr:= ACfg.DisabledIds;
  EnArr := ACfg.EnabledIds;
  if AEnabled then
  begin
    // add to enabled (if not already there)
    if not ContainsId(EnArr, AId) then
      EnArr:= EnArr + [AId];
    // remove from disabled to avoid contradiction
    DisArr:= RemoveId(DisArr, AId);
    ACfg.SetDisabled(DisArr);
    ACfg.SetEnabled(EnArr);
  end
  else
  begin
    // remove from enabled only
    EnArr:= RemoveId(EnArr, AId);
    ACfg.SetEnabled(EnArr);
  end;
end;

class procedure TLintConfigWriter.SetThreshold(var ACfg: TLintConfig;
  const AName: string; AValue: Integer);
begin
  ACfg.SetThresholdPair(AName, AValue);
end;

class procedure TLintConfigWriter.SetSeverity(var ACfg: TLintConfig;
  const AId, ASeverity: string);
begin
  ACfg.SetSeverityPair(AId, ASeverity);
end;

class function TLintConfigWriter.LoadOrDefault(const APath: string): TLintConfig;
begin
  Result:= TLintConfig.Load(APath, '');
end;

class function TLintConfigWriter.TryParamText(const ACfg: TLintConfig; const AName: string; out AText: string): Boolean;
begin
  Result:= True;
  var Known: TValueParam;
  if FindValueParam(AName, Known) then AText:= ACfg.RuleParam(Known.RuleId, Known.Name, Known.Preset)
  else if SameText(AName, PARAM_IFDEF_ALLOW) then AText:= string.Join(LIST_JOINER, ACfg.IfdefAllow)
  else if SameText(AName, PARAM_PLATFORM_DIVERGENT_ALLOW) then AText:= string.Join(LIST_JOINER, ACfg.PlatformDivergentAllow)
  else if SameText(AName, PARAM_EXEMPT_NAMES) then AText:= string.Join(LIST_JOINER, ACfg.Naming.ParamExempt)
  else if SameText(AName, PARAM_HUNGARIAN) then AText:= ACfg.Naming.ParamHungarian
  else if SameText(AName, PARAM_PREFIX) then AText:= ACfg.Naming.ParamPrefix
  else if SameText(AName, PARAM_PREFIXES) then AText:= string.Join(LIST_JOINER, ACfg.Naming.ParamPrefixes)
  else if SameText(AName, PARAM_EXCEPTION_CLASS) then AText:= ACfg.IndexGuardExceptionClass
  else
  begin
    AText:= '';
    Result:= False;
  end;
end;

class function TLintConfigWriter.SetParamText(var ACfg: TLintConfig; const AName, AText: string): Boolean;
begin
  Result:= True;
  var Known: TValueParam;
  if FindValueParam(AName, Known) then
  begin
    Result:= ParamTextError(AName, AText) = '';
    if Result then ACfg.SetRuleParam(Known.RuleId, Known.Name, LowerCase(Trim(AText)));
  end
  else if SameText(AName, PARAM_IFDEF_ALLOW) then ACfg.IfdefAllow:= SplitList(AText)
  else if SameText(AName, PARAM_PLATFORM_DIVERGENT_ALLOW) then ACfg.PlatformDivergentAllow:= SplitList(AText)
  else if SameText(AName, PARAM_EXEMPT_NAMES) then ACfg.Naming.ParamExempt:= SplitList(AText)
  else if SameText(AName, PARAM_HUNGARIAN) then ACfg.Naming.ParamHungarian:= LowerCase(Trim(AText))
  else if SameText(AName, PARAM_PREFIXES) then ACfg.Naming.ParamPrefixes:= SplitList(AText)
  else if SameText(AName, PARAM_PREFIX) then SetPreferredPrefix(ACfg, Trim(AText))
  else if SameText(AName, PARAM_EXCEPTION_CLASS) then
  begin
    var ClassName: string:= Trim(AText);
    Result:= ParamTextError(AName, AText) = '';
    { the catalogue default shown for "not configured" is not a setting }
    if Result and not ((ACfg.IndexGuardExceptionClass = '') and SameText(ClassName, DEFAULT_EXCEPTION_CLASS)) then
      ACfg.IndexGuardExceptionClass:= ClassName;
  end
  else Result:= False;
end;

class function TLintConfigWriter.ParamTextError(const AName, AText: string): string;
begin
  Result:= '';
  if SameText(AName, PARAM_EXCEPTION_CLASS) and (Trim(AText) <> '') and not HasNameForm(Trim(AText), True) then
    Result:= 'exception_class "' + Trim(AText) + '" is not a Pascal class name (index-possibly-out-of-range); nothing was saved.';
  var Known: TValueParam;
  if FindValueParam(AName, Known) and not MatchText(Trim(AText), Known.Values.Split([','])) then
    Result:= Format('%s "%s" is not one of %s (%s); nothing was saved.', [Known.Name, Trim(AText), Known.Values.Replace(',', ', '), Known.RuleId]);
end;

{ Members of the file's naming object that the writer does not write: saved presets, comments, newer keys. }
procedure KeepUnknownMembers(const pOld, pNew: TJSONValue);
begin
  if (pOld is not TJSONObject) or (pNew is not TJSONObject) then Exit;
  for var Pair: TJSONPair in TJSONObject(pOld) do
  begin
    var Written: TJSONValue:= TJSONObject(pNew).GetValue(Pair.JsonString.Value);
    if Written = nil then TJSONObject(pNew).AddPair(TJSONPair(Pair.Clone))
    else KeepUnknownMembers(Pair.JsonValue, Written); { type_prefix }
  end;
end;

{ A severity that is no text, a threshold that is no whole number: the config record cannot hold it, the file keeps it. }
procedure KeepUnreadValues(const pOld, pNew: TJSONValue; pNumbers: Boolean);
begin
  if (pOld is not TJSONObject) or (pNew is not TJSONObject) then Exit;
  var Number: Integer;
  for var Pair: TJSONPair in TJSONObject(pOld) do
  begin
    var Held: Boolean:= if pNumbers then TryStrToInt(Pair.JsonValue.Value, Number) else Pair.JsonValue is TJSONString;
    if Held then Continue;
    var Name: string:= Pair.JsonString.Value;
    if TJSONObject(pNew).GetValue(Name) = nil then Continue; { taken out by the caller }
    TJSONObject(pNew).RemovePair(Name).Free;
    TJSONObject(pNew).AddPair(TJSONPair(Pair.Clone));
  end;
end;

{ What goes into the file for one config: a copy of pOwned (from BuildOwnedObject) plus everything pExisting holds that the
  writer does not write. pExisting is the root of the file or one of its profiles, nil when there is none. The caller owns all
  three. }
function MergedConfig(const pExisting, pOwned: TJSONObject; const pConfig: TLintConfig): TJSONObject;
const
  KEY_NAMING     = 'naming';
  KEY_SEVERITY   = 'severity';
  KEY_THRESHOLDS = 'thresholds';
  OWNED_KEYS: array[0..8] of string = (KEY_DISABLED, KEY_ENABLED, 'autofix', 'autofix_off', KEY_SEVERITY, KEY_THRESHOLDS, KEY_NAMING,
    PARAM_IFDEF_ALLOW, PARAM_PLATFORM_DIVERGENT_ALLOW);
begin
  if pExisting = nil then Exit(TJSONObject(pOwned.Clone));
  Result:= TJSONObject.Create;
  for var Pair: TJSONPair in pExisting do
    if SameText(Pair.JsonString.Value, KEY_PARAMS) then
      Result.AddPair(KEY_PARAMS, ParamsOfConfig(Pair.JsonValue, pConfig))
    else if not MatchText(Pair.JsonString.Value, OWNED_KEYS) then
      Result.AddPair(TJSONPair(Pair.Clone)); { profiles, rule_overrides, exclude_paths .. }
  for var Pair: TJSONPair in pOwned do
    if Result.GetValue(Pair.JsonString.Value) = nil then Result.AddPair(TJSONPair(Pair.Clone));
  KeepUnknownMembers(pExisting.GetValue(KEY_NAMING), Result.GetValue(KEY_NAMING));
  KeepUnreadValues(pExisting.GetValue(KEY_SEVERITY), Result.GetValue(KEY_SEVERITY), False);
  KeepUnreadValues(pExisting.GetValue(KEY_THRESHOLDS), Result.GetValue(KEY_THRESHOLDS), True);
end;

{ The settings file as an object the caller owns; nil when it is not there. The caller holds LockForUpdate. Raises for a file that
  cannot be read (2.7 LOCK27) or holds no JSON object (2.9): neither is ever written over. }
function ExistingConfig(const pPath: string): TJSONObject;
begin
  var Text: string;
  Result:= if ReadSettled(pPath, TSourceFile.ReadSettings, Text) then ParseForUpdate(pPath, Text) else nil;
end;

function IdsOf(const pRoot: TJSONObject; const pKey: string): TArray<string>;
begin
  Result:= nil;
  if (pRoot = nil) or (pRoot.GetValue(pKey) is not TJSONArray) then Exit;
  for var Item: TJSONValue in TJSONArray(pRoot.GetValue(pKey)) do Result:= Result + [Item.Value];
end;

function RuleListsOf(const pRoot: TJSONObject): TRuleLists;
begin
  Result.Disabled:= IdsOf(pRoot, KEY_DISABLED);
  Result.Enabled := IdsOf(pRoot, KEY_ENABLED);
end;

{ pNow with the ids added that pMine has and pSeen has not, and without those that pSeen has and pMine has not. }
function MergedIds(const pNow, pSeen, pMine: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Id: string in pNow do
    if MatchText(Id, pMine) or not MatchText(Id, pSeen) then Result:= Result + [Id];
  for var Id: string in pMine do
    if not MatchText(Id, pSeen) and not MatchText(Id, Result) then Result:= Result + [Id];
end;

{ pIds without those of pTaken. }
function WithoutIds(const pIds, pTaken: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Id: string in pIds do
    if not MatchText(Id, pTaken) then Result:= Result + [Id];
end;

class function TLintConfigWriter.ReadRuleLists(const APath: string): TRuleLists;
begin
  var Root: TJSONObject:= ExistingConfig(APath);
  try
    Result:= RuleListsOf(Root);
  finally
    Root.Free;
  end;
end;

class procedure TLintConfigWriter.SaveToFile(const APath: string; const ACfg: TLintConfig; const ASeen: TRuleLists);
begin
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-27 TAILS300: scope guard -- releasing it at the end of the routine is its use
  var Now: TRuleLists:= ReadRuleLists(APath);
  var Mine: TRuleLists;
  Mine.Disabled:= ACfg.DisabledIds;
  Mine.Enabled := ACfg.EnabledIds;
  var Cfg: TLintConfig:= ACfg;
  { a rule that stands in one list by the caller's own change leaves the other one }
  Cfg.SetDisabled(WithoutIds(MergedIds(Now.Disabled, ASeen.Disabled, Mine.Disabled), WithoutIds(Mine.Enabled, ASeen.Enabled)));
  Cfg.SetEnabled(WithoutIds(MergedIds(Now.Enabled, ASeen.Enabled, Mine.Enabled), WithoutIds(Mine.Disabled, ASeen.Disabled)));
  SaveToFile(APath, Cfg);
end;

class procedure TLintConfigWriter.SaveToFile(const APath: string;
  const ACfg: TLintConfig);
begin
  var Merged: TJSONObject:= nil;
  var Owned: TJSONObject:= nil;
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  var Existing: TJSONObject:= ExistingConfig(APath);
  try
    Owned:= BuildOwnedObject(ACfg);
    Merged:= MergedConfig(Existing, Owned, ACfg);
    WriteAnsiCrlf(APath, Merged.Format(2));
  finally
    Merged.Free;
    Owned.Free;
    Existing.Free;
  end;
end;
class function TLintConfigWriter.RevertRuleOverride(const APath, ARuleId: string): Boolean;
const
  KEY_OVERRIDES = 'rule_overrides';
var
  Root     : TJSONObject;
  Overrides: TJSONObject;
  Removed  : TJSONPair;
begin
  Result:= False;
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  if not SettledFileExists(APath) then Exit;
  Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(APath)) as TJSONObject;
  if Root = nil then Exit;
  try
    if Root.GetValue(KEY_OVERRIDES) is not TJSONObject then Exit;
    Overrides:= Root.GetValue(KEY_OVERRIDES) as TJSONObject;
    Removed:= nil;
    for var Pair: TJSONPair in Overrides do
      if SameText(Pair.JsonString.Value, ARuleId) then Removed:= Pair;
    if Removed = nil then Exit;
    Overrides.RemovePair(Removed.JsonString.Value).Free;
    if Overrides.Count = 0 then Root.RemovePair(KEY_OVERRIDES).Free;
    WriteAnsiCrlf(APath, Root.Format(2));
    Result:= True;
  finally
    Root.Free;
  end;
end;

class function TLintConfigWriter.ListProfileNames(
  const APath: string): TArray<string>;
var
  Root, Profs: TJSONObject;
  RootVal: TJSONValue;
  Pair: TJSONPair;
begin
  Result:= nil;
  if not TFile.Exists(APath) then Exit;
  RootVal:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(APath));
  if (RootVal is not TJSONObject) then begin RootVal.Free;
  Exit; end;
  try
    Root:= RootVal as TJSONObject;
    if Root.GetValue('profiles') is TJSONObject then
    begin
      Profs:= Root.GetValue('profiles') as TJSONObject;
      for Pair in Profs do Result:= Result + [Pair.JsonString.Value];
    end;
  finally
    RootVal.Free;
  end;
end;

class procedure TLintConfigWriter.SaveToProfile(const APath, AName: string;
  const ACfg: TLintConfig);
var
  Root, Profs, Owned: TJSONObject;
  RemovedPair: TJSONPair;
begin
  { start from existing file, or a fresh object }
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  Root:= ExistingConfig(APath);
  if Root = nil then Root:= TJSONObject.Create;
  try
    { ensure a "profiles" object }
    if (Root.GetValue('profiles') is not TJSONObject) then
    begin
      RemovedPair:= Root.RemovePair('profiles');
      RemovedPair.Free;
      Profs:= TJSONObject.Create;
      Root.AddPair('profiles', Profs);
    end
    else
      Profs:= Root.GetValue('profiles') as TJSONObject;
    { set profiles.<AName> := owned config + what the old profile holds beside it (exclude_paths, disallowed ..) }
    RemovedPair:= Profs.RemovePair(AName);
    Owned:= BuildOwnedObject(ACfg);
    try
      var Old: TJSONObject:= if (RemovedPair <> nil) and (RemovedPair.JsonValue is TJSONObject) then TJSONObject(RemovedPair.JsonValue) else nil;
      Profs.AddPair(AName, MergedConfig(Old, Owned, ACfg));
    finally
      Owned.Free;
      RemovedPair.Free;
    end;
    WriteAnsiCrlf(APath, Root.Format(2));
  finally
    Root.Free;   { frees the whole tree incl. Profs + Owned }
  end;
end;

class procedure TLintConfigWriter.SetActiveProfile(const APath, AName: string);
begin
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- scope guard, as in SaveToFile: releasing it at the end of the routine is its use
  var Root: TJSONObject:= ExistingConfig(APath);
  if Root = nil then Root:= TJSONObject.Create;
  try
    Root.RemovePair(KEY_PROFILE).Free;
    if AName <> '' then Root.AddPair(KEY_PROFILE, AName);
    WriteAnsiCrlf(APath, Root.Format(2));
  finally
    Root.Free;
  end;
end;
end.
