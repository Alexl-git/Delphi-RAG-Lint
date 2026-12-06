unit DLT.T3s2.VrecVariantPath;

/// <summary>Twin of run_v163_VREC_variant_path.ps1 (1.63 FOLD-VREC F8, G-39 / C14 variant-record punning): symbol_extras.variant_path is the storage path of a record field, outermost first, '/'-joined (a NUMBER step is a variant branch, a NAME step the field whose anonymous record type holds the field), NULL when no step is a branch. P1/P2 paths of TShape, TBox and TMix (1.68 EXT168-ANONREC: a member of an anonymous record is qualified under the field that declares the record -- uVrec.TBox.Pair.Lo, uVrec.TBox.Pt.X, uVrec.TMix.P.PLo; the paths stay relative to the named record), P3 the invariant "variant_part > 0 iff the last step is a number, and then equal", N the negative twins (no row, or a row with variant_path NULL).</summary>
/// <remarks>Same 30 checks as the runner without -BaseExe (index, 18 paths, 2 variant_part 0, 3 invariants, 4 no-row, 2 NULL-path rows -> 30 tests). The runner's O part (an older engine indexes, this engine re-indexes, --force-reparse) exists only with -BaseExe and has no twin. Fixture tests\fixtures\v163-vrec (uVrec.pas) is copied into a scratch folder; index and `sql --json` are SPAWNED. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_VREC_variant_path.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2VrecVariantPathTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1VrecCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  RowsSql = 'SELECT s.qualified_name AS qn, s.kind AS kind, x.variant_part AS vpart, x.variant_tag AS vtag, x.variant_path AS vpath ' +
    'FROM symbol_extras x JOIN symbols s ON s.id = x.symbol_id ORDER BY s.qualified_name';
  WantQn: array[0..17] of string = ('uVrec.TShape.Width', 'uVrec.TShape.Height', 'uVrec.TShape.Radius', 'uVrec.TShape.Sub', 'uVrec.TShape.Inner', 'uVrec.TShape.Outer',
    'uVrec.TShape.Side', 'uVrec.TBox.Raw', 'uVrec.TBox.Pair', 'uVrec.TBox.Pair.Lo', 'uVrec.TBox.Pair.Hi', 'uVrec.TBox.Pt', 'uVrec.TBox.Pt.X', 'uVrec.TBox.Pt.Y',
    'uVrec.TMix.P.PLo', 'uVrec.TMix.P.PHi', 'uVrec.TMix.A', 'uVrec.TMix.B');
  WantPath: array[0..17] of string = ('1', '1', '2', '2', '2/3', '2/4', '5', '1', '2', '2/Pair/1', '2/Pair/2', '3', '3/Pt', '3/Pt', 'P/1', 'P/2', '1', '2');

/// <summary>Whether a text is all digits (the runner's `-match '^\d+$'`).</summary>
function IsNum(const pText: string): Boolean;
begin
  Result:= pText <> '';
  for var C: Char in pText do
    if (C < '0') or (C > '9') then
      Exit(False);
end;

procedure TDLT3s2VrecVariantPathTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2vrec');
  try
    Fx.CopyFixture('tests\fixtures\v163-vrec', 'fx');
    var Db: string:= Fx.P('vrec.sqlite');
    FRec.Add('index exit 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode = 0);
    var X: TTwinRows:= TT3.Sql(Fx, Db, RowsSql);

    for var I: Integer:= 0 to High(WantQn) do
    begin
      var Rs: TArray<Integer>:= X.Idx(['qn', WantQn[I]]);
      var Got: string:= (if Length(Rs) = 1 then '''' + X.Cell(Rs[0], 'vpath') + '''' else 'rows=' + IntToStr(Length(Rs)));
      FRec.Add(Format('path %s = %s', [WantQn[I], WantPath[I]]), (Length(Rs) = 1) and SameStr(X.Cell(Rs[0], 'vpath'), WantPath[I]), 'got=' + Got);
    end;
    for var Qn: string in ['uVrec.TBox.Pt.X', 'uVrec.TBox.Pt.Y'] do
    begin
      var Rs: TArray<Integer>:= X.Idx(['qn', Qn]);
      FRec.Add(Format('P2 %s variant_part 0 (no branch of its own record scope)', [Qn]), (Length(Rs) = 1) and (StrToIntDef(X.Cell(Rs[0], 'vpart'), -1) = 0));
    end;

    // P3 invariant
    var WithPath: Integer:= 0;
    var Bads: TArray<string>:= nil;
    var NoPath: Integer:= 0;
    for var R: Integer:= 0 to X.Count - 1 do
    begin
      var Path: string:= X.Cell(R, 'vpath');
      var VPart: Integer:= StrToIntDef(X.Cell(R, 'vpart'), 0);
      if Path <> '' then
      begin
        Inc(WithPath);
        var Last: string:= Path.Substring(Path.LastIndexOf('/') + 1);
        var Num: Boolean:= IsNum(Last);
        if not (((VPart > 0) = Num) and (not Num or (StrToInt(Last) = VPart))) then
          Bads:= Bads + [X.Cell(R, 'qn')];
      end
      else if VPart > 0 then
        Inc(NoPath);
    end;
    FRec.Add('P3 rows with a path exist', WithPath = Length(WantQn), 'n=' + IntToStr(WithPath));
    FRec.Add('P3 variant_part > 0 iff last step numeric, and equal', (WithPath > 0) and (Length(Bads) = 0), 'bad=' + string.Join(',', Bads));
    FRec.Add('P3 no row with variant_part > 0 lacks a path', (WithPath > 0) and (NoPath = 0), 'n=' + IntToStr(NoPath));

    // N negative twin
    for var Qn: string in ['uVrec.TPlain.Width', 'uVrec.TPlain.Radius', 'uVrec.TShape.Id', 'uVrec.TMix.P'] do
      FRec.Add('N no row ' + Qn, Length(X.Idx(['qn', Qn])) = 0);
    var All: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM symbol_extras');
    for var Qn: string in ['uVrec.TShape.Kind', 'uVrec.Show.AShape'] do
    begin
      var Rs: TArray<Integer>:= X.Idx(['qn', Qn]);
      FRec.Add('N ' + Qn + ' row with variant_path NULL', (All.Count = 1) and (Length(Rs) >= 1) and (X.Cell(Rs[0], 'vpath') = ''), 'rows=' + IntToStr(Length(Rs)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2VrecVariantPathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2VrecVariantPathTest.T1VrecCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1VrecCheck', ['index exit 0',
    'path uVrec.TShape.Width = 1', 'path uVrec.TShape.Height = 1', 'path uVrec.TShape.Radius = 2', 'path uVrec.TShape.Sub = 2', 'path uVrec.TShape.Inner = 2/3',
    'path uVrec.TShape.Outer = 2/4', 'path uVrec.TShape.Side = 5', 'path uVrec.TBox.Raw = 1', 'path uVrec.TBox.Pair = 2', 'path uVrec.TBox.Pair.Lo = 2/Pair/1',
    'path uVrec.TBox.Pair.Hi = 2/Pair/2', 'path uVrec.TBox.Pt = 3', 'path uVrec.TBox.Pt.X = 3/Pt', 'path uVrec.TBox.Pt.Y = 3/Pt', 'path uVrec.TMix.P.PLo = P/1',
    'path uVrec.TMix.P.PHi = P/2', 'path uVrec.TMix.A = 1', 'path uVrec.TMix.B = 2',
    'P2 uVrec.TBox.Pt.X variant_part 0 (no branch of its own record scope)', 'P2 uVrec.TBox.Pt.Y variant_part 0 (no branch of its own record scope)',
    'P3 rows with a path exist', 'P3 variant_part > 0 iff last step numeric, and equal', 'P3 no row with variant_part > 0 lacks a path',
    'N no row uVrec.TPlain.Width', 'N no row uVrec.TPlain.Radius', 'N no row uVrec.TShape.Id', 'N no row uVrec.TMix.P',
    'N uVrec.TShape.Kind row with variant_path NULL', 'N uVrec.Show.AShape row with variant_path NULL']);
  TDUnitX.RegisterTestFixture(TDLT3s2VrecVariantPathTest);

end.
