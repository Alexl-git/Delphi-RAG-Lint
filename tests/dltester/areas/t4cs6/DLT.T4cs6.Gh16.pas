unit DLT.T4cs6.Gh16;

/// <summary>Twin of run_v152_GH16.ps1 (GitHub #16): source text from a unit saved as UTF-8 WITH a BOM came out double-encoded in `context` (and find-callers --context): the BOM printed as text and every non-ASCII character as two. Output (--output-encoding utf8) of a UTF-8+BOM unit carries e-acute as C3 A9, never C3 83 C2 A9, and no BOM bytes; a cp1252 unit with the same comment still prints C3 A9.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). The engine's stdout is decoded as UTF-8 by TDLProcess, so "C3 A9" is U+00E9, the double-encoded form is U+00C3 U+00A9 and a printed BOM is U+FEFF or U+00EF U+00BB U+00BF; the fixture bytes are written from code points so this file stays 7-bit ASCII. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GH16.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Gh16Test = class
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
    procedure T4cs6Gh16_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_CTX_GOOD = 'context BOM unit: e-acute is C3 A9';
  ID_CTX_NOT_DOUBLE = 'context BOM unit: not double-encoded';
  ID_CTX_NO_BOM = 'context BOM unit: no BOM in output';
  ID_FC_CTX = 'find-callers --context BOM unit: not double-encoded';
  ID_ANSI = 'control: cp1252 unit still prints C3 A9';
  CP_1252 = 1252;
  E_ACUTE = #$E9;

function Good: string;
begin
  Result:= 'caf' + E_ACUTE;
end;

function Bad: string;
begin
  Result:= #$C3 + #$A9;
end;

function BomText: string;
begin
  Result:= #$FEFF;
end;

function BomDoubled: string;
begin
  Result:= #$EF + #$BB + #$BF;
end;

procedure TDLT4cs6Gh16Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6gh16');
  try
    Fx.Put('fx\Shapes.pas', TT4cs6.Src(['unit Shapes;', 'interface', 'type', '  TCircle = class', '  public', '    procedure Draw;', '  end;', 'implementation',
      'procedure TCircle.Draw; begin end;', 'end.']));
    var Painter: string:= TT4cs6.Src(['unit Painter;', 'interface', 'uses Shapes;', 'procedure PaintCircle(C: TCircle);', 'implementation',
      'procedure PaintCircle(C: TCircle);', 'begin', '  { caf' + E_ACUTE + ': draw the circle }', '  C.Draw;', 'end;', 'end.']);
    TFile.WriteAllBytes(Fx.P('fx\Painter.pas'), TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Painter));
    var Ansi: string:= TT4cs6.Src(['unit AnsiPainter;', 'interface', 'uses Shapes;', 'procedure PaintAnsi(C: TCircle);', 'implementation',
      'procedure PaintAnsi(C: TCircle);', 'begin', '  { caf' + E_ACUTE + ': draw it again }', '  C.Draw;', 'end;', 'end.']);
    TFile.WriteAllBytes(Fx.P('fx\AnsiPainter.pas'), TEncoding.GetEncoding(CP_1252).GetBytes(Ansi));
    var Db: string:= Fx.P('fx.sqlite');
    var Idx: Integer:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode;
    FRec.Add(ID_INDEXED, (Idx = 0) and FileExists(Db), 'exit ' + IntToStr(Idx));

    var H: string:= TT3.Go(Fx, ['context', '--task', 'modify Painter.PaintCircle', '--format', 'md', '--output-encoding', 'utf8', '--db', Db]).StdOut;
    FRec.Add(ID_CTX_GOOD, H.Contains(Good), 'caf + C3 A9 not found');
    FRec.Add(ID_CTX_NOT_DOUBLE, not H.Contains(Bad), 'found C3 83 C2 A9');
    FRec.Add(ID_CTX_NO_BOM, not H.Contains(BomDoubled) and not H.Contains(BomText), 'found BOM bytes');

    H:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Draw', '--context', '2', '--output-encoding', 'utf8', '--db', Db]).StdOut;
    FRec.Add(ID_FC_CTX, not H.Contains(Bad) and H.Contains(Good), 'C3 83 C2 A9 present or C3 A9 missing');

    H:= TT3.Go(Fx, ['context', '--task', 'modify AnsiPainter.PaintAnsi', '--format', 'md', '--output-encoding', 'utf8', '--db', Db]).StdOut;
    FRec.Add(ID_ANSI, H.Contains(Good) and not H.Contains(Bad), 'cp1252 decode changed');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Gh16Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Gh16Test.T4cs6Gh16_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Gh16_Check', [
    ID_INDEXED,
    ID_CTX_GOOD,
    ID_CTX_NOT_DOUBLE,
    ID_CTX_NO_BOM,
    ID_FC_CTX,
    ID_ANSI]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Gh16Test);

end.
