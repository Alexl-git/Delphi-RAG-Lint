unit DRagLint.Lint.DataModuleFormGlobal;

{ The `datamodule-form-global` project rule (1.42 lane ruleset): a unit that declares a TDataModule
  descendant reads or writes another unit's global form variable. The data layer now needs that form
  to exist and to have been created -- the "FormGlobal coupling in data modules" of the old ROADMAP
  candidate list. ON since 1.52 (DEFAULTS); reviewed again in 1.67 (DATAMOD-2, data-module rules D2): the
  message also counts the module's .dfm properties that name a component of that form (Connection =
  frmMain.IBD, DATAMOD-0 gap G9), and RelatedFile / RelatedLine carry the form variable's declaration, which
  datamodule-ui-unit-in-uses reads so one place gets one finding.

  A store rule because only the index knows both ends: which classes descend from TDataModule and
  which unit-level vars are typed by a TForm descendant, across units.

  Name-keyed on purpose (refs of kind read / write carry no symbol id), so three checks keep a
  homonym out: the name is bare (no receiver), the declaring file names no symbol of that spelling
  of its own (a field or local of the same name wins in scope), and the data module's unit lists
  the unit that declares the form variable in its uses clause. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>The rule id, as `rules --json`, `--rule` and dl:ok markers spell it.</summary>
  DATAMODULE_FORM_GLOBAL_RULE = 'datamodule-form-global';

/// <summary>Runs the rule over a project index.</summary>
/// <param name="AStore">The project index; nil yields no findings.</param>
/// <param name="ALibraryStore">The platform library index, or nil. It answers which library classes
/// are forms, so a form descending from TdxRibbonForm counts (measured: the only form of Loader2025).
/// Without it only the well-known form bases (TForm, TdxForm, TdxRibbonForm, TJvForm ..) count.</param>
/// <returns>One 'datamodule-form-global' hint per (data module unit, form variable), anchored at
/// the first reference; the message counts the references.</returns>
/// <remarks>
/// Not thread-safe. A form variable named only inside an inactive {$IFDEF} branch has no
/// ref and is not reported. T10 (v1511, measured on a Loader2025 copy): 75 findings, all real data-module
/// reaches into its one form, which descends from TdxRibbonForm; since 2.10 they need no platform library.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectRules.TProjectLintRules.Run (DRagLint.Lint.ProjectRules.pas), DRagLint.V167.DataModule.TV167DataModuleRules.CheckProject (DRagLint.V167.DataModule.pas)</para>
/// <para>Calls: Default, DfmBindingNote, DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.LoadFormVars, DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.LoadModules, DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.ScanModule, Format, IsFormType, LowerCase, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetEnumerator, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, Trim, UpperCase, VarVisibleFrom</para>
/// <para>Returns: nil; Findings.ToArray</para>
/// <seealso cref="DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.LoadFormVars"/>
/// <seealso cref="DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.LoadModules"/>
/// <seealso cref="DRagLint.Lint.DataModuleFormGlobal.CollectDataModuleFormGlobal.ScanModule"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CollectDataModuleFormGlobal(const AStore: ISymbolStore; const ALibraryStore: ISymbolStore = nil): TArray<TLintFinding>;

implementation

uses
  DRagLint.Sql.WideBind,
  DRagLint.Lint.InReach,
  System.SysUtils
  , System.IOUtils
  , System.Generics.Collections
  , FireDAC.Comp.Client
  , FireDAC.Stan.Param
  , DRagLint.Storage.SQLite
  ;

const
  DFM_EXT    = '.dfm';
  KIND_CLASS = 'class';
  KIND_VAR   = 'var';
  KIND_UNIT  = 'unit';
  REF_READ   = 'read';
  REF_WRITE  = 'write';
  ANCESTOR_DATA_MODULE = 'TDataModule';
  { 2.10: the form bases of the common third-party libraries stand here too, so the rule finds such a form without a library index }
  ANCESTORS_FORM: array[0..7] of string = ('TForm', 'TCustomForm', 'TdxForm', 'TdxCustomForm', 'TdxRibbonForm', 'TdxCustomRibbonForm', 'TdxFluentDesignForm', 'TJvForm');

function CollectDataModuleFormGlobal(const AStore, ALibraryStore: ISymbolStore): TArray<TLintFinding>;
var
  ModuleFiles: TDictionary<Int64, string>;  { file id -> name of the data module class it declares }
  FormTypes  : TDictionary<string, Boolean>;
  FormVars   : TDictionary<string, TArray<TSymbol>>; { lower var name -> the form-typed vars so named }
  UnitNames  : TDictionary<Int64, string>;  { unit symbol id -> lower-case unit name }
  Findings   : TList<TLintFinding>;

  procedure LoadModules;
  begin
    var Names: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var N in AStore.FindDescendantNames(ANCESTOR_DATA_MODULE) do Names.AddOrSetValue(LowerCase(N), True);
      if Names.Count = 0 then Exit;
      for var C in AStore.FindSymbolsByKind(KIND_CLASS, False, MaxInt) do
        if Names.ContainsKey(LowerCase(C.Name)) then ModuleFiles.AddOrSetValue(C.FileId, C.Name);
    finally
      Names.Free;
    end;
  end;

  { AType is a class of the project in sight of AFileId with a known form name in its ancestor closure, which names also an
    ancestor that only the library set can resolve (TdxRibbonForm); or a known form name when the file sees no such class. }
  function IsFormType(const AType: string; AFileId: Int64): Boolean;
  begin
    var IsOwn: Boolean:= False;
    for var C in NamedInReach(AStore, AFileId, AType) do
    begin
      if C.Kind = skClass then IsOwn:= True;
      for var A in AStore.GetTransitiveAncestors(C.Id) do
        if FormTypes.ContainsKey(LowerCase(A.Name)) then Exit(True);
    end;
    Result:= not IsOwn and FormTypes.ContainsKey(LowerCase(AType));
  end;

  procedure LoadFormVars;
  begin
    for var A in ANCESTORS_FORM do
    begin
      FormTypes.AddOrSetValue(LowerCase(A), True);
      for var N in AStore.FindDescendantNames(A) do FormTypes.AddOrSetValue(LowerCase(N), True);
      if ALibraryStore <> nil then
        for var N in ALibraryStore.FindDescendantNames(A) do FormTypes.AddOrSetValue(LowerCase(N), True);
    end;
    for var U in AStore.FindSymbolsByKind(KIND_UNIT, False, MaxInt) do UnitNames.AddOrSetValue(U.Id, LowerCase(U.Name));
    for var V in AStore.FindSymbolsByKind(KIND_VAR, False, MaxInt) do
    begin
      if not IsFormType(Trim(V.Signature), V.FileId) then Continue;
      if not UnitNames.ContainsKey(V.ParentId) then Continue; { a unit-level var, not a local or a field }
      var Key: string:= LowerCase(V.Name);
      var List: TArray<TSymbol>;
      if not FormVars.TryGetValue(Key, List) then List:= nil;
      FormVars.AddOrSetValue(Key, List + [V]);
    end;
  end;

  { The form var this name resolves to through AFileId's uses clause; False when none does. }
  function VarVisibleFrom(AFileId: Int64; const AVars: TArray<TSymbol>; out AVar: TSymbol): Boolean;
  begin
    Result:= False;
    AVar:= Default(TSymbol);
    var Uses_: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    try
      for var U in AStore.GetUnitUsesForFile(AFileId) do Uses_.AddOrSetValue(LowerCase(U.UnitName), True);
      for var V in AVars do
      begin
        if Uses_.ContainsKey(UnitNames[V.ParentId]) then
        begin
          AVar:= V;
          Exit(True);
        end;
      end;
    finally
      Uses_.Free;
    end;
  end;

  { v167 DATAMOD-2 (DATAMOD-0 gap G9): the module's own .dfm properties that name a component of that form
    (Connection = frmMain.IBD) -- the coupling its code references do not show. '' when there is none, or the store
    is not an SQLite index. }
  function DfmBindingNote(const AUnitPath, AFormVar: string): string;
  begin
    Result:= '';
    if (AStore as TObject) is not TSQLiteSymbolStore then Exit;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= (AStore as TSQLiteSymbolStore).GetConnection;
      Q.SQL.Text:= 'SELECT o.name AS obj, p.name AS prop, p.value_text AS val FROM dfm_properties p ' +
        'JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal JOIN files f ON f.id = p.file_id ' +
        'WHERE f.path = :dfm COLLATE NOCASE AND p.value_kind = ''ident'' AND UPPER(SUBSTR(p.value_text, 1, :n)) = :pfx ' +
        'ORDER BY p.start_line, p.start_col';
      BindText(Q.ParamByName('dfm'), TPath.ChangeExtension(AUnitPath, DFM_EXT));
      Q.ParamByName('n').AsInteger:= Length(AFormVar) + 1;
      BindText(Q.ParamByName('pfx'), UpperCase(AFormVar + '.'));
      Q.Open;
      var N: Integer:= 0;
      var First: string:= '';
      while not Q.Eof do
      begin
        Inc(N);
        if First = '' then
          First:= Format('%s.%s = %s', [Q.Fields[0].AsString, Q.Fields[1].AsString, Q.Fields[2].AsString]);
        Q.Next;
      end;
      if N > 0 then
        Result:= Format(' Its .dfm also binds %d component(s) of %s (%s%s).', [N, AFormVar, First,
          if N > 1 then ', ...' else '']);
    finally
      Q.Free;
    end;
  end;

  procedure ScanModule(AFileId: Int64; const AModule: string);
  begin
    var Path: string:= AStore.GetFilePath(AFileId);
    var Own: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
    var First: TDictionary<string, TReference>:= TDictionary<string, TReference>.Create;
    var Count: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var S in AStore.FindSymbolsByFile(Path) do Own.AddOrSetValue(LowerCase(S.Name), True);
      for var R in AStore.GetReferencesFromFile(AFileId) do
      begin
        if ((R.Kind <> REF_READ) and (R.Kind <> REF_WRITE)) or (R.ReceiverText <> '') then Continue;
        var Key: string:= LowerCase(R.NameText);
        if Own.ContainsKey(Key) or not FormVars.ContainsKey(Key) then Continue;
        var Hits: Integer;
        if not Count.TryGetValue(Key, Hits) then
        begin
          Hits:= 0;
          First.Add(Key, R);
        end;
        Count.AddOrSetValue(Key, Hits + 1);
      end;
      for var Pair in First do
      begin
        var V: TSymbol;
        if not VarVisibleFrom(AFileId, FormVars[Pair.Key], V) then Continue;
        var F: TLintFinding:= Default(TLintFinding);
        F.RuleId   := DATAMODULE_FORM_GLOBAL_RULE;
        F.Severity := 'hint';
        F.FilePath := Path;
        F.StartLine:= Pair.Value.StartLine;
        F.StartCol := Pair.Value.StartCol;
        F.EndLine  := Pair.Value.EndLine;
        F.EndCol   := Pair.Value.EndCol;
        F.Message  := Format('Data module %s reaches the global form variable %s (%s, %s) %d time(s) -- '
          + 'the data layer now needs that form to exist. Pass what it needs in, or raise an event the form handles.',
          [AModule, V.Name, Trim(V.Signature), TPath.GetFileName(AStore.GetFilePath(V.FileId)), Count[Pair.Key]])
          + DfmBindingNote(Path, V.Name);  // dl:ok query-in-loop@560a -- REVIEWED 2026-12-05 DATAMOD-2: one small SELECT per finding (one per data module and form variable: 75 on Loader2025), each on one .dfm by path
        { v167 DATAMOD-2: the form variable's declaration, so datamodule-ui-unit-in-uses can leave its unit to this
          finding (one finding per place) }
        F.RelatedFile:= AStore.GetFilePath(V.FileId);
        F.RelatedLine:= V.StartLine;
        Findings.Add(F);
      end;
    finally
      Count.Free;
      First.Free;
      Own.Free;
    end;
  end;

begin
  Result:= nil;
  if AStore = nil then Exit;
  ModuleFiles:= TDictionary<Int64, string>.Create;
  FormTypes  := TDictionary<string, Boolean>.Create;
  FormVars   := TDictionary<string, TArray<TSymbol>>.Create;
  UnitNames  := TDictionary<Int64, string>.Create;
  Findings   := TList<TLintFinding>.Create;
  try
    LoadModules;
    if ModuleFiles.Count = 0 then Exit;
    LoadFormVars;
    if FormVars.Count = 0 then Exit;
    for var Pair in ModuleFiles do ScanModule(Pair.Key, Pair.Value);
    Result:= Findings.ToArray;
  finally
    Findings.Free;
    UnitNames.Free;
    FormVars.Free;
    FormTypes.Free;
    ModuleFiles.Free;
  end;
end;

end.
