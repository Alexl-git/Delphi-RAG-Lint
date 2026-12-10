unit DLT.T4as5.V165SubfixParenIndex;

/// <summary>Twin of run_v165_SUBFIX_paren_index.ps1 (1.65 SUBFIX-165): a subscript whose index holds a parenthesised sub-expression keeps its element type -- `EWclassconv[(3 - 1)].SampCorr` and `IDs[High(IDs)].SampCorr` bind the member to REWClassConv with a typed receiver and a ref_subscript_types row, the no-paren subscripts and the project hard casts `PREWClassConv(P)^.SampCorr` stay right.</summary>
/// <remarks>Same 16 checks as the runner (index, refs read, 8 member bindings, 6 subscript types), in the runner's order; every engine call is spawned (index with --library-db none, then `sql --json`). The fixture is the repo folder tests\fixtures\v165-subfix. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_SUBFIX_paren_index.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V165SubfixParenIndexTest = class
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
    procedure T5SubfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4as1.Common,
  DLT.T4as5.Common;

type
  TWant = record
    Stmt, Base, Member, Labl: string;
  end;

const
  WANT: array[0..7] of TWant = (
    (Stmt: 'sscorr := EWclassconv[(3 - 1)].SampCorr;'; Base: 'EWclassconv'; Member: 'SampCorr'; Labl: 'paren literal index'),
    (Stmt: 'sscorr := EWclassconv[(3 - fInspMode)].CharClass;'; Base: 'EWclassconv'; Member: 'CharClass'; Labl: 'paren index with a field'),
    (Stmt: 'sscorr := EWclassconv[fConfLevel * 2 + (3 - fInspMode) * 4].SampCorr;'; Base: 'EWclassconv'; Member: 'SampCorr'; Labl: 'paren sub-expression inside a longer index'),
    (Stmt: 'sscorr := IDs[High(IDs)].SampCorr;'; Base: 'IDs'; Member: 'SampCorr'; Labl: 'intrinsic call in the index'),
    (Stmt: 'sscorr := EWclassconv[3 - fInspMode].SampCorr;'; Base: 'EWclassconv'; Member: 'SampCorr'; Labl: 'CONTROL no paren'),
    (Stmt: 'sscorr := IDs[fConfLevel].CharClass;'; Base: 'IDs'; Member: 'CharClass'; Labl: 'CONTROL dynamic array no paren'),
    (Stmt: 'sscorr := PREWClassConv(P)^.SampCorr;'; Base: ''; Member: 'SampCorr'; Labl: 'CONTROL project hard cast ^ (call-head rung)'),
    (Stmt: 'sscorr := PREWClassConv(P).CharClass;'; Base: ''; Member: 'CharClass'; Labl: 'CONTROL project hard cast implicit ^'));

function CheckIds: TArray<string>;
begin
  Result:= ['fixture indexes', 'refs were read'];
  for var W: TWant in WANT do
  begin
    Result:= Result + [W.Labl + ': .' + W.Member + ' bound to REWClassConv.' + W.Member + ' (receiver typed)'];
    if W.Base <> '' then
      Result:= Result + [W.Labl + ': ' + W.Base + '[..] has a subscript type'];
  end;
end;

procedure TDLT4as5V165SubfixParenIndexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5subfix');
  try
    Fx.CopyFixture('tests\fixtures\v165-subfix', 'app');
    var Src: TArray<string>:= TFile.ReadAllLines(Fx.P('app\Inspplan.pas'));
    var I: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('app'), '--db', Fx.Db, '--library-db', 'none']);
    FRec.Add('fixture indexes', I.ExitCode = 0, I.Both);
    var Rows: TTwinRows:= TT4.Sql(Fx, Fx.Db, 'SELECT r.start_line AS l, r.kind AS k, r.name_text AS n, r.receiver_type_text AS rt, ' +
      's.name AS sym, (SELECT count(*) FROM ref_subscript_types t WHERE t.ref_id = r.id) AS st ' +
      'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
      'WHERE f.path LIKE ''%Inspplan.pas'' AND r.kind IN (''member-access'', ''read'') ORDER BY r.start_line, r.start_col');
    FRec.Add('refs were read', Rows.Count > 0, '');
    for var W: TWant in WANT do
    begin
      var L: Integer:= -1;
      for var K: Integer:= 0 to High(Src) do
        if Src[K].Trim = W.Stmt then
        begin
          L:= K + 1;
          Break;
        end;
      if L < 0 then
        raise EArgumentException.Create('fixture statement not found: ' + W.Stmt);
      var M: TArray<Integer>:= nil;
      for var K: Integer:= 0 to Rows.Count - 1 do
        if (Rows.Cell(K, 'l') = IntToStr(L)) and (Rows.Cell(K, 'k') = 'member-access') and SameText(Rows.Cell(K, 'n'), W.Member) then
          M:= M + [K];
      var Detail: string:= 'line ' + IntToStr(L) + ' rows: ';
      for var K: Integer in M do
        Detail:= Detail + 'rt=' + Rows.Cell(K, 'rt') + ' sym=' + Rows.Cell(K, 'sym') + '; ';
      FRec.Add(W.Labl + ': .' + W.Member + ' bound to REWClassConv.' + W.Member + ' (receiver typed)',
        (Length(M) = 1) and SameText(Rows.Cell(M[0], 'sym'), W.Member) and TT45.Rx(Rows.Cell(M[0], 'rt'), '^P?REWClassConv$'), Detail);
      if W.Base <> '' then
      begin
        var B: Integer:= -1;
        for var K: Integer:= 0 to Rows.Count - 1 do
          if (Rows.Cell(K, 'l') = IntToStr(L)) and (Rows.Cell(K, 'k') = 'read') and SameText(Rows.Cell(K, 'n'), W.Base) then
          begin
            B:= K;
            Break;
          end;
        FRec.Add(W.Labl + ': ' + W.Base + '[..] has a subscript type', (B >= 0) and (StrToIntDef(Rows.Cell(B, 'st'), 0) >= 1), 'line ' + IntToStr(L));
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V165SubfixParenIndexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V165SubfixParenIndexTest.T5SubfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5SubfixCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4as5V165SubfixParenIndexTest);

end.
