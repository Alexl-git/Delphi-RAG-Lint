unit DLT.T4fs16.V153SymidFkClasses;

/// <summary>Twin of run_v153_symid_fk_classes.ps1 (GitHub #18 slice 2, spec A10): every column that holds a symbols.id (the REFERENCES symbols(id) columns of a freshly indexed 3-unit fixture DB, plus the known non-FK holders orm_links.delphi_symbol_id, orm_links.sql_symbol_id, type_ancestors.ancestor_symbol_id) must be classified E / R / D / P in the SYMBOL_ID_COLUMN_CLASSES const of DRagLint.Storage.SQLite.pas, and no classified column may be missing from the schema; a positive control drops one parsed entry in memory and the same check must name it.</summary>
/// <remarks>Twin of run_v153_symid_fk_classes.ps1. Same 6 checks as the runner (1:1); the three labels that print a count or the victim name carry a * for it. Spawned CLI calls (index, sql --json with pragma_foreign_key_list) on a scratch fixture DB; the class list is parsed out of the worktree source with TRegEx (no new verb). Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_symid_fk_classes.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16V153SymidFkClassesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16SymidFkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common,
  DLT.T4fs16.H3Common;

const
  SrcA = 'unit uA;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    procedure Run; virtual;'#10'  end;'#10#10'function Calc(AValue: Integer): Integer;'#10#10 +
    'implementation'#10#10'procedure TBase.Run;'#10'begin'#10'end;'#10#10'function Calc(AValue: Integer): Integer;'#10'begin'#10'  Result := AValue + 1;'#10'end;'#10#10'end.'#10;
  SrcB = 'unit uB;'#10#10'interface'#10#10'uses'#10'  uA;'#10#10'type'#10'  TDerived = class(TBase)'#10'  public'#10'    procedure Run; override;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TDerived.Run;'#10'begin'#10'  Calc(2);'#10'end;'#10#10'end.'#10;
  SrcC = 'unit uC;'#10#10'interface'#10#10'uses'#10'  uA, uB;'#10#10'procedure Go;'#10#10'implementation'#10#10'procedure Go;'#10'var'#10'  D: TDerived;'#10'begin'#10 +
    '  D := TDerived.Create;'#10'  D.Run;'#10'  Calc(3);'#10'end;'#10#10'end.'#10;
  FkQuery = 'SELECT m.name, p."from" FROM sqlite_master m, pragma_foreign_key_list(m.name) p WHERE m.type = ''table'' AND p."table" = ''symbols''';
  ClassRx = 'SYMBOL_ID_COLUMN_CLASSES\s*:\s*array\s*\[[^\]]*\]\s*of\s*string\s*=\s*\((?<body>.*?)\);';
  EntryRx = '''(?<col>[a-z_]+\.[a-z_]+)=(?<cls>[ERDP])''';

type
  TStrSet = TDictionary<string, string>;

/// <summary>The runner's Get-Unclassified: schema columns that are not keys of pMap, in schema order.</summary>
function Unclassified(const pCols: TArray<string>; pMap: TStrSet): TArray<string>;
begin
  Result:= nil;
  for var C: string in pCols do
    if not pMap.ContainsKey(C) then
      Result:= Result + [C];
end;

/// <summary>The runner's Get-Stale: classified columns the schema no longer has, sorted.</summary>
function Stale(const pCols: TArray<string>; pMap: TStrSet): TArray<string>;
begin
  Result:= nil;
  for var K: string in pMap.Keys do
    if not TArray.Contains<string>(pCols, K) then
      Result:= Result + [K];
  TArray.Sort<string>(Result);
end;

function Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(', ', pItems);
end;

procedure TDLT4fs16V153SymidFkClassesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-symidfk');
  try
    Fx.Put('src\uA.pas', SrcA);
    Fx.Put('src\uB.pas', SrcB);
    Fx.Put('src\uC.pas', SrcC);
    var Db: string:= TT4fDb.Guard(Fx.P('fk.sqlite'));
    var Out: string:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]).Both;
    FRec.Add('SANITY: the fixture indexed into a fresh database', TFile.Exists(Db), Out);
    // Every column that REFERENCES symbols(id), plus the holders sqlite_master cannot name.
    var FkSet: TList<string>:= TList<string>.Create;
    try
      for var R: TArray<string> in TS16Sqlite.Rows(Db, FkQuery) do
        if Length(R) >= 2 then
        begin
          var Col: string:= R[0] + '.' + R[1];
          if not FkSet.Contains(Col) then
            FkSet.Add(Col);
        end;
      for var Extra: string in ['orm_links.delphi_symbol_id', 'orm_links.sql_symbol_id', 'type_ancestors.ancestor_symbol_id'] do
      begin
        var Parts: TArray<string>:= Extra.Split(['.']);
        if (StrToIntDef(TS8Sql.Scalar(Db, 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ''' + Parts[0] + ''''), 0) > 0) and
          (StrToIntDef(TS8Sql.Scalar(Db, 'SELECT COUNT(*) FROM pragma_table_info(''' + Parts[0] + ''') WHERE name = ''' + Parts[1] + ''''), 0) > 0) and
          not FkSet.Contains(Extra) then
          FkSet.Add(Extra);
      end;
      FkSet.Sort(TComparer<string>.Construct(function(const A, B: string): Integer
        begin
          Result:= CompareStr(A, B);
        end));
      var SchemaCols: TArray<string>:= FkSet.ToArray;
      FRec.Add('SANITY: the schema holds symbol-id columns (*)', Length(SchemaCols) >= 30, Join(SchemaCols));  // dl:ok magic-literal@c42b -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
      // The class list, parsed out of the source (no debug verb by design).
      var Pas: string:= TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.SQLite.pas'));
      var Classes: TStrSet:= TStrSet.Create;
      try
        var M: TMatch:= TRegEx.Match(Pas, ClassRx, [roSingleLine]);
        if M.Success then
          for var E: TMatch in TRegEx.Matches(M.Groups['body'].Value, EntryRx) do
            Classes.AddOrSetValue(E.Groups['col'].Value, E.Groups['cls'].Value);
        FRec.Add('the SYMBOL_ID_COLUMN_CLASSES const is present in DRagLint.Storage.SQLite.pas', M.Success);
        var Missing: TArray<string>:= Unclassified(SchemaCols, Classes);
        FRec.Add('every symbol-id column is classified E/R/D/P (* columns)', Length(Missing) = 0,
          'unclassified (' + IntToStr(Length(Missing)) + '): ' + Join(Missing));
        var StaleCols: TArray<string>:= Stale(SchemaCols, Classes);
        FRec.Add('no classified column is missing from the schema', Length(StaleCols) = 0, 'stale: ' + Join(StaleCols));
        // POSITIVE CONTROL: drop one entry in memory -- the same check must name it.
        if Classes.Count > 0 then
        begin
          var Keys: TArray<string>:= Classes.Keys.ToArray;
          TArray.Sort<string>(Keys);
          var Victim: string:= Keys[0];
          var Copy: TStrSet:= TStrSet.Create;
          try  // dl:ok nested-try-depth@2e03 -- REVIEWED 2026-12-09 DTEST4F: nesting mirrors the runner try/finally cleanup order
            for var K: string in Classes.Keys do
              if K <> Victim then
                Copy.Add(K, Classes[K]);
            var PcMissing: TArray<string>:= Unclassified(SchemaCols, Copy);
            FRec.Add('POSITIVE CONTROL: dropping ''*'' from the list is reported', (Length(PcMissing) = 1) and (PcMissing[0] = Victim),
              'reported: ' + Join(PcMissing));
          finally
            Copy.Free;
          end;
        end
        else
          FRec.Add('POSITIVE CONTROL: dropping ''*'' from the list is reported', False, 'no entries parsed');
      finally
        Classes.Free;
      end;
    finally
      FkSet.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16V153SymidFkClassesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16V153SymidFkClassesTest.T1S16SymidFkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16SymidFkCheck', ['SANITY: the fixture indexed into a fresh database', 'SANITY: the schema holds symbol-id columns (*)',
    'the SYMBOL_ID_COLUMN_CLASSES const is present in DRagLint.Storage.SQLite.pas', 'every symbol-id column is classified E/R/D/P (* columns)',
    'no classified column is missing from the schema', 'POSITIVE CONTROL: dropping ''*'' from the list is reported']);
  TDUnitX.RegisterTestFixture(TDLT4fs16V153SymidFkClassesTest);

end.
