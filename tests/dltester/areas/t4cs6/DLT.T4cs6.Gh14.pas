unit DLT.T4cs6.Gh14;

/// <summary>Twin of run_v152_GH14.ps1 (GitHub #14): `impact --qname` counted the callers of EVERY routine sharing the last name segment and answered for a qname that names no symbol. Fixture Shapes.TCircle.Draw / Shapes.TSquare.Draw with Painter + AnsiPainter calling TCircle.Draw and SquarePainter calling TSquare.Draw: depth 1 of TCircle.Draw is 2 callers in 2 units (json agrees, find-callers --resolved agrees, usages --width wide agrees), TSquare.Draw is 1 caller in 1 unit, an unknown qname exits 1 without a caller count, depth 2 still walks to Client.Go.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). The fixture units are written by the twin and indexed by the spawned engine; text answers are read as the runners' 2&gt;&amp;1 capture, json answers from stdout only. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_GH14.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6Gh14Test = class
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
    procedure T4cs6Gh14_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_CIRCLE = 'TCircle.Draw: 2 callers in 2 units, exit 0';
  ID_SQUARE = 'TSquare.Draw: 1 caller in 1 unit';
  ID_JSON = 'json levels[0] = 2 callers / 2 units';
  ID_FINDCALLERS = 'agrees with find-callers --resolved (2 callers)';
  ID_UNKNOWN = 'unknown qname: exit 1, no caller count';
  ID_USAGES = 'usages --width wide at TCircle.Draw: impact depth 1 = 2 callers';
  ID_DEPTH2 = 'positive control: depth 2 reaches Client.Go (1 caller)';
  USAGES_LINE = '6';
  USAGES_COL = '46';
  CALLERS_TWO = 2;

procedure TDLT4cs6Gh14Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6gh14');
  try
    Fx.Put('fx\Shapes.pas', TT4cs6.Src(['unit Shapes;', 'interface', 'type', '  TCircle = class', '  public', '    procedure Draw;', '  end;',
      '  TSquare = class', '  public', '    procedure Draw;', '  end;', 'implementation', 'procedure TCircle.Draw; begin end;',
      'procedure TSquare.Draw; begin end;', 'end.']));
    Fx.Put('fx\Painter.pas', TT4cs6.Src(['unit Painter;', 'interface', 'uses Shapes;', 'procedure PaintCircle(C: TCircle);', 'implementation',
      'procedure PaintCircle(C: TCircle); begin C.Draw; end;', 'end.']));
    Fx.Put('fx\AnsiPainter.pas', TT4cs6.Src(['unit AnsiPainter;', 'interface', 'uses Shapes;', 'procedure PaintAnsi(C: TCircle);', 'implementation',
      'procedure PaintAnsi(C: TCircle); begin C.Draw; end;', 'end.']));
    Fx.Put('fx\SquarePainter.pas', TT4cs6.Src(['unit SquarePainter;', 'interface', 'uses Shapes;', 'procedure PaintSquare(S: TSquare);', 'implementation',
      'procedure PaintSquare(S: TSquare); begin S.Draw; end;', 'end.']));
    Fx.Put('fx\Client.pas', TT4cs6.Src(['unit Client;', 'interface', 'uses Shapes, Painter;', 'procedure Go;', 'implementation',
      'procedure Go; var C: TCircle; begin C := TCircle.Create; PaintCircle(C); end;', 'end.']));
    var Db: string:= Fx.P('fx.sqlite');
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    FRec.Add(ID_INDEXED, (Idx.ExitCode = 0) and FileExists(Db), 'exit ' + IntToStr(Idx.ExitCode));

    var R: TDLProcResult:= TT3.Go(Fx, ['impact', '--qname', 'Shapes.TCircle.Draw', '--depth', '1', '--db', Db]);
    FRec.Add(ID_CIRCLE, TT4cs6.Rx(R.Both, 'Depth 1:\s+2 callers in 2 units') and (R.ExitCode = 0), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);
    R:= TT3.Go(Fx, ['impact', '--qname', 'Shapes.TSquare.Draw', '--depth', '1', '--db', Db]);
    FRec.Add(ID_SQUARE, TT4cs6.Rx(R.Both, 'Depth 1:\s+1 callers? in 1 units?') and (R.ExitCode = 0), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);

    var J: TJSONValue:= TT4cs6.Json(TT3.Go(Fx, ['impact', '--qname', 'Shapes.TCircle.Draw', '--depth', '1', '--format', 'json', '--db', Db]).StdOut);
    try
      var Ok: Boolean:= False;
      var Lv: TJSONArray:= TT4cs6.Arr(J, 'levels');
      if (Lv <> nil) and (Lv.Count > 0) then
        Ok:= (TT4cs6.Int(Lv.Items[0], 'callers') = CALLERS_TWO) and (TT4cs6.Int(Lv.Items[0], 'units') = CALLERS_TWO);
      FRec.Add(ID_JSON, Ok, 'levels[0] is not 2 callers / 2 units');
    finally
      J.Free;
    end;

    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'TCircle.Draw', '--resolved', '--db', Db]);
    FRec.Add(ID_FINDCALLERS, TT4cs6.Rx(R.Both, '2 callers'), R.Both.Trim);

    R:= TT3.Go(Fx, ['impact', '--qname', 'NoSuchUnit.TNothing.Draw', '--depth', '1', '--db', Db]);
    FRec.Add(ID_UNKNOWN, (R.ExitCode = 1) and not TT4cs6.Rx(R.Both, 'callers in') and TT4cs6.Rx(R.Both, 'NoSuchUnit\.TNothing\.Draw'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);

    var U: TJSONValue:= TT4cs6.Json(TT3.Go(Fx, ['usages', '--name', 'Draw', '--in', Fx.P('fx\Painter.pas'), '--line', USAGES_LINE, '--col', USAGES_COL,
      '--width', 'wide', '--depth', '1', '--format', 'json', '--db', Db]).StdOut);
    try
      var UOk: Boolean:= False;
      var Imp: TJSONArray:= TT4cs6.Arr(U, 'impact');
      if (Imp <> nil) and (Imp.Count > 0) then
        UOk:= TT4cs6.Rx(TT4cs6.Str(U as TJSONObject, 'bound'), 'TCircle\.Draw') and (TT4cs6.Int(Imp.Items[0], 'callers') = CALLERS_TWO);
      FRec.Add(ID_USAGES, UOk, 'bound / impact[0].callers not as wanted');
    finally
      U.Free;
    end;

    R:= TT3.Go(Fx, ['impact', '--qname', 'Shapes.TCircle.Draw', '--depth', '2', '--db', Db]);
    FRec.Add(ID_DEPTH2, TT4cs6.Rx(R.Both, 'Depth 2:\s+1 callers? in 1 units?'), 'exit ' + IntToStr(R.ExitCode) + ' / ' + R.Both.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6Gh14Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6Gh14Test.T4cs6Gh14_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Gh14_Check', [
    ID_INDEXED,
    ID_CIRCLE,
    ID_SQUARE,
    ID_JSON,
    ID_FINDCALLERS,
    ID_UNKNOWN,
    ID_USAGES,
    ID_DEPTH2]);
  TDUnitX.RegisterTestFixture(TDLT4cs6Gh14Test);

end.
