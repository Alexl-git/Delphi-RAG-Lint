unit DRagLint.Preprocess.Profile;

// PP-Task-7: the define-profile resolver. Derives the active TDefineProfile
// (the set of defines the in-process preprocessor treats as "on") from either
// a RAD Studio .dproj project file (indexing a specific project/config) or the
// platform built-ins (library scans / no project). Consumed by the indexer
// (Task 9) to pick per-config defines so {$IFDEF} resolution matches the build.
//
// PlatformBuiltins ports the JS defaults (defaults.js DEFAULT_DEFINES,
// cli.js:38-43) extended per platform. All symbols are lowercased.
//
// ProfileFromDproj parses the .dproj MSBuild XML through DprojEffectiveDefines:
// the DCC_Define of a PropertyGroup without a config selector (no Condition, or one
// on Config / Platform alone) at its place in the file, and
// the DCC_Define of the Base PropertyGroup, the Base_<Platform> group, then each
// config of the selected config's chain (the NAME mapped to its Cfg_N key by the
// .dproj's own '$(Config)'=='Name' selector groups, CfgParent walked root
// first) followed by its Cfg_N_<Platform> group -- applied IN ORDER: a value
// carrying the $(DCC_Define) recursion token appends, one without it REPLACES
// the set so far (X5, 2026-10-25). The result is lowercased and unioned with
// the platform built-ins (deduped). A missing / unparseable .dproj yields just
// the platform built-ins for APlatform (never raises).
//
// Encoding note: directive / MSBuild tokens like the recursion macro are STRING
// constants; comments in this unit use // exclusively (never a brace inside a
// { } block comment).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DRagLint.Preprocess.Types;

const
  /// <summary>Delphi 13 Florence: the CompilerVersion the built-ins describe
  /// when no other is set, and the default whenever an installation's own number
  /// cannot be read.</summary>
  DEFAULT_COMPILER_VERSION = 37;

/// <summary>The Delphi 13 target platform names PlatformBuiltins knows.</summary>
/// <returns>The platform names, Win32 and Win64 first.</returns>
/// <remarks>
/// Pure. Lets a caller walk every platform table.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LibraryReady.CanonicalPlatform (DRagLint.CLI.LibraryReady.pas), DRagLint.Lint.IfdefUndefined.TIfdefUndefinedCheck.IsCompilerPredefined (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Project.CondSelect.IsEnvironmentSymbol (DRagLint.Project.CondSelect.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function KnownPlatforms: TArray<string>;

/// <summary>extractor 1.27.0 (PR #8): the compiler version the built-ins describe --
/// 37 (Delphi 13) unless the caller names another. The CLI sets it once, from
/// the RAD Studio installation it resolved, so a project built with Delphi 10.3
/// (BDS 20.0) is preprocessed with VER330 / CompilerVersion 33. Independent of
/// --target-compiler, which gates LINT rules (DRagLint.Lint.TargetCompiler).</summary>
/// <param name="AVersion">A CompilerVersion (33 for 10.3, 37 for 13; 13 for Delphi
/// 5, which has no such constant but defines VER130).</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ApplyPreprocessCompilerVersion (DRagLint.CLI.pas), DRagLint.CLI.ApplySectionCompilerVersion (DRagLint.CLI.pas), DRagLint.CLI.DoIndex (DRagLint.CLI.pas), DRagLint.CLI.DoPpProfile (DRagLint.CLI.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure SetTargetCompilerVersion(AVersion: Integer);

/// <summary>The compiler version PlatformBuiltins and CompilerNumerics describe.</summary>
/// <returns>A CompilerVersion; 37 until SetTargetCompilerVersion is called.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexerFingerprint (DRagLint.CLI.pas)</para>
/// <para>Returns: GTargetCompilerVersion</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function TargetCompilerVersion: Integer;

/// <summary>The CompilerVersion of the RAD Studio installed at ARoot, read from
/// the root folder's BDS number (`...\Studio\20.0` -> BDS 20 -> 33): BDS 14..23
/// add 13; from BDS 37 (Delphi 13) the two numbers are equal.</summary>
/// <param name="ARoot">A Studio root, as TStudioEnv resolves it; '' allowed.</param>
/// <returns>The CompilerVersion, or 0 when the folder name is not a BDS number.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.ApplySectionCompilerVersion (DRagLint.CLI.pas), DRagLint.CLI.RunCommand (DRagLint.CLI.pas), DRagLint.Project.TargetStudio.BdsKeyOfCompilerVersion (DRagLint.Project.TargetStudio.pas)</para>
/// <para>Calls: Copy, Pos, System.Math.InRange/3, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExtractFileName, System.SysUtils.Trim, System.SysUtils.TryStrToInt</para>
/// <para>Returns: 0; Bds + BDS_COMPILER_OFFSET; Bds</para>
/// <seealso cref="System.Math.InRange"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TryStrToInt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompilerVersionOfStudioRoot(const ARoot: string): Integer;

/// <summary>Returns the built-in compiler defines for the given target
/// platform, ALL LOWERCASED, for Delphi 13 / RAD Studio 37 (VER370). 'Win32' and
/// 'Win64' are EXACTLY what dcc32 / dcc64 report as defined (e.g. Win64 has
/// cpux64, cpu64bits, win64, mswindows, assembler, weakref, nativecode, dcc;
/// Win32 has cpux86, cpu386, cpu32bits, win32, underscoreimportname). Win64x,
/// Linux64, OSX64, OSXARM64, Android,
/// Android64, iOSDevice64 and iOSSimARM64 each get their own POSIX / CPU / OS
/// set (UNVERIFIED: no cross compiler is installed). Platform
/// match is case-insensitive; an unknown platform falls back to the Win64
/// set.</summary>
/// <param name="APlatform">A Delphi 13 target platform name listed above
/// (case-insensitive). Empty or unknown defaults to Win64.</param>
/// <returns>Lowercased built-in define names.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.IfdefUndefined.TIfdefUndefinedCheck.IsCompilerPredefined (DRagLint.Lint.IfdefUndefined.pas), DRagLint.Preprocess.Profile.BuiltinsProfile (DRagLint.Preprocess.Profile.pas), DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas), DRagLint.Project.CondSelect.IsEnvironmentSymbol (DRagLint.Project.CondSelect.pas), DRagLint.Project.DefineProfile.UnionWithBuiltins (DRagLint.Project.DefineProfile.pas) (+1 more)</para>
/// <para>Calls: System.StrUtils.SplitString, System.SysUtils.IntToStr/1, System.SysUtils.SameText/2, System.SysUtils.StringReplace</para>
/// <para>Pure</para>
/// <para>Returns: TArray&lt;string&gt;.Create('win32', 'cpu386', 'ver' + IntToStr(GTargetCompilerVersion) + '0'); SplitString(Spec, ',')</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 68 lines (full implementation)</para>
/// <seealso cref="System.StrUtils.SplitString"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlatformBuiltins(const APlatform: string): TArray<string>;

/// <summary>Resolves the active TDefineProfile for a specific project + config:
/// PlatformBuiltins(APlatform) UNION DprojEffectiveDefines(content,
/// PlatformGroupSuffix(APlatform), AConfig) -- Base, Base_&lt;Platform&gt;, then
/// the config chain (each Cfg_N and its Cfg_N_&lt;Platform&gt; group), applied in
/// order, where a DCC_Define without $(DCC_Define) REPLACES the inherited set.
/// Symbols are lowercased and deduped. A missing or unparseable .dproj returns
/// just PlatformBuiltins(APlatform) -- it never raises. Lane INC2: a valued
/// define (DEBUG2=3) defines DEBUG2 and adds debug2 -&gt; 3 to NumericDefines,
/// after CompilerNumerics; Switches are CompilerDefaultSwitches then
/// DprojEffectiveSwitches.</summary>
/// <param name="ADprojPath">Path to the .dproj; missing/unreadable -> builtins
/// only.</param>
/// <param name="APlatform">Target platform for the built-ins (default caller
/// passes 'Win64').</param>
/// <param name="AConfig">A config name declared by the .dproj (case-insensitive),
/// or 'Base'; '' means 'Release'. See DprojEffectiveDefines for the
/// fallback when the name is not declared.</param>
/// <returns>The resolved define profile (Defines populated, deduped,
/// lowercased).</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoPpProfile (DRagLint.CLI.pas), DRagLint.CLI.ResolveIndexProfile (DRagLint.CLI.pas), DRagLint.Project.DefineProfile.ResolveActiveBuild (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.CompilerDefaultSwitches, DRagLint.Preprocess.Profile.CompilerNumerics, DRagLint.Preprocess.Profile.DprojEffectiveDefines, DRagLint.Preprocess.Profile.DprojEffectiveSwitches, DRagLint.Preprocess.Profile.PlatformBuiltins, DRagLint.Preprocess.Profile.PlatformGroupSuffix, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.Generics.Collections.TPair.Create, System.SysUtils.LowerCase/1, System.SysUtils.TryStrToInt</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Preprocess.Profile.CompilerDefaultSwitches"/>
/// <seealso cref="DRagLint.Preprocess.Profile.CompilerNumerics"/>
/// <seealso cref="DRagLint.Preprocess.Profile.DprojEffectiveDefines"/>
/// <seealso cref="DRagLint.Preprocess.Profile.DprojEffectiveSwitches"/>
/// <seealso cref="DRagLint.Preprocess.Profile.PlatformBuiltins"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ProfileFromDproj(const ADprojPath, APlatform, AConfig: string): TDefineProfile;

type
  /// <summary>One symbol of an effective DCC_Define set and the PropertyGroup
  /// alias that last put it there.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.Profile.pas), DRagLint.Lint.PlatformDivergent.CollectDivergences (DRagLint.Lint.PlatformDivergent.pas), DRagLint.Lint.PlatformDivergent.NameSet (DRagLint.Lint.PlatformDivergent.pas), DRagLint.Preprocess.Profile.DprojEffectiveDefines (DRagLint.Preprocess.Profile.pas), DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.Lint.PlatformDivergent, DRagLint.Preprocess.Profile, DRagLint.Project.Facts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDprojDefine = record
    /// <summary>The symbol as spelled in the .dproj (first spelling wins), without
    /// any '=VALUE' part.</summary>
    Name : string;
    /// <summary>Lane INC2: the text after '=' of a valued define (DEBUG2=3 -> '3');
    /// '' for a plain symbol. The last group that sets the symbol wins.</summary>
    Value: string;
    /// <summary>The group alias that added it to the current set: 'Base',
    /// 'Base_Win32', 'Cfg_1', 'Cfg_3_Win64', ...</summary>
    Group: string;
    /// <summary>Every group alias that sets it since the last replacing group,
    /// in application order; Groups[0] = Group.</summary>
    Groups: TArray<string>;
  end;

/// <summary>The EFFECTIVE DCC_Define set of one config + platform, computed the
/// way MSBuild applies a RAD Studio .dproj: groups Base, Base_&lt;P&gt;, then
/// every config of the chain from the root ancestor down to AConfig, each
/// followed by its _&lt;P&gt; group. A DCC_Define that contains the
/// $(DCC_Define) recursion token APPENDS; one without it REPLACES the set
/// inherited so far. A group that names no config group counts at its place in the file when its Condition holds. Platform built-ins are NOT included.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <param name="APlatform">The platform group suffix, used verbatim ('Win32',
/// 'Win64').</param>
/// <param name="AConfig">A config NAME ('Debug', 'Release', a custom name) or
/// 'Base'. Mapped to its Cfg_N key through the .dproj's own
/// '$(Config)'=='Name' groups, walking CfgParent; '' means 'Release'; a name
/// the .dproj does not declare falls back to Debug -&gt; Cfg_1, anything
/// else -&gt; Cfg_2.</param>
/// <returns>The effective symbols in first-seen order, deduplicated
/// case-insensitively; other $(...) macro references are dropped.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// Pure: reads only AContent. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.PlatformDivergent.CollectDivergences (DRagLint.Lint.PlatformDivergent.pas), DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas), DRagLint.Project.Facts.ReadProjectFacts (DRagLint.Project.Facts.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.DprojGroupChain, DRagLint.Preprocess.Profile.SplitDefineToken, DRagLint.Preprocess.Profile.TryDccDefineInGroup, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Clear, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Create/0 (+9 more)</para>
/// <para>Returns: Order.ToArray</para>
/// <seealso cref="DRagLint.Preprocess.Profile.DprojGroupChain"/>
/// <seealso cref="DRagLint.Preprocess.Profile.SplitDefineToken"/>
/// <seealso cref="DRagLint.Preprocess.Profile.TryDccDefineInGroup"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Clear"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DprojEffectiveDefines(const AContent, APlatform, AConfig: string): TArray<TDprojDefine>;

/// <summary>The build-config names a .dproj declares, from its
/// '$(Config)'=='Name' or '$(Cfg_N)'!='' PropertyGroups, in document order.
/// 'Base' is not included.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <returns>Config names as spelled; empty when none is declared.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.PlatformDivergent.TPlatformDivergentCheck.CheckFiles (DRagLint.Lint.PlatformDivergent.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.ReadConfigSelectors, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
/// <para>Returns: Names.ToArray</para>
/// <seealso cref="DRagLint.Preprocess.Profile.ReadConfigSelectors"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <seealso cref="System.Generics.Collections.TList.ToArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DprojConfigNames(const AContent: string): TArray<string>;

/// <summary>The PropertyGroup aliases MSBuild applies for one config +
/// platform, in order: Base, Base_&lt;P&gt;, then each config of AConfig's
/// CfgParent chain from the root down, each followed by its _&lt;P&gt;
/// group -- the order DprojEffectiveDefines applies DCC_Define in.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <param name="APlatform">The platform group suffix, used verbatim.</param>
/// <param name="AConfig">A config name or 'Base'; mapped as in
/// DprojEffectiveDefines.</param>
/// <returns>Aliases such as ['Base', 'Base_Win64', 'Cfg_2', 'Cfg_2_Win64'].
/// The last 'Cfg_N' entry (or 'Base') is the config's own key.</returns>
/// <remarks>
/// Pure: reads only AContent. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.Profile.DprojEffectiveDefines (DRagLint.Preprocess.Profile.pas), DRagLint.Preprocess.Profile.DprojEffectiveSwitches (DRagLint.Preprocess.Profile.pas), DRagLint.Project.Facts.ReadProjectFacts (DRagLint.Project.Facts.pas), DRagLint.V151.APP.Support.DprojConsoleTarget (DRagLint.V151.APP.Support.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.ConfigChain</para>
/// <seealso cref="DRagLint.Preprocess.Profile.ConfigChain"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DprojGroupChain(const AContent, APlatform, AConfig: string): TArray<string>;

/// <summary>The unit scope names (DCC_Namespace) of a .dproj in the order the compiler searches them: a later group
/// that writes 'Winapi;$(DCC_Namespace)' puts its own names before those of the groups above it.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <returns>The names of every config and platform as spelled, each once; empty without a DCC_Namespace.</returns>
/// <remarks>Pure. A group that replaces the list keeps the names above it at the end: they may belong to another
/// config.</remarks>
function DprojUnitScopes(const AContent: string): TArray<string>;

/// <summary>The platforms a .dproj enables:
/// &lt;Platform value="P"&gt;True&lt;/Platform&gt; entries, in document
/// order.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <returns>Platform names as spelled ('Win32', 'Win64', ...).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.PlatformDivergent.ComparedPlatforms (DRagLint.Lint.PlatformDivergent.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DprojEnabledPlatforms(const AContent: string): TArray<string>;

/// <summary>Lane INC2: splits one define token the way a DCC_Define list or a
/// dcc -D option spells it: 'NAME' or 'NAME=VALUE'. Both halves are trimmed.</summary>
/// <param name="AToken">One token, e.g. 'DEBUG2=3' or 'FEATX'.</param>
/// <param name="AName">Receives the symbol ('' for a token such as '=3').</param>
/// <param name="AValue">Receives the text after the first '=', '' when none.</param>
/// <returns>True when the token carries a non-empty value.</returns>
/// <remarks>
/// Pure. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.Profile.DprojEffectiveDefines (DRagLint.Preprocess.Profile.pas), DRagLint.Project.DefineProfile.ReadDelphiLspDefines (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim</para>
/// <para>Returns: AValue &lt;&gt; ''</para>
/// <para>Mutates: AName (out), AValue (out)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SplitDefineToken(const AToken: string; out AName, AValue: string): Boolean;

/// <summary>Lane INC2: the compiler's own numeric constants an {$IF} can test
/// for TargetCompilerVersion: CompilerVersion and RTLVersion, both 37 for
/// Delphi 13 (the integer part; the evaluator is integer-only).</summary>
/// <returns>Lowercased name / value pairs.</returns>
/// <remarks>
/// Reads the process-wide TargetCompilerVersion.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.Profile.BuiltinsProfile (DRagLint.Preprocess.Profile.pas), DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas), DRagLint.Project.DefineProfile.ResolveActiveBuild (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: System.Generics.Collections.TPair.Create</para>
/// <seealso cref="System.Generics.Collections.TPair.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompilerNumerics: TArray<TPair<string, Integer>>;

/// <summary>Lane INC2: dcc's switch states with no .dproj option and no source
/// directive, for {$IFOPT}: B- C+ D+ G+ H+ I+ J- L+ M- O+ P+ Q- R- T- U- V+ W-
/// X+ Y+.</summary>
/// <returns>Lowercased letter / on pairs.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.Profile.BuiltinsProfile (DRagLint.Preprocess.Profile.pas), DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas), DRagLint.Project.DefineProfile.ResolveActiveBuild (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: System.Generics.Collections.TPair.Create</para>
/// <seealso cref="System.Generics.Collections.TPair.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CompilerDefaultSwitches: TArray<TPair<string, Boolean>>;

/// <summary>Lane INC2: the switch states a .dproj sets for one config +
/// platform: each DCC_ switch property (DCC_RangeChecking -> R,
/// DCC_Optimize -> O, DCC_DebugInformation -> D, ...) as the LAST group of
/// DprojGroupChain that sets it leaves it; 'false' and '0' are off, any other
/// value on.</summary>
/// <param name="AContent">The .dproj text.</param>
/// <param name="APlatform">The platform group suffix, used verbatim.</param>
/// <param name="AConfig">A config name or 'Base'; mapped as in
/// DprojEffectiveDefines.</param>
/// <returns>Lowercased letter / on pairs, only for properties the .dproj
/// sets.</returns>
/// <remarks>
/// Pure: reads only AContent. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Preprocess.Profile.ProfileFromDproj (DRagLint.Preprocess.Profile.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.DprojGroupChain, DRagLint.Preprocess.Profile.TryPropertyInGroup, System.Generics.Collections.TPair.Create, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.Preprocess.Profile.DprojGroupChain"/>
/// <seealso cref="DRagLint.Preprocess.Profile.TryPropertyInGroup"/>
/// <seealso cref="System.Generics.Collections.TPair.Create"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DprojEffectiveSwitches(const AContent, APlatform, AConfig: string): TArray<TPair<string, Boolean>>;

/// <summary>Lane INC2: the profile of a build with no project: the platform
/// built-in symbols, CompilerNumerics and CompilerDefaultSwitches.</summary>
/// <param name="APlatform">As for PlatformBuiltins.</param>
/// <returns>The profile.</returns>
/// <remarks>
/// Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.DoPpProfile (DRagLint.CLI.pas), DRagLint.CLI.ResolveIndexProfile (DRagLint.CLI.pas), DRagLint.Project.CondSelect.RunCondSelectStage (DRagLint.Project.CondSelect.pas), DRagLint.Project.CondSelect.SelectCopies (DRagLint.Project.CondSelect.pas), DRagLint.Project.DefineProfile.ResolveActiveBuild (DRagLint.Project.DefineProfile.pas)</para>
/// <para>Calls: DRagLint.Preprocess.Profile.CompilerDefaultSwitches, DRagLint.Preprocess.Profile.CompilerNumerics, DRagLint.Preprocess.Profile.PlatformBuiltins</para>
/// <seealso cref="DRagLint.Preprocess.Profile.CompilerDefaultSwitches"/>
/// <seealso cref="DRagLint.Preprocess.Profile.CompilerNumerics"/>
/// <seealso cref="DRagLint.Preprocess.Profile.PlatformBuiltins"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuiltinsProfile(const APlatform: string): TDefineProfile;

/// <summary>2.5 DOFDEFINES26: the conditional defines a pre-.dproj Delphi project keeps beside its
/// program file: the -D switches of &lt;base&gt;.cfg (what dcc32 reads when it compiles the project),
/// else the Conditionals= value of the [Directories] section of &lt;base&gt;.dof (what the IDE writes the
/// .cfg from).</summary>
/// <param name="AProgramFile">Path of a .dpr or .dpk; any other extension answers nil.</param>
/// <returns>The lowercased, deduped symbol names (a valued token X=1 contributes X); nil when the file
/// is no .dpr / .dpk, when a sibling &lt;base&gt;.dproj exists (the .dproj owns the build), or when
/// neither legacy file exists or defines anything.</returns>
/// <remarks>
/// Precedence: .dproj &gt; .cfg &gt; .dof -- the first that EXISTS decides (a .cfg without a -D line
/// means no defines, the .dof is not consulted). Every -D line of a .cfg counts (dcc32 accumulates
/// them); a quoted value (-D"A;B") is unquoted. Only defines are read: the .cfg switches (-$R- ...)
/// and search paths are not. Reads two files; never raises (unreadable = absent).
/// </remarks>
function LegacyProjectDefines(const AProgramFile: string): TArray<string>;

implementation

uses
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions;

// The MSBuild recursion token that terminates every DCC_Define list -- dropped
// when splitting a DCC_Define value into concrete symbols.
const
  RECURSION_TOKEN = '$(DCC_Define)';
  // The group alias of the root config, and the config name that selects only
  // the Base groups.
  BASE_KEY = 'Base';
  // The config an empty config name means (the indexer passes '').
  DEFAULT_CONFIG = 'Release';
  // Longest CfgParent chain followed (a cycle guard).
  MAX_CFG_DEPTH = 16;
  // One <PropertyGroup ...>...</PropertyGroup>: group 1 = attributes, 2 = body.
  GROUP_PATTERN = '<PropertyGroup\b([^>]*)>(.*?)</PropertyGroup>';
  // A config selector: '$(Config)'=='Name' or '$(Cfg_N)'!=''.
  SELECTOR_PATTERN = '''\$\(Config\)''\s*==\s*''([^'']+)''\s+or\s+''\$\(([A-Za-z0-9_]+)\)''\s*!=\s*''''';
  CFGPARENT_PATTERN = '<CfgParent>\s*([A-Za-z0-9_]+)\s*</CfgParent>';
  // PPUNSET24: an extra clause of a group Condition on a build property of its own:
  // and '$(NAME)'=='value' (group 1 = NAME, 2 = == or !=, 3 = value).
  EXTRA_CLAUSE_PATTERN = '\sand\s+''\$\(([A-Za-z0-9_]+)\)''\s*(==|!=)\s*''([^'']*)''';
  // One comparison of a Condition: 'left'=='right' (1 = left, 2 = == or !=, 3 = right).
  CLAUSE_PATTERN = '^[\s(]*''([^'']*)''\s*(==|!=)\s*''([^'']*)''[\s)]*$';
  // The name shown for a PropertyGroup without a config selector.
  PLAIN_GROUP = 'PropertyGroup';
  // <Platform value="Win64">True</Platform> in the BorlandProject section.
  PLATFORM_ENABLED_PATTERN = '<Platform\s+value="([^"]+)"\s*>\s*True\s*</Platform>';

  // BDS numbering ran 13 behind CompilerVersion (BDS 20.0 = 10.3 = 33) up to
  // BDS 23.0 (Delphi 12, 36); Delphi 13 jumped both to 37.
  // D6 (14) introduced CONDITIONALEXPRESSIONS and MSWINDOWS: below it the Delphi 13
  // rows do not describe the compiler at all (see PlatformBuiltins).
  FIRST_MODERN_BUILTINS = 14;
  BDS_COMPILER_OFFSET  = 13;
  BDS_LAST_OFFSET      = 23;
  BDS_FIRST_OFFSET     = 14;

type
  // What one PropertyGroup says about a property.
  TPropertyStep = record
    // Where the group begins in the .dproj.
    At   : Integer;
    // The config alias of the group (Base, Cfg_1_Win64), or PLAIN_GROUP.
    Group: string;
    Value: string;
  end;

var
  GTargetCompilerVersion: Integer = DEFAULT_COMPILER_VERSION;

procedure SetTargetCompilerVersion(AVersion: Integer);
begin
  if AVersion > 0 then GTargetCompilerVersion:= AVersion;
end;

function TargetCompilerVersion: Integer;
begin
  Result:= GTargetCompilerVersion;
end;

function CompilerVersionOfStudioRoot(const ARoot: string): Integer;
var
  Leaf: string ;
  Dot : Integer;
  Bds : Integer;
begin
  Result:= 0;
  Leaf:= ExtractFileName(ExcludeTrailingPathDelimiter(Trim(ARoot)));
  Dot := Pos('.', Leaf);
  if Dot > 0 then Leaf:= Copy(Leaf, 1, Dot - 1);
  if not TryStrToInt(Leaf, Bds) then Exit;
  if InRange(Bds, BDS_FIRST_OFFSET, BDS_LAST_OFFSET) then Result:= Bds + BDS_COMPILER_OFFSET
  else if Bds >= DEFAULT_COMPILER_VERSION then Result:= Bds;
end;

function KnownPlatforms: TArray<string>;
begin
  Result := TArray<string>.Create('Win32', 'Win64', 'Win64x', 'Linux64', 'OSX64',
    'OSXARM64', 'Android', 'Android64', 'iOSDevice64', 'iOSSimARM64');
end;

function PlatformBuiltins(const APlatform: string): TArray<string>;
const
  // VERIFIED rows (Win32, Win64): produced by the installed Delphi 13 compilers
  // (Studio\37.0\bin\dcc32.exe / dcc64.exe) on 2026-10-28 with a probe program
  // that emits {$IFDEF X}{$MESSAGE HINT} for ~70 candidate symbols; the rows
  // below are EXACTLY the symbols the compiler reported, nothing more. The
  // compiler does NOT define COMPILER_VERSION_37 (removed from the old set).
  WIN32_SET = 'cpu32bits,cpux86,cpu386,mswindows,win32,assembler,weakref,'
    + 'underscoreimportname,unicode,conditionalexpressions,ver370,nativecode,dcc';
  WIN64_SET = 'cpux64,cpu64bits,mswindows,win64,assembler,weakref,'
    + 'unicode,conditionalexpressions,ver370,nativecode,dcc';
  // UNVERIFIED rows (no cross compiler is installed under Studio\37.0\bin; only
  // dcc32 / dcc64 exist): best recollection of the Embarcadero DocWiki
  // "Conditional compilation (Delphi)" table plus the compiler-wide symbols the
  // probe showed on both Windows compilers (unicode, conditionalexpressions,
  // ver370, nativecode, dcc, weakref). Re-verify when a cross compiler is
  // available.
  // UNVERIFIED Win64x (LLVM-based Windows 64): taken to equal Win64.
  WIN64X_SET = WIN64_SET;
  // UNVERIFIED Linux64: LINUX, LINUX64, POSIX, POSIX64, CPUX64, CPU64BITS,
  // EXTERNALLINKER.
  LINUX64_SET = 'linux,linux64,posix,posix64,cpux64,cpu64bits,externallinker,assembler,'
    + 'weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  // UNVERIFIED macOS: MACOS, MACOS64, OSX, OSX64, POSIX, POSIX64, CPU64BITS,
  // CPUX64 (Intel) or CPUARM + CPUARM64 (Apple silicon); EXTERNALLINKER.
  OSX64_SET = 'macos,macos64,osx,osx64,posix,posix64,cpux64,cpu64bits,externallinker,assembler,'
    + 'weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  OSXARM64_SET = 'macos,macos64,osx,osx64,posix,posix64,cpuarm,cpuarm64,cpu64bits,externallinker,'
    + 'weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  // UNVERIFIED Android: ANDROID + ANDROID32 / ANDROID64, POSIX + POSIX32 /
  // POSIX64, CPUARM (+ CPUARM32 / CPUARM64), CPU32BITS / CPU64BITS; no LINUX.
  ANDROID_SET = 'android,android32,posix,posix32,cpuarm,cpuarm32,cpu32bits,externallinker,'
    + 'weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  ANDROID64_SET = 'android,android64,posix,posix64,cpuarm,cpuarm64,cpu64bits,externallinker,'
    + 'weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  // UNVERIFIED iOS: IOS, IOS64, IOSDEVICE, IOSDEVICE64 (device) or IOSSIMULATOR
  // (simulator), plus MACOS, MACOS64, POSIX, POSIX64, CPUARM, CPUARM64,
  // CPU64BITS.
  IOSDEV64_SET = 'ios,ios64,iosdevice,iosdevice64,macos,macos64,posix,posix64,cpuarm,cpuarm64,'
    + 'cpu64bits,externallinker,weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
  IOSSIM64_SET = 'ios,ios64,iossimulator,macos,macos64,posix,posix64,cpuarm,cpuarm64,'
    + 'cpu64bits,externallinker,weakref,unicode,conditionalexpressions,ver370,nativecode,dcc';
var
  Spec: string;
begin
  { D5-COMPILERVER (1.43): D1..D5 know VER<N>0, WIN32 and CPU386 and none of the
    rest; only Win32 exists, whatever --platform says. UNVERIFIED: from the Delphi 5
    documentation, no such compiler is on the build box. }
  if GTargetCompilerVersion < FIRST_MODERN_BUILTINS then
    Exit(TArray<string>.Create('win32', 'cpu386', 'ver' + IntToStr(GTargetCompilerVersion) + '0'));
  if SameText(APlatform, 'Win32') then Spec := WIN32_SET
  else if SameText(APlatform, 'Win64x') then Spec := WIN64X_SET
  else if SameText(APlatform, 'Linux64') then Spec := LINUX64_SET
  else if SameText(APlatform, 'OSX64') then Spec := OSX64_SET
  else if SameText(APlatform, 'OSXARM64') then Spec := OSXARM64_SET
  else if SameText(APlatform, 'Android') then Spec := ANDROID_SET
  else if SameText(APlatform, 'Android64') then Spec := ANDROID64_SET
  else if SameText(APlatform, 'iOSDevice64') then Spec := IOSDEV64_SET
  else if SameText(APlatform, 'iOSSimARM64') then Spec := IOSSIM64_SET
  else
    // Win64 is the default (also for unknown/empty platforms).
    Spec := WIN64_SET;
  { PR #8: the VER<N>0 symbol follows TargetCompilerVersion (ver330 for 10.3).
    The verified rows are the Delphi 13 compiler's; only the version symbol is
    known to move with the compiler, so only it is rewritten. }
  if GTargetCompilerVersion <> DEFAULT_COMPILER_VERSION then
    Spec := StringReplace(Spec, 'ver370', 'ver' + IntToStr(GTargetCompilerVersion) + '0', []);
  Result := SplitString(Spec, ',');
end;
// Map a config name to its RAD Studio Cfg_N alias the way the IDE templates
// lay it out: Release -> Cfg_2, Debug -> Cfg_1. Only the FALLBACK now, for a
// config name the .dproj itself does not declare (see ConfigChain).
function CfgAliasFor(const AConfig: string): string;
begin
  Result := if SameText(AConfig, 'Debug') then 'Cfg_1' else 'Cfg_2';
end;

// The platform suffix RAD Studio uses in its per-platform group aliases
// (Base_Win32, Cfg_1_Win64). Mirrors PlatformBuiltins: Win32 is Win32, and
// anything else -- including empty/unknown -- is the Win64 default.
function PlatformGroupSuffix(const APlatform: string): string;
begin
  // Every platform with built-ins above has its own group suffix (Base_Linux64);
  // anything else keeps the Win64 default.
  Result := if MatchText(APlatform, ['Win32', 'Win64x', 'Linux64', 'OSX64', 'OSXARM64', 'Android', 'Android64', 'iOSDevice64', 'iOSSimARM64']) then APlatform else 'Win64';
end;

// PPUNSET24: a group Condition may carry a clause on a build property of its
// own ("'$(Base)'!='' and '$(DL_EUREKALOG)'=='1'"). MSBuild reads an unset
// property as '' -- the build default -- so such a group applies only when the
// clause holds against the value the .dproj itself sets (<NAME>v</NAME>), else ''.
// Clauses on the selector properties (Base*, Cfg_*, Config, Platform) are the
// profile's own business and never veto a group; a condition with 'or' is left alone.
function ExtraClausesHold(const AContent, AAttributes: string): Boolean;
var
  C   : TMatch;
  V   : TMatch;
  Name: string;
  Have: string;
begin
  Result := True;
  if ContainsText(AAttributes, ' or ') then Exit;
  C := TRegEx.Match(AAttributes, EXTRA_CLAUSE_PATTERN, [roIgnoreCase]);
  while C.Success do
  begin
    Name := C.Groups[1].Value;
    if not (StartsText('Base', Name) or StartsText('Cfg_', Name)
      or SameText(Name, 'Config') or SameText(Name, 'Platform')) then
    begin
      V := TRegEx.Match(AContent, '<' + Name + '>([^<]*)</' + Name + '>', [roIgnoreCase]);
      Have := if V.Success then Trim(V.Groups[1].Value) else '';
      if SameText(Have, C.Groups[3].Value) <> (C.Groups[2].Value = '==') then Exit(False);
    end;
    C := C.NextMatch;
  end;
end;

// Find the DCC_Define of the first PropertyGroup whose Condition contains
// AConditionNeedle (e.g. '$(Base)' or '$(Cfg_1_Win64)') and that HAS a
// DCC_Define. True when one was found -- an empty <DCC_Define></DCC_Define>
// is found, with AValue '' (it replaces the set). A needle never matches the
// wrong group: '$(Base_Win64)' does not contain '$(Base)', and '$(Cfg_10)'
// does not contain '$(Cfg_1)'. The config-selector groups carry no
// DCC_Define, so they are passed over.
function TryPropertyInGroup(const AContent, AConditionNeedle, AProperty: string;
  out AStep: TPropertyStep): Boolean;
var
  M : TMatch;
  DM: TMatch;
begin
  Result := False;
  AStep := Default(TPropertyStep);
  M := TRegEx.Match(AContent, GROUP_PATTERN, [roIgnoreCase, roSingleLine]);
  while M.Success do
  begin
    if ContainsText(M.Groups[1].Value, AConditionNeedle)
      and ExtraClausesHold(AContent, M.Groups[1].Value) then
    begin
      DM := TRegEx.Match(M.Groups[2].Value, '<' + AProperty + '>(.*?)</' + AProperty + '>',
        [roIgnoreCase, roSingleLine]);
      if DM.Success then
      begin
        AStep.At := M.Index;
        AStep.Value := DM.Groups[1].Value;
        Exit(True);
      end;
    end;
    M := M.NextMatch;
  end;
end;

// True for a group that no config selector ($(Base..), $(Cfg_..)) governs and that MSBuild applies for this platform
// and config: it has no Condition, or only comparisons that hold. A property the .dproj does not set reads as ''.
// A condition with 'or' or a function is not evaluated: such a group is left out.
function PlainGroupHolds(const AContent, AAttributes, APlatform, AConfig: string): Boolean;

  function Expanded(const AText: string): string;
  begin
    Result := AText;
    for var LName: TMatch in TRegEx.Matches(AText, '\$\(([A-Za-z0-9_]+)\)') do
    begin
      var LProperty: string := LName.Groups[1].Value;
      var LValue: string;
      if SameText(LProperty, 'Platform') then LValue := APlatform
      else if SameText(LProperty, 'Config') then LValue := if AConfig = '' then DEFAULT_CONFIG else AConfig
      else
      begin
        var LSet: TMatch := TRegEx.Match(AContent, '<' + LProperty + '>([^<]*)</' + LProperty + '>', [roIgnoreCase]);
        LValue := if LSet.Success then Trim(LSet.Groups[1].Value) else '';
      end;
      Result := Result.Replace(LName.Value, LValue);
    end;
  end;

begin
  var LCondition: TMatch := TRegEx.Match(AAttributes, '\bCondition\s*=\s*"([^"]*)"', [roIgnoreCase]);
  if not LCondition.Success then Exit(True);
  var LText: string := LCondition.Groups[1].Value;
  if TRegEx.IsMatch(LText, '\$\((Base|Cfg_)|\sor\s', [roIgnoreCase]) then Exit(False);
  for var LPart: string in TRegEx.Split(LText, '\s+and\s+', [roIgnoreCase]) do
  begin
    var LClause: TMatch := TRegEx.Match(LPart, CLAUSE_PATTERN);  // dl:ok regex-created-in-loop@1efd -- REVIEWED 2026-12-26 INT29: a project file has a few groups; it is read once per run
    if not LClause.Success then Exit(False);
    if SameText(Expanded(LClause.Groups[1].Value), Expanded(LClause.Groups[3].Value)) <> (LClause.Groups[2].Value = '==') then Exit(False);
  end;
  Result := True;
end;

// Every group that sets AProperty for this platform and config, in the order MSBuild applies them: the config groups in
// the order of DprojGroupChain, each plain group (PlainGroupHolds) at its place in the file.
function PropertySteps(const AContent, APlatform, AConfig, AProperty: string): TArray<TPropertyStep>;
var
  Plain: TArray<TPropertyStep>;
  Next : Integer;
  Step : TPropertyStep;

  procedure TakePlain(ABefore: Integer);
  begin
    while (Next <= High(Plain)) and (Plain[Next].At < ABefore) do
    begin
      Result := Result + [Plain[Next]];
      Inc(Next);
    end;
  end;

begin
  Result := nil;
  Plain := nil;
  Next := 0;
  for var LGroup: TMatch in TRegEx.Matches(AContent, GROUP_PATTERN, [roIgnoreCase, roSingleLine]) do
  begin
    var LValue: TMatch := TRegEx.Match(LGroup.Groups[2].Value, '<' + AProperty + '>(.*?)</' + AProperty + '>', [roIgnoreCase, roSingleLine]);  // dl:ok regex-created-in-loop@e88d -- REVIEWED 2026-12-26 INT29: a project file has a few groups; it is read once per run
    if not LValue.Success or not PlainGroupHolds(AContent, LGroup.Groups[1].Value, APlatform, AConfig) then Continue;
    Step.At := LGroup.Index;
    Step.Group := PLAIN_GROUP;
    Step.Value := LValue.Groups[1].Value;
    Plain := Plain + [Step];
  end;
  for var LAlias: string in DprojGroupChain(AContent, APlatform, AConfig) do
    if TryPropertyInGroup(AContent, '$(' + LAlias + ')', AProperty, Step) then
    begin
      Step.Group := LAlias;
      TakePlain(Step.At);
      Result := Result + [Step];
    end;
  TakePlain(MaxInt);
end;

// Read the config-selector groups -- Condition
// "'$(Config)'=='Name' or '$(Cfg_N)'!=''" -- into AKeyOfName (lowercased name
// -> Cfg_N key) and AParentOfKey (lowercased key -> its CfgParent key). ANames,
// when not nil, receives each declared name once, in document order. 'Base'
// is skipped: it selects no Cfg_N.
procedure ReadConfigSelectors(const AContent: string;
  AKeyOfName, AParentOfKey: TDictionary<string, string>; ANames: TList<string>);
var
  M   : TMatch;
  S   : TMatch;
  P   : TMatch;
  Name: string;
  Key : string;
begin
  M := TRegEx.Match(AContent, GROUP_PATTERN, [roIgnoreCase, roSingleLine]);
  while M.Success do
  begin
    S := TRegEx.Match(M.Groups[1].Value, SELECTOR_PATTERN, [roIgnoreCase]);
    if S.Success and not SameText(S.Groups[1].Value, BASE_KEY) then
    begin
      Name := S.Groups[1].Value;
      Key  := S.Groups[2].Value;
      if not AKeyOfName.ContainsKey(LowerCase(Name)) then
      begin
        AKeyOfName.Add(LowerCase(Name), Key);
        if ANames <> nil then ANames.Add(Name);
      end;
      P := TRegEx.Match(M.Groups[2].Value, CFGPARENT_PATTERN, [roIgnoreCase]);
      if P.Success then AParentOfKey.AddOrSetValue(LowerCase(Key), P.Groups[1].Value);
    end;
    M := M.NextMatch;
  end;
end;

// The Cfg_N keys of AConfig's inheritance chain, ROOT FIRST, Base excluded:
// Profiling (Cfg_3, CfgParent Cfg_2) -> [Cfg_2, Cfg_3]. 'Base' -> []. '' is
// 'Release'. A name the .dproj does not declare falls back to CfgAliasFor.
// The walk stops at Base, at a key with no known parent, or after
// MAX_CFG_DEPTH steps (a cycle guard).
function ConfigChain(const AContent, AConfig: string): TArray<string>;
var
  KeyOfName  : TDictionary<string, string>;
  ParentOfKey: TDictionary<string, string>;
  Name       : string;
  Key        : string;
  Depth      : Integer;
begin
  Result := nil;
  if SameText(AConfig, BASE_KEY) then Exit;
  Name := if AConfig = '' then DEFAULT_CONFIG else AConfig;
  KeyOfName   := TDictionary<string, string>.Create;
  ParentOfKey := TDictionary<string, string>.Create;
  try
    ReadConfigSelectors(AContent, KeyOfName, ParentOfKey, nil);
    if not KeyOfName.TryGetValue(LowerCase(Name), Key) then
      Key := CfgAliasFor(Name);
    Depth := 0;
    while (Key <> '') and not SameText(Key, BASE_KEY) and (Depth < MAX_CFG_DEPTH) do
    begin
      Result := [Key] + Result;
      if not ParentOfKey.TryGetValue(LowerCase(Key), Key) then Key := '';
      Inc(Depth);
    end;
  finally
    ParentOfKey.Free;
    KeyOfName.Free;
  end;
end;

function DprojGroupChain(const AContent, APlatform, AConfig: string): TArray<string>;
var
  Key: string;
begin
  Result := [BASE_KEY, BASE_KEY + '_' + APlatform];
  for Key in ConfigChain(AContent, AConfig) do
    Result := Result + [Key, Key + '_' + APlatform];
end;

function DprojEffectiveDefines(const AContent, APlatform, AConfig: string): TArray<TDprojDefine>;
var
  Step   : TPropertyStep;
  Part   : string;
  Sym    : string;
  Val    : string;
  Def    : TDprojDefine;
  Order  : TList<TDprojDefine>;
  Seen   : TDictionary<string, Integer>;
  Idx    : Integer;
begin
  // MSBuild applies, in order: Base, Base_<P>, then each config of the chain
  // from the root ancestor down, each followed by its own _<P> group. The two
  // platform groups were missed until 2026-09-23 (Micronite2027's EUREKALOG);
  // REPLACE semantics and the name -> Cfg_N mapping until 2026-10-25 (X5).
  Order := TList<TDprojDefine>.Create;
  Seen  := TDictionary<string, Integer>.Create;
  try
    for Step in PropertySteps(AContent, APlatform, AConfig, 'DCC_Define') do
    begin
      // No recursion token: this group's value IS the set from here on.
      if not ContainsText(Step.Value, RECURSION_TOKEN) then
      begin
        Order.Clear;
        Seen.Clear;
      end;
      for Part in Step.Value.Split([';']) do
      begin
        Sym := Trim(Part);
        // Drop blanks and MSBuild property references, the recursion token
        // included -- a macro cannot be expanded here.
        if (Sym = '') or StartsStr('$(', Sym) then Continue;
        // Lane INC2: 'DEBUG2=3' defines DEBUG2 and carries the value 3.
        SplitDefineToken(Trim(Part), Sym, Val);
        if Sym = '' then Continue;
        if Seen.TryGetValue(LowerCase(Sym), Idx) then
        begin
          Def := Order[Idx];
          if IndexText(Step.Group, Def.Groups) < 0 then Def.Groups := Def.Groups + [Step.Group];
          if Val <> '' then Def.Value := Val;
          Order[Idx] := Def;
          Continue;
        end;
        Seen.Add(LowerCase(Sym), Order.Count);
        Def.Name   := Sym;
        Def.Value  := Val;
        Def.Group  := Step.Group;
        Def.Groups := [Step.Group];
        Order.Add(Def);
      end;
    end;
    Result := Order.ToArray;
  finally
    Seen.Free;
    Order.Free;
  end;
end;

function DprojUnitScopes(const AContent: string): TArray<string>;
const
  SCOPE_TOKEN = '$(DCC_Namespace)';
var
  Above: TArray<string>;

  procedure Take(const AName: string);
  begin
    if (AName <> '') and (IndexText(AName, Result) < 0) then Result := Result + [AName];
  end;

begin
  Result := nil;
  for var LValue: TMatch in TRegEx.Matches(AContent, '<DCC_Namespace\b[^>]*>([^<]*)</DCC_Namespace>', [roIgnoreCase]) do
  begin
    Above := Result;
    Result := nil;
    for var LPart: string in LValue.Groups[1].Value.Split([';']) do
      if SameText(Trim(LPart), SCOPE_TOKEN) then
        for var LName: string in Above do Take(LName)
      else
        Take(Trim(LPart));
    for var LName: string in Above do Take(LName);
  end;
end;

function DprojConfigNames(const AContent: string): TArray<string>;
var
  KeyOfName  : TDictionary<string, string>;
  ParentOfKey: TDictionary<string, string>;
  Names      : TList<string>;
begin
  KeyOfName   := TDictionary<string, string>.Create;
  ParentOfKey := TDictionary<string, string>.Create;
  Names       := TList<string>.Create;
  try
    ReadConfigSelectors(AContent, KeyOfName, ParentOfKey, Names);
    Result := Names.ToArray;
  finally
    Names.Free;
    ParentOfKey.Free;
    KeyOfName.Free;
  end;
end;

function DprojEnabledPlatforms(const AContent: string): TArray<string>;
var
  M: TMatch;
begin
  Result := nil;
  M := TRegEx.Match(AContent, PLATFORM_ENABLED_PATTERN, [roIgnoreCase]);
  while M.Success do
  begin
    Result := Result + [M.Groups[1].Value];
    M := M.NextMatch;
  end;
end;

function SplitDefineToken(const AToken: string; out AName, AValue: string): Boolean;
var
  Eq: Integer;
begin
  Eq := Pos('=', AToken);
  if Eq = 0 then
  begin
    AName  := Trim(AToken);
    AValue := '';
  end
  else
  begin
    AName  := Trim(Copy(AToken, 1, Eq - 1));
    AValue := Trim(Copy(AToken, Eq + 1, MaxInt));
  end;
  Result := AValue <> '';
end;

const
  // dcc's default switch states (letter + sign), no option and no directive.
  DEFAULT_SWITCHES: array[0..18] of string = (
    'b-', 'c+', 'd+', 'g+', 'h+', 'i+', 'j-', 'l+', 'm-', 'o+',
    'p+', 'q-', 'r-', 't-', 'u-', 'v+', 'w-', 'x+', 'y+');
  // The .dproj property that sets each switch, and its letter. Parallel arrays.
  SWITCH_PROPERTIES: array[0..18] of string = (
    'DCC_FullBooleanEvaluations', 'DCC_AssertionsAtRuntime', 'DCC_DebugInformation',
    'DCC_ImportedDataReferences', 'DCC_LongStrings', 'DCC_IOChecking',
    'DCC_WriteableConstants', 'DCC_LocalDebugSymbols', 'DCC_RunTimeTypeInfo',
    'DCC_Optimize', 'DCC_OpenStringParams', 'DCC_IntegerOverflowCheck',
    'DCC_RangeChecking', 'DCC_TypedAtParameter', 'DCC_PentiumSafeDivide',
    'DCC_StrictVarStrings', 'DCC_GenerateStackFrames', 'DCC_ExtendedSyntax',
    'DCC_SymbolReferenceInfo');
  SWITCH_PROPERTY_LETTERS: array[0..18] of string = (
    'b', 'c', 'd', 'g', 'h', 'i', 'j', 'l', 'm', 'o',
    'p', 'q', 'r', 't', 'u', 'v', 'w', 'x', 'y');

function CompilerNumerics: TArray<TPair<string, Integer>>;
begin
  // PR #8: both follow TargetCompilerVersion (37 for Delphi 13, 33 for 10.3).
  Result := [TPair<string, Integer>.Create('compilerversion', GTargetCompilerVersion),
             TPair<string, Integer>.Create('rtlversion', GTargetCompilerVersion)];
end;

function CompilerDefaultSwitches: TArray<TPair<string, Boolean>>;
var
  S: string;
begin
  Result := nil;
  for S in DEFAULT_SWITCHES do
    Result := Result + [TPair<string, Boolean>.Create(S[1], S[2] = '+')];
end;

function DprojEffectiveSwitches(const AContent, APlatform, AConfig: string): TArray<TPair<string, Boolean>>;
var
  Steps: TArray<TPropertyStep>;
  Last : string;
  K    : Integer;
begin
  Result := nil;
  for K := Low(SWITCH_PROPERTIES) to High(SWITCH_PROPERTIES) do
  begin
    Steps := PropertySteps(AContent, APlatform, AConfig, SWITCH_PROPERTIES[K]);
    if Steps = nil then Continue;
    Last := Trim(Steps[High(Steps)].Value);
    Result := Result + [TPair<string, Boolean>.Create(SWITCH_PROPERTY_LETTERS[K],
      not (SameText(Last, 'false') or (Last = '0')))];
  end;
end;

function BuiltinsProfile(const APlatform: string): TDefineProfile;
begin
  Result.Defines        := PlatformBuiltins(APlatform);
  Result.NumericDefines := CompilerNumerics;
  Result.Switches       := CompilerDefaultSwitches;
end;

// Adds each ';'-separated symbol of AValue (quotes dropped) to AList, lowercased, once.
procedure AddLegacyDefineList(const AValue: string; const AList: TList<string>);
var
  Token  : string;
  Name   : string;
  Ignored: string; // dl:ok local-only-out-arg@e8eb -- REVIEWED 2026-12-23 DOFDEFINES26: SplitDefineToken's value out-param; legacy defines carry names only
begin
  for Token in AValue.Replace('"', '').Split([';']) do
  begin
    SplitDefineToken(Token, Name, Ignored);
    Name := LowerCase(Trim(Name));
    if (Name <> '') and not AList.Contains(Name) then AList.Add(Name);
  end;
end;

// The trimmed lines of a legacy options file, nil when it cannot be read.
function LegacyFileLines(const APath: string): TArray<string>;
begin
  try
    Result := TSourceFile.ReadAllLines(APath);
  except
    on Exception do Result := nil; // dl:ok catch-all-not-handled@b89c -- REVIEWED 2026-12-23 DOFDEFINES26: contract is never-raises; an unreadable .cfg / .dof is treated as absent
  end;
  for var K: Integer := 0 to High(Result) do Result[K] := Trim(Result[K]);
end;

function LegacyProjectDefines(const AProgramFile: string): TArray<string>;
const
  DOF_SECTION = '[directories]';
  DOF_KEY     = 'conditionals=';
  CFG_DASH    = '-D';
  CFG_SLASH   = '/D';
var
  Ext    : string;
  CfgPath: string;
  DofPath: string;
  Line   : string;
  Section: string;
  List   : TList<string>;
begin
  Result := nil;
  Ext := ExtractFileExt(AProgramFile);
  if not (SameText(Ext, '.dpr') or SameText(Ext, '.dpk')) then Exit;
  if FileExists(ChangeFileExt(AProgramFile, '.dproj')) then Exit;
  CfgPath := ChangeFileExt(AProgramFile, '.cfg');
  DofPath := ChangeFileExt(AProgramFile, '.dof');
  List := TList<string>.Create;
  try
    if FileExists(CfgPath) then
    begin
      for Line in LegacyFileLines(CfgPath) do
        if StartsText(CFG_DASH, Line) or StartsText(CFG_SLASH, Line) then
          AddLegacyDefineList(Copy(Line, Length(CFG_DASH) + 1, MaxInt), List);
    end
    else if FileExists(DofPath) then
    begin
      Section := '';
      for Line in LegacyFileLines(DofPath) do
        if Line.StartsWith('[') then Section := LowerCase(Line)
        else if (Section = DOF_SECTION) and StartsText(DOF_KEY, Line) then
          AddLegacyDefineList(Copy(Line, Length(DOF_KEY) + 1, MaxInt), List);
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;
function ProfileFromDproj(const ADprojPath, APlatform, AConfig: string): TDefineProfile;
var
  Seen   : TDictionary<string, Byte>;
  Order  : TList<string>;
  Content: string;
  Sym    : string;
  Def    : TDprojDefine;
  Num    : Integer;
begin
  Result.Defines := nil;
  // Lane INC2: the compiler's own values first; the .dproj's override them.
  Result.NumericDefines := CompilerNumerics;
  Result.Switches       := CompilerDefaultSwitches;

  Seen  := TDictionary<string, Byte>.Create;
  Order := TList<string>.Create;
  try
    // Platform built-ins are always present: the compiler sets them, so no
    // DCC_Define -- not even a replacing one -- can remove them.
    for Sym in PlatformBuiltins(APlatform) do
      if not Seen.ContainsKey(Sym) then
      begin
        Seen.Add(Sym, 0);
        Order.Add(Sym);
      end;

    // Layer the .dproj-derived defines on top when the file is present + parses.
    if (ADprojPath <> '') and TFile.Exists(ADprojPath) then
    begin
      Content := '';
      try
        Content := TSourceFile.ReadAllText(ADprojPath);
      except  // dl:ok bare-except@6eed -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
        Content := ''; // unparseable/unreadable -> builtins only (no raise)
      end;
      for Def in DprojEffectiveDefines(Content, PlatformGroupSuffix(APlatform), AConfig) do
      begin
        Sym := LowerCase(Def.Name);
        if not Seen.ContainsKey(Sym) then
        begin
          Seen.Add(Sym, 0);
          Order.Add(Sym);
        end;
        // Lane INC2: DEBUG2=3 -> {$IF DEBUG2 = 3}. A non-integer value only defines.
        if (Def.Value <> '') and TryStrToInt(Def.Value, Num) then
          Result.NumericDefines := Result.NumericDefines + [TPair<string, Integer>.Create(Sym, Num)];
      end;
      Result.Switches := Result.Switches +
        DprojEffectiveSwitches(Content, PlatformGroupSuffix(APlatform), AConfig);
    end;

    Result.Defines := Order.ToArray;
  finally
    Order.Free;
    Seen.Free;
  end;
end;

end.
