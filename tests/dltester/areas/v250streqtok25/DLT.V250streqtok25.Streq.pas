unit DLT.V250streqtok25.Streq;

/// <summary>2.5 STREQTOK25: string-equality-comparison fires at base on Tok = 'K', Token = 'usecmap' and PrevTok = 'BI' (a lexer variable compared with a case-exact token literal); all three must be silent. Controls: S1 = S2, Rec.Name = literal, Name = literal and Tok = S1 (token vs variable) still fire.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The token shapes with their positive controls.</summary>
  [TestFixture]
  [Category('v250streqtok25')]
  TDLTV250streqtok25StreqTest = class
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
    procedure V250streqtok25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  STREQ_SRC =
    'unit SeqNt;'#10#10'interface'#10#10'type'#10'  TNd = record'#10'    NodeType: string;'#10'  end;'#10 +
    '  TRec = record'#10'    Name: string;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure Test(const Rec: TRec; const S1, S2, Token: string);'#10 +
    'var'#10'  Tok: string;'#10'  PrevTok: string;'#10'  Name: string;'#10'begin'#10 +
    '  Tok:= S1;'#10 +
    '  PrevTok:= S2;'#10 +
    '  Name:= S1;'#10 +
    '  if Tok = ''K'' then Exit;'#10 +
    '  if Token = ''usecmap'' then Exit;'#10 +
    '  if PrevTok = ''BI'' then Exit;'#10 +
    '  if Tok = S1 then Exit;'#10 +
    '  if Name = ''yes'' then Exit;'#10 +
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
      var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-23 STREQTOK25: test helper over a few lint-output lines
      if M.Success then
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          Result:= Result + M.Groups[G].Value;  // dl:ok concat-in-loop@ee72 -- REVIEWED 2026-12-23 STREQTOK25: test helper over a few lint-output lines
        Result:= Result + ',';  // dl:ok concat-in-loop@1b94 -- REVIEWED 2026-12-23 STREQTOK25: test helper over a few lint-output lines
    end;
end;

procedure TDLTV250streqtok25StreqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250streqtok25');
  try
    Fx.Put('src\SeqNt.pas', STREQ_SRC);
    var Db: string:= Fx.P('fp.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqNt.pas').Replace(#13, '').Split([#10]);
    var Store: TC4Res:= Fx.Run(['check-ast', Fx.P('src\SeqNt.pas'), '--db', Db]);
    var Hits: string:= HitLines(Store.Out, 'string-equality-comparison');
    var Tk: Integer:= LineOf(Seq, 'Tok = ''K''');
    var Tn: Integer:= LineOf(Seq, 'Token = ''usecmap''');
    var Pt: Integer:= LineOf(Seq, 'PrevTok = ''BI''');
    var Tv: Integer:= LineOf(Seq, 'Tok = S1');
    var Nm: Integer:= LineOf(Seq, 'if Name = ''yes''');
    var Gen: Integer:= LineOf(Seq, 'if S1 = S2');
    var Mem: Integer:= LineOf(Seq, 'Rec.Name =');
    FRec.Add('tok_local', not Hits.Contains(',' + IntToStr(Tk) + ','), 'FP on Tok = literal (line ' + IntToStr(Tk) + '), hits ' + Hits);
    FRec.Add('tok_param', not Hits.Contains(',' + IntToStr(Tn) + ','), 'FP on Token = literal (line ' + IntToStr(Tn) + '), hits ' + Hits);
    FRec.Add('tok_suffix', not Hits.Contains(',' + IntToStr(Pt) + ','), 'FP on PrevTok = literal (line ' + IntToStr(Pt) + '), hits ' + Hits);
    FRec.Add('tok_var_control', Hits.Contains(',' + IntToStr(Tv) + ','), 'Tok = S1 (line ' + IntToStr(Tv) + ') not flagged, hits ' + Hits);
    FRec.Add('tok_name_control', Hits.Contains(',' + IntToStr(Nm) + ','), 'user string Name = literal (line ' + IntToStr(Nm) + ') not flagged, hits ' + Hits);
    FRec.Add('tok_control', Hits.Contains(',' + IntToStr(Gen) + ','), 'genuine S1 = S2 (line ' + IntToStr(Gen) + ') not flagged, hits ' + Hits);
    FRec.Add('tok_member', Hits.Contains(',' + IntToStr(Mem) + ','), 'Rec.Name = literal (line ' + IntToStr(Mem) + ') not flagged, hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250streqtok25StreqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250streqtok25StreqTest.V250streqtok25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250streqtok25Check', ['index', 'tok_local', 'tok_param', 'tok_suffix', 'tok_var_control', 'tok_name_control', 'tok_control', 'tok_member']);
  TDUnitX.RegisterTestFixture(TDLTV250streqtok25StreqTest);

end.
