unit DLT.CR.ForinAnonArrayField;

/// <summary>The implied GetEnumerator / MoveNext / Current refs of a for-in over an anonymous
/// array field bind to the for-in intrinsics; a class with a project GetEnumerator binds the
/// project methods; a class without one stays unbound.</summary>
/// <remarks>Twin of tests\callresolve\run_forin_anon_array_field.ps1 (6 checks -> 6 tests: the
/// helper `Intrinsic` of the old runner is called for 3 routines, each one test; same
/// expectations and fixture). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_forin_anon_array_field.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrForinAnonArrayFieldTest = class
  strict private
    FWork: string;
    FRes: TDLSqlResult;
    procedure Intrinsic(const pFrom: string);
  public
    /// <summary>Indexes the inline ufaf fixture and reads the implied for-in refs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture produced 15 implied for-in refs.</summary>
    [Test] procedure FifteenImpliedRefs;
    /// <summary>RunOwnDyn binds the three refs to the for-in intrinsics.</summary>
    [Test] procedure OwnDynIntrinsic;
    /// <summary>RunOwnStatic binds the three refs to the for-in intrinsics.</summary>
    [Test] procedure OwnStaticIntrinsic;
    /// <summary>RunInherited binds the three refs to the for-in intrinsics.</summary>
    [Test] procedure InheritedIntrinsic;
    /// <summary>RunBag (project GetEnumerator) binds the project methods, no intrinsic.</summary>
    [Test] procedure BagBindsProjectMethods;
    /// <summary>RunPlain (no GetEnumerator) stays unbound, no external target.</summary>
    [Test] procedure PlainStaysUnbound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrForinAnonArrayFieldTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('forinanon');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'ufaf.pas'), '''
      unit ufaf;

      interface

      type
        TEnum = class
          function MoveNext: Boolean;
          function GetCurrent: Integer;
          property Current: Integer read GetCurrent;
        end;

        TEnumBag = class
          function GetEnumerator: TEnum;
        end;

        TPlain = class
          Tag: Integer;
        end;

        TBase = class
        protected
          FItems: array of Integer;
        end;

        TOwner = class(TBase)
        private
          FNames: array[0..2] of string;
          FBag  : TEnumBag;
          FPlain: TPlain;
        public
          procedure RunOwnDyn;
          procedure RunOwnStatic;
          procedure RunInherited;
          procedure RunBag;
          procedure RunPlain;
        end;

      implementation

      function TEnum.MoveNext: Boolean; begin Result := False; end;
      function TEnum.GetCurrent: Integer; begin Result := 0; end;
      function TEnumBag.GetEnumerator: TEnum; begin Result := nil; end;

      procedure TOwner.RunOwnDyn;
      var
        I: Integer;
      begin
        for I in FItems do
          if I > 0 then Exit;
      end;

      procedure TOwner.RunOwnStatic;
      var
        S: string;
      begin
        for S in FNames do
          if S <> '' then Exit;
      end;

      procedure TOwner.RunInherited;
      var
        I: Integer;
      begin
        for I in FItems do
          if I < 0 then Exit;
      end;

      procedure TOwner.RunBag;
      var
        I: Integer;
      begin
        for I in FBag do
          if I > 0 then Exit;
      end;

      procedure TOwner.RunPlain;
      var
        I: Integer;
      begin
        for I in FPlain do
          if I > 0 then Exit;
      end;

      end.
      ''');
  var Db: string:= TPath.Combine(FWork, 'faf.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db, '--quiet'], FWork);
  FRes:= TCR.Sql(Db, FWork,
    'SELECT enc.name AS enc, r.name_text AS nm, coalesce(s.qualified_name, '''') AS sym, ' +
    'coalesce(r.external_target, '''') AS ext, coalesce(r.external_kind, '''') AS kind ' +
    'FROM refs r JOIN symbols enc ON enc.id = r.enclosing_symbol_id ' +
    'LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.kind IN (''call'', ''member-access'') AND r.name_text IN (''GetEnumerator'', ''MoveNext'', ''Current'')');
end;

procedure TDLCrForinAnonArrayFieldTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrForinAnonArrayFieldTest.Intrinsic(const pFrom: string);
begin
  var Total: Integer:= 0;
  var Bound: Integer:= 0;
  for var I: Integer:= 0 to FRes.RowCount - 1 do
    if FRes.Cell(I, 'enc') = pFrom then
    begin
      Inc(Total);
      if (FRes.Cell(I, 'kind') = 'intrinsic') and FRes.Cell(I, 'ext').StartsWith('System.@intrinsic.ForIn.', True) then
        Inc(Bound);
    end;
  Assert.IsTrue((Total = 3) and (Bound = 3), pFrom + ': rows=' + IntToStr(Total) + ' intrinsic=' + IntToStr(Bound));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: GetEnumerator/MoveNext/Current = 3 implied refs per for-in
end;

procedure TDLCrForinAnonArrayFieldTest.FifteenImpliedRefs;
begin
  Assert.AreEqual(15, FRes.RowCount, 'rows');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: expected implied for-in refs of the fixture
end;

procedure TDLCrForinAnonArrayFieldTest.OwnDynIntrinsic;
begin
  Intrinsic('RunOwnDyn');
end;

procedure TDLCrForinAnonArrayFieldTest.OwnStaticIntrinsic;
begin
  Intrinsic('RunOwnStatic');
end;

procedure TDLCrForinAnonArrayFieldTest.InheritedIntrinsic;
begin
  Intrinsic('RunInherited');
end;

procedure TDLCrForinAnonArrayFieldTest.BagBindsProjectMethods;
begin
  var Total: Integer:= 0;
  var Bound: Integer:= 0;
  for var I: Integer:= 0 to FRes.RowCount - 1 do
    if FRes.Cell(I, 'enc') = 'RunBag' then
    begin
      Inc(Total);
      if FRes.Cell(I, 'sym').StartsWith('ufaf.T', True) and (FRes.Cell(I, 'ext') = '') then
        Inc(Bound);
    end;
  Assert.IsTrue((Total = 3) and (Bound = 3), 'RunBag: rows=' + IntToStr(Total) + ' project-bound=' + IntToStr(Bound));  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1a: GetEnumerator/MoveNext/Current = 3 implied refs per for-in
end;

procedure TDLCrForinAnonArrayFieldTest.PlainStaysUnbound;
begin
  var Total: Integer:= 0;
  var Bound: Integer:= 0;
  for var I: Integer:= 0 to FRes.RowCount - 1 do
    if FRes.Cell(I, 'enc') = 'RunPlain' then
    begin
      Inc(Total);
      if (FRes.Cell(I, 'sym') <> '') or (FRes.Cell(I, 'ext') <> '') then
        Inc(Bound);
    end;
  Assert.IsTrue((Total >= 1) and (Bound = 0), 'RunPlain: rows=' + IntToStr(Total) + ' bound=' + IntToStr(Bound));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrForinAnonArrayFieldTest);

end.
