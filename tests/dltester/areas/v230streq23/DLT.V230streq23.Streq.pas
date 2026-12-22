unit DLT.V230streq23.Streq;

/// <summary>2.3 STREQ23: string-equality-comparison fires on 3 FP shapes at base (both sides case-normalised, named tag constant, inside Assert.*) and must be silent; controls: S1 = S2, Rec.Name = literal and ParamStr(1) = literal still fire.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The three FP shapes with their positive controls.</summary>
  [TestFixture]
  [Category('v230streq23')]
  TDLTV230streq23StreqTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both fixtures once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V230streq23Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  STREQ_SRC =
    'unit SeqFp;'#10#10'interface'#10#10'type'#10'  TRec = record'#10'    Name: string;'#10'  end;'#10#10 +
    'const'#10'  RESOLVED_BY_CALL = ''call'';'#10#10'implementation'#10#10 +
    'uses System.SysUtils;'#10#10 +
    'procedure Test(const Rec: TRec; const S1, S2: string);'#10'begin'#10 +
    '  if UpperCase(S1) = UpperCase(S2) then Exit;'#10 +
    '  if S1 = RESOLVED_BY_CALL then Exit;'#10 +
    '  Assert.IsTrue(S1 = S2);'#10 +
    '  if S1 = S2 then Exit;'#10 +
    '  if Rec.Name = ''yes'' then Exit;'#10 +
    '  if ParamStr(1) = ''yes'' then Exit;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

function HitLines(const pOut, pRule: string): string;
begin
  Result:= ',';
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then
    begin
      var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-21 STREQ23: test helper over a few lint-output lines
      if M.Success then
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          Result:= Result + M.Groups[G].Value;  // dl:ok concat-in-loop@ee72 -- REVIEWED 2026-12-21 STREQ23: test helper over a few lint-output lines
        Result:= Result + ',';  // dl:ok concat-in-loop@1b94 -- REVIEWED 2026-12-21 STREQ23: test helper over a few lint-output lines
    end;
end;

procedure TDLTV230streq23StreqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230streq23');
  try
    Fx.Put('src\SeqFp.pas', STREQ_SRC);
    var Db: string:= Fx.P('fp.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqFp.pas').Replace(#13, '').Split([#10]);
    var Store: TC4Res:= Fx.Run(['check-ast', Fx.P('src\SeqFp.pas'), '--db', Db]);
    var Hits: string:= HitLines(Store.Out, 'string-equality-comparison');
    var Case: Integer:= LineOf(Seq, 'UpperCase(S1) =');
    var Cst: Integer:= LineOf(Seq, 'S1 = RESOLVED_BY_CALL');
    var Ast: Integer:= LineOf(Seq, 'Assert.IsTrue');
    var Gen: Integer:= LineOf(Seq, 'if S1 = S2');
    var Mem: Integer:= LineOf(Seq, 'Rec.Name =');
    var Prm: Integer:= LineOf(Seq, 'ParamStr(1) =');
    FRec.Add('seq_casenorm', not Hits.Contains(',' + IntToStr(Case) + ','), 'FP on UpperCase = UpperCase (line ' + IntToStr(Case) + '), hits ' + Hits);
    FRec.Add('seq_const', not Hits.Contains(',' + IntToStr(Cst) + ','), 'FP on S1 = RESOLVED_BY_CALL (line ' + IntToStr(Cst) + '), hits ' + Hits);
    FRec.Add('seq_assert', not Hits.Contains(',' + IntToStr(Ast) + ','), 'FP inside Assert.IsTrue (line ' + IntToStr(Ast) + '), hits ' + Hits);
    FRec.Add('seq_control', Hits.Contains(',' + IntToStr(Gen) + ','), 'genuine S1 = S2 (line ' + IntToStr(Gen) + ') not flagged, hits ' + Hits);
    FRec.Add('seq_member', Hits.Contains(',' + IntToStr(Mem) + ','), 'Rec.Name = literal (line ' + IntToStr(Mem) + ') not flagged, hits ' + Hits);
    FRec.Add('seq_paramstr', Hits.Contains(',' + IntToStr(Prm) + ','), 'ParamStr(1) = literal (line ' + IntToStr(Prm) + ') not flagged, hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230streq23StreqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230streq23StreqTest.V230streq23Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V230streq23Check', ['index', 'seq_casenorm', 'seq_const', 'seq_assert', 'seq_control', 'seq_member', 'seq_paramstr']);
  TDUnitX.RegisterTestFixture(TDLTV230streq23StreqTest);

end.