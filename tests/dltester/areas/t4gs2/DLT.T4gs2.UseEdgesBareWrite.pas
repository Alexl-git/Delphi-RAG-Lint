unit DLT.T4gs2.UseEdgesBareWrite;

/// <summary>Twin of run_use_edges_bare_write.ps1 (E-USE-EDGES-PHASE2): a bare, Self.-qualified or with-scoped WRITE of a property or field records its use edge (member_accesses row with mode and accessor, call edge for a method accessor) exactly as the read of the same member and the dotted write do; local writes stay identity-only; find-callers --resolved and usages --rw list each site once.</summary>
/// <remarks>Same 14 checks as the runner (one test per Check line; the runner's FATAL exit on a failed control 1 becomes a red test 1). Fixture units are fixtures\UProv.txt and UCons.txt; line numbers are located by the { Xn } anchors. The engine is SPAWNED (DLT.T3s1.Common). Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_use_edges_bare_write.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2UseEdgesBareWriteTest = class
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
    procedure T1UseEdgesBareWriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4gs1.Common,
  DLT.T4gs2.Common;

/// <summary>The member_accesses row (or none) of the ref of a name at a line.</summary>
function Site(pFx: TC4Fx; const pFile: string; pLine: Integer; const pKind, pName: string): TTwinRows;
begin
  Result:= TT3.Sql(pFx, pFx.Db, 'SELECT s.qualified_name AS qn, ma.mode AS mode, a.name AS acc, ma.accessor_kind AS ak, ' +
    '(SELECT t.name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id WHERE ce.ref_id = r.id) AS edge ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'LEFT JOIN member_accesses ma ON ma.ref_id = r.id LEFT JOIN symbols a ON a.id = ma.accessor_symbol_id ' +
    'WHERE f.path LIKE ''%\' + pFile + ''' AND r.start_line = ' + IntToStr(pLine) + ' AND r.kind = ''' + pKind +
    ''' AND r.name_text = ''' + pName + '''');
end;

/// <summary>Detail text of a row set (the runner prints the rows as JSON).</summary>
function Show(const pR: TTwinRows): string;
begin
  Result:= 'rows=' + IntToStr(pR.Count);
  for var I: Integer:= 0 to pR.Count - 1 do
    Result:= Result + ' [' + pR.Cell(I, 'qn') + ' ' + pR.Cell(I, 'mode') + ' ' + pR.Cell(I, 'acc') + ' ' + pR.Cell(I, 'ak') + ' ' + pR.Cell(I, 'edge') + ']';
end;

/// <summary>Writers of the first target of `usages --name X --rw --json`: path and line pairs.</summary>
function Writers(pFx: TC4Fx; const pName: string): TArray<string>;
begin
  Result:= nil;
  var Raw: string:= TT3.Go(pFx, ['usages', '--name', pName, '--rw', '--db', pFx.Db, '--json']).StdOut;
  var S: Integer:= Raw.IndexOf('{');
  var E: Integer:= Raw.LastIndexOf('}');
  if (S < 0) or (E < S) then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(S, E - S + 1));
  try
    var Ts: TJSONValue:= (if J = nil then nil else J.FindValue('targets'));
    if (Ts is TJSONArray) and (TJSONArray(Ts).Count > 0) then
    begin
      var Ws: TJSONValue:= TJSONArray(Ts).Items[0].FindValue('writers');
      if Ws is TJSONArray then
        for var W: TJSONValue in TJSONArray(Ws) do
          Result:= Result + [W.GetValue<string>('path', '') + '|' + IntToStr(W.GetValue<Integer>('line', -1))];
    end;
  finally
    J.Free;
  end;
end;

/// <summary>How many writers sit in a file at a line.</summary>
function CountAt(const pW: TArray<string>; const pFile: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var X: string in pW do
    if X.EndsWith('\' + pFile + '|' + IntToStr(pLine), True) then
      Inc(Result);
end;

procedure TDLT4gs2UseEdgesBareWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs2useedge');
  try
    Fx.Put('uProv.pas', TT4s.Fix('UProv.txt'));
    Fx.Put('uCons.pas', TT4s.Fix('UCons.txt'));
    var P: string:= Fx.Text('uProv.pas');
    var C: string:= Fx.Text('uCons.pas');
    var B1: Integer:= TT3.LineOfText(P, '{ B1 ');
    var B2: Integer:= TT3.LineOfText(P, '{ B2 ');
    var B3: Integer:= TT3.LineOfText(P, '{ B3 ');
    var B5: Integer:= TT3.LineOfText(P, '{ B5 ');
    var B6: Integer:= TT3.LineOfText(P, '{ B6 ');
    var B8: Integer:= TT3.LineOfText(P, '{ B8 ');
    var B9: Integer:= TT3.LineOfText(P, '{ B9 ');
    var C2: Integer:= TT3.LineOfText(C, '{ C2 ');
    var C4: Integer:= TT3.LineOfText(C, '{ C4 ');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]);

    var R: TTwinRows:= Site(Fx, 'uProv.pas', B2, 'read', 'FFlag');
    FRec.Add('1 bare read B2 FFlag: member_accesses mode read',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.FFlag') and (R.Cell(0, 'mode') = 'read'), Show(R));
    R:= Site(Fx, 'uProv.pas', B1, 'write', 'FFlag');
    FRec.Add('2 B1 FFlag := True: mode write, no accessor',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.FFlag') and (R.Cell(0, 'mode') = 'write') and (R.Cell(0, 'acc') = ''), Show(R));
    R:= Site(Fx, 'uProv.pas', B3, 'write', 'Value');
    FRec.Add('3 B3 Value := 5: mode write, accessor SetValue (method), call edge SetValue',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.Value') and (R.Cell(0, 'mode') = 'write') and (R.Cell(0, 'acc') = 'SetValue')
      and (R.Cell(0, 'ak') = 'method') and (R.Cell(0, 'edge') = 'SetValue'), Show(R));
    R:= Site(Fx, 'uProv.pas', B5, 'write', 'Flag');
    FRec.Add('4 B5 Flag := False: mode write, accessor FFlag (field), no edge',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.Flag') and (R.Cell(0, 'mode') = 'write') and (R.Cell(0, 'acc') = 'FFlag')
      and (R.Cell(0, 'ak') = 'field') and (R.Cell(0, 'edge') = ''), Show(R));
    R:= Site(Fx, 'uProv.pas', B6, 'write', 'FInh');
    FRec.Add('5 B6 inherited FInh := L: mode write',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TBase.FInh') and (R.Cell(0, 'mode') = 'write'), Show(R));
    R:= Site(Fx, 'uProv.pas', B8, 'write', 'FFlag');
    FRec.Add('6 B8 Self.FFlag := False: mode write',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.FFlag') and (R.Cell(0, 'mode') = 'write'), Show(R));
    R:= Site(Fx, 'uCons.pas', C4, 'write', 'Flag');
    FRec.Add('7 C4 with FProv do Flag := True: mode write, accessor FFlag',
      (R.Count = 1) and (R.Cell(0, 'qn') = 'uProv.TProvider.Flag') and (R.Cell(0, 'mode') = 'write') and (R.Cell(0, 'acc') = 'FFlag'), Show(R));

    R:= Site(Fx, 'uProv.pas', B9, 'write', 'L');
    FRec.Add('8a L := 1: bound to the local, no member_accesses row',
      (R.Count = 1) and R.Cell(0, 'qn').EndsWith('Work.L') and (R.Cell(0, 'mode') = ''), Show(R));
    var U: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'SELECT COUNT(*) AS n FROM refs WHERE kind = ''write'' AND symbol_id IS NULL AND name_text <> ''Result''');
    FRec.Add('8b every write ref keeps its binding', (U.Count = 1) and (StrToIntDef(U.Cell(0, 'n'), -1) = 0), 'n=' + U.Cell(0, 'n'));

    var T: string:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'SetValue', '--resolved', '--db', Fx.Db]).StdOut;
    FRec.Add('9a SetValue: dotted write C2 (control)', T.Contains('uCons.pas:' + IntToStr(C2) + ')'), T);
    FRec.Add('9b SetValue: bare write B3', T.Contains('uProv.pas:' + IntToStr(B3) + ')'), T);
    T:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Work', '--resolved', '--db', Fx.Db]).StdOut;
    FRec.Add('10 Work: exactly one caller', TT4g.Rx(T, '(?m)^1 callers'), T);

    var W: TArray<string>:= Writers(Fx, 'FFlag');
    FRec.Add('11a FFlag writers: B1 B5 B8 C4, once each',
      (CountAt(W, 'uProv.pas', B1) = 1) and (CountAt(W, 'uProv.pas', B5) = 1) and (CountAt(W, 'uProv.pas', B8) = 1)
      and (CountAt(W, 'uCons.pas', C4) = 1) and (Length(W) = 4), string.Join(' ', W));
    W:= Writers(Fx, 'SetValue');
    FRec.Add('11b SetValue writers: B3 and C2, once each',
      (CountAt(W, 'uProv.pas', B3) = 1) and (CountAt(W, 'uCons.pas', C2) = 1) and (Length(W) = 2), string.Join(' ', W));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs2UseEdgesBareWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2UseEdgesBareWriteTest.T1UseEdgesBareWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UseEdgesBareWriteCheck', ['1 bare read B2 FFlag: member_accesses mode read',
    '2 B1 FFlag := True: mode write, no accessor',
    '3 B3 Value := 5: mode write, accessor SetValue (method), call edge SetValue',
    '4 B5 Flag := False: mode write, accessor FFlag (field), no edge',
    '5 B6 inherited FInh := L: mode write',
    '6 B8 Self.FFlag := False: mode write',
    '7 C4 with FProv do Flag := True: mode write, accessor FFlag',
    '8a L := 1: bound to the local, no member_accesses row',
    '8b every write ref keeps its binding',
    '9a SetValue: dotted write C2 (control)',
    '9b SetValue: bare write B3',
    '10 Work: exactly one caller',
    '11a FFlag writers: B1 B5 B8 C4, once each',
    '11b SetValue writers: B3 and C2, once each']);
  TDUnitX.RegisterTestFixture(TDLT4gs2UseEdgesBareWriteTest);

end.
