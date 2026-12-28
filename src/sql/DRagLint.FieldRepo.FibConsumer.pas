unit DRagLint.FieldRepo.FibConsumer;

{ drag-lint 1.63 -- lane RG-FIB (PLAN-163 N1): `repo gen-fib-consumer`, the generated consumer of ONE FIB$
  registry table that now lives in the field repository (DL_FIELDS_INFO, DL_DATASETS_INFO, DL_ENUMVALUES,
  DL_ERROR_MESSAGES). Two shapes, chosen per table:
    const -- a unit with the rows as a compile-time array of records (DRagLint.FieldRepo.ConstGen) plus a
             Find<Stem>Row(key) function: in RAM, no dataset, no database;
    dfm   -- a data module whose TFDMemTable carries the rows in its form (DRagLint.FieldRepo.ConstDataModule)
             plus a Locate<Stem>Row(module, key) function: slower to load, but a dataset.
  Both keep the repository mark of `repo gen-const`, so `repo check-const` tells when a consumer is stale.
  The readers `repo fib-readers` lists are the code a consumer replaces. Nothing is written to Firebird. }

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client;

type
  /// <summary>Raised for a bad option: an unknown table, a table that is not a FIB$ registry table, a unit or
  /// module name that is not an identifier, or an unknown mode.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoFibConsumer.RunRepoFibConsumerVerb (DRagLint.CLI.RepoFibConsumer.pas) ?, DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas), DRagLint.FieldRepo.FibConsumer.ParseFibConsumerMode (DRagLint.FieldRepo.FibConsumer.pas), DRagLint.FieldRepo.FibConsumer.ResolveFibTable (DRagLint.FieldRepo.FibConsumer.pas), DRagLint.FieldRepo.FibConsumer.Splice (DRagLint.FieldRepo.FibConsumer.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoFibConsumer, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFibConsumerError = class(Exception);

  /// <summary>Shape of a generated consumer.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibConsumer.pas) ?, DRagLint.FieldRepo.FibConsumer.ParseFibConsumerMode (DRagLint.FieldRepo.FibConsumer.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibConsumerMode = (
    /// <summary>A unit with a constant array of records and a Find function.</summary>
    fcmConst,
    /// <summary>A data module with a pre-filled TFDMemTable (form text) and a Locate function.</summary>
    fcmDfm);

  /// <summary>What to generate.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibConsumer.pas) ?, DRagLint.CLI.RepoFibConsumer.Generate (DRagLint.CLI.RepoFibConsumer.pas) ?, DRagLint.CLI.RepoFibConsumer.RunRepoFibConsumerVerb (DRagLint.CLI.RepoFibConsumer.pas), DRagLint.CLI.RepoFibConsumer.UsageError (DRagLint.CLI.RepoFibConsumer.pas) ?, DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas) ?</para>
  /// <para>Used in units: DRagLint.CLI.RepoFibConsumer, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibConsumerOptions = record
    /// <summary>The table: its DL_ name or its FIB$ name, case-insensitive.</summary>
    Table: string;
    /// <summary>Shape of the consumer.</summary>
    Mode: TFibConsumerMode;
    /// <summary>Name of the generated unit; must be a Pascal identifier.</summary>
    UnitName: string;
    /// <summary>Data module name (fcmDfm only); '' means 'dm' + the table stem, e.g. dmErrorMessages.</summary>
    ModuleName: string;
    /// <summary>Base name of the source repository, written into the header comment.</summary>
    SourceName: string;
  end;

  /// <summary>The generated text.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibConsumer.pas) ?, DRagLint.CLI.RepoFibConsumer.Generate (DRagLint.CLI.RepoFibConsumer.pas) ?, DRagLint.FieldRepo.FibConsumer.GenFibConsumer (DRagLint.FieldRepo.FibConsumer.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoFibConsumer, DRagLint.FieldRepo.FibConsumer</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibConsumerSource = record
    /// <summary>The unit source: 7-bit ASCII, CRLF.</summary>
    Pas: string;
    /// <summary>The form text of the data module (fcmDfm); '' for fcmConst.</summary>
    Dfm: string;
  end;

/// <summary>Reads a --mode value.</summary>
/// <param name="pText">'const' or 'dfm', case-insensitive.</param>
/// <returns>The mode.</returns>
/// <exception cref="EFibConsumerError">Any other text.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoFibConsumer.RunRepoFibConsumerVerb (DRagLint.CLI.RepoFibConsumer.pas)</para>
/// <para>Calls: System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2</para>
/// <para>Returns: VMode</para>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseFibConsumerMode(const pText: string): TFibConsumerMode;


/// <summary>Generates the consumer of one FIB$ registry table.</summary>
/// <param name="pConn">Open repository connection (read only); never modified.</param>
/// <param name="pOptions">Table, mode, unit name, module name, source name.</param>
/// <returns>The unit (and, for fcmDfm, the form): identical bytes for identical repository content.</returns>
/// <exception cref="EFibConsumerError">The table is unknown for the repository's schema version or is not one of
/// the four FIB$ registry tables; a name is not an identifier.</exception>
/// <exception cref="EConstGenError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule: data module name "; via DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule: the class T; via DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule: unit name " (+1 more)</exception>
/// <remarks>
/// The data part is exactly what `repo gen-const` (fcmConst) or `repo gen-const --datamodule` (fcmDfm)
/// writes for that one table; the finder is added before `implementation` and implemented before `end.`.
/// Keys compare case-sensitively, as Firebird compares the FIB$ key columns. Not thread-safe over one
/// connection.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoFibConsumer.Generate (DRagLint.CLI.RepoFibConsumer.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule, DRagLint.FieldRepo.ConstGen.CountConstRows, DRagLint.FieldRepo.ConstGen.GenRepoConstUnit, DRagLint.FieldRepo.ConstGen.IsPasIdent, DRagLint.FieldRepo.FibConsumer.ConstFinder, DRagLint.FieldRepo.FibConsumer.DfmLocator, DRagLint.FieldRepo.FibConsumer.FibConsumerStem, DRagLint.FieldRepo.FibConsumer.ResolveFibTable, DRagLint.FieldRepo.FibConsumer.Splice, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.RaiseOuterException</para>
/// <para>Returns: Default(TFibConsumerSource)</para>
/// <para>Catches: EConstGenError (swallowed)</para>
/// <seealso cref="DRagLint.FieldRepo.ConstDataModule.GenRepoDataModule"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.CountConstRows"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.GenRepoConstUnit"/>
/// <seealso cref="DRagLint.FieldRepo.ConstGen.IsPasIdent"/>
/// <seealso cref="DRagLint.FieldRepo.FibConsumer.ConstFinder"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenFibConsumer(pConn: TFDConnection; const pOptions: TFibConsumerOptions): TFibConsumerSource;

implementation

uses
  System.StrUtils,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.ConstGen,
  DRagLint.FieldRepo.ConstDataModule;

const
  CRLF = #13#10;
  FIB_PREFIX = 'FIB$';
  REPO_PREFIX = 'DL_';
  MODULE_PREFIX = 'dm';
  PARAM_PREFIX = 'p';
  GEN_CONST_LINE = '// Generated by drag-lint repo gen-const -- do not edit.';
  GEN_FIB_LINE = '// Generated by drag-lint repo gen-fib-consumer -- do not edit.';
  IMPL_LINE = CRLF + 'implementation' + CRLF;
  UNIT_END = CRLF + 'end.' + CRLF;
  MODE_NAMES: array[TFibConsumerMode] of string = ('const', 'dfm');

function ParseFibConsumerMode(const pText: string): TFibConsumerMode;
var
  VMode: TFibConsumerMode;
begin
  for VMode := Low(TFibConsumerMode) to High(TFibConsumerMode) do
    if SameText(pText, MODE_NAMES[VMode]) then
      Exit(VMode);
  raise EFibConsumerError.Create('mode "' + pText + '" is not const or dfm');
end;

{ CONSTRAINT_NAME -> ConstraintName }
function CamelWords(const pName: string): string;
var
  VPart: string;
begin
  Result := '';
  for VPart in pName.Split(['_'], TStringSplitOptions.ExcludeEmpty) do
    Result := Result + UpperCase(Copy(VPart, 1, 1)) + LowerCase(Copy(VPart, 2, MaxInt));
end;

{ DL_ERROR_MESSAGES -> ErrorMessages: DL_ dropped, each word capitalised. }
function FibConsumerStem(const pTableName: string): string;
begin
  Result := CamelWords(if StartsText(REPO_PREFIX, pTableName) then Copy(pTableName, Length(REPO_PREFIX) + 1, MaxInt)
    else pTableName);
end;

{ The FIB$ registry table pName names (DL_ or FIB$ name) in the repository's own schema version. }
function ResolveFibTable(pConn: TFDConnection; const pName: string): TRepoTable;
var
  VTable: TRepoTable;
begin
  for VTable in RepoTablesFor(RepoSchemaVersion(pConn)) do
    if SameText(VTable.Name, pName) or SameText(VTable.SourceName, pName) then
    begin
      if not StartsText(FIB_PREFIX, VTable.SourceName) then
        raise EFibConsumerError.Create('table ' + VTable.Name + ' does not replace a FIB$ table');
      Exit(VTable);
    end;
  raise EFibConsumerError.Create('unknown table "' + pName + '"');
end;

function PasKeyType(pKind: TRepoColKind): string;
begin
  case pKind of
    rckInteger: Result := 'Integer';
    rckSmallint: Result := 'SmallInt';
    rckBoolean: Result := 'Boolean';
    rckByte: Result := 'Byte';
  else
    Result := 'string';
  end;
end;

function KeyParam(const pColumn: TRepoColumn): string;
begin
  Result := PARAM_PREFIX + CamelWords(pColumn.Name);
end;

{ "const pA: string; const pB: Integer" }
function KeyParams(const pKeys: TArray<TRepoColumn>): string;
var
  VCol: TRepoColumn;
begin
  Result := '';
  for VCol in pKeys do
    Result := Result + IfThen(Result <> '', '; ') + 'const ' + KeyParam(VCol) + ': ' + PasKeyType(VCol.Kind);
end;

function KeyDocs(const pTable: TRepoTable; const pKeys: TArray<TRepoColumn>): string;
var
  VCol: TRepoColumn;
begin
  Result := '';
  for VCol in pKeys do
    Result := Result + '/// <param name="' + KeyParam(VCol) + '">' + VCol.Name + ' of the row (key column of '
      + pTable.Name + ').</param>' + CRLF;
end;

function ConstFinder(const pTable: TRepoTable; pRows: Integer; out pImpl: string): string;
var
  VKeys: TArray<TRepoColumn>;
  VHead, VCond: string;
  VCol: TRepoColumn;
begin
  VKeys := pTable.PkColumns;
  VHead := 'function Find' + FibConsumerStem(pTable.Name) + 'Row(' + KeyParams(VKeys) + '): Integer;';
  Result := '/// <summary>Finds the row of ' + pTable.Name + ' (' + pTable.SourceName + ') with the given primary key.</summary>'
    + CRLF + KeyDocs(pTable, VKeys)
    + '/// <returns>The 0-based row index (primary-key order), or -1 when no row has that key.</returns>' + CRLF
    + '/// <remarks>Linear search over constants, case-sensitive; allocates nothing; thread-safe.</remarks>' + CRLF
    + VHead + CRLF + CRLF;
  if pRows = 0 then
  begin
    pImpl := VHead + CRLF + 'begin' + CRLF + '  Result := -1;' + CRLF + 'end;' + CRLF + CRLF;
    Exit;
  end;
  VCond := '';
  for VCol in VKeys do
    VCond := VCond + IfThen(VCond <> '', ' and ') + '(' + pTable.Name + '_ROWS[I].' + VCol.Name + ' = ' + KeyParam(VCol) + ')';
  pImpl := VHead + CRLF + 'var' + CRLF + '  I: Integer;' + CRLF + 'begin' + CRLF
    + '  for I := Low(' + pTable.Name + '_ROWS) to High(' + pTable.Name + '_ROWS) do' + CRLF
    + '    if ' + VCond + ' then' + CRLF
    + '      Exit(I);' + CRLF
    + '  Result := -1;' + CRLF + 'end;' + CRLF + CRLF;
end;

function DfmLocator(const pTable: TRepoTable; const pModule: string; out pImpl: string; out pVariants: Boolean): string;
var
  VKeys: TArray<TRepoColumn>;
  VHead, VNames, VValues: string;
  VCol: TRepoColumn;
begin
  VKeys := pTable.PkColumns;
  VHead := 'function Locate' + FibConsumerStem(pTable.Name) + 'Row(pModule: T' + pModule + '; ' + KeyParams(VKeys)
    + '): Boolean;';
  Result := '/// <summary>Moves ' + ConstMemTableName(pTable.Name) + ' of pModule to the row of ' + pTable.Name + ' ('
    + pTable.SourceName + ') with the given primary key.</summary>' + CRLF
    + '/// <param name="pModule">The created data module; must not be nil.</param>' + CRLF
    + KeyDocs(pTable, VKeys)
    + '/// <returns>True when a row has that key (the cursor is on it); False leaves the cursor where it was.</returns>'
    + CRLF + '/// <remarks>TDataSet.Locate, case-sensitive. Main thread only, like the data module.</remarks>' + CRLF
    + VHead + CRLF + CRLF;
  VNames := '';
  VValues := '';
  for VCol in VKeys do
  begin
    VNames := VNames + IfThen(VNames <> '', ';') + VCol.Name;
    VValues := VValues + IfThen(VValues <> '', ', ') + KeyParam(VCol);
  end;
  pVariants := Length(VKeys) > 1;
  if pVariants then
    VValues := 'VarArrayOf([' + VValues + '])';
  pImpl := VHead + CRLF + 'begin' + CRLF + '  Result := pModule.' + ConstMemTableName(pTable.Name) + '.Locate('''
    + VNames + ''', ' + VValues + ', []);' + CRLF + 'end;' + CRLF + CRLF;
end;

{ Puts pDecl before the last "implementation" line and pImpl before the final "end."; names the generator. }
function Splice(const pUnit, pDecl, pImpl: string): string;
var
  VImpl, VEnd: Integer;
begin
  VImpl := pUnit.LastIndexOf(IMPL_LINE);
  VEnd := pUnit.LastIndexOf(UNIT_END);
  if (VImpl < 0) or (VEnd < VImpl) then
    raise EFibConsumerError.Create('the generated unit has no implementation section');
  Result := Copy(pUnit, 1, VImpl + Length(CRLF)) + pDecl
    + Copy(pUnit, VImpl + Length(CRLF) + 1, VEnd + Length(CRLF) - VImpl - Length(CRLF)) + pImpl
    + Copy(pUnit, VEnd + Length(CRLF) + 1, MaxInt);
  Result := StringReplace(Result, GEN_CONST_LINE, GEN_FIB_LINE, []);
end;

function GenFibConsumer(pConn: TFDConnection; const pOptions: TFibConsumerOptions): TFibConsumerSource;
var
  VTable: TRepoTable;
  VGen: TConstGenOptions;
  VCounts: TArray<TConstGenCount>;
  VModule, VDecl, VImpl: string;
  VDm: TConstDataModuleSource;
  VVariants: Boolean;
begin
  VTable := ResolveFibTable(pConn, pOptions.Table);
  if not IsPasIdent(pOptions.UnitName) then
    raise EFibConsumerError.Create('unit name "' + pOptions.UnitName + '" is not an identifier');
  VGen := Default(TConstGenOptions);
  VGen.UnitName := pOptions.UnitName;
  VGen.SourceName := pOptions.SourceName;
  VGen.Tables := [VTable.Name];
  Result := Default(TFibConsumerSource);
  try
    if pOptions.Mode = fcmConst then
    begin
      VCounts := CountConstRows(pConn, VGen);
      VDecl := ConstFinder(VTable, VCounts[0].Rows, VImpl);
      Result.Pas := Splice(GenRepoConstUnit(pConn, VGen), VDecl, VImpl);
    end
    else
    begin
      VModule := if pOptions.ModuleName <> '' then pOptions.ModuleName else MODULE_PREFIX + FibConsumerStem(VTable.Name);
      VDm := GenRepoDataModule(pConn, VGen, VModule);
      VDecl := DfmLocator(VTable, VModule, VImpl, VVariants);
      if VVariants then
        VImpl := 'uses' + CRLF + '  System.Variants;' + CRLF + CRLF + VImpl;
      Result.Pas := Splice(VDm.Pas, VDecl, VImpl);
      Result.Dfm := VDm.Dfm;
    end;
  except
    on E: EConstGenError do
      Exception.RaiseOuterException(EFibConsumerError.Create(E.Message));
  end;
end;

end.