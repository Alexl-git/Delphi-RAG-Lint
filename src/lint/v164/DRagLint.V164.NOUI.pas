unit DRagLint.V164.NOUI;

{ Wave v164 (1.64.0-alpha) lane NOUI -- the project-wide rule form-no-ui-path (PLAN-RULES-165 D1,
  owner request 2026-11-30): a form of the program that no menu / click path from the main form
  reaches. DRagLint.V164.NOUI.Support holds the check; it reuses the forms-csv walker
  (DRagLint.FormsMap), never a second implementation. Called only by DRagLint.V151.Dispatch (the ONE
  provider mechanism; v164 lanes reuse the DRagLint.V151.Api types). ON by default, lint-all only. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v164 lane NOUI; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV164NoUiRules = class
  public
    /// <summary>Declares the rule id form-no-ui-path (project-wide, warning, ON by default).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up; must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check; the lane has none (the rule is project-wide).</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the sibling form file; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckProject"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Raw-bytes check; the lane has none.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from.</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Always nil.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.Catalog"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckFile"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check: one form-no-ui-path finding per form of the program that the
    /// forms-csv walker leaves unresolved and that no class registry, by-name lookup, popupForms
    /// entry or .dpr show can open.</summary>
    /// <param name="ACtx">The project; Store is the index the walker reads.</param>
    /// <returns>Findings on each form's class declaration; nil when the rule is off, the project is
    /// not a program or has no forms.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.IsEnabled, DRagLint.V151.Api.TV151ProjectCtx.Wants, DRagLint.V164.NOUI.Support.TNoUiPath.Run, System.SysUtils.SameText/2</para>
    /// <para>Returns: nil; TNoUiPath.Run(ACtx.Store, ACtx.ProjectPath, ACtx.FilePaths)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsEnabled"/>
    /// <seealso cref="DRagLint.V151.Api.TV151ProjectCtx.Wants"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.Run"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.V164.NOUI.TV164NoUiRules.Catalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.V164.NOUI.Support
  ;

class procedure TV164NoUiRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_FORM_NO_UI_PATH, 'project-wide', 'warning', 'A form of the program that no menu / '
    + 'click path from the main form reaches (forms-csv walker: unresolved). A form named in a class registry, '
    + 'factory or TFormClass array, looked up by name, declared in popupForms or shown from the .dpr is a possible '
    + 'caller and not reported; a form only a timer / action opens is not this rule. lint-all only', False));
end;

class function TV164NoUiRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@b7ea -- fixed TV151 frame hook signature; the rule is project-wide
begin
  Result:= nil;
end;

class function TV164NoUiRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@6b58 -- fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164NoUiRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@409a -- fixed TV151 frame hook signature; the lane has no check here
begin
  Result:= nil;
end;

class function TV164NoUiRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.Store = nil) or not ACtx.Wants(RULE_FORM_NO_UI_PATH) then Exit;
  if not (SameText(ACtx.NarrowRule, RULE_FORM_NO_UI_PATH) or ACtx.Cfg.IsEnabled(RULE_FORM_NO_UI_PATH)) then Exit;
  Result:= TNoUiPath.Run(ACtx.Store, ACtx.ProjectPath, ACtx.FilePaths);
end;

end.
