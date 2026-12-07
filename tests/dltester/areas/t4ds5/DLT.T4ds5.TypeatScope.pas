unit DLT.T4ds5.TypeatScope;

/// <summary>Twin of run_typeat_scope.ps1: typeat on a parameter N inside Shadow (a free routine with const N) resolves to ScopeFixture.Shadow.N, never the same-named field TFoo.N, for both the signature and the body occurrence; TFoo.N stays queryable.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_typeat_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5TypeatScopeTest = class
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
    procedure T1TypeatScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils;

const
  IDS: array[0..8] of string = (
    'index fixture exits 0',
    'db created',
    'located Shadow signature line in fixture',
    'located Shadow body line in fixture',
    'signature N resolves to Shadow.N (not TFoo.N)',
    'signature N does NOT resolve to TFoo.N',
    'body N resolves to Shadow.N (not TFoo.N)',
    'body N does NOT resolve to TFoo.N',
    'TFoo.N (the field) is still indexed');
  SIG_TEXT = 'function Shadow(const N, DIGITS: integer): string;';
  BODY_TEXT = '  S1 := StringOfChar(''0'', DIGITS) + IntToStr(N);';
  RESOLVED = 'Resolved:\s+ScopeFixture\.Shadow\.N\s*(\r|\n|$)';


/// <summary>Writes the first fixture file of this twin into the scratch folder.</summary>
procedure WriteScopeFixture(pFx: TC4Fx);
begin
  TT5.Put(pFx, 'src\ScopeFixture.pas', TT5.Src([
      'unit ScopeFixture;', '', 'interface', '', 'type', '  TFoo = class', '  public', '    N: TDateTime;',
      '    procedure Touch;', '  end;', '', 'function Shadow(const N, DIGITS: integer): string;', '', 'implementation', '',
      'uses', '  System.SysUtils;', '', 'procedure TFoo.Touch;', 'begin', '  N := Now;', 'end;', '',
      SIG_TEXT, 'var', '  S1: string;', 'begin', BODY_TEXT, '  Result := Copy(S1, Length(S1) - DIGITS + 1, DIGITS);',
      'end;', '', 'end.']));
end;

procedure TDLT4ds5TypeatScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5typeatscope');
  try
    var Pas: string:= Fx.P('src\ScopeFixture.pas');
    var Db: string:= Fx.P('scope.sqlite');
    WriteScopeFixture(Fx);
    FRec.Add(IDS[0], TT5.Code(Fx, ['index', Fx.P('src'), '--db', Db]) = 0);
    FRec.Add(IDS[1], TFile.Exists(Db));
    var SigLine: Integer:= TT5.LineNo(Pas, SIG_TEXT);
    var BodyLine: Integer:= TT5.LineNo(Pas, BODY_TEXT);
    FRec.Add(IDS[2], SigLine > 0);
    FRec.Add(IDS[3], BodyLine > 0);
    var SigCol: Integer:= SIG_TEXT.IndexOf('const N') + Length('const ') + 1;
    var SigOut: string:= TT5.Both(Fx, ['typeat', Pas + ':' + IntToStr(SigLine) + ':' + IntToStr(SigCol), '--db', Db]);
    FRec.Add(IDS[4], TT5.Rx(SigOut, RESOLVED), SigOut);
    FRec.Add(IDS[5], not TT5.Rx(SigOut, 'ScopeFixture\.TFoo\.N'), SigOut);
    var BodyCol: Integer:= BODY_TEXT.IndexOf('IntToStr(N)') + Length('IntToStr(') + 1;
    var BodyOut: string:= TT5.Both(Fx, ['typeat', Pas + ':' + IntToStr(BodyLine) + ':' + IntToStr(BodyCol), '--db', Db]);
    FRec.Add(IDS[6], TT5.Rx(BodyOut, RESOLVED), BodyOut);
    FRec.Add(IDS[7], not TT5.Rx(BodyOut, 'ScopeFixture\.TFoo\.N'), BodyOut);
    var QOut: string:= TT5.Both(Fx, ['query', '--qname', 'ScopeFixture.TFoo.N', '--db', Db]);
    FRec.Add(IDS[8], TT5.Rx(QOut, 'ScopeFixture\.TFoo\.N'), QOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5TypeatScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5TypeatScopeTest.T1TypeatScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypeatScopeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5TypeatScopeTest);

end.