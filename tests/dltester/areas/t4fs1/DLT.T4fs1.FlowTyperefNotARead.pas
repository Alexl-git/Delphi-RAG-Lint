unit DLT.T4fs1.FlowTyperefNotARead;

/// <summary>Twin of run_flow_typeref_not_a_read.ps1: a TYPE ANNOTATION is not a variable read. A qualified type A.LSP.C.TThing whose MIDDLE component equals a local named LSP must not make used-before-assignment fire (shape E). Pairs: K1 / K2 real read / K4 initialiser read MUST FIRE, the two type-annotation lines MUST BE SILENT, and the rule fired at all and on exactly the three genuine reads.</summary>
/// <remarks>Same 8 checks as the runner (1:1: located, K1, K2, K4, two type lines in order, vacuity, exactly three). The runner was listed as lsp-blocked by a keyword match; it is a plain `lint &lt;file&gt; --json` on one fixture unit. Spawned engine (rule loading is fresh-process state). Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_typeref_not_a_read.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1FlowTyperefNotAReadTest = class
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
    procedure T1TyperefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit TypeRefProbe;'#10#10'interface'#10#10'implementation'#10#10'uses A.LSP.C;'#10#10'function K1: Integer;'#10'var'#10'  LSP: Integer;'#10'begin'#10 +
    '  Result := LSP + 1;'#10'end;'#10#10'function K2: Integer;'#10'var'#10'  LSP: Integer;'#10'begin'#10'  Result := 0;'#10'  if Result = 0 then'#10 +
    '  begin'#10'    var Opt: A.LSP.C.TThing;'#10'    Opt.X := 1;'#10'  end;'#10'  Result := LSP;'#10'  LSP := 3;'#10'end;'#10#10 +
    'function K3: Integer;'#10'var'#10'  LSP: Integer;'#10'begin'#10'  Result := 0;'#10'  if Result = 0 then'#10'  begin'#10'    var Opt: A.LSP.C.TThing;'#10 +
    '    Opt.X := 1;'#10'  end;'#10'  LSP := 3;'#10'  Result := LSP;'#10'end;'#10#10'function K4: Integer;'#10'var'#10'  LSP: Integer;'#10'begin'#10 +
    '  Result := 0;'#10'  var Seed: Integer := LSP + 1;'#10'  Result := Seed;'#10'  LSP := 2;'#10'end;'#10#10'end.'#10;

/// <summary>Joins line numbers as the runner prints them.</summary>
function Show(pList: TList<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pList do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
end;

procedure TDLT4fs1FlowTyperefNotAReadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-typeref');
  var Hit: TList<Integer>:= TList<Integer>.Create;
  var TypeLines: TList<Integer>:= TList<Integer>.Create;
  try
    Fx.Put('TypeRefProbe.pas', Src);
    var K1Read: Integer:= TT4s1.LineOf(Src, 'Result := LSP + 1;');
    var Lines: TArray<string>:= Src.Split([#10]);
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('var Opt: A.LSP.C.TThing;') then
        TypeLines.Add(I + 1);
    var K2Real: Integer:= TT4s1.LineOf(Src, 'Result := LSP;');
    var K4Read: Integer:= TT4s1.LineOf(Src, 'var Seed: Integer := LSP + 1;');
    FRec.Add('located the probe lines', (K1Read > 0) and (TypeLines.Count = 2) and (K2Real > 0) and (K4Read > 0),
      Format('k1=%d types=%s k2read=%d k4=%d', [K1Read, Show(TypeLines), K2Real, K4Read]));
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('TypeRefProbe.pas')]);
    for var F: TTwinFind in All do
      if F.Rule = 'used-before-assignment' then
        Hit.Add(F.Line);
    FRec.Add('K1 unassigned read', Hit.Contains(K1Read));
    FRec.Add('K2 real read', Hit.Contains(K2Real));
    FRec.Add('K4 read inside an initialiser', Hit.Contains(K4Read), 'the initialiser is a SIBLING of the type node; the fix must not swallow it');
    FRec.Add('no finding on the type annotation (K2)', (TypeLines.Count = 2) and not Hit.Contains(TypeLines[0]));
    FRec.Add('no finding on the type annotation (K3)', (TypeLines.Count = 2) and not Hit.Contains(TypeLines[1]));
    FRec.Add('the rule produced findings on this file', Hit.Count > 0, 'count=' + IntToStr(Hit.Count));
    FRec.Add('and exactly the three genuine ones', Hit.Count = 3, 'count=' + IntToStr(Hit.Count) + ' lines=' + Show(Hit));  // dl:ok magic-literal@636a -- REVIEWED 2026-12-06 DTEST4F: expected fixture literal, line number or LSP request id copied from the runner check
  finally
    TypeLines.Free;
    Hit.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs1FlowTyperefNotAReadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1FlowTyperefNotAReadTest.T1TyperefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TyperefCheck', ['located the probe lines', 'K1 unassigned read', 'K2 real read', 'K4 read inside an initialiser',
    'no finding on the type annotation (K2)', 'no finding on the type annotation (K3)', 'the rule produced findings on this file',
    'and exactly the three genuine ones']);
  TDUnitX.RegisterTestFixture(TDLT4fs1FlowTyperefNotAReadTest);

end.
