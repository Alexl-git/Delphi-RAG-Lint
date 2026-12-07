unit DLT.T4ds6.UsagesFieldAccess;

/// <summary>Twin of run_usages_field_access.ps1: `usages` reports a QUALIFIED field access (AJob.Streaming, LJob.Streaming := True) as a read or a write, answers for a qualified name (TJob.Streaming), and its text counts equal the JSON arrays.</summary>
/// <remarks>All 12 checks (1:1; the runner's check 1 loops over two sites). Fixtures uJob / uUse as .txt, located by `{ Xn }` anchors. Spawned engine, stdout only. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_field_access.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6UsagesFieldAccessTest = class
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
    procedure T1UsagesFieldAccessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

procedure TDLT4ds6UsagesFieldAccessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6fieldaccess');
  try
    var Job: string:= TT46.Fix('uJob.pas.txt');
    var Use: string:= TT46.Fix('uUse.pas.txt');
    Fx.Put('uJob.pas', Job);
    Fx.Put('uUse.pas', Use);
    var W1: Integer:= TT3.LineOfText(Job, '{ W1 ');
    var W2: Integer:= TT3.LineOfText(Job, '{ W2 ');
    var R1: Integer:= TT3.LineOfText(Use, '{ R1 ');
    var R9: Integer:= TT3.LineOfText(Use, '{ R9 ');
    TT46.IxMust(Fx);
    var Sites: TArray<string>:= ['uUse.pas|' + IntToStr(R1) + '|read', 'uJob.pas|' + IntToStr(W2) + '|write'];
    for var S: string in Sites do
    begin
      var P: TArray<string>:= S.Split(['|']);
      var Rows: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'SELECT s.qualified_name AS qn, ma.mode AS mode FROM refs r JOIN files f ON f.id = r.file_id ' +
        'JOIN symbols s ON s.id = r.symbol_id JOIN member_accesses ma ON ma.ref_id = r.id ' +
        'WHERE f.path LIKE ''%\' + P[0] + ''' AND r.start_line = ' + P[1] + ' AND r.kind = ''member-access'' AND r.name_text = ''Streaming''');
      FRec.Add(Format('1 %s:%s is a bound member-access, mode %s', [P[0], P[1], P[2]]),
        (Rows.Count = 1) and (Rows.Cell(0, 'qn') = 'uJob.TJob.Streaming') and (Rows.Cell(0, 'mode') = P[2]), 'rows=' + IntToStr(Rows.Count));
    end;
    var U: TJSONValue:= TT46.Usages(Fx, 'Streaming', Fx.Db, ['--format', 'json']);
    FRec.Add('2 bare write W1 is under writes', (U <> nil) and TT46.RowAt(U.FindValue('writes'), 'uJob.pas', W1), 'no document');
    FRec.Add('3 dotted read R1 is under reads', TT46.RowAt(U.FindValue('reads'), 'uUse.pas', R1), 'reads missing R1');
    FRec.Add('4 dotted write W2 is under writes', TT46.RowAt(U.FindValue('writes'), 'uJob.pas', W2), 'writes missing W2');
    FRec.Add('5 R1 and W2 are NOT under calls', not TT46.RowAt(U.FindValue('calls'), 'uUse.pas', R1) and not TT46.RowAt(U.FindValue('calls'), 'uJob.pas', W2), 'R1 or W2 under calls');
    var Q: TJSONValue:= TT46.Usages(Fx, 'TJob.Streaming', Fx.Db, ['--format', 'json']);
    FRec.Add('6a TJob.Streaming: one declaration', (Q <> nil) and (TT46.Cnt(Q.FindValue('declarations')) = 1), 'declarations');
    FRec.Add('6b TJob.Streaming: R1 under reads', TT46.RowAt(Q.FindValue('reads'), 'uUse.pas', R1), 'reads missing R1');
    FRec.Add('6c TJob.Streaming: W1 + W2 under writes', TT46.RowAt(Q.FindValue('writes'), 'uJob.pas', W1) and TT46.RowAt(Q.FindValue('writes'), 'uJob.pas', W2), 'writes missing W1/W2');
    var InAll: Boolean:= TT46.RowAt(Q.FindValue('reads'), 'uUse.pas', R9) or TT46.RowAt(Q.FindValue('writes'), 'uUse.pas', R9) or TT46.RowAt(Q.FindValue('calls'), 'uUse.pas', R9);
    FRec.Add('6d TJob.Streaming: TOther.Streaming read R9 NOT listed', not InAll, 'R9 listed');
    FRec.Add('6e bare Streaming DOES list R9 (control for 6d)', TT46.RowAt(U.FindValue('reads'), 'uUse.pas', R9) or TT46.RowAt(U.FindValue('calls'), 'uUse.pas', R9), 'R9 not listed');
    var T: string:= TT3.Go(Fx, ['usages', '--name', 'Streaming', '--db', Fx.Db]).StdOut;
    var Want: string:= Format('reads: %d  writes: %d  calls: %d', [TT46.Cnt(U.FindValue('reads')), TT46.Cnt(U.FindValue('writes')), TT46.Cnt(U.FindValue('calls'))]);
    FRec.Add('7 text counts equal JSON counts', T.Contains(Want), 'want ' + Want + ' in: ' + T);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6UsagesFieldAccessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6UsagesFieldAccessTest.T1UsagesFieldAccessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesFieldAccessCheck', ['1 uUse.pas:8 is a bound member-access, mode read',
    '1 uJob.pas:24 is a bound member-access, mode write',
    '2 bare write W1 is under writes',
    '3 dotted read R1 is under reads',
    '4 dotted write W2 is under writes',
    '5 R1 and W2 are NOT under calls',
    '6a TJob.Streaming: one declaration',
    '6b TJob.Streaming: R1 under reads',
    '6c TJob.Streaming: W1 + W2 under writes',
    '6d TJob.Streaming: TOther.Streaming read R9 NOT listed',
    '6e bare Streaming DOES list R9 (control for 6d)',
    '7 text counts equal JSON counts']);
  TDUnitX.RegisterTestFixture(TDLT4ds6UsagesFieldAccessTest);

end.
