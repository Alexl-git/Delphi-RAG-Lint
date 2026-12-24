unit DLT.V240streqfp24.Streq;

/// <summary>2.4 STREQFP24: string-equality-comparison fires at base on a local holding Node.NodeType (K = 'statement') and on a *NodeType parameter; both must be silent. Controls: S1 = S2, Rec.Name = literal and an unrelated string named Kind still fire.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The node-type shapes with their positive controls.</summary>
  [TestFixture]
  [Category('v240streqfp24')]
  TDLTV240streqfp24StreqTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240streqfp24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  STREQ_SRC =
    'unit SeqNt;'#10#10'interface'#10#10'type'#10'  TNd = record'#10'    NodeType: string;'#10'  end;'#10 +
    '  TRec = record'#10'    Name: string;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure Test(const Node: TNd; const Rec: TRec; const S1, S2, ANodeType: string);'#10 +
    'var'#10'  K: string;'#10'  Kind: string;'#10'begin'#10 +
    '  K:= Node.NodeType;'#10 +
    '  Kind:= S1;'#10 +
    '  if K = ''statement'' then Exit;'#10 +
    '  var Ty: string:= Node.NodeType;'#10 +
    '  if Ty = ''identifier'' then Exit;'#10 +
    '  if ANodeType = ''exprCall'' then Exit;'#10 +
    '  if Kind = ''Key Equal'' then Exit;'#10 +
    '  if S1 = S2 then Exit;'#10 +
    '  if Rec.Name = ''yes'' then Exit;'#10'end;'#10#10'end.'#10;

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
      var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-23 STREQFP24: test helper over a few lint-output lines
      if M.Success then
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          Result:= Result + M.Groups[G].Value;  // dl:ok concat-in-loop@ee72 -- REVIEWED 2026-12-23 STREQFP24: test helper over a few lint-output lines
        Result:= Result + ',';  // dl:ok concat-in-loop@1b94 -- REVIEWED 2026-12-23 STREQFP24: test helper over a few lint-output lines
    end;
end;

procedure TDLTV240streqfp24StreqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240streqfp24');
  try
    Fx.Put('src\SeqNt.pas', STREQ_SRC);
    var Db: string:= Fx.P('fp.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqNt.pas').Replace(#13, '').Split([#10]);
    var Store: TC4Res:= Fx.Run(['check-ast', Fx.P('src\SeqNt.pas'), '--db', Db]);
    var Hits: string:= HitLines(Store.Out, 'string-equality-comparison');
    var Loc: Integer:= LineOf(Seq, 'K = ''statement''');
    var Inl: Integer:= LineOf(Seq, 'Ty = ''identifier''');
    var Prm: Integer:= LineOf(Seq, 'ANodeType =');
    var Kd: Integer:= LineOf(Seq, 'Kind = ''Key Equal''');
    var Gen: Integer:= LineOf(Seq, 'if S1 = S2');
    var Mem: Integer:= LineOf(Seq, 'Rec.Name =');
    FRec.Add('nt_local', not Hits.Contains(',' + IntToStr(Loc) + ','), 'FP on K = literal, K:= Node.NodeType (line ' + IntToStr(Loc) + '), hits ' + Hits);
    FRec.Add('nt_inline', not Hits.Contains(',' + IntToStr(Inl) + ','), 'FP on inline var Ty:= Node.NodeType (line ' + IntToStr(Inl) + '), hits ' + Hits);
    FRec.Add('nt_param', not Hits.Contains(',' + IntToStr(Prm) + ','), 'FP on ANodeType = literal (line ' + IntToStr(Prm) + '), hits ' + Hits);
    FRec.Add('nt_kind_control', Hits.Contains(',' + IntToStr(Kd) + ','), 'user string Kind (line ' + IntToStr(Kd) + ') not flagged, hits ' + Hits);
    FRec.Add('nt_control', Hits.Contains(',' + IntToStr(Gen) + ','), 'genuine S1 = S2 (line ' + IntToStr(Gen) + ') not flagged, hits ' + Hits);
    FRec.Add('nt_member', Hits.Contains(',' + IntToStr(Mem) + ','), 'Rec.Name = literal (line ' + IntToStr(Mem) + ') not flagged, hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240streqfp24StreqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240streqfp24StreqTest.V240streqfp24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240streqfp24Check', ['index', 'nt_local', 'nt_inline', 'nt_param', 'nt_kind_control', 'nt_control', 'nt_member']);
  TDUnitX.RegisterTestFixture(TDLTV240streqfp24StreqTest);

end.
